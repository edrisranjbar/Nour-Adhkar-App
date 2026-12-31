package com.example.data.model

enum class ArticleStyle { PARAGRAPH, HEADING, SUBHEADING, ARABIC, QUOTE, BULLET, SOURCE }

data class ArticleBlock(val style: ArticleStyle, val text: String)

private val marks = Regex("[\u064B-\u0652\u0670]")
private val persian = Regex("[پچژگکی]")
private val bullet = Regex("^[•▪-]\\s+")

/** Legacy articles have only line breaks. Never strip punctuation or diacritics. */
fun legacyArticleBlocks(title: String, body: String): List<ArticleBlock> {
    val result = mutableListOf<ArticleBlock>()
    val lines = body.lineSequence().map { it.trim() }.filter { it.isNotEmpty() }.toList()
    lines.forEachIndexed { index, line ->
        if (index == 0 && lines.size > 1 && line == title.trim()) return@forEachIndexed
        val style = when {
            line.startsWith("📌") || line.startsWith("منبع:") || line.startsWith("منابع:") ||
                line.startsWith("منبع تکمیلی:") -> ArticleStyle.SOURCE
            line.startsWith("﴿") || (!persian.containsMatchIn(line) && marks.findAll(line).take(3).count() == 3) -> ArticleStyle.ARABIC
            line.startsWith("«") && line.trimEnd('.', '،', ' ').endsWith("»") -> ArticleStyle.QUOTE
            bullet.containsMatchIn(line) -> ArticleStyle.BULLET
            line.length <= 78 && line.endsWith(':') -> ArticleStyle.SUBHEADING
            index < lines.lastIndex && line.length in 4..58 && line.last().isLetter() &&
                lines[index + 1].length > 80 && !line.contains('،') -> ArticleStyle.HEADING
            else -> ArticleStyle.PARAGRAPH
        }
        result += ArticleBlock(style, if (style == ArticleStyle.BULLET) line.replaceFirst(bullet, "") else line)
    }
    return result
}
