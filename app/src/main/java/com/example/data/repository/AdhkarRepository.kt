package com.example.data.repository

import com.example.data.local.DhikrProgressDao
import com.example.data.local.DhikrProgressEntity
import com.example.data.local.TasbihSessionDao
import com.example.data.local.TasbihSessionEntity
import com.example.data.model.AdhkarData
import com.example.data.model.DhikrItem
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onStart
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.delay
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.util.Calendar

class AdhkarRepository(
    private val dhikrProgressDao: DhikrProgressDao,
    private val tasbihSessionDao: TasbihSessionDao
) {
    private val progressMutex = Mutex()
    internal fun dayTicker(): Flow<Long> = flow {
        while (true) {
            val now = System.currentTimeMillis()
            emit(now)
            val next = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            delay((next - now).coerceIn(1_000L, 60_000L))
        }
    }
    private fun isCurrentProgress(row: DhikrProgressEntity, now: Long = System.currentTimeMillis()): Boolean {
        if (row.categoryId !in setOf("morning", "evening")) return true
        val today = Calendar.getInstance().apply { timeInMillis = now }
        val updated = Calendar.getInstance().apply { timeInMillis = row.lastUpdated }
        return today.get(Calendar.ERA) == updated.get(Calendar.ERA) &&
            today.get(Calendar.YEAR) == updated.get(Calendar.YEAR) &&
            today.get(Calendar.DAY_OF_YEAR) == updated.get(Calendar.DAY_OF_YEAR)
    }
    // Read on use: admin-panel collections can arrive after the repository is created.
    private val groupedHistoryTitles get() = AdhkarData.categories.associate { it.id to it.title } + mapOf(
        "sleep" to "اذکار خواب"
    )

    fun getAdhkarByCategory(categoryId: String): Flow<List<DhikrItem>> {
        val staticList = AdhkarData.adhkarList[categoryId] ?: emptyList()
        return combine(dhikrProgressDao.getProgressByCategory(categoryId), dayTicker()) { progressEntities, now ->
            val progressMap = progressEntities.filter { isCurrentProgress(it, now) }.associate { it.dhikrId to it.currentCount }
            staticList.map { dhikr ->
                dhikr.copy(currentCount = progressMap[dhikr.id] ?: 0)
            }
        }.catch {
            emit(staticList)
        }.onStart {
            emit(staticList)
        }
    }

    suspend fun incrementDhikrCount(categoryId: String, dhikrId: Int, targetCount: Int): Boolean = progressMutex.withLock {
        val id = "${categoryId}_${dhikrId}"
        val existingProgress = dhikrProgressDao.getProgressById(id)?.takeIf { isCurrentProgress(it) }
        val categoryItems = AdhkarData.adhkarList[categoryId].orEmpty()
        val progressBeforeIncrement = dhikrProgressDao.getProgressByCategory(categoryId).first()
            .filter { isCurrentProgress(it) }.associateBy { it.dhikrId }
        val wasCategoryCompleted = categoryItems.isNotEmpty() && categoryItems.all { item ->
            (progressBeforeIncrement[item.id]?.currentCount ?: 0) >= item.targetCount
        }

        val newCount = (existingProgress?.currentCount ?: 0) + 1
        val progressEntity = DhikrProgressEntity(
            id = id,
            categoryId = categoryId,
            dhikrId = dhikrId,
            currentCount = newCount,
            targetCount = targetCount,
            lastUpdated = System.currentTimeMillis()
        )
        dhikrProgressDao.insertOrUpdateProgress(progressEntity)

        val progressById = dhikrProgressDao.getProgressByCategory(categoryId).first()
            .filter { isCurrentProgress(it) }.associateBy { it.dhikrId }
        val categoryCompleted = categoryItems.isNotEmpty() && categoryItems.all { item ->
            (progressById[item.id]?.currentCount ?: 0) >= item.targetCount
        }
        if (!wasCategoryCompleted && categoryCompleted) {
            recordGroupedCategoryCompletion(categoryId, System.currentTimeMillis())
        }
        categoryCompleted
    }

    suspend fun resetCategoryProgress(categoryId: String) {
        dhikrProgressDao.deleteProgressForCategory(categoryId)
    }

    suspend fun completeCategory(categoryId: String, recordHistory: Boolean) = progressMutex.withLock {
        val items = AdhkarData.adhkarList[categoryId].orEmpty()
        val now = System.currentTimeMillis()
        items.forEach { item ->
            dhikrProgressDao.insertOrUpdateProgress(
                DhikrProgressEntity(
                    id = "${categoryId}_${item.id}",
                    categoryId = categoryId,
                    dhikrId = item.id,
                    currentCount = item.targetCount,
                    targetCount = item.targetCount,
                    lastUpdated = now
                )
            )
        }

        if (recordHistory && categoryId in groupedHistoryTitles) {
            recordGroupedCategoryCompletion(categoryId, now)
        }
    }

    private suspend fun recordGroupedCategoryCompletion(categoryId: String, timestamp: Long) {
        val historyTitle = groupedHistoryTitles[categoryId] ?: return
        tasbihSessionDao.insertSession(
            TasbihSessionEntity(
                dhikrName = historyTitle,
                count = 1,
                timestamp = timestamp
            )
        )
    }

    suspend fun resetCompletedProgress(categoryId: String) {
        dhikrProgressDao.deleteCompletedProgressForCategory(categoryId)
    }

    suspend fun resetSingleDhikr(categoryId: String, dhikrId: Int) {
        val id = "${categoryId}_${dhikrId}"
        dhikrProgressDao.deleteProgressById(id)
    }

    suspend fun decrementDhikrCount(categoryId: String, dhikrId: Int) = progressMutex.withLock {
        val id = "${categoryId}_${dhikrId}"
        val existingProgress = dhikrProgressDao.getProgressById(id)?.takeIf { isCurrentProgress(it) } ?: return@withLock
        val newCount = (existingProgress.currentCount - 1).coerceAtLeast(0)

        if (newCount == 0) {
            dhikrProgressDao.deleteProgressById(id)
        } else {
            dhikrProgressDao.insertOrUpdateProgress(
                existingProgress.copy(
                    currentCount = newCount,
                    lastUpdated = System.currentTimeMillis()
                )
            )
        }
    }

    fun getAllProgress(): Flow<List<DhikrProgressEntity>> {
        return combine(dhikrProgressDao.getAllProgress(), dayTicker()) { rows, now -> rows.filter { isCurrentProgress(it, now) } }
    }

    suspend fun resetAllProgress() {
        dhikrProgressDao.deleteAllProgress()
    }

    /** Every saved tasbih session (the live flow is capped at 500); for the statistics page. */
    suspend fun getAllTasbihSessions(): List<TasbihSessionEntity> = tasbihSessionDao.getAllSessions()

    fun getRecentTasbihSessions(): Flow<List<TasbihSessionEntity>> {
        return tasbihSessionDao.getRecentSessions()
    }

    suspend fun saveTasbihSession(dhikrName: String, count: Int) {
        if (count > 0) {
            tasbihSessionDao.insertSession(
                TasbihSessionEntity(
                    dhikrName = dhikrName,
                    count = count
                )
            )
        }
    }

    suspend fun deleteTasbihSession(id: Int) {
        tasbihSessionDao.deleteSessionById(id)
    }

    suspend fun clearTasbihHistory() {
        tasbihSessionDao.clearHistory()
    }
}
