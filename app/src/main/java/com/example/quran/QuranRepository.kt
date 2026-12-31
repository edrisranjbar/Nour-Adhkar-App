package com.example.quran

import android.content.Context
import android.util.Xml
import org.json.JSONArray
import org.json.JSONObject
import org.xmlpull.v1.XmlPullParser

data class QuranVerse(
    val surahNumber: Int,
    val surahName: String,
    val verseNumber: Int,
    val text: String,
    val bismillah: String?,
    val pageNumber: Int,
    /** KFGQPC-encoded text for the bundled UthmanicHafs font; [text] stays Tanzil for search. */
    val displayText: String = text,
    /** Old Madinah Unicode encoding for the page reader. */
    val madaniText: String = displayText
) {
    val id: String = "$surahNumber:$verseNumber"
}

data class QuranPage(
    val number: Int,
    val verses: List<QuranVerse>,
    val lines: List<MadaniLine>
)

sealed interface MadaniLine {
    data class Ayahs(val tokenCount: Int, val centered: Boolean) : MadaniLine
    data class Heading(val surahNumber: Int, val text: String) : MadaniLine
    data class Bismillah(val text: String) : MadaniLine
}

data class QuranSurah(
    val number: Int,
    val name: String,
    val firstPage: Int,
    val verseCount: Int
)

data class QuranCorpus(
    val pages: List<QuranPage>,
    val verses: List<QuranVerse>,
    val surahs: List<QuranSurah>
)

/**
 * Loads the unchanged Tanzil Uthmani text and maps it to the 604 Madani pages.
 * The original text and its required copyright notice are bundled in assets.
 *
 * The KFGQPC HAFS font uses KFGQPC's own mark encoding (e.g. U+06E1 for sukun, U+0652 for the
 * rounded zero), so Tanzil text shows placeholder circles in it. Each verse therefore also carries
 * the matching KFGQPC text for display, and bismillah headers use KFGQPC's 1:1.
 */
object QuranRepository {
    const val PAGE_COUNT = 604
    const val VERSE_COUNT = 6236

    @Volatile
    private var cachedCorpus: QuranCorpus? = null

    fun load(context: Context): QuranCorpus {
        cachedCorpus?.let { return it }
        return synchronized(this) {
            cachedCorpus ?: parse(context.applicationContext).also { cachedCorpus = it }
        }
    }

    private fun parse(context: Context): QuranCorpus {
        val pageByVerse = parsePageIndex(context)
        val displayTextByVerse = parseDisplayText(context, "kfgqpc-hafs.txt")
        val madaniTextByVerse = parseDisplayText(context, "madani-display.txt")
        check(displayTextByVerse.size == VERSE_COUNT) {
            "Expected $VERSE_COUNT KFGQPC verses, found ${displayTextByVerse.size}."
        }
        check(madaniTextByVerse.size == VERSE_COUNT) {
            "Expected $VERSE_COUNT Old Madinah verses, found ${madaniTextByVerse.size}."
        }
        val displayBismillah = displayTextByVerse.getValue("1:1")
        val madaniBismillah = madaniTextByVerse.getValue("1:1")
        val verses = parseVerses(context, pageByVerse).map { verse ->
            verse.copy(
                displayText = requireNotNull(displayTextByVerse[verse.id]) { "No KFGQPC text for ${verse.id}." },
                bismillah = verse.bismillah?.let { displayBismillah },
                madaniText = madaniTextByVerse.getValue(verse.id)
            )
        }
        check(verses.size == VERSE_COUNT) { "Expected $VERSE_COUNT Quran verses, found ${verses.size}." }

        val surahs = verses
            .groupBy(QuranVerse::surahNumber)
            .toSortedMap()
            .map { (number, surahVerses) ->
                QuranSurah(
                    number = number,
                    name = surahVerses.first().surahName,
                    firstPage = surahVerses.first().pageNumber,
                    verseCount = surahVerses.size
                )
            }
        check(surahs.size == 114) { "Expected 114 Quran surahs, found ${surahs.size}." }
        val layout = context.assets.open("quran/madani-lines.json").bufferedReader().use {
            JSONArray(it.readText())
        }
        check(layout.length() == PAGE_COUNT)
        val versesByPage = verses.groupBy(QuranVerse::pageNumber)
        var surahHeadingNumber = 0
        val pages = (1..PAGE_COUNT).map { pageNumber ->
            val pageVerses = versesByPage.getValue(pageNumber)
            val rows = layout.getJSONArray(pageNumber - 1)
            val expectedRows = if (pageNumber <= 2) 8 else 15
            check(rows.length() == expectedRows) { "Incorrect Madani row count on page $pageNumber." }
            val lines = List(rows.length()) { index ->
                when (val row = rows.get(index)) {
                    is Int -> {
                        check(row != 0) { "Empty ayah line on page $pageNumber." }
                        MadaniLine.Ayahs(kotlin.math.abs(row), centered = row < 0)
                    }
                    "b" -> MadaniLine.Bismillah(madaniBismillah)
                    is String -> {
                        check(row.startsWith("s"))
                        MadaniLine.Heading(++surahHeadingNumber, row.removePrefix("s"))
                    }
                    else -> error("Invalid Madani layout row on page $pageNumber: $row")
                }
            }
            val expectedTokens = pageVerses.sumOf { verse ->
                verse.madaniText.count { it == ' ' } + 2 // Words plus one ayah medallion.
            }
            check(lines.filterIsInstance<MadaniLine.Ayahs>().sumOf { it.tokenCount } == expectedTokens) {
                "Madani line lengths do not match page $pageNumber."
            }
            QuranPage(pageNumber, pageVerses, lines)
        }
        check(surahHeadingNumber == surahs.size)
        return QuranCorpus(pages = pages, verses = verses, surahs = surahs)
    }

