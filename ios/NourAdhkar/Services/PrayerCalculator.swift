import Foundation
// Solar prayer calculation mirroring Android Adhan presets (angles in degrees).
struct PrayerCalculator {
 static func params(_ method:String)->(fajr:Double,isha:Double,ishaMinutes:Int?) {
  switch method {
  case "KARACHI": return (18,18,nil); case "EGYPTIAN": return (19.5,17.5,nil)
  case "KUWAIT": return (18,17.5,nil); case "UMM_AL_QURA": return (18.5,0,90)
  case "NORTH_AMERICA": return (15,15,nil); case "QATAR": return (18,0,90)
  case "DUBAI": return (18.2,18.2,nil); case "SINGAPORE": return (20,18,nil)
  default: return (18,17,nil) } } // MWL + Moonsighting approximation
 static func times(place:PrayerPlace, date:Date)->[Date?] {
  guard place.isValid else { return Array(repeating:nil,count:6) }
  let tz = TimeZone(identifier:place.timeZoneID) ?? .current
  var cal = Calendar(identifier:.gregorian); cal.timeZone = tz
  let start = cal.startOfDay(for:date)
  let jd = julianDay(start) - place.longitude/(15*24)
  let sun = sunPosition(jd)
  let noon = fixHour(12 - sun.equation - place.longitude/15 + Double(tz.secondsFromGMT(for:date))/3600)
  func angleTime(_ angle:Double, morning:Bool)->Double? {
   let cosH = (-sin(rad(angle)) - sin(rad(sun.declination))*sin(rad(place.latitude))) /
              (cos(rad(sun.declination))*cos(rad(place.latitude)))
   guard cosH >= -1 && cosH <= 1 else { return nil }
   let h = deg(acos(cosH))/15; return morning ? noon-h : noon+h }
  let p = params(place.method)
  let fajr = angleTime(p.fajr,morning:true)
  let sunrise = angleTime(0.833,morning:true)
  let sunset = angleTime(0.833,morning:false)
  let shadow = place.hanafi ? 2.0 : 1.0
  let asrAngle = -deg(atan(1/(shadow + tan(rad(abs(place.latitude-sun.declination))))))
  let asr = angleTime(asrAngle,morning:false)
  var isha: Double? = p.ishaMinutes != nil ? sunset.map{$0+Double(p.ishaMinutes!)/60} : angleTime(p.isha,morning:false)
  if isha == nil { isha = sunset }
  let hours:[Double?] = [fajr,sunrise,noon,asr,sunset,isha]
  return hours.enumerated().map { i,h in h.map{ start.addingTimeInterval($0*3600 + Double(place.offsets.indices.contains(i) ? place.offsets[i] : 0)*60) } }
 }
 static func rad(_ d:Double)->Double{ d * .pi/180 }; static func deg(_ r:Double)->Double{ r * 180 / .pi }
 static func fixHour(_ h:Double)->Double{ var x=h.truncatingRemainder(dividingBy:24); if x<0{x+=24}; return x }
 static func julianDay(_ date:Date)->Double{ date.timeIntervalSince1970/86400 + 2440587.5 }
 static func sunPosition(_ jd:Double)->(declination:Double,equation:Double){
  let d = jd - 2451545.0
  let g = rad(fixAngle(357.529 + 0.98560028*d)); let q = fixAngle(280.459 + 0.98564736*d)
  let l = rad(fixAngle(q + 1.915*sin(g) + 0.020*sin(2*g)))
  let e = rad(23.439 - 0.00000036*d)
  let ra = fixHour(deg(atan2(cos(e)*sin(l),cos(l)))/15)
  return (deg(asin(sin(e)*sin(l))), q/15 - ra) }
 static func fixAngle(_ a:Double)->Double{ var x=a.truncatingRemainder(dividingBy:360); if x<0{x+=360}; return x }
 static func qibla(lat:Double,lon:Double)->Double{
  let kaabaLat=21.4225, kaabaLon=39.8262
  let dLon=rad(kaabaLon-lon)
  let y=sin(dLon); let x=cos(rad(lat))*tan(rad(kaabaLat))-sin(rad(lat))*cos(dLon)
  var b=deg(atan2(y,x)); if b<0{b+=360}; return b }
}
