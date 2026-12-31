import Foundation; import SwiftUI
@MainActor final class AppStore: ObservableObject {
 @Published var bundle: AdhkarBundle
 @Published var darkMode=false { didSet{save()} }
 @Published var fontScale:Double=1 { didSet{save()} }
 @Published var vibration=true { didSet{save()} }
 @Published var sound=true { didSet{save()} }
 @Published var notifications=false { didSet{save(); rescheduleReminders()} }
 @Published var morningTime="06:00" { didSet{save(); rescheduleReminders()} }
 @Published var eveningTime="18:00" { didSet{save(); rescheduleReminders()} }
 @Published var kahfFriday=false { didSet{save(); rescheduleReminders()} }
 @Published var onboarded=false { didSet{save()} }
 @Published var hijriOffset=0 { didSet{save()} }
 @Published var language="fa" { didSet{save()} }
 @Published var places:[PrayerPlace]=[PrayerPlace()] { didSet{save()} }
 @Published var activePlaceID:UUID? { didSet{save()} }
 @Published var adhanEnabled:Set<String>=[] { didSet{save(); reschedulePrayers()} }
 @Published var postPrayerReminder=false { didSet{save()} }
 @Published var counts:[String:Int]=[:] { didSet{save()} } // yyyy-MM-dd|cat:id
 @Published var favorites:Set<String>=[] { didSet{save()} }
 @Published var checklist:[String:Set<String>]=[:]{ didSet{save()} } // date -> ids
 @Published var personalTasks:[String]=[] { didSet{save()} }
 @Published var tasbihDhikr="سُبْحَانَ اللَّهِ" { didSet{save()} }
 @Published var tasbihCount=0 { didSet{save()} }
 @Published var customDhikrs:[String]=[] { didSet{save()} }
 @Published var tasbihHistory:[TasbihSession]=[] { didSet{save()} }
 @Published var qazaTotal=0 { didSet{save()} }
 @Published var qazaDone=0 { didSet{save()} }
 @Published var activityDays:Set<String>=[] { didSet{save()} }
 private var loading=true
 init(){
  if let url=Bundle.main.url(forResource:"adhkar",withExtension:"json"),
     let data=try? Data(contentsOf:url), let b=try? JSONDecoder().decode(AdhkarBundle.self,from:data) { bundle=b }
  else { bundle=AdhkarBundle(categories:[],ayat:[],adhkar:[:]) }
  load(); loading=false
  NotificationCenter.default.addObserver(forName:.nourStoreDidImport,object:nil,queue:.main){ [weak self] _ in Task{ @MainActor in self?.load() } }
 }
 var place:PrayerPlace { get{ places.first{$0.id==activePlaceID} ?? places.first ?? PrayerPlace() }
  set{ if let i=places.firstIndex(where:{$0.id==newValue.id}){places[i]=newValue}else{places=[newValue]}; activePlaceID=newValue.id; reschedulePrayers() } }
 func items(_ cat:String)->[DhikrItem]{ bundle.adhkar[cat] ?? [] }
 static func dayKey(_ d:Date=Date())->String{ let f=DateFormatter(); f.dateFormat="yyyy-MM-dd"; f.locale=Locale(identifier:"en_US_POSIX"); return f.string(from:d) }
 func count(cat:String,id:Int)->Int{ counts["\(Self.dayKey())|\(cat):\(id)"] ?? 0 }
 func increment(cat:String,item:DhikrItem){ let k="\(Self.dayKey())|\(cat):\(item.id)"; counts[k]=min(item.target,(counts[k] ?? 0)+1); markActivity(); haptic() }
 func decrement(cat:String,item:DhikrItem){ let k="\(Self.dayKey())|\(cat):\(item.id)"; counts[k]=max(0,(counts[k] ?? 0)-1) }
 func reset(cat:String){ for item in items(cat){ counts["\(Self.dayKey())|\(cat):\(item.id)"]=0 } }
 func progress(cat:String)->Double{ let it=items(cat); guard !it.isEmpty else{return 0}
  return Double(it.filter{count(cat:cat,id:$0.id)>=$0.target}.count)/Double(it.count) }
 func toggleFavorite(cat:String,id:Int){ let k="\(cat):\(id)"; if favorites.contains(k){favorites.remove(k)}else{favorites.insert(k)} }
 func isFavorite(cat:String,id:Int)->Bool{ favorites.contains("\(cat):\(id)") }
 var todayChecklist:Set<String>{ checklist[Self.dayKey()] ?? [] }
 func toggleChecklist(_ id:String){ var s=todayChecklist; if s.contains(id){s.remove(id)}else{s.insert(id); markActivity()}; checklist[Self.dayKey()]=s; haptic() }
 func markActivity(){ activityDays.insert(Self.dayKey()) }
 var streak:Int{ var n=0; var d=Date(); while activityDays.contains(Self.dayKey(d)){ n+=1; d=d.addingTimeInterval(-86400) }; return n }
 func prayerTimes(_ date:Date=Date())->[Date?]{ PrayerCalculator.times(place:place,date:date) }
 func nextPrayer()->(name:String,date:Date)?{
  let now=Date(); let today=prayerTimes(now)
  for i in [0,2,3,4,5] { if let t=today[i], t>now { return (prayerNames[i],t) } }
  if let t=prayerTimes(now.addingTimeInterval(86400))[0] { return ("صبح فردا",t) }; return nil }
 func haptic(){ if vibration { UIImpactFeedbackGenerator(style:.light).impactOccurred() } }
 func rescheduleReminders(){ guard !loading else{return}; Notify.cancel(prefix:"reminder-")
  guard notifications else{return}; Notify.request()
  let m=morningTime.split(separator:":").compactMap{Int($0)}; let e=eveningTime.split(separator:":").compactMap{Int($0)}
  if m.count==2{Notify.schedule(id:"reminder-morning",title:"اذکار صبحگاه",body:"روز خود را با یاد خدا آغاز کنید",hour:m[0],minute:m[1])}
  if e.count==2{Notify.schedule(id:"reminder-evening",title:"اذکار شامگاه",body:"پایان روز را با یاد پروردگار به آرامش برسانید",hour:e[0],minute:e[1])}
  if kahfFriday{Notify.schedule(id:"reminder-kahf",title:"سوره کهف",body:"یادآوری تلاوت سوره کهف در جمعه",hour:9,minute:0,weekday:6)} }
 func reschedulePrayers(){ guard !loading, place.isValid else{return}; Notify.cancel(prefix:"prayer-")
  for day in 0..<7 { let times=prayerTimes(Date().addingTimeInterval(Double(day)*86400))
   for i in [0,2,3,4,5] where adhanEnabled.contains(prayerNames[i]) { if let t=times[i]{Notify.schedulePrayer(name:prayerNames[i],date:t)} } } }
 // persistence
 private struct Saved:Codable{ var darkMode:Bool; var fontScale:Double; var vibration:Bool; var sound:Bool
  var notifications:Bool; var morningTime:String; var eveningTime:String; var kahfFriday:Bool; var onboarded:Bool
  var hijriOffset:Int; var language:String; var places:[PrayerPlace]; var activePlaceID:UUID?
  var adhanEnabled:Set<String>; var postPrayerReminder:Bool; var counts:[String:Int]; var favorites:Set<String>
  var checklist:[String:Set<String>]; var personalTasks:[String]; var tasbihDhikr:String; var tasbihCount:Int
  var customDhikrs:[String]; var tasbihHistory:[TasbihSession]; var qazaTotal:Int; var qazaDone:Int; var activityDays:Set<String> }
 func save(){ guard !loading else{return}
  let s=Saved(darkMode:darkMode,fontScale:fontScale,vibration:vibration,sound:sound,notifications:notifications,
   morningTime:morningTime,eveningTime:eveningTime,kahfFriday:kahfFriday,onboarded:onboarded,hijriOffset:hijriOffset,
   language:language,places:places,activePlaceID:activePlaceID,adhanEnabled:adhanEnabled,postPrayerReminder:postPrayerReminder,
   counts:counts,favorites:favorites,checklist:checklist,personalTasks:personalTasks,tasbihDhikr:tasbihDhikr,
   tasbihCount:tasbihCount,customDhikrs:customDhikrs,tasbihHistory:tasbihHistory,qazaTotal:qazaTotal,qazaDone:qazaDone,activityDays:activityDays)
  if let d=try? JSONEncoder().encode(s){ UserDefaults.standard.set(d,forKey:"nour-store-v1") }; WidgetBridge.syncAll(store:self) }
 func load(){ guard let d=UserDefaults.standard.data(forKey:"nour-store-v1"),
   let s=try? JSONDecoder().decode(Saved.self,from:d) else{return}
  darkMode=s.darkMode; fontScale=s.fontScale; vibration=s.vibration; sound=s.sound; notifications=s.notifications
  morningTime=s.morningTime; eveningTime=s.eveningTime; kahfFriday=s.kahfFriday; onboarded=s.onboarded
  hijriOffset=s.hijriOffset; language=s.language; places=s.places; activePlaceID=s.activePlaceID
  adhanEnabled=s.adhanEnabled; postPrayerReminder=s.postPrayerReminder; counts=s.counts; favorites=s.favorites
  checklist=s.checklist; personalTasks=s.personalTasks; tasbihDhikr=s.tasbihDhikr; tasbihCount=s.tasbihCount
  customDhikrs=s.customDhikrs; tasbihHistory=s.tasbihHistory; qazaTotal=s.qazaTotal; qazaDone=s.qazaDone; activityDays=s.activityDays }
}
