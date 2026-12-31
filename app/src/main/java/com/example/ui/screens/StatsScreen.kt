package com.example.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.Insights
import androidx.compose.material.icons.rounded.LocalFireDepartment
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.calendar.Jalali
import com.example.stats.StatsAggregator
import com.example.stats.StatsInput
import com.example.stats.StatsMetric
import com.example.ui.components.StatsBarChart
import com.example.ui.language.AppLanguage
import com.example.ui.language.LocalAppLanguage
import com.example.ui.language.text
import com.example.ui.util.toPersianDigits
import com.example.ui.viewmodel.AdhkarViewModel
import com.example.ui.language.LocalizedIcon as Icon
import com.example.ui.language.LocalizedText as Text

/** Two summary tiles and one selectable activity chart. See docs/stats.md. */
@Composable
fun StatsScreen(viewModel: AdhkarViewModel, innerPadding: PaddingValues) {
    val fontScale by viewModel.fontScale.collectAsState()
    val input by viewModel.statsInput.collectAsState()
    val streak = rememberStreakState(viewModel).count
    LaunchedEffect(Unit) { viewModel.refreshStats() }
    val data = input
    if (data == null) {
        Box(Modifier.fillMaxSize().padding(innerPadding), contentAlignment = Alignment.Center) {
            CircularProgressIndicator()
        }
        return
    }
    val summary = remember(data) { StatsAggregator.summary(data) }
    val colors = MaterialTheme.colorScheme
    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(top = innerPadding.calculateTopPadding()),
        contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp,
            bottom = innerPadding.calculateBottomPadding() + 24.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        item(key = "summary") {
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                SummaryTile(Icons.Rounded.LocalFireDepartment, streak.toPersianDigits(), "روز پیاپی", fontScale,
                    colors.primaryContainer, colors.onPrimaryContainer, Modifier.weight(1f).fillMaxHeight())
                SummaryTile(Icons.Rounded.CalendarMonth, summary.activeThisMonth.toPersianDigits(), "روز فعال این ماه", fontScale,
                    colors.secondaryContainer, colors.onSecondaryContainer, Modifier.weight(1f).fillMaxHeight())
            }
        }
        item(key = "activity") { ActivityChartCard(data, fontScale) }
    }
}

