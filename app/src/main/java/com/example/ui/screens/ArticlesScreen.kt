package com.example.ui.screens
import com.example.ui.language.LocalAppLanguage
import com.example.ui.language.inLanguage
import com.example.ui.language.text

import androidx.activity.compose.BackHandler
import androidx.compose.material.icons.outlined.*
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.ui.graphics.Color
import android.widget.Toast
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.size
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import coil.compose.AsyncImage
import com.example.R
import kotlinx.coroutines.CancellationException
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.platform.LocalContext
import com.example.ui.language.LocalizedIcon as Icon
import androidx.compose.material3.TextButton
import androidx.compose.material.icons.Icons
import androidx.compose.foundation.lazy.rememberLazyListState

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import com.example.ui.language.LocalizedText as Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.data.repository.ArticlesException
import com.example.data.repository.ArticlesRepository
import com.example.data.model.ArticleItem
import com.example.ui.theme.SandDark
import com.example.ui.theme.SoftBorder
import com.example.ui.theme.SunGold
import com.example.ui.theme.TextArabic
import com.example.ui.theme.TextPersian
import com.example.ui.util.toPersianDigits
import com.example.ui.viewmodel.AdhkarViewModel

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ArticlesScreen(
    onOpenDrawer: () -> Unit,
    viewModel: AdhkarViewModel,
    innerPadding: PaddingValues
) {
    val fontScale by viewModel.fontScale.collectAsState()
    val language = LocalAppLanguage.current
    val context = LocalContext.current
    // Cached articles show immediately; the refresh runs quietly behind them.
    var loaded by remember(language) { mutableStateOf(ArticlesRepository.cached(context)) }
    var loading by remember(language) { mutableStateOf(loaded.isEmpty()) }
    var error by remember(language) { mutableStateOf<String?>(null) }
    var reloadKey by remember { mutableStateOf(0) }
    var refreshing by remember(language) { mutableStateOf(false) }
    LaunchedEffect(language, reloadKey) {
        if (loaded.isEmpty()) loading = true
        try {
            loaded = ArticlesRepository.refresh(context, force = reloadKey > 0)
            error = null
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            if (loaded.isEmpty()) {
                error = (e as? ArticlesException)?.message ?: "دریافت مقالات ممکن نشد. لطفاً دوباره تلاش کنید."
            } else if (reloadKey > 0) {
                Toast.makeText(context, language.text("به‌روزرسانی مقالات ناموفق بود."), Toast.LENGTH_SHORT).show()
            }
        } finally {
            loading = false
            refreshing = false
        }
    }
    val articles = remember(loaded, language) { loaded.map { it.inLanguage(language) } }
    val prefs = remember { context.getSharedPreferences("article_reader", 0) }
    var savedOnly by rememberSaveable { mutableStateOf(false) }

    var expandedArticleId by rememberSaveable(language) { mutableStateOf<String?>(null) }
    val selected = articles.firstOrNull { it.id == expandedArticleId }
    val listState = rememberLazyListState()
    if (selected != null) {
        ArticleReader(selected, articles, fontScale, prefs,
            onOpen = { expandedArticleId = it.id }, onBack = { expandedArticleId = null })
        return
    }
    var search by rememberSaveable { mutableStateOf(false) }
    var query by rememberSaveable { mutableStateOf("") }
    var category by rememberSaveable { mutableStateOf(0) }
    var reverse by rememberSaveable { mutableStateOf(false) }
    var changes by remember { mutableStateOf(0) }
    val c = MaterialTheme.colorScheme
    val term = query.trim()
    val saved = remember(articles, changes) { articles.filter { prefs.getBoolean("saved:" + it.id,false) }.toSet() }
    val results = remember(articles, saved, savedOnly, search, term, category, reverse) {
        val list = articles.filter {
            (!savedOnly || it in saved) && (search || savedOnly || category == 0 || it.topic() == category) &&
                (it.title.contains(term,true) || it.summary.contains(term,true) || it.content.contains(term,true))
        }
        if (search && !reverse) list.sortedByDescending { it.title.contains(term,true) }
        else if (!search && reverse) list.reversed() else list
    }
    val hero = if (!search && !savedOnly && category == 0 && !reverse) results.firstOrNull() else null
    fun key(a: ArticleItem) = "position:$language:" + a.id
    fun percent(a: ArticleItem) = prefs.getInt(key(a) + ":percent",0)
    val resume = if (savedOnly && !search) articles.filter { percent(it)>0 }
        .maxByOrNull { prefs.getLong(key(it)+":updated",0) } else null
    fun back() {
        if (search) { search = false; query = "" } else savedOnly = false
        reverse = false
    }
    BackHandler(search || savedOnly) { back() }
    @Composable fun saveButton(a: ArticleItem) {
        IconButton(onClick = {
            prefs.edit().putBoolean("saved:" + a.id,a !in saved).apply()
            changes++
        }) { BookmarkGlyph(a in saved) }
    }
    Column(Modifier.fillMaxSize().background(c.background).padding(innerPadding)) {
        Row(Modifier.padding(6.dp),verticalAlignment = Alignment.CenterVertically) {
            if (search || savedOnly) IconButton(onClick = { back() }) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack,"بازگشت")
            } else IconButton(onClick = onOpenDrawer) { Icon(Icons.Outlined.Menu,"منو") }
            Text(when {
                search -> if (savedOnly) "جست‌وجو در ذخیره‌شده‌ها" else "جست‌وجو در مقالات"
                savedOnly -> "ذخیره‌شده‌ها"
                else -> "مقالات"
            },Modifier.weight(1f),fontSize = 21.sp,fontWeight = FontWeight.Bold)
            if (!search) IconButton(onClick = { search = true; reverse = false }) { Icon(Icons.Outlined.Search,"جست‌وجو") }
            if (!savedOnly && !search) IconButton(onClick = { savedOnly = true; reverse = false }) {
                Icon(Icons.Outlined.Bookmarks,"ذخیره‌شده‌ها")
            }
        }
        if (search) OutlinedTextField(query,{ query = it },Modifier.fillMaxWidth().padding(horizontal = 16.dp),
            singleLine = true,shape = RoundedCornerShape(18.dp),placeholder = { Text("جست‌وجو در مقالات") },
            leadingIcon = { Icon(Icons.Outlined.Search,null) },
            trailingIcon = { IconButton(onClick = { query = "" }) { Icon(Icons.Outlined.Close,"پاک کردن") } })
        else if (!savedOnly) LazyRow(contentPadding = PaddingValues(horizontal = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(topics.size) { i ->
                FilterChip(category == i,{ category = i; listState.requestScrollToItem(0) },{ Text(topics[i]) },
                    shape = RoundedCornerShape(50),colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = c.primary,selectedLabelColor = c.onPrimary))
            }
        }
        val state = if (search || savedOnly) rememberLazyListState() else listState
        PullToRefreshBox(refreshing,{ refreshing = true; reloadKey++ },Modifier.weight(1f)) {
            LazyColumn(state = state,contentPadding = PaddingValues(16.dp,12.dp,16.dp,60.dp),
                modifier = Modifier.fillMaxSize()) {
                if (resume != null) item { Text("ادامه مطالعه",fontSize = 18.sp,fontWeight = FontWeight.Bold) }
                val lead = hero ?: resume
                if (lead != null) item {
                    Surface(onClick = { expandedArticleId = lead.id },shape = RoundedCornerShape(22.dp),
                        border = BorderStroke(1.dp,c.outlineVariant),color = c.surface) {
                        Column {
                            if (hero != null) LibraryImage(lead,0,Modifier.fillMaxWidth().aspectRatio(2.65f))
                            Row(Modifier.padding(start = 16.dp,end = 16.dp,top = 12.dp),
                                verticalAlignment = Alignment.CenterVertically) {
                                Rosette()
                                Text(topics[lead.topic()],Modifier.weight(1f).padding(start = 8.dp),color = c.primary)
                                Surface(shape = RoundedCornerShape(50),color = c.primary.copy(alpha = .09f)) { TimeBadge(lead) }
                            }
                            Row(Modifier.padding(start = 16.dp,bottom = 10.dp,end = 4.dp),
                                verticalAlignment = Alignment.CenterVertically) {
                                Text(lead.title,Modifier.weight(1f),fontSize = (19 * fontScale).sp,fontWeight = FontWeight.Bold)
                                saveButton(lead)
                            }
                            if (resume != null) {
                                Text((percent(lead).toString()+"٪").toPersianDigits(),Modifier.padding(horizontal = 16.dp))
                                LinearProgressIndicator(progress = { percent(lead)/100f },modifier = Modifier.fillMaxWidth())
                            }
                        }
                    }
                }
                if (hero == null || results.size > 1) item {
                    Row(Modifier.padding(top = 12.dp),verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(4.dp,20.dp).background(Color(0xFFB88C39),RoundedCornerShape(3.dp)))
                        Text(when {
                            search -> (results.size.toString()+" نتیجه").toPersianDigits()
                            savedOnly -> "مقالات ذخیره‌شده"
                            reverse -> "مقالات"
                            else -> "تازه‌ترین مقالات"
                        },Modifier.weight(1f).padding(start = 8.dp),fontWeight = FontWeight.Bold,fontSize = 17.sp)
                        TextButton(onClick = { reverse = !reverse; state.requestScrollToItem(0) }) {
                            Text(when {
                                search && !reverse -> "مرتبط‌ترین"
                                reverse && !search -> "قدیمی‌ترین"
                                else -> "جدیدترین"
                            })
                            Icon(Icons.Outlined.Sort,null,Modifier.padding(start = 6.dp).size(18.dp))
                        }
                    }
                }
                if (results.isEmpty()) item {
                    Box(Modifier.fillMaxWidth().padding(vertical = 40.dp),contentAlignment = Alignment.Center) {
                        when {
                            loading -> CircularProgressIndicator()
                            error != null -> TextButton(onClick = { reloadKey++ }) { Text(language.text(error.orEmpty())+"  "+language.text("تلاش دوباره")) }
                            savedOnly && !search -> Text("هنوز مقاله‌ای ذخیره نکرده‌اید.")
                            else -> Text("مقاله‌ای پیدا نشد.")
                        }
                    }
                }
                items(results.filterNot { it == hero },key = { it.id }) { a ->
                    Row(Modifier.fillMaxWidth().clickable { expandedArticleId = a.id }.padding(vertical = 15.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        LibraryImage(a,1 + (a.id.hashCode() and Int.MAX_VALUE)%5,Modifier.size(86.dp))
                        Column(Modifier.weight(1f).padding(start = 12.dp)) {
                            MatchText(a.title,term,(16 * fontScale).sp,true)
                            if (term.isNotEmpty()) {
                                val body = if (a.summary.contains(term,true)) a.summary else a.content
                                val start = (body.indexOf(term,ignoreCase = true)-25).coerceAtLeast(0)
                                MatchText(body.drop(start).take(140).trim(),term,13.sp,false)
                            }
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(topics[a.topic()],color = c.primary,fontSize = 12.sp)
                                TimeBadge(a)
                            }
                        }
                        saveButton(a)
                    }
                    HorizontalDivider(color = c.outlineVariant.copy(alpha = .6f))
                }
            }
        }
    }
}

