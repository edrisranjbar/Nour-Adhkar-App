package com.example

import com.example.data.model.AdhkarSearchIndex
import com.example.data.model.Category
import com.example.data.model.DhikrItem
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AdhkarSearchTest {
    private val leaving = Category("leaving_mosque", "دعای خروج از مسجد", "", "mosque", 1)
    private val remembrance = Category("daily", "ذکرهای روزانه", "", "", 1)
    private val bodyMatch = Category("other", "دعای دیگر", "", "", 1)
    private val disabled = Category("disabled", "خروج از مسجد", "", "", 1, isEnabled = false)
    private val exitPrayer = DhikrItem(1, "اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ", "بارالها! از فضل تو درخواست می‌کنم.", 1, "")
    private val index = AdhkarSearchIndex(
        categories = listOf(bodyMatch, remembrance, leaving, disabled),
        items = mapOf(
            leaving.id to listOf(exitPrayer),
            bodyMatch.id to listOf(exitPrayer.copy(persianTranslation = "هنگام خروج از مسجد"))
        ),
        translateTitle = { if (it == leaving.title) "دعاء الخروج من المسجد" else it },
        includePersianTranslation = true
    )

    @Test
    fun findsLeavingMosqueByTitleBeforeTextMatches() {
        val suggestions = index.search("خروج از مسجد").suggestions
        assertEquals(listOf(leaving.id, bodyMatch.id), suggestions.map { it.category.id })
        assertNull(suggestions.first().preview)
        assertNotNull(suggestions.last().preview)
    }

    @Test
    fun normalizesArabicAndPersianFormsAndSpacing() {
        assertEquals(leaving, index.search("دُعايِ   خروج از مسجد").suggestions.first().category)
        assertEquals(remembrance, index.search("ذكرهاي روزانه").suggestions.first().category)
        assertEquals(remembrance, index.search("ذکرهای‌روزانه").suggestions.first().category)
        assertEquals(leaving, index.search("الخروج من المسجد").suggestions.first().category)
    }

    @Test
    fun searchesUnvocalizedArabicAndIgnoresEmptyQueries() {
        assertEquals(exitPrayer, index.search("اسالك من فضلك").suggestions.single { it.category == leaving }.preview)
        assertTrue(index.search("  ـ  ").suggestions.isEmpty())
    }
}
