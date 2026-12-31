import Foundation
struct Category: Codable, Identifiable, Hashable { let id:String; let title:String; let description:String; let icon:String; let count:Int }
struct DhikrItem: Codable, Identifiable, Hashable { let id:Int; let arabic:String; let translation:String; let target:Int; let source:String }
struct Ayah: Codable, Hashable { let text:String; let translation:String; let reference:String }
struct AdhkarBundle: Codable { let categories:[Category]; let ayat:[Ayah]; let adhkar:[String:[DhikrItem]] }
struct ChecklistEntry: Identifiable { let id:String; let title:String }
let dailyChecklist: [ChecklistEntry] = [
 .init(id:"salah_fajr",title:"نماز صبح"),.init(id:"salah_dhuhr",title:"نماز ظهر"),
 .init(id:"salah_asr",title:"نماز عصر"),.init(id:"salah_maghrib",title:"نماز مغرب"),
 .init(id:"salah_isha",title:"نماز عشاء"),.init(id:"rawatib_fajr",title:"سنت قبل از نماز صبح"),
 .init(id:"rawatib_dhuhr_before",title:"سنت قبل از نماز ظهر"),.init(id:"rawatib_dhuhr_after",title:"سنت بعد از نماز ظهر"),
 .init(id:"rawatib_maghrib",title:"سنت بعد از نماز مغرب"),.init(id:"rawatib_isha",title:"سنت بعد از نماز عشاء"),
 .init(id:"morning_adhkar",title:"اذکار صبحگاه"),.init(id:"quran",title:"تلاوت قرآن"),
 .init(id:"duha",title:"نماز ضحی"),.init(id:"charity",title:"صدقه"),
 .init(id:"istighfar",title:"استغفار"),.init(id:"salawat",title:"صلوات بر پیامبر (ص)"),
 .init(id:"evening_adhkar",title:"اذکار شامگاه"),.init(id:"witr_tahajjud",title:"نماز وتر و تهجد"),
 .init(id:"sleep_adhkar",title:"اذکار خواب")]
struct TasbihSession: Codable, Identifiable { var id=UUID(); let dhikr:String; let count:Int; let date:Date }
struct PrayerPlace: Codable, Identifiable, Hashable {
 var id=UUID(); var name:String=""; var latitude:Double=0; var longitude:Double=0
 var timeZoneID:String="Asia/Tehran"; var method:String="MUSLIM_WORLD_LEAGUE"; var hanafi:Bool=false
 var offsets:[Int]=[0,0,0,0,0,0]
 var isValid:Bool { !name.isEmpty && latitude != 0 && longitude != 0 }
}
let prayerMethods: [(String,String)] = [
 ("MUSLIM_WORLD_LEAGUE","رابطة العالم الاسلامی"),("KARACHI","دانشگاه علوم اسلامی کراچی"),
 ("EGYPTIAN","سازمان نقشه‌برداری مصر"),("KUWAIT","وزارت اوقاف کویت"),
 ("UMM_AL_QURA","ام‌القری، مکه"),("NORTH_AMERICA","آمریکای شمالی (ISNA)"),
 ("QATAR","قطر"),("DUBAI","دبی (مدل محاسباتی Adhan)"),("SINGAPORE","سنگاپور"),
 ("MOON_SIGHTING_COMMITTEE","کمیته رؤیت هلال")]
let prayerNames = ["صبح","طلوع","ظهر","عصر","مغرب","عشاء"]
extension Int { var fa:String { String(self).map{ "۰۱۲۳۴۵۶۷۸۹".dropFirst(Int(String($0)) ?? 0).first.map(String.init) ?? String($0) }.joined() } }
func faNum(_ s:String)->String{ s.map{ c in c.isNumber ? String("۰۱۲۳۴۵۶۷۸۹".dropFirst(Int(String(c)) ?? 0).first ?? c) : String(c)}.joined() }
