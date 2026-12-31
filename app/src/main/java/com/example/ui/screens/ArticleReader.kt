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
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*
import com.example.data.model.*
import com.example.ui.language.LocalAppLanguage
import com.example.ui.language.text
import com.example.ui.util.toPersianDigits
import android.content.SharedPreferences
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.lazy.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.example.share.appShareFooter
import com.example.share.shareAppText
import kotlin.math.roundToInt

internal data class ReadingStyle(val size: Int, val arabic: Int, val spacing: Int, val mode: Int)

@Composable
internal fun ArticleReader(article: ArticleItem, articles: List<ArticleItem>, scale: Float,
    prefs: SharedPreferences, onOpen: (ArticleItem) -> Unit, onBack: () -> Unit) {
    val appDark = MaterialTheme.colorScheme.background.luminance() < 0.5f
    val defaults = ReadingStyle(16, 19, 18, if (appDark) 2 else 1)
    var style by remember {
        mutableStateOf(ReadingStyle(prefs.getInt("size",16), prefs.getInt("arabic",19),
            prefs.getInt("spacing",18), prefs.getInt("mode",defaults.mode)))
    }
    var settings by rememberSaveable { mutableStateOf(false) }
    val dark = style.mode == 2
    val paper = when (style.mode) {
        2 -> Color(0xFF151916)
        1 -> Color(0xFFFAF8F3)
        else -> Color.White
    }
    val colors = if (dark) darkColorScheme(background = paper, surface = paper,
        onBackground = Color(0xFFF4EBD8), onSurface = Color(0xFFF4EBD8), onSurfaceVariant = Color(0xFFCDCDBE),
        primary = Color(0xFFC5DDA6), secondary = Color(0xFFEAC565), primaryContainer = Color(0xFF29382D),
        outlineVariant = Color(0xFF424C3D))
    else lightColorScheme(background = paper, surface = paper, onBackground = Color(0xFF222522),
        onSurface = Color(0xFF222522), onSurfaceVariant = Color(0xFF52584F),
        primary = Color(0xFF104322), secondary = Color(0xFFA88025),
        primaryContainer = Color(0xFFEFF1E2), outlineVariant = Color(0xFFDCE0CD))
    Dialog(onDismissRequest = onBack, properties = DialogProperties(usePlatformDefaultWidth = false,
        decorFitsSystemWindows = false)) {
        val window = (LocalView.current.parent as? DialogWindowProvider)?.window
        SideEffect {
            window?.let {
                val controller = WindowCompat.getInsetsController(it, it.decorView)
                controller.isAppearanceLightStatusBars = !dark
                controller.isAppearanceLightNavigationBars = !dark
            }
        }
        CompositionLocalProvider(LocalLayoutDirection provides LocalAppLanguage.current.layoutDirection, LocalContentColor provides colors.primary) {
            MaterialTheme(colorScheme = colors, typography = MaterialTheme.typography) {
                key(article.id) {
                    ReaderPage(article, articles, prefs, style, scale, onBack, onOpen) { settings = true }
                }
                if (settings) ReadingOptions(style, defaults, { settings = false }) {
                    style = it
                    prefs.edit().putInt("size", it.size).putInt("arabic", it.arabic)
                        .putInt("spacing", it.spacing).apply {
                            if (it == defaults) remove("mode") else putInt("mode", it.mode)
                        }.apply()
                }
            }
        }
    }
}

