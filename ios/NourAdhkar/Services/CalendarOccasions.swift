import Foundation

/// A fixed, offline calendar occasion.
///
/// The core table mirrors Android `calendar/Occasions.kt` in
/// edrisranjbar/Nour-Adhkar-App exactly (same ids, titles, details and
/// sources): only dates on which the major sources agree. Android
/// deliberately leaves disputed dates out (Mawlid, Isra and Mi'raj,
/// 15 Sha'ban); the extra entries requested for iOS are included below
/// but flagged `isDisputed` so the UI can label them as such instead of
/// presenting them as agreed dates. Wording makes no regional or
/// official claim; Hijri dates follow Umm al-Qura plus the user's
/// `hijriOffset`, Jalali dates never move.
struct CalendarOccasion: Identifiable, Hashable {
    enum Kind: String, Hashable { case religious, calendar }
    enum CalendarKind: String, Hashable { case hijri, jalali }

    let id: String
    let title: String
    let detail: String
    /// Checkable citation, e.g. "صحیح مسلم، حدیث ۱۱۶۲". Nil for pure
    /// calendar entries (Nowruz) and for disputed entries.
    let source: String?
    let kind: Kind
    let calendar: CalendarKind
    /// 1...12 in `calendar`.
    let month: Int
    /// Inclusive day range in `month` (e.g. 11...13 for Tashreeq,
    /// 1...30 for Ramadan, odd nights are separate entries).
    let days: ClosedRange<Int>
    /// True for dates Android intentionally omits because sources
    /// disagree on the day (Mawlid, Isra and Mi'raj, 15 Sha'ban,
    /// Laylat al-Qadr's exact night). UI should show a note.
    let isDisputed: Bool

    init(id: String, title: String, detail: String, source: String?,
         kind: Kind, calendar: CalendarKind, month: Int,
         days: ClosedRange<Int>, isDisputed: Bool = false) {
        self.id = id; self.title = title; self.detail = detail
        self.source = source; self.kind = kind; self.calendar = calendar
        self.month = month; self.days = days; self.isDisputed = isDisputed
    }
}