    private fun parsePageIndex(context: Context): Map<String, Int> {
        val jsonText = context.assets.open("quran/page-index.json").bufferedReader().use { it.readText() }
        val index = JSONObject(jsonText)
        val result = HashMap<String, Int>(VERSE_COUNT)
        val pageKeys = index.keys()
        while (pageKeys.hasNext()) {
            val pageNumber = pageKeys.next().toInt()
            val ranges = index.getJSONArray(pageNumber.toString())
            for (rangeIndex in 0 until ranges.length()) {
                val range = ranges.getJSONObject(rangeIndex)
                val surah = range.getInt("s")
                for (ayah in range.getInt("a1")..range.getInt("a2")) {
                    result["$surah:$ayah"] = pageNumber
                }
            }
        }
        return result
    }

    private fun parseDisplayText(context: Context, fileName: String): Map<String, String> {
        val result = HashMap<String, String>(VERSE_COUNT)
        context.assets.open("quran/$fileName").bufferedReader().useLines { lines ->
            lines.filter { it.isNotBlank() && !it.startsWith("#") }.forEach { line ->
                val parts = line.split('|', limit = 3)
                result["${parts[0]}:${parts[1]}"] = parts[2]
            }
        }
        return result
    }

    private fun parseVerses(context: Context, pageByVerse: Map<String, Int>): List<QuranVerse> {
        return context.assets.open("quran/tanzil-uthmani.xml").use { input ->
            val parser = Xml.newPullParser().apply { setInput(input, "UTF-8") }
            parseXmlVerses(parser, pageByVerse)
        }
    }

    private fun parseXmlVerses(
        parser: XmlPullParser,
        pageByVerse: Map<String, Int>
    ): List<QuranVerse> {
        val verses = mutableListOf<QuranVerse>()
        var currentSurahNumber = 0
        var currentSurahName = ""

        while (parser.eventType != XmlPullParser.END_DOCUMENT) {
            if (parser.eventType == XmlPullParser.START_TAG) {
                when (parser.name) {
                    "sura" -> {
                        currentSurahNumber = parser.getAttributeValue(null, "index").toInt()
                        currentSurahName = parser.getAttributeValue(null, "name")
                    }

                    "aya" -> {
                        val verseNumber = parser.getAttributeValue(null, "index").toInt()
                        val id = "$currentSurahNumber:$verseNumber"
                        val pageNumber = requireNotNull(pageByVerse[id]) { "No page mapping for verse $id." }
                        verses += QuranVerse(
                            surahNumber = currentSurahNumber,
                            surahName = currentSurahName,
                            verseNumber = verseNumber,
                            text = parser.getAttributeValue(null, "text"),
                            bismillah = parser.getAttributeValue(null, "bismillah"),
                            pageNumber = pageNumber
                        )
                    }
                }
            }
            parser.next()
        }
        return verses
    }
}
