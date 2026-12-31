package com.example.data.repository

import android.content.Context
import com.example.ui.language.AppLanguage
import androidx.core.text.HtmlCompat
import com.example.data.model.ArticleItem
import com.example.data.model.ArticleBlock
import com.example.data.model.ArticleStyle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Articles managed in the admin panel («مقالات»), from `GET /api/app-articles`.
 *
 * Built to open instantly: the last response is cached on disk and kept parsed in memory, the cache
 * is warmed in the background when the app starts ([prefetch]), and refreshes are conditional
 * (ETag), so an unchanged list costs a tiny 304 and no re-parsing.
 */
object ArticlesRepository {
    private const val URL_ARTICLES = "https://api.adhkar.ir/api/app-articles"
    private const val PREFS = "articles"
    private const val KEY_CACHE = "articles_json"
    private const val KEY_LEGACY_CACHE = "posts_json"
    private const val KEY_ETAG = "articles_etag"
    private const val KEY_CHECKED_AT = "articles_checked_at"
    /** A list checked this recently is shown as is, without contacting the server again. */
    private const val FRESH_MILLIS = 10 * 60_000L

    // The original feed and its on-disk cache stay unchanged for existing readers.
    private val original = kotlinx.coroutines.flow.MutableStateFlow<List<ArticleItem>>(emptyList())
    private val english = kotlinx.coroutines.flow.MutableStateFlow<List<ArticleItem>>(emptyList())
    private fun memory(locale: String) = if (locale == "en") english else original
    fun articles(language: AppLanguage): kotlinx.coroutines.flow.StateFlow<List<ArticleItem>> = memory(language.code)

    private fun feed(context: Context) =
        if (PreferenceRepository(context).getAppLanguage() == AppLanguage.ENGLISH) "en" else "fa"

    /** Cached articles (memory first, then disk), or empty before the first successful load. */
    fun cached(context: Context): List<ArticleItem> = cached(context, feed(context))

    private fun cached(context: Context, locale: String): List<ArticleItem> {
        memory(locale).value.takeIf { it.isNotEmpty() }?.let { return it }
        val prefs = prefs(context, locale)
        val json = prefs.getString(KEY_CACHE, null) ?: prefs.getString(KEY_LEGACY_CACHE, null)
        return (json?.let { runCatching { parse(JSONArray(it)) }.getOrNull() }.orEmpty()).also { if (it.isNotEmpty()) memory(locale).value = it }
    }

    /** Warms the cache in the background at app start; failures are ignored (the screen retries). */
    suspend fun prefetch(context: Context) {
        runCatching { refresh(context) }
    }

    /**
     * Returns up-to-date articles. Skips the network when the list was checked within
     * [FRESH_MILLIS] unless [force]. Throws [ArticlesException] with a friendly message.
     */
    suspend fun refresh(context: Context, force: Boolean = false): List<ArticleItem> = withContext(Dispatchers.IO) {
        val locale = feed(context)
        val prefs = prefs(context, locale)
        val current = cached(context, locale)
        val checkedAt = prefs.getLong(KEY_CHECKED_AT, 0L)
        if (!force && current.isNotEmpty() && System.currentTimeMillis() - checkedAt < FRESH_MILLIS) return@withContext current

        val url = if (locale == "en") "$URL_ARTICLES?locale=en" else URL_ARTICLES
        val connection = (URL(url).openConnection() as HttpURLConnection).apply {
            useCaches = false
            connectTimeout = 15000
            readTimeout = 20000
            setRequestProperty("Accept", "application/json")
            if (current.isNotEmpty()) prefs.getString(KEY_ETAG, null)?.let { setRequestProperty("If-None-Match", it) }
        }
        try {
            val code = try { connection.responseCode } catch (e: IOException) {
                throw ArticlesException("اتصال به اینترنت برقرار نشد. لطفاً اتصال را بررسی کنید.")
            }
            if (code == HttpURLConnection.HTTP_NOT_MODIFIED) {
                prefs.edit().putLong(KEY_CHECKED_AT, System.currentTimeMillis()).apply()
                return@withContext current
            }
            if (code !in 200..299) throw ArticlesException("دریافت مقالات از سرور ممکن نشد. لطفاً بعداً دوباره تلاش کنید.")
            val body = connection.inputStream.bufferedReader().use { it.readText() }
            val data = runCatching { JSONObject(body).getJSONArray("data") }.getOrElse {
                throw ArticlesException("پاسخ سرور قابل خواندن نبود. لطفاً بعداً دوباره تلاش کنید.")
            }
            val parsed = parse(data)
            if (parsed.any { it.id.isBlank() || it.title.isBlank() } ||
                parsed.distinctBy { it.id }.size != parsed.size) {
                throw ArticlesException("پاسخ سرور قابل خواندن نبود.")
            }
            prefs.edit()
                .putString(KEY_CACHE, data.toString())
                .putString(KEY_ETAG, connection.getHeaderField("ETag"))
                .putLong(KEY_CHECKED_AT, System.currentTimeMillis())
                .remove(KEY_LEGACY_CACHE)
                .apply()
            memory(locale).value = parsed
            parsed
        } catch (e: IOException) {
            throw ArticlesException("اتصال به اینترنت برقرار نشد. لطفاً اتصال را بررسی کنید.")
        } finally {
            connection.disconnect()
        }
    }

    /** Reads both the app-articles shape and the older /api/posts cache. */
    private fun parse(data: JSONArray): List<ArticleItem> = (0 until data.length()).map { i ->
        val post = data.getJSONObject(i)
        val blocks = post.optJSONArray("blocks")?.let { array ->
            runCatching {
                List(array.length()) { index ->
                    val block = array.getJSONObject(index)
                    val style = ArticleStyle.valueOf(block.getString("type").uppercase())
                    val text = block.getString("text")
                    require(text.isNotBlank())
                    ArticleBlock(style, text)
                }
            }.getOrNull()
        }.orEmpty()
        val content = if (blocks.isEmpty()) post.optString("content").asPlainText() else post.getString("content")
        ArticleItem(
            id = post.optString("slug").takeIf { it.isNotBlank() && it != "null" } ?: post.optString("id"),
            title = post.optString("title").asPlainText(),
            summary = post.optString("excerpt").takeIf { it.isNotBlank() && it != "null" }?.asPlainText()
                ?: content.take(140),
            content = content,
            blocks = blocks,
            coverUrl = post.optString("coverUrl").takeIf { it.startsWith("https://") },
            readTime = readTime(content),
            author = post.optJSONObject("user")?.optString("name")?.takeIf { it.isNotBlank() } ?: "اذکار نور"
        )
    }

    /** Older posts may be rich HTML; the app shows plain text with paragraph breaks. */
    private fun String.asPlainText(): String =
        if ('<' in this && '>' in this) HtmlCompat.fromHtml(this, HtmlCompat.FROM_HTML_MODE_COMPACT).toString().trim()
        else trim()

    private fun readTime(content: String): String {
        val words = content.split(Regex("\\s+")).count { it.isNotBlank() }
        val minutes = (words / 180).coerceAtLeast(1)
        return "$minutes دقیقه مطالعه"
    }

    private fun prefs(context: Context, locale: String) =
        context.applicationContext.getSharedPreferences(if (locale == "fa") PREFS else "${PREFS}_$locale", Context.MODE_PRIVATE)
}

class ArticlesException(message: String) : Exception(message)
