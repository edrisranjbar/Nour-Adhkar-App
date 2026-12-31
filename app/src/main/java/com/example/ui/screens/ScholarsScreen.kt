package com.example.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material.icons.filled.Check
import androidx.compose.foundation.interaction.collectIsDraggedAsState
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.animation.core.animateDpAsState
import kotlinx.coroutines.launch
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import android.widget.Toast
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.TextButton
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.distinctUntilChanged
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Forward10
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Replay10
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import com.example.ui.language.LocalizedIcon as Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import com.example.ui.language.LocalizedText as Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import coil.compose.AsyncImage
import coil.request.ImageRequest
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.data.model.Lecture
import com.example.data.model.Scholar
import com.example.data.repository.ScholarsRepository
import com.example.media.LecturePlayer
import com.example.share.lectureShareText
import com.example.share.lectureSummary
import com.example.share.shareAppText
import com.example.ui.language.LocalAppLanguage
import com.example.ui.language.text
import com.example.ui.util.toPersianDigits
import com.example.ui.viewmodel.AdhkarViewModel
import kotlinx.coroutines.delay
import kotlin.math.cos
import kotlin.math.sin

private fun scholarDark(hue: Float) = Color.hsv(hue, 0.60f, 0.30f)
private fun scholarMid(hue: Float) = Color.hsv(hue, 0.55f, 0.55f)

private fun formatTime(ms: Int): String {
    val total = (ms / 1000).coerceAtLeast(0)
    val h = total / 3600
    val m = (total % 3600) / 60
    val s = total % 60
    val text = if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%02d:%02d".format(m, s)
    return text.toPersianDigits()
}

/** «علما و مشاهیر»: scholars → their lectures → full-screen player. */
@Composable
fun ScholarsScreen(viewModel: AdhkarViewModel, innerPadding: PaddingValues) {
    val context = LocalContext.current
    val fontScale by viewModel.fontScale.collectAsState()
    val screenLanguage = LocalAppLanguage.current
    var scholars by remember { mutableStateOf(ScholarsRepository.inMemory().orEmpty()) }
    var readingCache by remember { mutableStateOf(ScholarsRepository.inMemory() == null) }
    val scholarsScroll = rememberLazyListState()
    var refreshing by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    LaunchedEffect(Unit) {
        scholars = ScholarsRepository.cached(context)
        readingCache = false
        ScholarsRepository.refresh(context)?.let { scholars = it }
    }
    // Pull-to-refresh on the list: keeps what is shown if the refresh fails.
    val onRefresh: () -> Unit = {
        if (!refreshing && !readingCache) scope.launch {
            refreshing = true
            val fresh = ScholarsRepository.refresh(context)
            if (fresh != null) {
                scholars = fresh
            } else {
                Toast.makeText(
                    context.applicationContext,
                    screenLanguage.text("به‌روزرسانی انجام نشد. اتصال اینترنت را بررسی کنید."),
                    Toast.LENGTH_SHORT
                ).show()
            }
            refreshing = false
        }
    }
    var scholarId by rememberSaveable { mutableStateOf<String?>(null) }
    var lectureId by rememberSaveable { mutableStateOf<String?>(null) }
    val lecturesScroll = androidx.compose.runtime.key(scholarId) { rememberLazyListState() }
    val scholar = scholars.firstOrNull { it.id == scholarId }
    val lecture = scholar?.lectures?.firstOrNull { it.id == lectureId }

    BackHandler(enabled = scholar != null) {
        if (lecture != null) lectureId = null else scholarId = null
    }

    CompositionLocalProvider(LocalLayoutDirection provides LocalAppLanguage.current.layoutDirection) {
        when {
            readingCache -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator()
            }
            scholar != null && lecture != null ->
                LecturePlayerPage(scholar, lecture, fontScale, innerPadding) { lectureId = null }
            scholar != null ->
                ScholarLecturesPage(scholar, fontScale, innerPadding, lecturesScroll, onBack = { scholarId = null }) { lectureId = it.id }
            else -> ScholarListPage(scholars, fontScale, innerPadding, scholarsScroll, refreshing, onRefresh) { scholarId = it.id }
        }
    }
}