enum CalendarOccasions {
    // Hijri month numbers: 1 Muharram, 2 Safar, 3 Rabi al-awwal,
    // 4 Rabi al-thani, 5 Jumada al-ula, 6 Jumada al-akhirah, 7 Rajab,
    // 8 Sha'ban, 9 Ramadan, 10 Shawwal, 11 Dhu al-Qa'dah, 12 Dhu al-Hijjah.
    static let all: [CalendarOccasion] = [
        // MARK: Jalali (Android: the only Jalali rule is Nowruz)
        CalendarOccasion(
            id: "nowruz", title: "نوروز، آغاز سال خورشیدی",
            detail: "نخستین روز سال هجری شمسی.", source: nil,
            kind: .calendar, calendar: .jalali, month: 1, days: 1...1),

        // MARK: Muharram
        CalendarOccasion(
            id: "hijri-new-year", title: "آغاز سال هجری قمری",
            detail: "نخستین روز ماه محرم، یکی از چهار ماه حرام.",
            source: "قرآن کریم، سوره توبه، آیه ۳۶",
            kind: .religious, calendar: .hijri, month: 1, days: 1...1),
        CalendarOccasion(
            id: "tasua", title: "تاسوعا",
            detail: "پیامبر ﷺ قصد کردند روز نهم محرم را همراه با عاشورا روزه بگیرند.",
            source: "صحیح مسلم، حدیث ۱۱۳۴",
            kind: .religious, calendar: .hijri, month: 1, days: 9...9),
        CalendarOccasion(
            id: "ashura", title: "عاشورا",
            detail: "امید است روزه این روز کفاره گناهان یک سال گذشته باشد.",
            source: "صحیح مسلم، حدیث ۱۱۶۲",
            kind: .religious, calendar: .hijri, month: 1, days: 10...10),

        // MARK: Disputed dates (not in Android; labelled in the UI)
        CalendarOccasion(
            id: "mawlid", title: "میلاد پیامبر ﷺ",
            detail: "سالروز میلاد پیامبر ﷺ؛ در تعیین روز دقیق آن میان منابع اختلاف است.",
            source: nil,
            kind: .religious, calendar: .hijri, month: 3, days: 12...12,
            isDisputed: true),
        CalendarOccasion(
            id: "isra-miraj", title: "اسراء و معراج",
            detail: "یاد سفر شبانه و معراج پیامبر ﷺ؛ در تعیین روز دقیق آن میان منابع اختلاف است.",
            source: nil,
            kind: .religious, calendar: .hijri, month: 7, days: 27...27,
            isDisputed: true),
        CalendarOccasion(
            id: "mid-shaban", title: "نیمه شعبان",
            detail: "شب نیمه شعبان؛ درباره فضیلت و اعمال خاص این شب میان منابع اختلاف است.",
            source: nil,
            kind: .religious, calendar: .hijri, month: 8, days: 15...15,
            isDisputed: true),

        // MARK: Ramadan and Laylat al-Qadr
        CalendarOccasion(
            id: "ramadan", title: "ماه رمضان",
            detail: "ماه روزه و ماه نزول قرآن.",
            source: "قرآن کریم، سوره بقره، آیه ۱۸۵",
            kind: .religious, calendar: .hijri, month: 9, days: 1...30),
        CalendarOccasion(
            id: "ramadan-start", title: "آغاز ماه رمضان",
            detail: "ماه روزه و ماه نزول قرآن.",
            source: "قرآن کریم، سوره بقره، آیه ۱۸۵",
            kind: .religious, calendar: .hijri, month: 9, days: 1...1),
        CalendarOccasion(
            id: "ramadan-last-ten", title: "آغاز دهه آخر رمضان",
            detail: "از غروب امروز دهه آخر رمضان آغاز می‌شود. شب قدر را در شب‌های فرد این دهه بجویید.",
            source: "صحیح بخاری، حدیث ۲۰۱۷",
            kind: .religious, calendar: .hijri, month: 9, days: 20...20),
        // Laylat al-Qadr is sought in the odd nights of the last ten;
        // no single night is agreed, hence `isDisputed`.
        CalendarOccasion(
            id: "laylat-al-qadr-21", title: "شب قدر (احتمالی)",
            detail: "شب بیست‌ویکم رمضان؛ شب قدر را در شب‌های فرد دهه آخر بجویید.",
            source: "صحیح بخاری، حدیث ۲۰۱۷",
            kind: .religious, calendar: .hijri, month: 9, days: 21...21,
            isDisputed: true),
        CalendarOccasion(
            id: "laylat-al-qadr-23", title: "شب قدر (احتمالی)",
            detail: "شب بیست‌وسوم رمضان؛ شب قدر را در شب‌های فرد دهه آخر بجویید.",
            source: "صحیح بخاری، حدیث ۲۰۱۷",
            kind: .religious, calendar: .hijri, month: 9, days: 23...23,
            isDisputed: true),
        CalendarOccasion(
            id: "laylat-al-qadr-25", title: "شب قدر (احتمالی)",
            detail: "شب بیست‌وپنجم رمضان؛ شب قدر را در شب‌های فرد دهه آخر بجویید.",
            source: "صحیح بخاری، حدیث ۲۰۱۷",
            kind: .religious, calendar: .hijri, month: 9, days: 25...25,
            isDisputed: true),
        CalendarOccasion(
            id: "laylat-al-qadr-27", title: "شب قدر (احتمالی)",
            detail: "شب بیست‌وهفتم رمضان؛ شب قدر را در شب‌های فرد دهه آخر بجویید.",
            source: "صحیح بخاری، حدیث ۲۰۱۷",
            kind: .religious, calendar: .hijri, month: 9, days: 27...27,
            isDisputed: true),
        CalendarOccasion(
            id: "laylat-al-qadr-29", title: "شب قدر (احتمالی)",
            detail: "شب بیست‌ونهم رمضان؛ شب قدر را در شب‌های فرد دهه آخر بجویید.",
            source: "صحیح بخاری، حدیث ۲۰۱۷",
            kind: .religious, calendar: .hijri, month: 9, days: 29...29,
            isDisputed: true),

        // MARK: Shawwal / Dhu al-Hijjah
        CalendarOccasion(
            id: "eid-al-fitr", title: "عید فطر",
            detail: "پایان ماه رمضان. روزه گرفتن در این روز نهی شده است.",
            source: "صحیح بخاری، حدیث ۱۹۹۰؛ صحیح مسلم، حدیث ۱۱۳۷",
            kind: .religious, calendar: .hijri, month: 10, days: 1...1),
        CalendarOccasion(
            id: "dhul-hijjah-ten", title: "آغاز دهه اول ذی‌الحجه",
            detail: "روزهایی که عمل نیک در آن‌ها نزد خداوند محبوب‌ترین است.",
            source: "صحیح بخاری، حدیث ۹۶۹",
            kind: .religious, calendar: .hijri, month: 12, days: 1...1),
        CalendarOccasion(
            id: "arafah", title: "روز عرفه",
            detail: "امید است روزه این روز کفاره گناهان سال گذشته و سال آینده باشد.",
            source: "صحیح مسلم، حدیث ۱۱۶۲",
            kind: .religious, calendar: .hijri, month: 12, days: 9...9),
        CalendarOccasion(
            id: "eid-al-adha", title: "عید قربان",
            detail: "روز قربانی. روزه گرفتن در این روز نهی شده است.",
            source: "صحیح بخاری، حدیث ۱۹۹۰؛ صحیح مسلم، حدیث ۱۱۳۷",
            kind: .religious, calendar: .hijri, month: 12, days: 10...10),
        CalendarOccasion(
            id: "tashreeq", title: "ایام تشریق",
            detail: "روزهای خوردن و نوشیدن و یاد خداوند.",
            source: "صحیح مسلم، حدیث ۱۱۴۱",
            kind: .religious, calendar: .hijri, month: 12, days: 11...13),
    ]