private enum class ActivityRange(val label: String, val days: Int) {
    WEEK("۷ روز", 7), MONTH("۳۰ روز", 30), YEAR("۱۲ ماه", 12)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ActivityChartCard(input: StatsInput, fontScale: Float) {
    val language = LocalAppLanguage.current
    val colors = MaterialTheme.colorScheme
    var range by rememberSaveable { mutableStateOf(ActivityRange.WEEK) }
    var metric by rememberSaveable { mutableStateOf(StatsMetric.TASBIH) }
    var metricMenu by remember { mutableStateOf(false) }
    val daily = remember(input, range) { StatsAggregator.daily(input, input.todayJdn, range.days) }
    val months = remember(input) { StatsAggregator.monthly(input) }
    val values = remember(daily, months, range, metric) {
        if (range == ActivityRange.YEAR) months.map { it.value(metric) }
        else daily.map { day ->
            when (metric) {
                StatsMetric.ACTIVE_DAYS -> if (day.active) 1 else 0
                StatsMetric.TASBIH -> day.tasbih
                StatsMetric.CHECKLIST -> day.checklist
            }
        }
    }
    val dates = if (range == ActivityRange.YEAR) months.map {
        "${language.text(Jalali.monthNames[it.month - 1])} ${it.year.toPersianDigits()}"
    } else daily.map { dayLabel(it.jdn, language) }
    var selected by rememberSaveable(range, metric, input.todayJdn) { mutableIntStateOf(values.lastIndex) }
    val selectedIndex = selected.coerceIn(0, values.lastIndex)
    val metricLabel = when (metric) {
        StatsMetric.ACTIVE_DAYS -> "روزهای فعال"
        StatsMetric.TASBIH -> "تسبیح"
        StatsMetric.CHECKLIST -> "چک‌لیست"
    }
    val labels = if (range == ActivityRange.YEAR) months.mapIndexed { i, month ->
        if (i == selectedIndex || (i % 3 == 0 && kotlin.math.abs(i - selectedIndex) > 1))
            language.text(Jalali.monthNames[month.month - 1]) else null
    } else daily.mapIndexed { i, day ->
        if (range == ActivityRange.WEEK || i % 5 == 0 || i == daily.lastIndex)
            Jalali.fromJdn(day.jdn).day.toPersianDigits() else null
    }
    Surface(
        modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(28.dp),
        color = colors.surface, border = BorderStroke(1.dp, colors.outlineVariant.copy(alpha = 0.6f))
    ) {
        Column(
            Modifier.background(Brush.verticalGradient(listOf(colors.primary.copy(alpha = 0.06f), Color.Transparent)))
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween) {
                Text("فعالیت شما", modifier = Modifier.weight(1f).semantics { heading() },
                    fontSize = (18 * fontScale).sp, fontWeight = FontWeight.Bold)
                Box {
                    TextButton(onClick = { metricMenu = true }) {
                        Text(metricLabel, fontSize = (12 * fontScale).sp)
                        Icon(Icons.Rounded.ExpandMore, null, Modifier.size(18.dp))
                    }
                    DropdownMenu(expanded = metricMenu, onDismissRequest = { metricMenu = false }) {
                        listOf(StatsMetric.TASBIH to "تسبیح", StatsMetric.CHECKLIST to "چک‌لیست",
                            StatsMetric.ACTIVE_DAYS to "روزهای فعال").forEach { (value, label) ->
                            DropdownMenuItem(text = { Text(label) }, onClick = { metric = value; metricMenu = false })
                        }
                    }
                }
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ActivityRange.entries.forEach { option ->
                    FilterChip(
                        selected = range == option, onClick = { range = option },
                        label = { Text(option.label, fontSize = (12 * fontScale).sp) },
                        modifier = Modifier.weight(1f), shape = RoundedCornerShape(50),
                        colors = FilterChipDefaults.filterChipColors(
                            selectedContainerColor = colors.primaryContainer,
                            selectedLabelColor = colors.onPrimaryContainer)
                    )
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(2.dp),
                modifier = Modifier.semantics(mergeDescendants = true) {}) {
                Text(formatCount(values.sum()), fontSize = (42 * fontScale).sp,
                    fontWeight = FontWeight.ExtraBold, color = colors.primary)
                Text(metricLabel, fontSize = (13 * fontScale).sp, color = colors.onSurfaceVariant)
            }
            StatsBarChart(
                values = values, labels = labels, selected = selectedIndex,
                onSelect = { selected = it }, height = 224.dp,
                barColor = colors.primary.copy(alpha = 0.28f), selectedColor = colors.primary,
                description = "${language.text("فعالیت شما")} · ${language.text(range.label)} · " +
                    "${language.text(metricLabel)}: ${formatCount(values.sum())}. " +
                    "${dates[selectedIndex]}: ${formatCount(values[selectedIndex])}"
            )
            Surface(shape = RoundedCornerShape(16.dp), color = colors.surfaceVariant.copy(alpha = 0.55f)) {
                Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(dates[selectedIndex], modifier = Modifier.weight(1f), fontSize = (12 * fontScale).sp,
                        color = colors.onSurfaceVariant)
                    Text(formatCount(values[selectedIndex]), fontSize = (18 * fontScale).sp,
                        fontWeight = FontWeight.Bold, color = colors.onSurface)
                }
            }
            if (StatsAggregator.firstDay(input) == null) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(Icons.Rounded.Insights, null, Modifier.size(20.dp), tint = colors.primary)
                    Text("با ثبت فعالیت، نمودار شما این‌جا شکل می‌گیرد.",
                        modifier = Modifier.weight(1f), fontSize = (12 * fontScale).sp,
                        lineHeight = (20 * fontScale).sp, color = colors.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
private fun SummaryTile(
    icon: ImageVector, value: String, label: String, fontScale: Float,
    containerColor: Color, contentColor: Color, modifier: Modifier = Modifier
) {
    Surface(modifier = modifier.heightIn(min = 142.dp), shape = RoundedCornerShape(24.dp), color = containerColor) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Surface(shape = RoundedCornerShape(12.dp), color = contentColor.copy(alpha = 0.08f)) {
                Icon(icon, null, modifier = Modifier.padding(8.dp).size(22.dp), tint = contentColor)
            }
            Text(value, fontSize = (30 * fontScale).sp, fontWeight = FontWeight.ExtraBold, color = contentColor)
            Text(label, fontSize = (12 * fontScale).sp, lineHeight = (18 * fontScale).sp, color = contentColor)
        }
    }
}

private fun dayLabel(jdn: Int, language: AppLanguage): String {
    val date = Jalali.fromJdn(jdn)
    return "${date.day} ${language.text(Jalali.monthNames[date.month - 1])}".toPersianDigits()
}

private fun formatCount(value: Int): String =
    String.format(java.util.Locale.US, "%,d", value).replace(',', '٬').toPersianDigits()