// ───────────────────────── Cover art ─────────────────────────

/** Cover: the scholar's photo when set in the admin panel, otherwise generated art (tinted gradient, star ornament, initial). */
@Composable
private fun CoverArt(scholar: Scholar, size: Dp, spinning: Boolean = false, corner: Dp = size * 0.18f) {
    val hue = scholar.hue
    val url = scholar.photoUrl
    var photoVisible by remember(url, size) { mutableStateOf(false) }
    Box(
        Modifier
            .size(size)
            .clip(RoundedCornerShape(corner))
            .background(Brush.linearGradient(listOf(scholarMid(hue), scholarDark(hue)))),
        contentAlignment = Alignment.Center
    ) {
        if (!photoVisible) {
            val rotation = if (spinning) {
                val transition = rememberInfiniteTransition(label = "cover")
                val angle by transition.animateFloat(0f, 360f,
                    infiniteRepeatable(tween(40000, easing = LinearEasing), RepeatMode.Restart),
                    label = "angle")
                Modifier.rotate(angle)
            } else Modifier
            Canvas(Modifier.fillMaxSize().then(rotation)) {
                val c = Offset(this.size.width / 2, this.size.height / 2)
                val r = this.size.minDimension / 2
                val gold = Color.White.copy(alpha = 0.22f)
                for (i in 1..4) drawCircle(gold, r * (0.28f + i * 0.17f), c, style = Stroke(r * 0.008f + 1f))
                // eight-pointed star (two overlapping squares)
                for (k in 0..1) {
                    val path = Path()
                    for (i in 0..3) {
                        val a = Math.toRadians((i * 90 + k * 45 + 45).toDouble())
                        val p = Offset(c.x + (r * 0.78f * cos(a)).toFloat(), c.y + (r * 0.78f * sin(a)).toFloat())
                        if (i == 0) path.moveTo(p.x, p.y) else path.lineTo(p.x, p.y)
                    }
                    path.close()
                    drawPath(path, Color.White.copy(alpha = 0.16f), style = Stroke(r * 0.012f + 1f))
                }
            }
            Text(
                scholar.name.removePrefix("شیخ ").take(1),
                color = Color.White,
                fontSize = (size.value * 0.36f).sp,
                fontWeight = FontWeight.Bold
            )
        }
        if (url != null) {
            val app = LocalContext.current.applicationContext
            val request = remember(app, url) {
                ImageRequest.Builder(app).data(url).diskCacheKey(url).crossfade(false).build()
            }
            AsyncImage(
                model = request,
                imageLoader = ScholarsRepository.portraitLoader(app),
                onSuccess = { photoVisible = true },
                onError = { photoVisible = false },
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        }
    }
}

// ───────────────────────── Scholar list ─────────────────────────

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ScholarListPage(
    scholars: List<Scholar>,
    fontScale: Float,
    innerPadding: PaddingValues,
    scroll: LazyListState,
    refreshing: Boolean,
    onRefresh: () -> Unit,
    onOpen: (Scholar) -> Unit
) {
    val pullState = rememberPullToRefreshState()
    PullToRefreshBox(
        isRefreshing = refreshing,
        onRefresh = onRefresh,
        state = pullState,
        modifier = Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background),
        indicator = {
            // Below the app bar, which overlaps the top of this screen.
            PullToRefreshDefaults.Indicator(
                state = pullState,
                isRefreshing = refreshing,
                modifier = Modifier.align(Alignment.TopCenter).padding(top = innerPadding.calculateTopPadding())
            )
        }
    ) {
    LazyColumn(
        state = scroll,
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(
            start = 16.dp, end = 16.dp,
            top = innerPadding.calculateTopPadding() + 4.dp,
            bottom = innerPadding.calculateBottomPadding() + 16.dp
        ),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        if (scholars.isEmpty()) item {
            Text("فهرستی برای نمایش نیست.", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        items(scholars, key = { it.id }) { scholar ->
            ScholarCard(scholar, fontScale) { onOpen(scholar) }
        }
    }
    }
}

@Composable
private fun ScholarCard(scholar: Scholar, fontScale: Float, onClick: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Surface(
        onClick = onClick, modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(18.dp), color = colors.surface,
        border = BorderStroke(1.dp, colors.outlineVariant)
    ) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            CoverArt(scholar, 76.dp, corner = 16.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                androidx.compose.material3.Text(scholar.name, fontSize = (17 * fontScale).sp, fontWeight = FontWeight.Bold)
                if (scholar.tagline.isNotBlank()) {
                    androidx.compose.material3.Text(scholar.tagline, color = colors.onSurfaceVariant, fontSize = (13 * fontScale).sp,
                        maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                Text(if (scholar.lectures.isEmpty()) "به‌زودی" else "${scholar.lectures.size.toPersianDigits()} سخنرانی",
                    color = colors.primary, fontWeight = FontWeight.Medium, fontSize = (12 * fontScale).sp)
            }
            Icon(Icons.Default.ChevronLeft, null, tint = colors.onSurfaceVariant)
        }
    }
}

// ───────────────────────── Lectures of one scholar ─────────────────────────

@Composable
private fun ScholarLecturesPage(
    scholar: Scholar,
    fontScale: Float,
    innerPadding: PaddingValues,
    scroll: LazyListState,
    onBack: () -> Unit,
    onOpen: (Lecture) -> Unit
) {
    val playback = remember {
        LecturePlayer.state.map { it.lectureId to it.isPlaying }.distinctUntilChanged()
    }
    val activeLecture by playback.collectAsState(initial = LecturePlayer.state.value.let { it.lectureId to it.isPlaying })
    val colors = MaterialTheme.colorScheme
    LazyColumn(
        state = scroll,
        modifier = Modifier.fillMaxSize().background(colors.background),
        contentPadding = PaddingValues(top = innerPadding.calculateTopPadding() + 8.dp,
            bottom = innerPadding.calculateBottomPadding() + 16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item(key = "scholar-header") {
            Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, "بازگشت", tint = colors.onBackground)
                    }
                    CoverArt(scholar, 68.dp, corner = 16.dp)
                    Column(Modifier.weight(1f)) {
                        androidx.compose.material3.Text(scholar.name, color = colors.onBackground, fontSize = (18 * fontScale).sp, fontWeight = FontWeight.Bold)
                        Text("${scholar.lectures.size.toPersianDigits()} سخنرانی", color = colors.primary,
                            fontSize = (13 * fontScale).sp)
                    }
                }
                if (scholar.bio.isNotBlank()) {
                    Text(scholar.bio, color = colors.onSurfaceVariant, fontSize = (13 * fontScale).sp,
                        lineHeight = (22 * fontScale).sp)
                }
            }
        }
        if (scholar.lectures.isEmpty()) {
            item {
                Text(
                    "سخنرانی‌های این استاد به‌زودی اضافه می‌شود.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth().padding(32.dp)
                )
            }
        }
        itemsIndexed(scholar.lectures, key = { _, lecture -> lecture.id }) { index, lecture ->
            val active = activeLecture.first == lecture.id
            Surface(
                shape = RoundedCornerShape(18.dp),
                color = if (active) MaterialTheme.colorScheme.secondaryContainer else MaterialTheme.colorScheme.surface,
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                modifier = Modifier.padding(horizontal = 16.dp).fillMaxWidth().clickable { onOpen(lecture) }
            ) {
                Row(
                    Modifier.padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    Box(
                        Modifier.size(40.dp).clip(CircleShape)
                            .background(if (active) colors.primary else colors.primary.copy(alpha = 0.1f)),
                        contentAlignment = Alignment.Center
                    ) {
                        if (active && activeLecture.second) {
                            Icon(Icons.Default.GraphicEq, null, tint = colors.onPrimary)
                        } else {
                            Icon(Icons.Default.PlayArrow, null, tint = if (active) colors.onPrimary else colors.primary)
                        }
                    }
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        androidx.compose.material3.Text(lecture.title, fontSize = (15 * fontScale).sp, fontWeight = FontWeight.Bold)
                        val preview = remember(lecture.description) {
                            lecture.description.take(220).removePrefix("خلاصه").trimStart()
                                .substringBefore("متن کامل سخنرانی").trim()
                        }
                        if (preview.isNotEmpty()) {
                            Text(preview, fontSize = (12 * fontScale).sp, color = colors.onSurfaceVariant,
                                maxLines = 2, overflow = TextOverflow.Ellipsis)
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text("سخنرانی ${(index + 1).toPersianDigits()}", color = colors.primary,
                                fontSize = (12 * fontScale).sp)
                            lecture.durationSec?.let {
                                Text(formatTime(it * 1000), fontSize = (12 * fontScale).sp, color = colors.onSurfaceVariant)
                            }
                        }
                    }
                }
            }
        }
    }
}

