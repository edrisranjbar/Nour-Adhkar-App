package com.example.prayer

import androidx.annotation.RawRes
import com.example.R

data class AdhanRecording(
    val id: String,
    val title: String,
    @param:RawRes val resource: Int
)

const val DEFAULT_ADHAN_SOUND_ID = "adhan_hayya_salah"

val adhanRecordings = listOf(
    AdhanRecording(DEFAULT_ADHAN_SOUND_ID, "اذان کوتاه علی بن احمد ملا", R.raw.adhan_hayya_salah),
    AdhanRecording("adhan_one", "علی بن احمد ملا (مکه)", R.raw.adhan_makkah),
    AdhanRecording("adhan_two", "اذان مسجدالنبی (مدینه)", R.raw.adhan_madinah),
    AdhanRecording("adhan_three", "مشاری راشد العفاسی", R.raw.adhan_alafasy),
    AdhanRecording("adhan_abdulbasit", "عبدالباسط عبدالصمد", R.raw.adhan_abdulbasit),
    AdhanRecording("adhan_qatami", "ناصر القطامی", R.raw.adhan_qatami),
    AdhanRecording("adhan_dossary", "یاسر الدوسری", R.raw.adhan_dossary)
)

data class AdhanSound(val id: String = "") {
    val isSelected: Boolean get() = adhanRecordings.any { it.id == id }
}