@Composable
private fun ReaderPage(article: ArticleItem, articles: List<ArticleItem>, prefs: SharedPreferences,
    style: ReadingStyle, scale: Float, onBack: () -> Unit, onOpen: (ArticleItem) -> Unit, options: () -> Unit) {
    val context = LocalContext.current
    val language = LocalAppLanguage.current
    val colors = MaterialTheme.colorScheme
    val original = remember(article) { article.blocks.ifEmpty { legacyArticleBlocks(article.title, article.content) } }
    val references = remember(original) {
        original.filterIndexed { i, block ->
            block.style == ArticleStyle.SOURCE && original.getOrNull(i - 1)?.style != ArticleStyle.ARABIC &&
                block.text.substringAfter(':', "").isNotBlank()
        }
    }
    val blocks = remember(original) { original.filterIndexed { i, block ->
        block !in references || original.getOrNull(i - 1)?.style == ArticleStyle.ARABIC
    } }
    val related = remember(articles, article) {
        val words = article.title.split(Regex("[^\\p{L}]+")).filter { it.length > 2 }
        articles.filterNot { it.id == article.id }.sortedByDescending { other ->
            words.count { other.title.contains(it) }
        }.take(2)
    }
    val id = article.id
    val pos = "position:$language:$id"
    val state = rememberLazyListState(prefs.getInt(pos, 0), prefs.getInt("$pos:offset", 0))
    fun savePosition() {
        val count = state.layoutInfo.totalItemsCount
        if (count == 0) return
        val percent = if (state.canScrollBackward && state.canScrollForward)
            (100 * state.firstVisibleItemIndex / count).coerceIn(1, 99) else 0
        prefs.edit().putInt("$pos:percent", percent)
            .putLong("$pos:updated", System.currentTimeMillis()).putInt(pos, state.firstVisibleItemIndex)
            .putInt("$pos:offset", state.firstVisibleItemScrollOffset).apply()
    }
    DisposableEffect(state) { onDispose { savePosition() } }
    LaunchedEffect(state) {
        snapshotFlow { state.isScrollInProgress }.collect { if (!it) savePosition() }
    }
    var saved by remember { mutableStateOf(prefs.getBoolean("saved:$id", false)) }
    val toggle = {
        saved = !saved
        prefs.edit().putBoolean("saved:$id", saved).apply()
    }
    val share = {
        shareAppText(context, "${article.title}\n\n${article.content}\n\n${appShareFooter(language)}",
            language.text("اشتراک‌گذاری مقاله"), article.title)
    }
    val showBar by remember { derivedStateOf { !state.canScrollBackward || !state.lastScrolledForward } }
    Column(Modifier.fillMaxSize().background(colors.background).safeDrawingPadding()) {
        AnimatedVisibility(showBar, enter = expandVertically(), exit = shrinkVertically()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = onBack) {
                    Icon(Icons.AutoMirrored.Filled.ArrowBack, language.text("بازگشت"))
                    Spacer(Modifier.width(10.dp))
                    Text(language.text("مقالات"), fontSize = 17.sp, fontWeight = FontWeight.Bold)
                }
                Spacer(Modifier.weight(1f))
                TextButton(onClick = options, modifier = Modifier.semantics { contentDescription = language.text("تنظیمات مطالعه") }) {
                    Text(if (language.code == "en") "Aa" else "الف", fontWeight = FontWeight.Bold, fontSize = 18.sp)
                }
                IconButton(onClick = share) { Icon(Icons.Outlined.Share, language.text("اشتراک‌گذاری مقاله")) }
                IconButton(onClick = toggle) { BookmarkGlyph(saved) }
            }
        }
        Canvas(Modifier.fillMaxWidth().height(2.dp)) {
            val info = state.layoutInfo
            val first = info.visibleItemsInfo.firstOrNull() ?: return@Canvas
            val fraction = if (!state.canScrollForward) 1f else
                (first.index + state.firstVisibleItemScrollOffset.toFloat() / first.size.coerceAtLeast(1)) /
                    info.totalItemsCount.coerceAtLeast(1)
            drawRect(colors.outlineVariant)
            drawLine(if (colors.background.luminance() < 0.5f) colors.secondary else colors.primary,
                Offset(size.width, 0f), Offset(size.width * (1f - fraction), 0f), size.height * 2)
        }
        LazyColumn(state = state, modifier = Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 32.dp)) {
            item { ReaderHeader(article, scale) }
            itemsIndexed(blocks, contentType = { _, block -> block.style }) { index, block ->
                val source = blocks.getOrNull(index + 1)?.takeIf { it.style == ArticleStyle.SOURCE }
                val attached = block.style == ArticleStyle.SOURCE && blocks.getOrNull(index - 1)?.style == ArticleStyle.ARABIC
                if (!attached) Box(Modifier.fillMaxWidth().padding(horizontal = 22.dp)) {
                    ArticleBodyBlock(block, style, scale, source?.text)
                }
            }
            item { ReaderFooter(saved, toggle, share, related, references, onOpen) }
        }
    }
}

