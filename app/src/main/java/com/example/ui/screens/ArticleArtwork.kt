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
import android.graphics.BitmapRegionDecoder
import android.graphics.Rect
import androidx.compose.ui.layout.ContentScale
import coil.compose.AsyncImage
import com.example.R
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

// Coordinates refer to the approved 1254 px design sheets. Decode only the artwork.
@Suppress("DEPRECATION")
@Composable
internal fun Illustration(index: Int, modifier: Modifier) {
    val context = LocalContext.current.applicationContext
    val dark = MaterialTheme.colorScheme.background.luminance() < 0.5f
    val art by produceState<ImageBitmap?>(null, index, dark) {
        value = withContext(Dispatchers.IO) {
            val dx = if (dark) 627 else 0
            val rect = when (index) {
                3 -> Rect(440 + dx, 636, 588 + dx, 758)
                4 -> Rect(440 + dx, 808, 588 + dx, 926)
                5 -> Rect(440 + dx, 974, 588 + dx, 1094)
                1 -> Rect(1084, 834, 1206, 955)
                2 -> Rect(1084, 1019, 1206, 1141)
                else -> if (dark) Rect(629, 101, 1254, 335) else Rect(0, 101, 625, 335)
            }
            val resource = if (index == 0) R.raw.reader_panoramas else if (index >= 3) R.raw.library_themes else R.raw.reader_thumbnails
            context.resources.openRawResource(resource).use {
                val decoder = BitmapRegionDecoder.newInstance(it, false) ?: return@use null
                try { decoder.decodeRegion(rect, null)?.asImageBitmap() } finally { decoder.recycle() }
            }
        }
    }
    art?.let { Image(it, null, modifier, contentScale = ContentScale.Crop) }
}

@Composable
internal fun ReaderHeader(article: ArticleItem, scale: Float) {
    val colors = MaterialTheme.colorScheme
    val dark = colors.background.luminance() < 0.5f
    val lang = LocalAppLanguage.current
    Box(Modifier.fillMaxWidth().aspectRatio(2.67f)) {
        Illustration(0, Modifier.matchParentSize())
        article.coverUrl?.let {
            AsyncImage(it, null, modifier = Modifier.matchParentSize(), contentScale = ContentScale.Crop,
                alpha = if (dark) 0.88f else 1f)
        }
        Box(Modifier.matchParentSize().background(Brush.verticalGradient(
            0f to Color.Transparent, 0.78f to Color.Transparent, 1f to colors.background)))
    }
    Column(Modifier.fillMaxWidth().padding(horizontal = 22.dp)) {
        Row(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            Rosette()
            Spacer(Modifier.width(8.dp))
            val topic = when {
                "نماز" in article.title || "دعا" in article.title -> "نماز و دعا"
                "ذکر" in article.title || "اذکار" in article.title -> "اذکار و ادعیه"
                else -> article.author
            }
            Text(lang.text(topic), Modifier.weight(1f), color = colors.primary,
                fontWeight = FontWeight.Bold, fontSize = (14 * scale).sp)
            Surface(shape = CircleShape, color = if (dark) Color(0xFF40523A) else Color(0xFFE7EAD9)) {
                Row(Modifier.padding(horizontal = 10.dp, vertical = 5.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Outlined.Schedule, null, Modifier.size(16.dp), tint = colors.primary)
                    Spacer(Modifier.width(5.dp))
                    Text(lang.text(article.readTime.toPersianDigits()), color = colors.primary, fontSize = (11 * scale).sp)
                }
            }
        }
        Text(article.title.toPersianDigits(), Modifier.fillMaxWidth().semantics { heading() },
            fontSize = (21 * scale).sp, lineHeight = (34 * scale).sp,
            fontWeight = FontWeight.Bold, color = colors.onBackground)
    }
}

@Composable
internal fun Rosette() {
    val gold = MaterialTheme.colorScheme.secondary
    Canvas(Modifier.size(21.dp)) {
        val path = Path()
        repeat(16) {
            val a = Math.PI * it / 8
            val radius = size.minDimension * (if (it % 2 == 0) 0.46f else 0.355f)
            val x = center.x + radius * kotlin.math.cos(a).toFloat()
            val y = center.y + radius * kotlin.math.sin(a).toFloat()
            if (it == 0) path.moveTo(x,y) else path.lineTo(x,y)
        }
        path.close()
        drawPath(path, gold, style = androidx.compose.ui.graphics.drawscope.Stroke(1.6.dp.toPx()))
    }
}

@Composable
internal fun ReaderFooter(saved: Boolean, toggle: () -> Unit, share: () -> Unit,
    related: List<ArticleItem>, references: List<ArticleBlock>, open: (ArticleItem) -> Unit) {
    val colors = MaterialTheme.colorScheme
    val lang = LocalAppLanguage.current
    Column(Modifier.fillMaxWidth().padding(horizontal = 22.dp)) {
        Row(Modifier.padding(vertical = 26.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            HorizontalDivider(Modifier.weight(1f))
            Rosette()
            HorizontalDivider(Modifier.weight(1f))
        }
        if (references.isNotEmpty()) {
            ReaderHeading(lang.text("منابع"), 18)
            references.forEach { reference ->
                Row(Modifier.fillMaxWidth().padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("•", color = colors.secondary)
                    Text(reference.text, color = colors.onBackground, fontSize = 14.sp, lineHeight = 25.sp)
                }
            }
            Spacer(Modifier.height(20.dp))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlinedButton(onClick = toggle, modifier = Modifier.weight(1f), shape = RoundedCornerShape(12.dp),
                contentPadding = PaddingValues(10.dp)) {
                BookmarkGlyph(saved)
                Spacer(Modifier.width(6.dp))
                Text(lang.text(if (saved) "ذخیره شد" else "ذخیره مقاله"))
            }
            OutlinedButton(onClick = share, modifier = Modifier.weight(1f), shape = RoundedCornerShape(12.dp),
                contentPadding = PaddingValues(10.dp)) {
                Icon(Icons.Outlined.Share, null)
                Spacer(Modifier.width(6.dp))
                Text(lang.text("اشتراک‌گذاری"))
            }
        }
        if (related.isNotEmpty()) ReaderHeading(lang.text("مطالب مرتبط"), 18)
        related.forEachIndexed { index, other ->
            Spacer(Modifier.height(12.dp))
            Surface(onClick = { open(other) }, shape = RoundedCornerShape(16.dp),
                border = BorderStroke(1.dp, colors.outlineVariant)) {
                Row(Modifier.fillMaxWidth().padding(10.dp), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(76.dp).clip(RoundedCornerShape(10.dp))) {
                        Illustration(index + 1, Modifier.matchParentSize())
                        other.coverUrl?.let { AsyncImage(it, null, Modifier.matchParentSize(), contentScale = ContentScale.Crop) }
                    }
                    Column(Modifier.weight(1f)) {
                        Text(other.title.toPersianDigits(), fontWeight = FontWeight.Bold, lineHeight = 24.sp)
                        Text(lang.text(other.readTime.toPersianDigits()), color = colors.primary, fontSize = 12.sp)
                    }
                    Icon(Icons.Default.ChevronLeft, null)
                }
            }
        }
    }
}
