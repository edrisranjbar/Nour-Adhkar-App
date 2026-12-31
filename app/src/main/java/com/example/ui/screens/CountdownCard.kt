package com.example.ui.screens

import androidx.compose.animation.*
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.*
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import androidx.lifecycle.*
import androidx.lifecycle.compose.LocalLifecycleOwner
import coil.compose.AsyncImage
import com.example.data.repository.*
import com.example.ui.language.LocalAppLanguage
import kotlinx.coroutines.*

internal data class Banner(val event: HomeEvent, val value: Long? = null, val unit: Long = 1000L)

@Composable
internal fun homeBanner(): Banner? {
    val context = LocalContext.current.applicationContext
    val owner = LocalLifecycleOwner.current
    val repo = remember { EventRepository(context) }
    var state by remember { mutableStateOf<Banner?>(null) }
    LaunchedEffect(owner) {
        owner.lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            var events = repo.cached()
            launch {
                while (isActive) {
                    try { events = repo.refresh() }
                    catch (e: CancellationException) { throw e }
                    catch (_: Exception) { /* retain offline schedule */ }
                    delay(60000)
                }
            }
            var celebrating: HomeEvent? = null
            var end = 0L
            while (isActive) {
                val now = repo.now()
                val event = events.firstOrNull { now >= it.start && now < it.target + it.grace &&
                    (it == celebrating || !repo.seen(it)) }
                var wait = 60000L
                if (event == null) state = null
                else if (now < event.target) {
                    val left = event.target - now
                    val (_, unit) = countdownUnit(left)
                    val value = countdownValue(left, unit)
                    state = Banner(event, value, unit)
                    wait = if (unit == 1000L) (left - 1) % unit + 1 else left % unit + 1
                } else {
                    if (celebrating != event) {
                        celebrating = event
                        repo.markSeen(event)
                        end = now + event.duration
                    }
                    if (now < end) {
                        state = Banner(event)
                        wait = end - now
                    } else {
                        celebrating = null
                        state = null
                    }
                }
                val startIn = events.filter { it.start > now }.minOfOrNull { it.start - now } ?: 60000L
                val snapshot = events
                withTimeoutOrNull(minOf(wait, startIn, 60000L).coerceAtLeast(1L)) {
                    while (events === snapshot) delay(1000)
                }
            }
        }
    }
    return state
}

@Composable
internal fun CountdownCard(banner: Banner) {
    val language = LocalAppLanguage.current
    val english = language.code == "en"
    val dark = MaterialTheme.colorScheme.surface.luminance() < .5f
    val colors = MaterialTheme.colorScheme
    val surface = if (dark) colors.surface else Color(0xFFF9FBF5)
    val green = if (dark) colors.tertiary else Color(0xFF3A6931)
    val shape = RoundedCornerShape(18.dp)
    val image = if (dark) banner.event.dark else banner.event.light
    val progress = remember(banner.event.key) { Animatable(0f) }
    if (banner.value == null) LaunchedEffect(banner.event.key) {
        progress.animateTo(1f, tween(2300))
    }
    Box(Modifier.fillMaxWidth().heightIn(min = 72.dp).clip(shape).background(surface)
        .border(1.dp, colors.outlineVariant, shape), contentAlignment = Alignment.CenterStart) {
        Canvas(Modifier.matchParentSize().graphicsLayer { scaleX = if (english) -1f else 1f }) {
            val w = size.width
            val h = size.height
            val ink = if (dark) Color(0xFF538055) else Color(0xFF73945B)
            drawRect(Brush.horizontalGradient(listOf(ink.copy(.16f), Color.Transparent),endX=w*.45f))
            fun dome(x: Float, y: Float, r: Float, a: Float) {
                val p = Path().apply {
                    moveTo(x-r,h)
                    lineTo(x-r,y+r)
                    cubicTo(x-r,y+r*.4f,x-r*.3f,y+r*.4f,x,y)
                    cubicTo(x+r*.3f,y+r*.4f,x+r,y+r*.4f,x+r,y+r)
                    lineTo(x+r,h)
                    close()
                }
                drawPath(p, ink.copy(a))
                drawLine(ink.copy(a), Offset(x,y),Offset(x,y-4.dp.toPx()),1.dp.toPx())
                for (i in -1..1) drawRoundRect(surface.copy(.8f),Offset(x+i*r*.48f-r*.11f,y+r*1.1f),Size(r*.22f,r*.42f),CornerRadius(3f))
            }
            for (i in 0..5) dome(w*(.035f+i*.054f),h*(.76f+i%2*.08f),w*.03f,.25f)
            dome(w*.16f,h*.48f,w*.049f,.85f)
            for (x in listOf(.075f,.242f)) {
                drawLine(ink.copy(.8f),Offset(w*x,h),Offset(w*x,h*.49f),5.dp.toPx())
                drawCircle(ink.copy(.9f),3.5.dp.toPx(),Offset(w*x,h*.46f))
                drawLine(ink,Offset(w*x,h*.46f),Offset(w*x,h*.36f),1.dp.toPx())
            }
            val moon = Offset(w*.126f,h*.26f)
            val r = 13.dp.toPx()
            val gold = if (dark) Color(0xFFFFE6A7) else Color(0xFFFFBC44)
            drawCircle(Brush.radialGradient(listOf(gold.copy(.42f), Color.Transparent),moon,r*2),r*2,moon)
            drawPath(Path.combine(PathOperation.Difference,Path().apply { addOval(Rect(moon,r)) },
                Path().apply { addOval(Rect(moon+Offset(.45f*r,-.32f*r),r)) }),gold)
            drawRect(Brush.verticalGradient(listOf(Color.Transparent,surface.copy(.62f)),h*.8f,h))
        }
        if (image != null) {
            AsyncImage(image, null, Modifier.matchParentSize(), contentScale = ContentScale.Crop)
            Box(Modifier.matchParentSize().background(Brush.horizontalGradient(if (english) listOf(surface, surface, Color.Transparent) else listOf(Color.Transparent, surface, surface))))
        }
        val message = banner.event.message(language.code)
        Text(buildAnnotatedString {
            val emphasis = SpanStyle(color = green, fontWeight = FontWeight.Bold, fontSize = 21.sp)
            if (banner.value == null) {
                withStyle(emphasis) { append(message.greeting) }
            } else {
                val template = message.label
                append(template.substringBefore("{time}", ""))
                withStyle(emphasis) { append(countdownAmount(banner.value, banner.unit, language)) }
                append(template.substringAfter("{time}", " $template"))
            }
        }, Modifier.fillMaxWidth(.65f).padding(horizontal = 14.dp, vertical = 10.dp),
            color = colors.onSurface, style = MaterialTheme.typography.titleMedium,
            textAlign = TextAlign.Start)
        if (banner.value == null) Canvas(Modifier.matchParentSize()) {
            val t = progress.value
            repeat(30) {
                drawCircle(Color(0xFFFFBD46).copy(1f-t), 2.dp.toPx(),
                    Offset(size.width*((it*37)%101)/101f,size.height*(1f-t*(1+it%4*.25f))))
            }
        }
    }
}
