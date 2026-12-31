package com.example

import androidx.compose.ui.unit.LayoutDirection
import com.example.quran.QuranTranslation
import com.example.ui.language.*
import org.junit.Assert.*
import org.junit.Test

class EnglishCatalogTest {
    @Test fun englishIsOptInAndUsesLeftToRightLayout() {
        assertEquals(AppLanguage.FARSI, AppLanguage.fromCode(null))
        assertEquals(AppLanguage.ENGLISH, AppLanguage.fromCode("en"))
        AppLanguage.entries.forEach {
            assertEquals(it == AppLanguage.ENGLISH, it.layoutDirection == LayoutDirection.Ltr)
        }
        assertEquals(QuranTranslation.ENGLISH_ROWWAD,
            QuranTranslation.forLanguage(AppLanguage.ENGLISH, "fa_khorramdel"))
    }

    @Test fun englishCoversSharedLabelsAndKeepsArguments() {
        assertTrue(EnglishCatalog.keys.containsAll(ArabicCatalog.keys))
        assertTrue(EnglishCatalog.keys.containsAll(UrduCatalog.keys))
        val source = java.io.File("src/main/java/com/example/ui/language/EnglishCatalog.kt")
        val slots = Regex("""\{[0-9]+\}""")
        source.readLines().filter { '|' in it }.forEach { line ->
            val (key, target) = line.split('|', limit = 2)
            assertTrue(key, target.isNotBlank())
            assertEquals(key, slots.findAll(key).map { it.value }.sorted().toList(),
                slots.findAll(target).map { it.value }.sorted().toList())
        }
        val en = AppLanguage.ENGLISH
        assertEquals("in 2 hr 15 min", en.text("۲ ساعت و ۱۵ دقیقه دیگر"))
        assertEquals("Isha adhan", en.text("اذان عشاء"))
        assertEquals("In one hour", en.text("یک ساعت بعد"))
        assertEquals("Page 41 · Verses: 6", en.text("صفحه ۴۱ · ۶ آیه"))
    }
}
