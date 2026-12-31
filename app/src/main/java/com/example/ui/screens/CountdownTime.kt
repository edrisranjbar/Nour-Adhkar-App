package com.example.ui.screens

import com.example.data.repository.EventMessage
import com.example.data.repository.HomeEvent
import com.example.ui.language.AppLanguage
import com.example.ui.language.text
import com.example.ui.util.toPersianDigits

internal fun countdownUnit(ms: Long): Pair<String, Long> = when {
    ms >= 86400000 -> "روز" to 86400000L
    ms >= 3600000 -> "ساعت" to 3600000L
    ms >= 60000 -> "دقیقه" to 60000L
    else -> "ثانیه" to 1000L
}

internal fun countdownValue(ms: Long, unit: Long) =
    if (unit == 1000L) (ms + 999) / unit else ms / unit

// Cached schedules from before the translated feed only carry the two Persian fields.
private val ramadan = mapOf(
    "en" to EventMessage("{time} until Ramadan", "Ramadan Mubarak!"),
    "prs" to EventMessage("{time} تا آغاز رمضان", "رمضان مبارک"),
    "ar" to EventMessage("بقي على رمضان {time}", "رمضان مبارك"),
    "ckb" to EventMessage("{time} بۆ هاتنی ڕەمەزان", "ڕەمەزانتان پیرۆز بێت"),
    "ur" to EventMessage("رمضان کے آغاز تک {time}", "رمضان مبارک")
)

internal fun HomeEvent.message(code: String): EventMessage {
    translations[code]?.let { return it }
    if (label == "تا شروع رمضان" || label == "تا رمضان") {
        ramadan[code]?.let { return it }
    }
    return EventMessage("{time} $label", greeting)
}

internal fun countdownAmount(value: Long, unit: Long, language: AppLanguage): String {
    val i = when (unit) {
        86400000L -> 0
        3600000L -> 1
        60000L -> 2
        else -> 3
    }
    val number = language.text(value.toPersianDigits())
    val word = when (language) {
        AppLanguage.ENGLISH -> listOf("day", "hour", "minute", "second")[i] + if (value == 1L) "" else "s"
        AppLanguage.KURDISH -> listOf("ڕۆژ", "کاتژمێر", "خولەک", "چرکە")[i]
        AppLanguage.URDU -> if (value == 1L) listOf("دن", "گھنٹہ", "منٹ", "سیکنڈ")[i]
            else listOf("دن", "گھنٹے", "منٹ", "سیکنڈ")[i]
        AppLanguage.ARABIC -> when (value) {
            1L -> return listOf("يوم واحد", "ساعة واحدة", "دقيقة واحدة", "ثانية واحدة")[i]
            2L -> return listOf("يومان", "ساعتان", "دقيقتان", "ثانيتان")[i]
            in 3L..10L -> listOf("أيام", "ساعات", "دقائق", "ثوانٍ")[i]
            else -> listOf("يومًا", "ساعة", "دقيقة", "ثانية")[i]
        }
        AppLanguage.FARSI, AppLanguage.DARI -> listOf("روز", "ساعت", "دقیقه", "ثانیه")[i]
    }
    return "$number $word"
}
