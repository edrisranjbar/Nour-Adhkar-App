package com.example.ui.language

import com.example.ui.util.toPersianDigits

internal fun AppLanguage.badgeCount(count: Int, unit: String): String {
    if (this != AppLanguage.ENGLISH) return "${count.toPersianDigits()} ${text(unit)}"
    val noun = when (unit) {
        "روز" -> if (count == 1) "day" else "days"
        "کار" -> if (count == 1) "task" else "tasks"
        "ذکر" -> if (count == 1) "repetition" else "repetitions"
        else -> text(unit)
    }
    return "$count $noun"
}

internal fun AppLanguage.badgeRemaining(count: Int, unit: String): String =
    if (this == AppLanguage.ENGLISH) "${badgeCount(count, unit)} left"
    else text("${count.toPersianDigits()} $unit مانده")

internal fun AppLanguage.badgeProgress(count: Int, target: Int, unit: String): String =
    if (this == AppLanguage.ENGLISH) "$count of ${badgeCount(target, unit)}"
    else text("${count.toPersianDigits()} / ${target.toPersianDigits()} $unit")

internal fun AppLanguage.badgeLevel(level: Int, total: Int): String =
    if (this == AppLanguage.ENGLISH) "Level $level of $total"
    else text("مرحله ${level.toPersianDigits()} از ${total.toPersianDigits()}")

internal fun AppLanguage.badgeSummary(label: String, count: String): String =
    "${text(label)}: ${text(count)}"

internal fun AppLanguage.badgeTotal(total: Int): String =
    if (this == AppLanguage.ENGLISH) "of $total" else text("از ${total.toPersianDigits()}")
