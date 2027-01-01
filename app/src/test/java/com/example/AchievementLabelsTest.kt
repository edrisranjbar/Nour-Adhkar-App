package com.example

import com.example.ui.language.*
import org.junit.Assert.assertEquals
import org.junit.Test

class AchievementLabelsTest {
    private val en = AppLanguage.ENGLISH

    @Test fun summaryUsesTranslatedLabelsAndLatinDigits() {
        assertEquals("Completed: 2", en.badgeSummary("کامل شده", "۲"))
        assertEquals("Locked: 0", en.badgeSummary("هنوز قفل", "۰"))
        assertEquals("of 9", en.badgeTotal(9))
        assertEquals("Level 2 of 3", en.badgeLevel(2, 3))
        assertEquals("Level 1", en.text("مرحله ۱"))
    }

    @Test fun nextGoalsAndSharedCountsUseTheRightUnit() {
        for ((unit, singular, plural) in listOf(
            Triple("روز", "day", "days"),
            Triple("کار", "task", "tasks"),
            Triple("ذکر", "repetition", "repetitions")
        )) {
            assertEquals("1 $singular left", en.badgeRemaining(1, unit))
            assertEquals("2 $plural left", en.badgeRemaining(2, unit))
            assertEquals("0 $plural", en.badgeCount(0, unit))
            assertEquals("1 $singular", en.badgeCount(1, unit))
            assertEquals("45 of 100 $plural", en.badgeProgress(45, 100, unit))
        }
        assertEquals("۱ روز مانده", AppLanguage.FARSI.badgeRemaining(1, "روز"))
    }
}
