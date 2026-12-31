package com.example.data.repository

import java.util.Calendar
import java.util.GregorianCalendar
import java.util.Locale
import java.util.TimeZone

/** Calendar-only civil dates, supported from API 24 without a downloaded runtime. */
data class ChecklistDate(val year: Int, val month: Int, val day: Int) : Comparable<ChecklistDate> {
    private fun calendar() = GregorianCalendar(TimeZone.getTimeZone("UTC")).apply {
        clear()
        isLenient = false
        set(year, month - 1, day)
    }
    fun withDayOfMonth(value: Int) = copy(day = value)
    fun plusMonths(value: Long): ChecklistDate = calendar().apply { add(Calendar.MONTH, value.toInt()) }.let(::from)
    override fun compareTo(other: ChecklistDate) = calendar().timeInMillis.compareTo(other.calendar().timeInMillis)
    override fun toString() = String.format(Locale.ROOT, "%04d-%02d-%02d", year, month, day)
    fun daysUntil(other: ChecklistDate) = (other.calendar().timeInMillis - calendar().timeInMillis) / 86_400_000L
    fun monthsUntil(other: ChecklistDate) = (other.year - year) * 12L + other.month - month
    companion object {
        private fun from(c: Calendar) = ChecklistDate(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH))
        fun now() = from(Calendar.getInstance())
        fun parse(value: String): ChecklistDate {
            val parts = value.split('-')
            require(parts.size == 3)
            return ChecklistDate(parts[0].toInt(), parts[1].toInt(), parts[2].toInt()).also { it.calendar().timeInMillis }
        }
    }
}