    /// Occasions on a Hijri month/day (1-based). The month-long
    /// `ramadan` entry is excluded here so a single day does not list
    /// both "ماه رمضان" and a day-specific entry; use
    /// `occasions(forHijriMonthDay:includeMonthLong:)` to keep it.
    static func occasions(forHijriMonthDay month: Int, _ day: Int) -> [CalendarOccasion] {
        occasions(forHijriMonthDay: month, day, includeMonthLong: false)
    }

    static func occasions(forHijriMonthDay month: Int, _ day: Int,
                          includeMonthLong: Bool) -> [CalendarOccasion] {
        all.filter {
            $0.calendar == .hijri && $0.month == month && $0.days.contains(day)
                && (includeMonthLong || $0.days.count < 28)
        }
    }

    static func occasions(forJalaliMonthDay month: Int, _ day: Int) -> [CalendarOccasion] {
        all.filter { $0.calendar == .jalali && $0.month == month && $0.days.contains(day) }
    }

    /// Occasions for a Gregorian date. `hijriOffset` shifts only the
    /// Hijri side (local moon sighting), matching Android and the
    /// existing calendar screen; Jalali occasions never move.
    static func occasions(on date: Date, hijriOffset: Int = 0) -> [CalendarOccasion] {
        let hijriDate = Calendar.current.date(byAdding: .day, value: hijriOffset, to: date) ?? date
        let hijri = Calendar(identifier: .islamicUmalQura)
            .dateComponents([.month, .day], from: hijriDate)
        let jalali = Calendar(identifier: .persian)
            .dateComponents([.month, .day], from: date)
        var result: [CalendarOccasion] = []
        if let month = hijri.month, let day = hijri.day {
            result += occasions(forHijriMonthDay: month, day)
        }
        if let month = jalali.month, let day = jalali.day {
            result += occasions(forJalaliMonthDay: month, day)
        }
        return result
    }

    /// Whether a date carries any occasion (for calendar dots).
    static func hasOccasion(on date: Date, hijriOffset: Int = 0) -> Bool {
        !occasions(on: date, hijriOffset: hijriOffset).isEmpty
    }

    /// Occasions falling inside a list of dates (e.g. the visible
    /// Jalali month), each paired with the first date it falls on,
    /// in date order. Multi-day occasions appear once.
    static func occasions(in dates: [Date], hijriOffset: Int = 0)
        -> [(date: Date, occasion: CalendarOccasion)] {
        var seen: Set<String> = []
        var result: [(date: Date, occasion: CalendarOccasion)] = []
        for date in dates.sorted() {
            for occasion in occasions(on: date, hijriOffset: hijriOffset)
            where !seen.contains(occasion.id) {
                seen.insert(occasion.id)
                result.append((date: date, occasion: occasion))
            }
        }
        return result
    }
}
