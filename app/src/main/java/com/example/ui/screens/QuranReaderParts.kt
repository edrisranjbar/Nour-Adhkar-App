package com.example.ui.screens

import com.example.ui.language.text
import android.graphics.Paint
import android.graphics.Rect
import androidx.compose.foundation.Canvas
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.core.content.res.ResourcesCompat

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.R
import com.example.quran.MadaniLine
import com.example.quran.QuranPage
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.style.TextOverflow
import com.example.quran.QuranVerse
import com.example.quran.QuranKhatmGoal
import com.example.quran.QuranKhatmPlan
import com.example.ui.util.toPersianDigits

internal val QuranHeaderHeight = 58.dp

@Composable
internal fun QuranPageView(
    headerVisible: Boolean,
    page: QuranPage,
    palette: QuranPalette,
    labels: QuranLabels,
    highlights: Map<String, String>,
    notes: Map<String, String>,
    playingVerseId: String?,
    searchFocusedVerseId: String?,
    focusedSurahNumber: Int?,
    onOpenSurahPicker: () -> Unit,
    onOpenPagePicker: () -> Unit,
    onSurahFocused: () -> Unit,
    onToggleFocus: () -> Unit = {},
    onVerseSelected: (QuranVerse) -> Unit
) {
    val toggleFocus by androidx.compose.runtime.rememberUpdatedState(onToggleFocus)
    val verseById = remember(page) { page.verses.associateBy { it.id } }
    LaunchedEffect(page, focusedSurahNumber) {
        if (focusedSurahNumber != null && page.verses.any { it.surahNumber == focusedSurahNumber }) {
            onSurahFocused()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .graphicsLayer()
            .background(palette.page)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(QuranHeaderHeight)
                .padding(horizontal = 20.dp)
                .then(if (headerVisible) Modifier else Modifier.clearAndSetSemantics { hideFromAccessibility() }),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            QuranHeaderSelector(
                text = page.verses.map { it.surahName }.distinct().joinToString(" · "),
                contentDescription = labels.goToSurah,
                palette = palette,
                onClick = onOpenSurahPicker,
                enabled = headerVisible,
                modifier = Modifier.weight(1f).heightIn(min = 48.dp)
            )
        }
        // A mushaf page is one fixed page: scale the text to fit the available height instead of scrolling.
        BoxWithConstraints(
            modifier = Modifier
                .weight(1f)
                .widthIn(max = 680.dp)
                .fillMaxWidth()
                .align(Alignment.CenterHorizontally)
                .padding(horizontal = 12.dp, vertical = 8.dp)
                .pointerInput(Unit) { detectTapGestures(onTap = { toggleFocus() }) },
            contentAlignment = Alignment.Center
        ) {
            val context = LocalContext.current
            val density = LocalDensity.current
            val rowHeight = with(density) {
                val slotHeight = (constraints.maxHeight / page.lines.size).toDp()
                minOf(slotHeight, QURAN_VERSE_LINE_HEIGHT_SP.sp.toDp())
            }
            val scale = with(density) { rowHeight.toPx() / QURAN_VERSE_LINE_HEIGHT_SP.sp.toPx() }
            val baseText = remember(page, highlights, notes, palette) {
                page.verses.asMushafText(highlights, notes, palette, playingVerseId = null)
            }
            val displayPlayingVerse = playingVerseId?.takeIf(verseById::containsKey)
            val displaySearchVerse = searchFocusedVerseId?.takeIf(verseById::containsKey)
            val displayText = remember(baseText, displayPlayingVerse, displaySearchVerse) {
                if (displayPlayingVerse == null && displaySearchVerse == null) baseText
                else page.verses.asMushafText(highlights, notes, palette, displayPlayingVerse, displaySearchVerse)
            }
            // Styling adds spans without moving any characters, so both versions share these ranges.
            val ranges = remember(page, baseText.text) { madaniLineRanges(page, baseText.text) }
            // Keep the text column proportional on wide or short displays.
            val pageWidth = minOf(maxWidth, rowHeight * 10)
            val widthPx = with(density) { pageWidth.roundToPx() }
            val lineStyles = remember(page, ranges, baseText.text, scale, widthPx, density, context) {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                    typeface = ResourcesCompat.getFont(context, R.font.digital_khatt_old_madina)
                    textSize = with(density) { (QURAN_VERSE_FONT_SP * scale).sp.toPx() }
                }
                page.lines.mapIndexed { index, line ->
                    if (line is MadaniLine.Ayahs) {
                        val range = ranges[index]
                        fitMadaniLine(
                            paint, baseText.text.substring(range),
                            scale, widthPx, line.centered
                        )
                    } else null
                }
            }

            Column(
                modifier = Modifier.width(pageWidth),
                verticalArrangement = Arrangement.Center
            ) {
                page.lines.forEachIndexed { index, line ->
                    Box(
                        modifier = Modifier.fillMaxWidth().height(rowHeight),
                        contentAlignment = Alignment.Center
                    ) {
                        when (line) {
                            is MadaniLine.Heading -> SurahOpeningHeader(line, palette)
                            is MadaniLine.Bismillah -> Text(
                                text = line.text,
                                style = bismillahStyle(scale, openingPage = page.number <= 2),
                                color = palette.text,
                                maxLines = 1,
                                softWrap = false
                            )
                            is MadaniLine.Ayahs -> {
                                val range = ranges[index]
                                val fit = requireNotNull(lineStyles[index])
                                val lineText = remember(displayText, range, fit) {
                                    fit.applySpacing(displayText.subSequence(range.first, range.last + 1))
                                }
                                MadaniAyahLine(
                                    text = lineText,
                                    style = fit.style.copy(color = palette.text),
                                    onTap = { toggleFocus() },
                                    onVerseSelected = { verseById[it]?.let(onVerseSelected) }
                                )
                            }
                        }
                    }
                }
            }
        }

        QuranHeaderSelector(
            text = labels.number(page.number),
            contentDescription = labels.goToPage,
            palette = palette,
            onClick = onOpenPagePicker,
            modifier = Modifier.align(Alignment.End).padding(horizontal = 12.dp)
        )
    }
}


