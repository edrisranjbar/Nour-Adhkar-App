package com.example

import com.example.data.model.AdhkarData
import com.example.data.model.AdhkarSearchIndex
import com.example.data.model.ADMIN_DHIKR_ID_OFFSET
import com.example.data.model.DhikrItem
import com.example.ui.language.*
import org.junit.Assert.*
import org.junit.Test

class EnglishAdhkarTest {
    private val en = AppLanguage.ENGLISH

    @Test fun everyBundledEntryHasAnEnglishNameMeaningAndSourceWhenProvided() {
        for (category in AdhkarData.categories) {
            assertNotEquals(category.title, en.text(category.title))
            assertNotEquals(category.description, en.text(category.description))
            for (item in AdhkarData.adhkarList.getValue(category.id)) {
                val label = "${category.id}/${item.id}"
                val translation = requireNotNull(item.english(en)) { label }
                assertTrue(label, translation.name.isNotBlank())
                assertTrue(label, translation.meaning.isNotBlank())
                assertEquals(item.persianTranslation, item.meaning(AppLanguage.FARSI))
                assertNull(item.meaning(AppLanguage.ARABIC))
                if (item.source.isNotBlank()) assertTrue(label, en.reference(item.source).any { it in 'A'..'Z' })
            }
        }
    }

    @Test fun englishSearchFindsNamesAndMeanings() {
        val index = AdhkarSearchIndex(AdhkarData.categories, AdhkarData.adhkarList, en::text, false) { item ->
            item.english(en)?.let { "${it.name} ${it.meaning}" }
        }
        for (query in listOf("THRONE VERSE", "neither drowsiness nor sleep")) {
            assertTrue(index.search(query).suggestions.any { it.category.id == "morning" })
        }
    }

    @Test fun changedPublishedTextCannotInheritAnotherMeaning() {
        val entry = DhikrItem(ADMIN_DHIKR_ID_OFFSET + 1, "اللَّهُمَّ صَيِّبًا نَافِعًا", "", 1, "")
        assertEquals("When it rains", entry.english(en)?.name)
        assertNull(entry.copy(arabicText = "changed").english(en))
    }
}