// ───────────────────────── Player ─────────────────────────

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun LecturePlayerPage(
    scholar: Scholar,
    lecture: Lecture,
    fontScale: Float,
    innerPadding: PaddingValues,
    onBack: () -> Unit
) {
    val context = LocalContext.current
    val language = LocalAppLanguage.current
    val summary = remember(lecture.description) { lectureSummary(lecture) }
    LaunchedEffect(lecture.id, lecture.audioUrl) { LecturePlayer.play(context, lecture.id, lecture.audioUrl) }
    Column(
        Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            .padding(top = innerPadding.calculateTopPadding(), bottom = innerPadding.calculateBottomPadding())
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Row(Modifier.fillMaxWidth().padding(top = 4.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
            IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "بازگشت", tint = MaterialTheme.colorScheme.onBackground) }
            PlayerSpeed(fontScale)
            IconButton(onClick = {
                shareAppText(context, lectureShareText(scholar, lecture, language),
                    chooserTitle = language.text("اشتراک‌گذاری سخنرانی"), subject = lecture.title)
            }) {
                Icon(Icons.Default.Share, contentDescription = language.text("اشتراک‌گذاری سخنرانی"), tint = MaterialTheme.colorScheme.onBackground)
            }
        }
        Spacer(Modifier.height(6.dp))
        PlayerPortrait(scholar, lecture.id)
        Spacer(Modifier.height(14.dp))
        Text(
            lecture.title, color = MaterialTheme.colorScheme.onBackground, fontSize = (19 * fontScale).sp,
            fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, lineHeight = (29 * fontScale).sp
        )
        Spacer(Modifier.height(4.dp))
        androidx.compose.material3.Text(scholar.name, color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = (15 * fontScale).sp)

        Spacer(Modifier.height(12.dp))
        Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surface,
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)) {
            PlaybackControls(lecture, fontScale)
        }
        if (lecture.description.isNotBlank()) {
            Spacer(Modifier.height(22.dp))
            Surface(
                shape = RoundedCornerShape(24.dp),
                color = MaterialTheme.colorScheme.surface,
                border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Text("درباره این سخنرانی", fontWeight = FontWeight.Bold, fontSize = (14 * fontScale).sp,
                            color = MaterialTheme.colorScheme.primary, modifier = Modifier.weight(1f))
                        if (summary.isNotBlank()) {
                            IconButton(onClick = {
                                val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                                clipboard.setPrimaryClip(ClipData.newPlainText(language.text("خلاصهٔ سخنرانی:"), summary))
                                // Android 13+ shows its own clipboard confirmation.
                                if (Build.VERSION.SDK_INT < 33) {
                                    Toast.makeText(context, language.text("خلاصهٔ سخنرانی کپی شد"), Toast.LENGTH_SHORT).show()
                                }
                            }) {
                                Icon(Icons.Default.ContentCopy, contentDescription = language.text("کپی خلاصهٔ سخنرانی"),
                                    tint = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                    var expanded by rememberSaveable(lecture.id) { mutableStateOf(false) }
                    val preview = summary.ifBlank { lecture.description }.take(500)
                    val more = lecture.description.length > 500 || lecture.description.contains("متن کامل سخنرانی")
                    Text(if (expanded || !more) lecture.description else preview.trimEnd() + "…",
                        fontSize = (14 * fontScale).sp, lineHeight = (24 * fontScale).sp,
                        color = MaterialTheme.colorScheme.onSurface)
                    if (more) TextButton(onClick = { expanded = !expanded }) {
                        Text(language.text(if (expanded) "نمایش کمتر" else "نمایش بیشتر"))
                    }
                }
            }
        }
        Spacer(Modifier.height(24.dp))
    }

}

