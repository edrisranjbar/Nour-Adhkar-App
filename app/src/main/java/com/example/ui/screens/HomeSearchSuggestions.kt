package com.example.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.FastOutLinearInEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.data.model.AdhkarSearchResult
import com.example.data.model.AdhkarSearchSuggestion
import com.example.ui.language.LocalizedText as Text
import com.example.ui.theme.AmiriQuran

@Composable
internal fun HomeSearchSuggestions(
    query: String,
    result: AdhkarSearchResult,
    fontScale: Float,
    onSelectCategory: (String) -> Unit
) {
    AnimatedVisibility(
        visible = query.isNotBlank(),
        enter = fadeIn(tween(160)) + expandVertically(
            animationSpec = tween(180, easing = LinearOutSlowInEasing),
            expandFrom = Alignment.Top
        ),
        exit = fadeOut(tween(100)) + shrinkVertically(
            animationSpec = tween(140, easing = FastOutLinearInEasing),
            shrinkTowards = Alignment.Top
        )
    ) {
        // Keep the last rendered rows visible while a newer query is being evaluated.
        val current = result.suggestions.takeIf { query.isNotBlank() && result.query == query }
        var previous by remember { mutableStateOf<List<AdhkarSearchSuggestion>?>(null) }
        LaunchedEffect(current) {
            if (current != null) previous = current
        }
        AnimatedContent(
            targetState = current ?: previous,
            transitionSpec = {
                (fadeIn(tween(135)) + slideInVertically(tween(145)) { it / 12 })
                    .togetherWith(fadeOut(tween(85)))
                    .using(SizeTransform { _, _ -> tween(145) })
            },
            label = "Adhkar search suggestions"
        ) { suggestions ->
            if (suggestions != null) {
                Surface(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(20.dp),
                    color = MaterialTheme.colorScheme.surface,
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                    tonalElevation = 2.dp
                ) {
                    Column {
                        if (suggestions.isEmpty()) {
                            Text(
                                text = "ذکری با این مشخصات یافت نشد.",
                                modifier = Modifier.padding(16.dp),
                                fontSize = (14 * fontScale).sp,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        }
                        suggestions.forEachIndexed { index, suggestion ->
                            if (index > 0) HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                            val category = suggestion.category
                            val preview = suggestion.preview
                            Surface(
                                onClick = { onSelectCategory(category.id) },
                                enabled = current?.contains(suggestion) == true,
                                color = MaterialTheme.colorScheme.surface,
                                modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)
                            ) {
                                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp)) {
                                    Text(
                                        text = category.title,
                                        fontSize = (14 * fontScale).sp,
                                        color = MaterialTheme.colorScheme.primary
                                    )
                                    val detail = preview?.arabicText ?: category.description
                                    if (detail.isNotBlank()) {
                                        Text(
                                            text = detail,
                                            fontFamily = if (preview != null) AmiriQuran else null,
                                            fontSize = ((if (preview != null) 16 else 12) * fontScale).sp,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