@Composable
internal fun QuranHeaderSelector(
    text: String,
    contentDescription: String,
    palette: QuranPalette,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true
) {
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        Text(
            text = text,
            style = MaterialTheme.typography.labelLarge,
            color = palette.header,
            maxLines = 1
        )
        Icon(
            imageVector = Icons.Default.KeyboardArrowDown,
            contentDescription = contentDescription,
            modifier = Modifier.size(18.dp),
            tint = palette.header
        )
    }
}

private val madaniToken = Regex("[^ ]+")

private fun madaniLineRanges(page: QuranPage, text: String): List<IntRange> {
    val tokens = madaniToken.findAll(text).map { it.range }.toList()
    var start = 0
    return page.lines.map { line ->
        if (line is MadaniLine.Ayahs) {
            val end = start + line.tokenCount
            val range = tokens[start].first..tokens[end - 1].last
            start = end
            range
        } else IntRange.EMPTY
    }
}

@Composable
private fun MadaniAyahLine(
    text: AnnotatedString,
    style: TextStyle,
    onTap: () -> Unit,
    onVerseSelected: (String) -> Unit
) {
    var layout by remember(text, style) { androidx.compose.runtime.mutableStateOf<TextLayoutResult?>(null) }
    val tap by androidx.compose.runtime.rememberUpdatedState(onTap)
    val selectVerse by androidx.compose.runtime.rememberUpdatedState(onVerseSelected)
    Text(
        text = text,
        modifier = Modifier.fillMaxWidth().pointerInput(text, style) {
            detectTapGestures(
                onTap = { tap() },
                onLongPress = { position ->
                    val result = layout ?: return@detectTapGestures
                    if (position.x >= result.getLineLeft(0) && position.x <= result.getLineRight(0)) {
                        val offset = result.getOffsetForPosition(position)
                        text.getStringAnnotations(VERSE_TAG, offset, offset)
                            .firstOrNull()?.let { selectVerse(it.item) }
                    }
                }
            )
        },
        style = style,
        maxLines = 1,
        softWrap = false,
        // Let Arabic strokes extend beyond their measured advance into the page margin.
        overflow = TextOverflow.Visible,
        onTextLayout = { layout = it }
    )
}

