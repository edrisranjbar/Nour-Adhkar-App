import SwiftUI
@main struct NourAdhkarApp: App {
 @StateObject var store=AppStore()
 init(){ Notify.installDelegate() }
 var body:some Scene{ WindowGroup{ RootView().environmentObject(store)
  // Live language switch: locale + layout direction follow store.language
  // (fa/ar/ur/ckb/dari are RTL, en is LTR) with no restart needed.
  .environment(\.layoutDirection,L10n.layoutDirection(store.language))
  .environment(\.locale,L10n.locale(store.language))
  .preferredColorScheme(store.darkMode ? .dark : .light) } }
}
struct RootView: View {
 @EnvironmentObject var store:AppStore; @State var tab=0
 var body:some View{
  TabView(selection:$tab){
   NavigationStack{ HomeView(selectedTab:$tab) }.tabItem{ Label(L10n.t("tab.home",language:store.language),systemImage:"house") }.tag(0)
   NavigationStack{ QuranView() }.tabItem{ Label(L10n.t("tab.quran",language:store.language),systemImage:"book") }.tag(1)
   NavigationStack{ TasbihView() }.tabItem{ Label(L10n.t("tab.tasbih",language:store.language),systemImage:"circle.dotted") }.tag(2)
   NavigationStack{ ChecklistView() }.tabItem{ Label(L10n.t("tab.checklist",language:store.language),systemImage:"checklist") }.tag(3)
   NavigationStack{ SettingsView() }.tabItem{ Label(L10n.t("tab.settings",language:store.language),systemImage:"gearshape") }.tag(4)
  }
  .tint(Nour.accent)
  .onAppear{ WidgetBridge.adoptWidgetTasbihCount(store:store); WidgetBridge.syncAll(store:store) }
  .onOpenURL{ url in switch url.host { case "quran": tab=1; case "tasbih": tab=2; case "checklist": tab=3; case "settings": tab=4; default: tab=0 } }
  .fullScreenCover(isPresented:Binding(get:{!store.onboarded},set:{_ in})){ OnboardingView() }
 }
}
struct OnboardingView: View { @EnvironmentObject var store:AppStore
 var body:some View{ VStack(spacing:20){ Spacer()
  Image(systemName:"moon.stars.fill").font(.system(size:64)).foregroundStyle(Nour.accent)
  Text(L10n.t("app.name",language:store.language)).font(.largeTitle.bold())
  Text(L10n.t("app.tagline",language:store.language)).multilineTextAlignment(.center)
  Button{ store.onboarded=true } label:{ Text(L10n.t("onboarding.start",language:store.language)) }.buttonStyle(.borderedProminent).tint(Nour.accent)
  Spacer() }.padding(32).background(Nour.lightBG) } }
