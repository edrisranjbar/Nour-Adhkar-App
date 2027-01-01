package com.example.data.model

import java.text.Normalizer

internal data class AdhkarSearchSuggestion(
    val category: Category,
    val preview: DhikrItem?
)

internal data class AdhkarSearchResult(
    val query: String = "",
    val suggestions: List<AdhkarSearchSuggestion> = emptyList()
)

internal class AdhkarSearchIndex(
    categories: List<Category>,
    items: Map<String, List<DhikrItem>>,
    translateTitle: (String) -> String,
    includePersianTranslation: Boolean,
    localizedContent: (DhikrItem) -> String? = { null }
) {
    private data class IndexedDhikr(val item: DhikrItem, val text: List<String>)
    private data class Entry(
        val category: Category,
        val titles: List<String>,
        val compactTitles: List<String>,
        val adhkar: List<IndexedDhikr>
    )

    private val entries = categories.filter(Category::isEnabled).map { category ->
        val titles = listOf(category.title, translateTitle(category.title)).map(::normalizeSearch).distinct()
        val adhkar = items[category.id].orEmpty().map { item ->
            val text = listOfNotNull(
                item.arabicText,
                localizedContent(item),
                item.persianTranslation.takeIf { includePersianTranslation }
            ).map(::normalizeSearch)
            IndexedDhikr(item, text)
        }
        Entry(category, titles, titles.map { it.replace(" ", "") }, adhkar)
    }

    fun search(query: String): AdhkarSearchResult {
        val phrase = normalizeSearch(query)
        if (phrase.isEmpty()) return AdhkarSearchResult(query)
        val terms = phrase.split(' ')
        val compact = terms.joinToString("")
        val suggestions = entries.mapNotNull { entry ->
            val rank = when {
                entry.titles.any { it == phrase } -> 0
                entry.titles.any { it.startsWith(phrase) } -> 1
                entry.titles.any { phrase in it } -> 2
                entry.titles.any { title -> terms.all { it in title } } -> 3
                entry.compactTitles.any { compact in it } -> 3
                else -> null
            }
            if (rank != null) {
                rank to AdhkarSearchSuggestion(entry.category, preview = null)
            } else {
                entry.adhkar.firstOrNull { dhikr ->
                    dhikr.text.any { text -> terms.all { it in text } }
                }?.let { 4 to AdhkarSearchSuggestion(entry.category, preview = it.item) }
            }
        }.sortedBy { it.first }.take(5).map { it.second }
        return AdhkarSearchResult(query, suggestions)
    }
}

private fun normalizeSearch(text: String): String =
    buildString {
        for (char in Normalizer.normalize(text, Normalizer.Form.NFKD)) {
            when {
                char == 'ـ' || char.category in ignoredSearchMarks -> Unit
                char == 'ك' -> append('ک')
                char == 'ي' || char == 'ى' -> append('ی')
                char == 'ٱ' -> append('ا')
                char == 'ة' -> append('ه')
                char.isDigit() -> append(char.digitToInt())
                char.isLetter() -> append(char.lowercaseChar())
                isNotEmpty() && last() != ' ' -> append(' ')
            }
        }
    }.trimEnd()

private val ignoredSearchMarks = setOf(
    CharCategory.NON_SPACING_MARK,
    CharCategory.COMBINING_SPACING_MARK,
    CharCategory.ENCLOSING_MARK
)