@Composable
private fun PlayerPortrait(scholar: Scholar, id: String) {
    val rotation = remember(id) {
        LecturePlayer.state.map { it.lectureId == id && it.isPlaying }.distinctUntilChanged()
    }
    val playing by rotation.collectAsState(initial = false)
    CoverArt(scholar, 148.dp, spinning = playing, corner = 28.dp)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PlaybackControls(lecture: Lecture, fontScale: Float) {
    val context = LocalContext.current
    val language = LocalAppLanguage.current
    val state by LecturePlayer.state.collectAsState()
    val current = state.lectureId == lecture.id
    val playing = current && state.isPlaying
    val loading = current && state.isLoading

    LaunchedEffect(playing) {
        while (playing) { LecturePlayer.refreshPosition(); delay(500) }
    }

    var dragging by remember { mutableStateOf<Float?>(null) }
    val duration = if (current && state.durationMs > 0) state.durationMs else (lecture.durationSec ?: 0) * 1000
    val position = if (current) state.positionMs else 0

    Column(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        // Playback controls read left-to-right regardless of the app direction.
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            Column(Modifier.fillMaxWidth()) {
                val shown = dragging ?: position.toFloat()
                val sliderInteraction = remember { MutableInteractionSource() }
                val isDragged by sliderInteraction.collectIsDraggedAsState()
                val thumbSize by animateDpAsState(if (isDragged) 20.dp else 12.dp, label = "thumb")
                val activeColor = MaterialTheme.colorScheme.primary
                val trackColor = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.16f)
                Slider(
                    value = shown.coerceIn(0f, duration.coerceAtLeast(1).toFloat()),
                    onValueChange = { dragging = it },
                    onValueChangeFinished = { dragging?.let { LecturePlayer.seekTo(it.toInt()) }; dragging = null },
                    valueRange = 0f..duration.coerceAtLeast(1).toFloat(),
                    enabled = current && !loading && state.error == null && duration > 0,
                    interactionSource = sliderInteraction,
                    thumb = {
                        Box(Modifier.size(thumbSize).shadow(if (isDragged) 6.dp else 2.dp, CircleShape).clip(CircleShape).background(activeColor))
                    },
                    track = { sliderState ->
                        val range = sliderState.valueRange.endInclusive - sliderState.valueRange.start
                        val fraction = if (range > 0f) ((sliderState.value - sliderState.valueRange.start) / range).coerceIn(0f, 1f) else 0f
                        Box(Modifier.fillMaxWidth().height(if (isDragged) 6.dp else 4.dp).clip(CircleShape).background(trackColor)) {
                            Box(Modifier.fillMaxWidth(fraction).fillMaxHeight().background(activeColor))
                        }
                    }
                )
                Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(
                        formatTime(shown.toInt()), fontSize = (12 * fontScale).sp, fontWeight = FontWeight.Medium,
                        color = if (isDragged) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    Text(
                        // Time left, like Spotify: counts down as the lecture plays.
                        if (duration > 0) "-" + formatTime((duration - shown.toInt()).coerceAtLeast(0)) else "—",
                        fontSize = (12 * fontScale).sp, color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Spacer(Modifier.height(10.dp))
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceEvenly,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(onClick = { LecturePlayer.skip(-10_000) }, modifier = Modifier.size(56.dp)) {
                        Icon(Icons.Default.Replay10, "۱۰ ثانیه عقب", modifier = Modifier.size(34.dp))
                    }
                    Box(
                        Modifier.size(68.dp).clip(CircleShape)
                            .background(MaterialTheme.colorScheme.primary)
                            .clickable(enabled = !loading) {
                                if (current && state.error == null) LecturePlayer.togglePlayPause()
                                else LecturePlayer.play(context, lecture.id, lecture.audioUrl)
                            },
                        contentAlignment = Alignment.Center
                    ) {
                        if (loading) CircularProgressIndicator(color = MaterialTheme.colorScheme.onPrimary, modifier = Modifier.size(34.dp), strokeWidth = 3.dp)
                        else Icon(
                            if (playing) Icons.Default.Pause else Icons.Default.PlayArrow,
                            if (playing) "توقف" else "پخش",
                            tint = MaterialTheme.colorScheme.onPrimary, modifier = Modifier.size(44.dp)
                        )
                    }
                    IconButton(onClick = { LecturePlayer.skip(10_000) }, modifier = Modifier.size(56.dp)) {
                        Icon(Icons.Default.Forward10, "۱۰ ثانیه جلو", modifier = Modifier.size(34.dp))
                    }
                }
            }
        }
        if (current && state.isDownloading) {
            state.downloadPercent?.let { percent ->
                LinearProgressIndicator(progress = { percent / 100f },
                    modifier = Modifier.fillMaxWidth().padding(top = 16.dp).clip(CircleShape))
            }
            Text(
                language.text("در حال دانلود سخنرانی") + (state.downloadPercent?.let { " ${it.toPersianDigits()}٪" } ?: ""),
                color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = (13 * fontScale).sp,
                textAlign = TextAlign.Center, modifier = Modifier.padding(top = 12.dp)
            )
        }
        if (current && state.error != null) {
            Text(state.error!!, color = MaterialTheme.colorScheme.error, fontSize = (13 * fontScale).sp, textAlign = TextAlign.Center,
                modifier = Modifier.padding(top = 12.dp))
        }

    }
}

