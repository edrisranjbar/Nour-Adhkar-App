package com.example

import com.example.media.GrowingLectureSource
import java.io.IOException
import java.util.concurrent.*
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class GrowingLectureSourceTest {
    @get:Rule val folder = TemporaryFolder()

    @Test fun readsBeforeCompletionAndWaitsAtBufferBoundary() {
        val file = folder.newFile()
        file.writeBytes(byteArrayOf(1, 2))
        GrowingLectureSource(file, "", -1, null).use { source ->
            source.publish(2)
            val bytes = ByteArray(4)
            assertEquals(2, source.readAt(0, bytes, 0, 4))
            assertEquals(-1L, source.getSize())
            val read = CompletableFuture.supplyAsync { source.readAt(2, bytes, 2, 2) }
            assertThrows(TimeoutException::class.java) { read.get(100, TimeUnit.MILLISECONDS) }
            file.appendBytes(byteArrayOf(3, 4))
            source.publish(4, complete = true)
            assertEquals(2, read.get(2, TimeUnit.SECONDS))
            assertArrayEquals(byteArrayOf(1, 2, 3, 4), bytes)
            assertEquals(4L, source.getSize())
            assertEquals(-1, source.readAt(4, bytes, 0, 4))
            assertEquals(1, source.readAt(0, bytes, 0, 1))
        }
    }

    @Test fun closeUnblocksPendingDecoderRead() {
        val source = GrowingLectureSource(folder.newFile(), "", 2048, null)
        val read = CompletableFuture.supplyAsync { source.readAt(0, ByteArray(1), 0, 1) }
        source.close()
        val failure = assertThrows(ExecutionException::class.java) { read.get(2, TimeUnit.SECONDS) }
        assertTrue(failure.cause is IOException)
    }

    @Test fun distantSeekCanReadAheadOfDownload() {
        val server = com.sun.net.httpserver.HttpServer.create(java.net.InetSocketAddress("127.0.0.1", 0), 0)
        server.createContext("/audio") { exchange ->
            if (exchange.requestHeaders.getFirst("Range")?.startsWith("bytes=200000-") == true) {
                exchange.responseHeaders.add("Content-Range", "bytes 200000-200001/200002")
                exchange.sendResponseHeaders(206, 2)
                exchange.responseBody.use { it.write(byteArrayOf(7, 8)) }
            } else exchange.sendResponseHeaders(400, -1)
            exchange.close()
        }
        server.start()
        try {
            val url = "http://127.0.0.1:${server.address.port}/audio"
            GrowingLectureSource(folder.newFile(), url, 200002, null).use { source ->
                val bytes = ByteArray(2)
                val read = CompletableFuture.supplyAsync { source.readAt(200000, bytes, 0, 2) }
                assertEquals(2, read.get(5, TimeUnit.SECONDS))
                assertArrayEquals(byteArrayOf(7, 8), bytes)
            }
        } finally {
            server.stop(0)
        }
    }
}
