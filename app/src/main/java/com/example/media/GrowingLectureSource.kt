package com.example.media

import java.io.Closeable
import kotlinx.coroutines.*
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL

/** Reads the same bytes the offline download writes. The open descriptor survives rename. */
internal class GrowingLectureSource(
    file: File,
    private val url: String,
    private val length: Long,
    private val validator: String?
) : Closeable {
    private val input = RandomAccessFile(file, "r")
    private val lock = Object()
    private var available = 0L
    private var finished = false
    private var closed = false
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var extraStart = -1L
    private var extra = ByteArray(0)
    private var fetching = false
    private var ranges = true

    fun publish(bytes: Long, complete: Boolean = false) = synchronized(lock) {
        available = bytes
        finished = complete
        lock.notifyAll()
    }

    fun getSize(): Long = synchronized(lock) { if (finished) available else length }

    fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
        if (size == 0) return 0
        synchronized(lock) {
            while (!closed) {
                if (position < available) {
                    input.seek(position)
                    return input.read(buffer, offset, minOf(size.toLong(), available - position).toInt())
                }
                if (finished || (length >= 0 && position >= length)) return -1
                val index = position - extraStart
                if (index >= 0 && index < extra.size) {
                    val count = minOf(size, extra.size - index.toInt())
                    extra.copyInto(buffer, offset, index.toInt(), index.toInt() + count)
                    return count
                }
                // A seek or a decoder probing end tags must not wait for the whole file.
                if (ranges && !fetching && position - available > 128 * 1024) {
                    fetching = true
                    scope.launch { fetchRange(position) }
                }
                lock.wait()
            }
        }
        throw IOException("Lecture closed")
    }

    private fun fetchRange(start: Long) {
        val bytes = runCatching {
            val connection = URL(url).openConnection() as HttpURLConnection
            try {
                connection.connectTimeout = 5000
                connection.readTimeout = 5000
                connection.setRequestProperty("Accept-Encoding", "identity")
                connection.setRequestProperty("Range", "bytes=$start-${start + 262143}")
                validator?.let { connection.setRequestProperty("If-Range", it) }
                check(connection.responseCode == HttpURLConnection.HTTP_PARTIAL)
                check(connection.getHeaderField("Content-Range")?.startsWith("bytes $start-") == true)
                val data = ByteArray(256 * 1024)
                var n = 0
                connection.inputStream.use { stream ->
                    while (n < data.size && scope.isActive) {
                        val count = stream.read(data, n, data.size - n)
                        if (count < 0) break
                        n += count
                    }
                }
                check(n > 0)
                data.copyOf(n)
            } finally {
                connection.disconnect()
            }
        }.getOrNull()
        synchronized(lock) {
            fetching = false
            if (bytes == null) ranges = false else {
                extraStart = start
                extra = bytes
            }
            lock.notifyAll()
        }
    }

    override fun close() {
        synchronized(lock) {
            if (closed) return
            closed = true
            lock.notifyAll()
            input.close()
        }
        scope.cancel()
    }
}
