import Foundation; import UserNotifications
enum Notify {
 static func request(){ UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge]){_,_ in} }
 static func schedule(id:String,title:String,body:String,hour:Int,minute:Int,weekday:Int?=nil){
  let c=UNMutableNotificationContent(); c.title=title; c.body=body; c.sound=.default
  var dc=DateComponents(); dc.hour=hour; dc.minute=minute; dc.weekday=weekday
  let t=UNCalendarNotificationTrigger(dateMatching:dc,repeats:true)
  UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:id,content:c,trigger:t)) }
 static func schedulePrayer(name:String,date:Date){
  guard date>Date() else{return}
  let c=UNMutableNotificationContent(); c.title="وقت نماز \(name)"; c.body="حي على الصلاة"; c.sound=.default
  let t=UNTimeIntervalNotificationTrigger(timeInterval:date.timeIntervalSinceNow,repeats:false)
  UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:"prayer-\(name)-\(Int(date.timeIntervalSince1970))",content:c,trigger:t)) }
 static func cancel(prefix:String){ UNUserNotificationCenter.current().getPendingNotificationRequests{ reqs in
  UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:reqs.map(\.identifier).filter{$0.hasPrefix(prefix)}) } }
}