@Composable
private fun PlayerSpeed(fontScale: Float) {
    val speeds = remember { LecturePlayer.state.map { it.speed }.distinctUntilChanged() }
    val speed by speeds.collectAsState(initial = LecturePlayer.state.value.speed)
    var showSpeedSheet by remember { mutableStateOf(false) }
    SpeedPill(speed, fontScale) { showSpeedSheet = true }
    if (showSpeedSheet) {
        SpeedSheet(current = speed, onSelect = { LecturePlayer.setSpeed(it); showSpeedSheet = false }, onDismiss = { showSpeedSheet = false })
    }
}

private val PlaybackSpeeds = listOf(0.5f, 0.75f, 1f, 1.25f, 1.5f, 1.75f, 2f)

private fun speedLabel(speed: Float): String =
    (if (speed % 1f == 0f) speed.toInt().toString() else speed.toString()).toPersianDigits() + "×"

/** Compact current-speed button (like Spotify's "1x"); tints when the speed is not normal. */
@Composable
private fun SpeedPill(speed: Float, fontScale: Float, onClick: () -> Unit) {
    val changed = speed != 1f
    Surface(
        shape = RoundedCornerShape(50),
        color = if (changed) MaterialTheme.colorScheme.primary.copy(alpha = 0.14f) else Color.Transparent,
        border = BorderStroke(1.dp, if (changed) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant),
        modifier = Modifier
            .widthIn(min = 68.dp)
            .clip(RoundedCornerShape(50))
            .clickable(onClick = onClick)
            .semantics { contentDescription = "سرعت پخش، ${speedLabel(speed)}" }
    ) {
        Box(Modifier.padding(horizontal = 10.dp, vertical = 12.dp), contentAlignment = Alignment.Center) {
            Text(
                speedLabel(speed), fontSize = (13 * fontScale).sp, fontWeight = FontWeight.Bold,
                color = if (changed) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SpeedSheet(current: Float, onSelect: (Float) -> Unit, onDismiss: () -> Unit) {
    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(Modifier.padding(bottom = 24.dp)) {
            Text(
                "سرعت پخش", fontWeight = FontWeight.Bold, fontSize = 16.sp,
                modifier = Modifier.padding(horizontal = 24.dp, vertical = 8.dp)
            )
            PlaybackSpeeds.forEach { speed ->
                val selected = speed == current
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clickable { onSelect(speed) }
                        .padding(horizontal = 24.dp, vertical = 14.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        if (speed == 1f) "عادی" else speedLabel(speed),
                        modifier = Modifier.weight(1f), fontSize = 16.sp,
                        fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
                        color = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface
                    )
                    if (selected) Icon(Icons.Default.Check, "انتخاب‌شده", tint = MaterialTheme.colorScheme.primary)
                }
            }
        }
    }
}
