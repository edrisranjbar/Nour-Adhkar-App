package com.example.ui.screens

import com.example.ui.language.text

import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.style.TextGeometricTransform
import androidx.compose.ui.unit.sp
import android.graphics.Paint
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import com.example.ui.theme.DigitalKhattOldMadina
import kotlin.math.abs

internal enum class QuranReaderColor(val id: String) {
    Paper("paper"),
    Sepia("sepia"),
    Sage("sage"),
    Night("night");

    companion object {
        fun fromId(id: String) = entries.firstOrNull { it.id == id } ?: Paper
    }
}

internal data class QuranPalette(
    val page: Color,
    val text: Color,
    val accent: Color,
    val header: Color
)


// DigitalKhatt's tallest marks span up to 2.22 em across the bundled rows.
internal const val MADANI_TEXT_FRACTION = 0.975f
internal const val QURAN_VERSE_FONT_SP = 20f
internal const val QURAN_VERSE_LINE_HEIGHT_SP = 46f
internal fun bismillahStyle(scale: Float, openingPage: Boolean) = TextStyle(
    fontFamily = DigitalKhattOldMadina,
    fontSize = (20 * scale).sp,
    fontFeatureSettings = if (openingPage) "'bism' 1" else "'basm' 1",
    lineHeight = (QURAN_VERSE_LINE_HEIGHT_SP * scale).sp,
    textAlign = TextAlign.Center,
    textDirection = TextDirection.Rtl
)

// DigitalKhatt's justification and elongation alternates keep the line in a single shaped run.
private val madaniWidthFeatures = listOf("'jalt' 1", "'kt01' 1", "'jalt' 1, 'kt01' 1")

internal data class MadaniLineFit(val style: TextStyle, val spaceScale: Float = 1f) {
    // Stretch only spaces. Compose lays out, draws and hit-tests the same annotated text.
    fun applySpacing(text: AnnotatedString): AnnotatedString {
        if (spaceScale <= 1f) return text
        val space = SpanStyle(textGeometricTransform = TextGeometricTransform(scaleX = spaceScale))
        return buildAnnotatedString {
            append(text)
            text.forEachIndexed { index, char ->
                if (char == ' ') addStyle(space, index, index + 1)
            }
        }
    }
}

/** Measure RTL advances without constructing a Compose paragraph for every candidate. */
internal fun fitMadaniLine(
    paint: Paint,
    text: String,
    scale: Float,
    widthPx: Int,
    centered: Boolean
): MadaniLineFit {
    val base = TextStyle(
        fontFamily = DigitalKhattOldMadina,
        fontSize = (QURAN_VERSE_FONT_SP * scale).sp,
        lineHeight = (QURAN_VERSE_LINE_HEIGHT_SP * scale).sp,
        letterSpacing = 0.sp,
        textAlign = TextAlign.Center,
        textDirection = TextDirection.Rtl
    )
    if (widthPx <= 2 || scale <= 0f) return MadaniLineFit(base)
    fun measure(features: String?): Float {
        paint.fontFeatureSettings = features
        return paint.getRunAdvance(text, 0, text.length, 0, text.length, true, text.length)
    }

    val target = widthPx * MADANI_TEXT_FRACTION
    var best: String? = null
    var naturalWidth = measure(null)
    if (naturalWidth <= 0f) return MadaniLineFit(base)
    if (!centered && naturalWidth < target * 0.94f) {
        for (features in madaniWidthFeatures) {
            val alternateWidth = measure(features)
            if (abs(target - alternateWidth) < abs(target - naturalWidth)) {
                best = features
                naturalWidth = alternateWidth
            }
        }
    }

    val fit = target / naturalWidth
    val widthScale = if (centered) 1f else fit.coerceIn(0.88f, 1.04f)
    val fontScale = (fit / widthScale).coerceAtMost(1f)
    val style = base.copy(
        fontFeatureSettings = best,
        fontSize = (QURAN_VERSE_FONT_SP * scale * fontScale).sp,
        textGeometricTransform = TextGeometricTransform(scaleX = widthScale)
    )
    val slack = target - naturalWidth * widthScale
    if (centered || slack < 1f) return MadaniLineFit(style)
    paint.fontFeatureSettings = best
    val spacesWidth = text.count { it == ' ' } * paint.measureText(" ") * widthScale
    return MadaniLineFit(style, if (spacesWidth > 0f) 1f + slack / spacesWidth else 1f)
}

internal fun QuranReaderColor.palette(): QuranPalette = when (this) {
    QuranReaderColor.Paper -> QuranPalette(
        page = Color(0xFFFFFCF3), text = Color(0xFF29241F), accent = Color(0xFF7A5B17), header = Color(0xFF6F6557)
    )
    QuranReaderColor.Sepia -> QuranPalette(
        page = Color(0xFFF3E6CD), text = Color(0xFF3A2A1A), accent = Color(0xFF8B5A2B), header = Color(0xFF74543A)
    )
    QuranReaderColor.Sage -> QuranPalette(
        page = Color(0xFFE6EFE6), text = Color(0xFF1F3126), accent = Color(0xFF3E7151), header = Color(0xFF526A58)
    )
    QuranReaderColor.Night -> QuranPalette(
        page = Color.Black, text = Color(0xFFF4F4F2), accent = Color(0xFF18846B), header = Color(0xFF959C9B)
    )
}
