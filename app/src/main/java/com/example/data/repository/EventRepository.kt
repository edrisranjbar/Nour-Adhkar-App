package com.example.data.repository

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

data class EventMessage(val label: String, val greeting: String)

data class HomeEvent(
    val key: String, val label: String, val greeting: String, val start: Long, val target: Long,
    val light: String?, val dark: String?, val duration: Long, val grace: Long,
    val translations: Map<String, EventMessage> = emptyMap()
)

class EventRepository(context: Context) {
    private val prefs = context.getSharedPreferences("home_events", Context.MODE_PRIVATE)

    private fun parse(raw: String): List<HomeEvent> {
        val events = JSONObject(raw).getJSONArray("events")
        return List(events.length()) { i ->
            val e = events.getJSONObject(i)
            fun image(name: String) = e.optString(name).takeIf { it.startsWith("https://") }
            val messages = e.optJSONObject("translations")
            val translations = messages?.keys()?.asSequence()?.mapNotNull { code ->
                val entry = messages.optJSONObject(code) ?: return@mapNotNull null
                val label = entry.optString("label").trim()
                val greeting = entry.optString("greeting").trim()
                if (label.isBlank() || greeting.isBlank()) null else code to EventMessage(label, greeting)
            }?.toMap().orEmpty()
            HomeEvent(e.getString("id") + ":" + e.getLong("target"), e.getString("label"),
                e.getString("greeting"), e.getLong("start"), e.getLong("target"),
                image("light"), image("dark"), e.getLong("duration"), e.getLong("grace"), translations)
        }
    }

    fun cached(): List<HomeEvent> {
        val raw = prefs.getString("json", null) ?: return emptyList()
        return runCatching { parse(raw) }.getOrDefault(emptyList())
    }

    fun seen(event: HomeEvent) = prefs.getBoolean(event.key, false)
    fun markSeen(event: HomeEvent) = prefs.edit().putBoolean(event.key, true).apply()
    fun now() = System.currentTimeMillis() + prefs.getLong("offset", 0)

    suspend fun refresh() = withContext(Dispatchers.IO) {
        val connection = URL("https://api.adhkar.ir/api/event-countdown").openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 5000
            connection.readTimeout = 5000
            connection.useCaches = false
            val raw = connection.inputStream.bufferedReader().use { it.readText() }
            val events = parse(raw)
            val offset = JSONObject(raw).getLong("now") - System.currentTimeMillis()
            prefs.edit().putString("json", raw).putLong("offset", offset).apply()
            events
        } finally { connection.disconnect() }
    }
}
