package com.example.ui.screens

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*
import com.example.data.model.*
import com.example.ui.language.LocalAppLanguage
import com.example.ui.language.text
import com.example.ui.util.toPersianDigits
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.style.TextDirection
import com.example.data.model.ArticleStyle.*
import com.example.ui.theme.AmiriQuran
import kotlinx.coroutines.delay

private val inlineQuote = Regex("«[^«»]+»")

@Composable
internal fun ReaderHeading(text: String, size: Int, scale: Float = 1f) {
    val colors = MaterialTheme.colorScheme
    Text(text, Modifier.fillMaxWidth().padding(top = 28.dp).semantics { heading() }.drawBehind {
        drawLine(colors.secondary, Offset(this.size.width, 0f), Offset(this.size.width, this.size.height), 6.dp.toPx())
    }.padding(start = 12.dp), color = colors.primary, fontWeight = FontWeight.Bold,
        fontSize = (size * scale).sp, lineHeight = (size * scale * 1.65f).sp)
}

@Composable
internal fun ArticleBodyBlock(block: ArticleBlock, style: ReadingStyle, scale: Float, source: String?) {
    val colors = MaterialTheme.colorScheme
    val accent = colors.primary
    val rtl = MaterialTheme.typography.bodyLarge.copy(textDirection = TextDirection.Content,
        fontSize = (style.size * scale).sp, lineHeight = (style.size * scale * style.spacing / 10f).sp)
    val text = block.text.toPersianDigits()
    when (block.style) {
        HEADING, SUBHEADING -> ReaderHeading(text, if (block.style == HEADING) 18 else 16, scale)
        ARABIC -> PrayerPassage(block.text, source, style, scale)
        QUOTE -> Text(text, Modifier.fillMaxWidth().padding(top = 20.dp).drawBehind {
            drawLine(colors.secondary, Offset(size.width, 0f), Offset(size.width, size.height), 6.dp.toPx())
        }.padding(start = 14.dp), style = rtl, fontWeight = FontWeight.Medium, color = accent)
        BULLET -> Row(Modifier.fillMaxWidth().padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("•", color = colors.secondary, style = rtl)
            Text(text, Modifier.weight(1f), style = rtl, color = colors.onBackground)
        }
        SOURCE -> Text(text, Modifier.fillMaxWidth().padding(top = 14.dp), color = colors.onSurfaceVariant,
            fontSize = (14 * scale).sp, lineHeight = (25 * scale).sp)
        PARAGRAPH -> {
            val annotated = remember(text, accent) {
                buildAnnotatedString {
                    append(text)
                    inlineQuote.findAll(text).forEach {
                        addStyle(SpanStyle(color = accent, fontWeight = FontWeight.Medium),
                            it.range.first, it.range.last + 1)
                    }
                }
            }
            Text(annotated, Modifier.fillMaxWidth().padding(top = 20.dp), color = colors.onBackground, style = rtl)
        }
    }
}

@Composable
private fun PrayerPassage(text: String, source: String?, style: ReadingStyle, scale: Float) {
    val colors = MaterialTheme.colorScheme
    val dark = colors.background.luminance() < 0.5f
    val ink = if (dark) colors.onBackground else colors.primary
    val context = LocalContext.current
    val lang = LocalAppLanguage.current
    var copied by remember(text) { mutableStateOf(false) }
    LaunchedEffect(copied) { if (copied) { delay(1800); copied = false } }
    Surface(Modifier.fillMaxWidth().padding(top = 14.dp), shape = RoundedCornerShape(14.dp),
        color = colors.primaryContainer, contentColor = ink) {
        Column(Modifier.drawBehind {
            val r = 28.dp.toPx()
            for (origin in listOf(Offset.Zero, Offset(size.width, size.height))) {
                repeat(4) { i ->
                    rotate(i * 22.5f, origin) {
                        drawRect(colors.secondary.copy(alpha = 0.30f), origin - Offset(r,r),
                            androidx.compose.ui.geometry.Size(r*2,r*2), style = Stroke(0.7.dp.toPx()))
                    }
                }
            }
        }.padding(horizontal = 18.dp)) {
            Text(text, Modifier.fillMaxWidth().padding(top = 20.dp, bottom = 12.dp),
                fontFamily = AmiriQuran, fontSize = (style.arabic * scale).sp,
                lineHeight = (style.arabic * scale * (style.spacing / 10f + 0.32f)).sp,
                style = MaterialTheme.typography.bodyLarge.copy(textDirection = TextDirection.Content))
            HorizontalDivider(color = ink.copy(alpha = 0.18f))
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = {
                    context.getSystemService(ClipboardManager::class.java)?.setPrimaryClip(ClipData.newPlainText("دعا", text))
                    copied = true
                }) {
                    Icon(if (copied) Icons.Default.Check else Icons.Outlined.ContentCopy,
                        lang.text("کپی"), Modifier.size(19.dp), tint = ink)
                    if (copied) Text(lang.text("کپی شد"), Modifier.padding(start = 4.dp), color = ink)
                }
                if (source != null) Text(source.toPersianDigits(), Modifier.weight(1f),
                    fontSize = (12 * scale).sp, textAlign = TextAlign.End)
            }
        }
    }
}
