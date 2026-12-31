import SwiftUI
enum Nour {
 static let accent = Color(red:0x3A/255,green:0x69/255,blue:0x31/255)
 static let sage = Color(red:0xDC/255,green:0xE6/255,blue:0xD5/255)
 static let lightBG = Color(red:0xF7/255,green:0xFA/255,blue:0xF3/255)
 static let darkBG = Color(red:0x11/255,green:0x13/255,blue:0x11/255)
 static let darkCard = Color(red:0x1A/255,green:0x1D/255,blue:0x1B/255)
 static let primaryContainer = Color(red:0xE8/255,green:0xF0/255,blue:0xE1/255)
}
struct NourCard: ViewModifier { @Environment(\.colorScheme) var scheme
 func body(content:Content)->some View{ content.padding(16)
  .background(scheme == .dark ? Nour.darkCard : .white)
  .clipShape(RoundedRectangle(cornerRadius:20))
  .overlay(RoundedRectangle(cornerRadius:20).stroke(Nour.sage.opacity(scheme == .dark ? 0.25 : 1))) } }
extension View { func nourCard()->some View{ modifier(NourCard()) } }
