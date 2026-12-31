package com.example.ui.components

import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.graphics.luminance
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import app.rive.runtime.kotlin.RiveAnimationView
import app.rive.runtime.kotlin.core.Fit
import androidx.compose.animation.core.*
import androidx.compose.foundation.Canvas
import androidx.compose.material.icons.filled.FavoriteBorder
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.R
import com.example.ui.util.toPersianDigits
import com.example.ui.viewmodel.AdhkarViewModel

@Composable
internal fun DhikrHeart(viewModel: AdhkarViewModel) {
    val full by viewModel.hasDhikrToday.collectAsStateWithLifecycle()
    val level = if (full) 100f else 0f
    Box(Modifier.size(48.dp).semantics {
        contentDescription = "پیشرفت اذکار امروز، ${level.toInt().toPersianDigits()} درصد"
    }, contentAlignment = Alignment.Center) {
        HomeRiveIcon(R.raw.dhikr_heart, R.raw.dhikr_heart_dark, "Heart", level = level) {
            Icon(if (full) Icons.Default.Favorite else Icons.Default.FavoriteBorder,
                null, tint = Color(0xFFCC4E56))
        }
        if (full) HeartShine()
    }
}

@Composable
private fun HeartShine() {
    val transition = rememberInfiniteTransition(label = "Heart shine")
    val intensity by transition.animateFloat(
        initialValue = 0f, targetValue = 1f,
        animationSpec = infiniteRepeatable(keyframes {
            durationMillis = 3200
            0f at 0
            1f at 420
            0f at 950
            0f at 3200
        }), label = "Glint"
    )
    Canvas(Modifier.size(36.dp)) {
        val light = Offset(size.width * .72f, size.height * .28f)
        val r = (2f + 4f * intensity).dp.toPx()
        drawCircle(Brush.radialGradient(listOf(Color.White.copy(.65f), Color.Transparent),
            light, r * 2), r * 2, light)
        val star = Path().apply {
            moveTo(light.x, light.y - r)
            quadraticBezierTo(light.x, light.y, light.x + r, light.y)
            quadraticBezierTo(light.x, light.y, light.x, light.y + r)
            quadraticBezierTo(light.x, light.y, light.x - r, light.y)
            quadraticBezierTo(light.x, light.y, light.x, light.y - r)
            close()
        }
        drawPath(star, Color.White)
    }
}

@Composable
internal fun HomeRiveIcon(
    lightResource: Int,
    darkResource: Int,
    name: String,
    modifier: Modifier = Modifier,
    level: Float? = null,
    fallback: @Composable () -> Unit
) {
    val resource = if (MaterialTheme.colorScheme.surface.luminance() < 0.5f) darkResource else lightResource
    val context = LocalContext.current
    var failed by remember(resource) { mutableStateOf(!RiveSupport.ensureInit(context)) }
    Box(modifier.size(36.dp), contentAlignment = Alignment.Center) {
        if (failed) {
            fallback()
        } else key(resource) {
            AndroidView(
                modifier = Modifier.fillMaxSize(),
                factory = { ctx ->
                    RiveAnimationView(ctx).apply {
                        runCatching {
                            setRiveResource(resId = resource, artboardName = if (level != null) "a" else name,
                                stateMachineName = name, autoplay = true, fit = Fit.CONTAIN)
                        }.onFailure { failed = true }
                    }
                },
                update = { view ->
                    if (level != null && !failed && view.tag != level) {
                        runCatching { view.setNumberState("Heart", "level", level) }
                            .onSuccess { view.tag = level }
                            .onFailure { failed = true }
                    }
                }
            )
        }
    }
}
