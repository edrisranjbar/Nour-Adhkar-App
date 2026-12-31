package com.example.media

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaDataSource
import android.media.PlaybackParams
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

data class LectureState(
    val lectureId: String? = null,
    val isLoading: Boolean = false,
    val isPlaying: Boolean = false,
    val isDownloading: Boolean = false,
    val downloadPercent: Int? = null,
    val isAvailableOffline: Boolean = false,
    val positionMs: Int = 0,
    val durationMs: Int = 0,
    val speed: Float = 1f,
    val error: String? = null
)

/** Plays from the growing download or a previously validated offline file. */
object LecturePlayer {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var downloadJob: Job? = null
    @Volatile private var generation = 0L
    private var loadedUrl: String? = null
    private var player: MediaPlayer? = null
    private var source: GrowingLectureSource? = null
    private var prepared = false
    private val _state = MutableStateFlow(LectureState())
    val state: StateFlow<LectureState> = _state.asStateFlow()
    private const val NET_ERROR = "پخش انجام نشد. اتصال اینترنت را بررسی کنید."

    fun play(context: Context, lectureId: String, url: String) {
        if (_state.value.lectureId == lectureId && loadedUrl == url && _state.value.error == null &&
            (player != null || downloadJob?.isActive == true)) {
            resume(); return
        }
        generation++
        downloadJob?.cancel()
        release()
        loadedUrl = url
        val request = generation
        val speed = _state.value.speed
        _state.value = LectureState(lectureId = lectureId, isLoading = true, speed = speed)
        val app = context.applicationContext
        downloadJob = scope.launch {
            try {
                val local = withContext(Dispatchers.IO) {
                    LectureAudioStore(app).getOrDownload(lectureId, url, onBuffered = { reader ->
                        // Keep the writer running even if the decoder immediately asks for more.
                        scope.launch {
                            if (request != generation || player != null || _state.value.error != null) {
                                reader.close()
                            } else {
                                source = reader
                                prepare {
                                    setDataSource(object : MediaDataSource() {
                                        override fun getSize() = reader.getSize()
                                        override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int) =
                                            reader.readAt(position, buffer, offset, size)
                                        override fun close() = reader.close()
                                    })
                                }
                            }
                        }
                    }) { percent ->
                        _state.update { current ->
                            if (request == generation) current.copy(isDownloading = true, downloadPercent = percent)
                            else current
                        }
                    }
                }
                ensureActive()
                if (request == generation) {
                    _state.value = _state.value.copy(isDownloading = false, isAvailableOffline = true)
                    if (player == null) prepare { setDataSource(local.absolutePath) }
                }
            } catch (cancelled: CancellationException) { throw cancelled }
            catch (error: Exception) {
                if (request == generation) fail(error)
            }
        }
    }

    private fun fail(error: Exception? = null) {
        generation++
        downloadJob?.cancel()
        release()
        _state.value = LectureState(lectureId = _state.value.lectureId, speed = _state.value.speed,
            error = if (error is AudioStorageFullException) "فضای کافی برای دانلود وجود ندارد. کمی فضا آزاد کنید و دوباره تلاش کنید." else NET_ERROR)
    }

    private fun prepare(configure: MediaPlayer.() -> Unit) {
        val mp = MediaPlayer()
        player = mp
        try {
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            mp.configure()
            mp.setOnPreparedListener {
                if (player === it) {
                    prepared = true
                    applySpeed(it, _state.value.speed)
                    it.start()
                    _state.value = _state.value.copy(isLoading = false, isPlaying = true, durationMs = it.duration)
                }
            }
            mp.setOnCompletionListener {
                if (player === it) _state.value = _state.value.copy(isPlaying = false, positionMs = it.duration)
            }
            mp.setOnErrorListener { it, _, _ ->
                if (player === it) {
                    fail()
                }
                true
            }
            mp.prepareAsync()
        } catch (e: Exception) {
            fail()
        }
    }

    fun togglePlayPause() {
        val mp = player ?: return
        if (!prepared) return
        if (mp.isPlaying) {
            mp.pause(); _state.value = _state.value.copy(isPlaying = false)
        } else resume()
    }

    private fun resume() {
        val mp = player ?: return
        if (!prepared) return
        if (mp.duration > 0 && mp.currentPosition >= mp.duration - 300) mp.seekTo(0)
        mp.start(); _state.value = _state.value.copy(isPlaying = true)
    }

    fun seekTo(ms: Int) {
        val mp = player ?: return
        if (!prepared) return
        val target = ms.coerceIn(0, mp.duration.takeIf { it > 0 } ?: Int.MAX_VALUE)
        mp.seekTo(target); _state.value = _state.value.copy(positionMs = target)
    }

    fun skip(deltaMs: Int) {
        val position = player?.takeIf { prepared }?.currentPosition ?: return
        seekTo(position + deltaMs)
    }

    fun setSpeed(speed: Float) {
        _state.value = _state.value.copy(speed = speed)
        player?.takeIf { prepared }?.let { applySpeed(it, speed) }
    }

    /** Called by the UI on a timer while visible. */
    fun refreshPosition() {
        val mp = player ?: return
        if (prepared) _state.value = _state.value.copy(positionMs = mp.currentPosition)
    }

    fun stop() {
        generation++
        downloadJob?.cancel()
        downloadJob = null
        loadedUrl = null
        release()
        _state.value = LectureState(speed = _state.value.speed)
    }

    private fun applySpeed(mp: MediaPlayer, speed: Float) {
        runCatching {
            val wasPlaying = mp.isPlaying
            mp.playbackParams = PlaybackParams().setSpeed(speed)
            if (!wasPlaying) mp.pause() // setting params can auto-start playback
        }
    }

    private fun release() {
        prepared = false
        val previous = player
        player = null
        source?.close()
        source = null
        previous?.release()
    }
}