@Composable
internal fun BookmarkGlyph(saved: Boolean) {
    Icon(if (saved) Icons.Filled.Bookmark else Icons.Outlined.BookmarkBorder,
        LocalAppLanguage.current.text(if (saved) "حذف از ذخیره‌شده‌ها" else "ذخیره مقاله"))
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ReadingOptions(style: ReadingStyle, defaults: ReadingStyle, close: () -> Unit, change: (ReadingStyle) -> Unit) {
    val lang = LocalAppLanguage.current
    ModalBottomSheet(onDismissRequest = close, containerColor = MaterialTheme.colorScheme.background) {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 22.dp).padding(bottom = 30.dp)) {
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Text(lang.text("تنظیمات مطالعه"), fontWeight = FontWeight.Bold, fontSize = 19.sp)
                IconButton(onClick = close, modifier = Modifier.align(Alignment.CenterEnd)) { Icon(Icons.Default.Close, lang.text("بستن")) }
            }
            ReadingSlider("اندازه متن", style.size, 13..23) { change(style.copy(size = it)) }
            ReadingSlider("اندازه متن عربی", style.arabic, 15..29) { change(style.copy(arabic = it)) }
            ReadingSlider("فاصله خطوط", style.spacing, 15..24, true) { change(style.copy(spacing = it)) }
            HorizontalDivider()
            Text(lang.text("رنگ صفحه"), Modifier.padding(vertical = 14.dp), fontWeight = FontWeight.Bold)
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                listOf(Color.White, Color(0xFFFAF8F3), Color(0xFF151916)).forEachIndexed { index, color ->
                    val active = style.mode == index
                    Column(Modifier.weight(1f).clip(RoundedCornerShape(12.dp)).clickable { change(style.copy(mode = index)) },
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        Box(Modifier.fillMaxWidth().height(56.dp).background(color, RoundedCornerShape(12.dp))
                            .border(if (active) 2.dp else 1.dp, if (active) MaterialTheme.colorScheme.secondary
                                else Color.Gray, RoundedCornerShape(12.dp)), contentAlignment = Alignment.Center) {
                            if (active) Icon(Icons.Default.Check, null, tint = if (index == 2) Color.White else Color(0xFF104322))
                        }
                        Text(lang.text(listOf("روشن","کاغذی","تیره")[index]), Modifier.padding(vertical = 8.dp))
                    }
                }
            }
            TextButton(onClick = { change(defaults) }, modifier = Modifier.align(Alignment.CenterHorizontally).padding(vertical = 12.dp)) {
                Icon(Icons.Default.Refresh, null)
                Spacer(Modifier.width(8.dp))
                Text(lang.text("بازگشت به پیش‌فرض"))
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ReadingSlider(label: String, value: Int, range: IntRange, decimal: Boolean = false, change: (Int) -> Unit) {
    val title = LocalAppLanguage.current.text(label)
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), fontSize = 14.sp)
        val colors = MaterialTheme.colorScheme
        Slider(value = value.toFloat(), onValueChange = { change(it.roundToInt()) },
            modifier = Modifier.weight(1.7f).semantics { contentDescription = title },
            valueRange = range.first.toFloat()..range.last.toFloat(), steps = range.last - range.first - 1,
            thumb = { Box(Modifier.size(20.dp).background(colors.primary, CircleShape)) },
            track = {
                Box(Modifier.fillMaxWidth().height(4.dp).clip(CircleShape).background(colors.outlineVariant)) {
                    Box(Modifier.fillMaxWidth((value - range.first).toFloat() / (range.last - range.first))
                        .fillMaxHeight().background(colors.primary))
                }
            })
        val number = if (decimal) "${value / 10}٫${value % 10}" else value.toString()
        Text(if (LocalAppLanguage.current.code == "en") number.replace('٫', '.') else number.toPersianDigits(),
            Modifier.width(36.dp), textAlign = TextAlign.End)
    }
}
