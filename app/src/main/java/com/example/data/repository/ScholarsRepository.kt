package com.example.data.repository

import android.content.Context
import coil.ImageLoader
import coil.imageLoader
import com.example.data.model.Lecture
import com.example.data.model.Scholar
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Scholars and lectures managed from the admin panel: `GET /api/scholars`, cached for offline use.
 * Falls back to the bundled `assets/scholars.json` when nothing has been fetched yet (see docs/scholars.md).
 */
object ScholarsRepository {
    private const val URL_SCHOLARS = "https://api.adhkar.ir/api/scholars"
    private const val PREFS = "scholars"
    private const val KEY_CACHE = "scholars_json"
    private val refreshLock = Mutex()
    @Volatile private var catalogue: List<Scholar>? = null
    @Volatile private var portraits: ImageLoader? = null

    // The panel stores each replacement under a new URL. Share Coil's caches but
    // skip HTTP expiry checks only for these public, versioned portraits.
    fun portraitLoader(context: Context): ImageLoader = portraits ?: synchronized(this) {
        portraits ?: context.applicationContext.imageLoader.newBuilder()
            .respectCacheHeaders(false)
            .build().also { portraits = it }
    }

    fun inMemory(): List<Scholar>? = catalogue

    /** Last fetched list, else the bundled one. Never throws. */
    suspend fun cached(context: Context): List<Scholar> = withContext(Dispatchers.IO) {
        refreshLock.withLock {
            catalogue ?: (context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_CACHE, null)
                ?.let { runCatching { parse(JSONArray(it)) }.getOrNull() }
                ?: bundled(context)).also { catalogue = it }
        }
    }

    /** Fetches the admin-managed list and caches it. Returns null on any failure so the caller keeps what it has. */
    suspend fun refresh(context: Context): List<Scholar>? = refreshLock.withLock {
        withContext(Dispatchers.IO) { fetch(context) }
    }

    private fun fetch(context: Context): List<Scholar>? {
        val connection = (URL(URL_SCHOLARS).openConnection() as HttpURLConnection).apply {
            connectTimeout = 15000
            readTimeout = 15000
            setRequestProperty("Accept", "application/json")
        }
        return try {
            if (connection.responseCode !in 200..299) return null
            val body = connection.inputStream.bufferedReader().use { it.readText() }
            val data = JSONObject(body).getJSONArray("data")
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val json = data.toString()
            if (json == prefs.getString(KEY_CACHE, null)) catalogue?.let { return it }
            val parsed = parse(data)
            prefs.edit().putString(KEY_CACHE, json).apply()
            parsed.also { catalogue = it }
        } catch (e: Exception) {
            null
        } finally {
            connection.disconnect()
        }
    }

    private fun bundled(context: Context): List<Scholar> = runCatching {
        val root = context.assets.open("scholars.json").bufferedReader().use { JSONObject(it.readText()) }
        parse(root.getJSONArray("scholars"))
    }.getOrDefault(emptyList())

    private fun parse(scholars: JSONArray): List<Scholar> = (0 until scholars.length()).map { i ->
        val s = scholars.getJSONObject(i)
        val id = s.get("id").toString()
        val lectures = s.optJSONArray("lectures")
        Scholar(
            id = id,
            name = s.getString("name"),
            tagline = s.optString("tagline"),
            bio = s.optString("bio"),
            hue = s.optDouble("hue", 150.0).toFloat(),
            photoUrl = s.optString("photoUrl").takeIf { it.startsWith("http") },
            lectures = (0 until (lectures?.length() ?: 0)).map { j ->
                val l = lectures!!.getJSONObject(j)
                Lecture(
                    id = "$id-${l.opt("id") ?: j}",
                    title = l.getString("title"),
                    description = l.optString("description").takeIf { it != "null" }.orEmpty(),
                    audioUrl = l.getString("audioUrl"),
                    durationSec = l.optInt("durationSec", -1).takeIf { it > 0 }
                )
            }
        )
    }
}