@Composable
private fun SurahOpeningHeader(line: MadaniLine.Heading, palette: QuranPalette) {
    val context = LocalContext.current
    val titleFont = remember(context) {
        requireNotNull(ResourcesCompat.getFont(context, R.font.quran_surah_names_v1))
    }
    // The title font maps U+E001–U+E072 to surah names and U+E000 to the word Surah.
    val title = "${(0xE000 + line.surahNumber).toChar()}\uE000"
    val paint = remember(titleFont, palette.text) {
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = titleFont
            color = palette.text.toArgb()
            textSize = 100f
        }
    }
    val bounds = remember(title, paint) {
        Rect().apply { paint.getTextBounds(title, 0, title.length, this) }
    }
    BoxWithConstraints(
        modifier = Modifier.fillMaxSize().semantics {
            heading()
            contentDescription = line.text
        },
        contentAlignment = Alignment.Center
    ) {
        val bandHeight = minOf(maxHeight * 0.72f, maxWidth / 11.5f)
        Box(modifier = Modifier.fillMaxWidth().height(bandHeight)) {
            Canvas(Modifier.fillMaxSize()) {
                val stroke = 0.6.dp.toPx()
                val top = stroke / 2
                val bottom = size.height - top
                drawLine(palette.accent, Offset(0f, top), Offset(size.width, top), stroke)
                drawLine(palette.accent, Offset(0f, bottom), Offset(size.width, bottom), stroke)
            }
            val end = painterResource(R.drawable.quran_madani_header_end)
            val tint = ColorFilter.tint(palette.accent)
            val endSize = Modifier.size(width = bandHeight * 2.35f, height = bandHeight)
            Image(
                painter = end, contentDescription = null, colorFilter = tint,
                modifier = endSize.align(AbsoluteAlignment.CenterLeft)
            )
            Image(
                painter = end, contentDescription = null, colorFilter = tint,
                modifier = endSize.align(AbsoluteAlignment.CenterRight).graphicsLayer { scaleX = -1f }
            )
            Canvas(Modifier.fillMaxSize()) {
                val fit = minOf(size.width * 0.53f / bounds.width(), size.height * 0.82f / bounds.height())
                drawIntoCanvas { canvas ->
                    val native = canvas.nativeCanvas
                    native.save()
                    native.translate(center.x, center.y)
                    native.scale(fit, fit)
                    native.drawText(title, -bounds.exactCenterX(), -bounds.exactCenterY(), paint)
                    native.restore()
                }
            }
        }
    }
}

internal const val VERSE_TAG = "quran_verse"

internal fun List<QuranVerse>.asMushafText(
    highlights: Map<String, String>,
    notes: Map<String, String>,
    palette: QuranPalette,
    playingVerseId: String?,
    searchFocusedVerseId: String? = null
): AnnotatedString = buildAnnotatedString {
    forEachIndexed { index, verse ->
        pushStringAnnotation(tag = VERSE_TAG, annotation = verse.id)
        val highlight = highlightChoices.firstOrNull { it.id == highlights[verse.id] }?.color
        // Search focus must remain visible even while this verse is being recited.
        val background = when {
            verse.id == searchFocusedVerseId -> palette.accent.copy(alpha = 0.35f)
            verse.id == playingVerseId -> palette.accent.copy(alpha = 0.22f)
            highlight != null -> highlight.copy(alpha = 0.5f)
            else -> Color.Transparent
        }
        withStyle(
            SpanStyle(
                background = background,
                textDecoration = if (notes[verse.id].isNullOrBlank()) null else TextDecoration.Underline
            )
        ) {
            append(verse.madaniText)
            append(' ')
            withStyle(SpanStyle(color = palette.accent)) {
                append('\u06DD')
                append(verse.verseNumber.toArabicIndicDigits())
            }
            if (index < lastIndex) append(' ')
        }
        pop()
    }
}

@Composable
internal fun QuranReaderAppBarTitle(
    title: String,
    khatmGoal: QuranKhatmGoal?,
    khatmPlan: QuranKhatmPlan?,
    khatmLabels: QuranKhatmLabels,
    onKhatmClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    if (khatmGoal == null || khatmPlan == null) {
        Text(
            text = title,
            modifier = modifier,
            style = MaterialTheme.typography.titleMedium,
            color = Color(0xFFFDF8EF),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        return
    }
    val progressText = if (khatmGoal.paused) khatmLabels.paused else khatmLabels.percent(khatmPlan.progress)
    val summary = "${khatmLabels.compactTitle(khatmPlan)} · $progressText"
    Column(
        modifier = modifier
            .heightIn(min = 48.dp)
            .clickable(onClickLabel = khatmLabels.goalTitle, onClick = onKhatmClick),
        verticalArrangement = Arrangement.Center
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            color = Color(0xFFFDF8EF),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        Text(
            text = summary,
            style = MaterialTheme.typography.labelSmall,
            color = Color(0xFFE9C46A),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

internal fun Int.toArabicIndicDigits(): String =
    toString().map { digit -> '\u0660' + (digit - '0') }.joinToString("")
