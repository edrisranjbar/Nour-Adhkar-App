import SwiftUI
@main struct NourAdhkarApp: App {
 @StateObject var store=AppStore()
 var body:some Scene{ WindowGroup{ RootView().environmentObject(store)
  .environment(\.layoutDirection,.rightToLeft)
  .environment(\.locale,Locale(identifier:"fa_IR"))
  .preferredColorScheme(store.darkMode ? .dark : .light) } }
}
struct RootView: View {
 @EnvironmentObject var store:AppStore; @State var tab=0
 var body:some View{
  TabView(selection:$tab){
   NavigationStack{ HomeView(selectedTab:$tab) }.tabItem{ Label("خانه",systemImage:"house") }.tag(0)
   NavigationStack{ QuranView() }.tabItem{ Label("قرآن",systemImage:"book") }.tag(1)
   NavigationStack{ TasbihView() }.tabItem{ Label("تسبیح",systemImage:"circle.dotted") }.tag(2)
   NavigationStack{ ChecklistView() }.tabItem{ Label("چک‌لیست",systemImage:"checklist") }.tag(3)
   NavigationStack{ SettingsView() }.tabItem{ Label("تنظیمات",systemImage:"gearshape") }.tag(4)
  }
  .tint(Nour.accent)
  .fullScreenCover(isPresented:Binding(get:{!store.onboarded},set:{_ in})){ OnboardingView() }
 }
}
struct OnboardingView: View { @EnvironmentObject var store:AppStore
 var body:some View{ VStack(spacing:20){ Spacer()
  Image(systemName:"moon.stars.fill").font(.system(size:64)).foregroundStyle(Nour.accent)
  Text("اذکار نور").font(.largeTitle.bold())
  Text("همراهی آرام و آفلاین برای اذکار روزانه، دعاها، تسبیح و مداومت در اعمال").multilineTextAlignment(.center)
  Button("شروع"){ store.onboarded=true }.buttonStyle(.borderedProminent).tint(Nour.accent)
  Spacer() }.padding(32).background(Nour.lightBG) } }