private val topics = listOf("همه","نماز و دعا","اذکار","قرآن","سبک زندگی")
private fun ArticleItem.topic() = when {
    "قرآن" in title || "سوره" in title -> 3
    "نماز" in title || "دعا" in title || "اذان" in title -> 1
    "ذکر" in title || "اذکار" in title || "استغفار" in title || "تسبیح" in title -> 2
    else -> 4
}

@Composable
private fun LibraryImage(article: ArticleItem,index: Int,modifier: Modifier) {
    Box(modifier.clip(RoundedCornerShape(if (index == 0) 0.dp else 15.dp))) {
        Illustration(index,Modifier.matchParentSize())
        article.coverUrl?.let { AsyncImage(it,null,Modifier.matchParentSize(),contentScale = ContentScale.Crop) }
    }
}

@Composable
private fun TimeBadge(article: ArticleItem) {
    Row(Modifier.padding(horizontal = 7.dp,vertical = 5.dp),verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Outlined.Schedule,null,Modifier.size(14.dp))
        Text(article.readTime.replace("مطالعه","").trim().toPersianDigits(),Modifier.padding(start = 4.dp),
            fontSize = 12.sp,color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun MatchText(value: String,term: String,size: androidx.compose.ui.unit.TextUnit,title: Boolean) {
    val annotated = androidx.compose.ui.text.buildAnnotatedString {
        append(value)
        if (term.isNotEmpty()) {
            var i = value.indexOf(term,ignoreCase = true)
            while (i >= 0) {
                addStyle(androidx.compose.ui.text.SpanStyle(background = Color(0x55E9B33B)),i,i+term.length)
                i = value.indexOf(term,i+term.length,true)
            }
        }
    }
    androidx.compose.material3.Text(annotated,fontSize = size,lineHeight = size * 1.6f,
        fontWeight = if (title) FontWeight.Bold else FontWeight.Normal,
        color = if (title) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
        maxLines = if (title) 3 else 2,overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
}

@Composable
internal fun HomeRecentArticles(source: List<ArticleItem>, scale: Float, onAll: () -> Unit) {
    val context = LocalContext.current
    val language = LocalAppLanguage.current
    val articles = remember(source, language) { source.map { it.inLanguage(language) } }
    val colors = MaterialTheme.colorScheme
    var reading by rememberSaveable { mutableStateOf<String?>(null) }
    articles.firstOrNull { it.id == reading }?.let { article ->
        ArticleReader(article, articles, scale, remember { context.getSharedPreferences("article_reader", 0) },
            onOpen = { reading = it.id }, onBack = { reading = null })
    }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        HomeSectionHeader("تازه‌ترین مقالات", Icons.Outlined.Article, scale,
            actionLabel = "همه مقالات", onAction = onAll)
        Surface(shape = RoundedCornerShape(20.dp), color = colors.surface,
            border = BorderStroke(1.dp, colors.outlineVariant.copy(alpha = .55f))) {
            Column {
                articles.take(3).forEachIndexed { index, article ->
                    if (index > 0) HorizontalDivider(Modifier.padding(horizontal = 14.dp),
                        color = colors.outlineVariant.copy(alpha = .5f))
                    Row(Modifier.fillMaxWidth().clickable { reading = article.id }.padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        LibraryImage(article, 1 + (article.id.hashCode() and Int.MAX_VALUE) % 5, Modifier.size(72.dp))
                        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                            Text(article.title, fontWeight = FontWeight.Bold, fontSize = (15 * scale).sp,
                                lineHeight = (24 * scale).sp, maxLines = 2,
                                overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(topics[article.topic()], color = colors.primary, fontSize = (12 * scale).sp)
                                TimeBadge(article)
                            }
                        }
                        Icon(Icons.Outlined.ChevronLeft, null, Modifier.size(20.dp), tint = colors.onSurfaceVariant)
                    }
                }
            }
        }
    }
}
