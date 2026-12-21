import SwiftUI
import SygnalistCore
#if os(iOS)
import WidgetKit
#endif

@main struct SygnalistApp: App {
    @StateObject private var store = SygnalistApp.start()
    var body: some Scene { WindowGroup { Root().environmentObject(store).preferredColorScheme(.dark) } }

    /// Where the Mac is: what he typed, or what was put in the app before it was signed. Never in the code.
    static let setting = "mac"
    static var address: String {
        let typed = UserDefaults.standard.string(forKey: setting) ?? ""
        return typed.isEmpty ? Bundle.main.object(forInfoDictionaryKey: "MacAddress") as? String ?? "" : typed
    }

    @MainActor private static func start() -> Store {
        let files = FileManager.default
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "fixture"), let wire = FixtureWire(name) {
            // A fresh phone each time, unless the test wants to see what survives.
            let folder = files.temporaryDirectory.appendingPathComponent("made-up")
            if !UserDefaults.standard.bool(forKey: "keep") { try? files.removeItem(at: folder) }
            return Store(mac: Mac(address: "https://mac.example/jobs", wire: wire), folder: folder, pictures: nil, frozen: true)
        }
        #endif
        let home = files.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Sygnalist")
        return Store(mac: Mac(address: address), folder: home, pictures: files.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("pictures"))
    }
}

struct Root: View {
    @EnvironmentObject private var store: Store
    @Environment(\.scenePhase) private var phase
    var body: some View {
        ZStack {
            Look.night.ignoresSafeArea()
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "widget") { WidgetWall() } else if store.hasAddress { Main() } else { FirstRun() }
            #else
            if store.hasAddress { Main() } else { FirstRun() }
            #endif
            WoodFrame()
        }
        .onOpenURL { if let p = Place($0) { store.go(p) } }
        .task(id: phase == .active && store.hasAddress) { if phase == .active, store.hasAddress { await store.watch() } }
        .onChange(of: phase) { if $0 == .background { Finish.run(store); Finish.tellWidgets() } else if $0 == .active { store.moved(to: SygnalistApp.address) } }
    }
}

/// Left the app with a tap still in its ten seconds: iOS gives it a little longer to send. If that isn't enough it goes next time.
@MainActor enum Finish {
    #if os(iOS)
    private static var id = UIBackgroundTaskIdentifier.invalid
    private static func end() { if id != .invalid { UIApplication.shared.endBackgroundTask(id); id = .invalid } }
    #endif
    /// The widget shows what he just did as soon as he leaves.
    static func tellWidgets() {
        #if os(iOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
    static func run(_ store: Store) {
        #if os(iOS)
        guard !store.waiting.isEmpty, id == .invalid else { return }
        id = UIApplication.shared.beginBackgroundTask { MainActor.assumeIsolated { end() } }
        store.poke()
        Task { for _ in 0..<100 where !store.waiting.isEmpty { try? await Task.sleep(nanoseconds: 200_000_000) }; end() }
        #endif
    }
}

struct Main: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        NavigationStack(path: $store.path) {
            Home().bare().navigationDestination(for: String.self) { CompanyScreen(key: $0).bare() }
        }
        .sheet(item: $store.tray) { TrayView(tray: $0).environmentObject(store) }
    }
}

private extension View {
    /// No bar of Apple's on top: the app has its own. The swipe back from the edge stays.
    @ViewBuilder func bare() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .navigationBar).background(SwipeBack())
        #else
        self
        #endif
    }
}

#if os(iOS)
/// iOS turns the edge swipe off when the bar is hidden. This turns it back on.
struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Finder { Finder() }
    func updateUIViewController(_ c: Finder, context: Context) {}
    final class Finder: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = self
            navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { (navigationController?.viewControllers.count ?? 0) > 1 }
    }
}
#endif

/// The two places: Today and Pipeline. A swipe goes between them.
struct Home: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        let s = store.shown, clear = store.tab == 0 && s?.today(now: store.now).isClear == true && store.landed.isEmpty && store.news.isEmpty
        GeometryReader { g in
            ZStack(alignment: .top) {
                Forest(time: s?.timeOfDay ?? .night, dark: clear || s == nil ? .clear : .list)
                if let n = s?.interview(now: store.now), store.tab == 0, Words.days(from: store.now, to: n.at) > 0 {
                    Sign(text: Words.countdown(to: n.at, now: store.now)).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 88).padding(.top, 8)
                }
                VStack(spacing: 0) {
                    Strip().padding(.horizontal, 20).padding(.top, 10)
                    #if TESTBUILD && os(iOS)
                    TestAlert().padding(.horizontal, 20).padding(.top, 26)
                    #endif
                    pages.padding(.top, 26)
                    Tabs().padding(.horizontal, 20).padding(.top, 4).padding(.bottom, max(14, g.safeAreaInsets.bottom * 0.5 + 6))
                }
                .ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .ignoresSafeArea(.keyboard)
    }

    @ViewBuilder private var pages: some View {
        if let s = store.shown {
            let t = TabView(selection: $store.tab) {
                Page { if s.today(now: store.now).isClear, store.landed.isEmpty { Clear(state: s) } else { TodayList(state: s) } }.tag(0)
                Page { PipelineList(state: s) }.tag(1)
            }
            #if os(iOS)
            t.tabViewStyle(.page(indexDisplayMode: .never))
            #else
            t
            #endif
        } else { Spacer() }
    }
}

/// A list that fades out at both ends instead of being cut.
struct Page<Content: View>: View {
    @ViewBuilder var content: Content
    @EnvironmentObject private var store: Store
    var body: some View {
        ScrollView { content.padding(.horizontal, 20).padding(.top, 10) }
            .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
            .refreshable { await store.read() }
            .mask(VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 8)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 14)
            })
    }
}

struct Clear: View {
    var state: MacState
    @EnvironmentObject private var store: Store
    var body: some View {
        let t = state.today(now: store.now)
        VStack(spacing: 28) {
            NewsList()
            Text("You're clear.").font(.rf(34, .heavy)).foregroundColor(Look.cream).padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 12).background(KeyFace(fill: Look.plate, lip: 4))
            Button { Buzz.key(); withAnimation(UIStill.on ? nil : Look.arrive) { store.tab = 1 } } label: { HStack(spacing: 6) { Text("\(t.applied) applied, \(t.confirmed) confirmed"); IconView(.next, size: 16) } }.buttonStyle(KeyStyle(kind: .plate))
        }
        .frame(maxWidth: .infinity).padding(.top, 18)
    }
}

struct Sign: View {
    var text: String
    var body: some View {
        PixelArt(pixels: Art.post, scale: 2)
            .overlay(alignment: .topLeading) { Flap(text: text).frame(width: 96).padding(.leading, 24).padding(.top, 24) }
            .accessibilityElement(children: .ignore).accessibilityLabel("Interview in " + Words.spoken(text))
    }
}

struct Strip: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        HStack(spacing: 8) {
            if let s = store.shown {
                HStack(spacing: 5) {
                    PixelArt(pixels: Art.sky(s.weather.kind ?? "cloud", dark: s.timeOfDay == .night || s.timeOfDay == .dusk), scale: 2)
                    if let t = s.weather.tempC { Text("\(Int(t.rounded()))°").font(.rf(15, .bold)).foregroundColor(Look.cream) }
                }
                .padding(.horizontal, 9).padding(.bottom, 2).frame(minHeight: 44).background(KeyFace(fill: Look.plate, lip: 4))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)      // it hangs beside the sign, which is a picture
                .accessibilityElement(children: .ignore).accessibilityLabel([s.weather.kind, s.weather.tempC.map { "\(Int($0.rounded())) degrees" }].compactMap { $0 }.joined(separator: ", "))
            }
            Spacer()
            if store.offline { Unreachable() }
            Button { Buzz.key(); store.path.append("~settings") } label: { IconView(.cog) }.buttonStyle(KeyStyle(kind: .plate, square: true))
                .accessibilityLabel("Settings").accessibilityIdentifier("settings")
        }
        .frame(minHeight: 44)
    }
}

struct Unreachable: View {
    @EnvironmentObject private var store: Store
    var body: some View { Button { Buzz.key(); store.load() } label: { Text("Can't reach Mac").font(.rf(14, .bold)) }.buttonStyle(KeyStyle(kind: .plate)).accessibilityHint("Tries again").accessibilityIdentifier("offline") }
}

struct Tabs: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        HStack(spacing: 0) { tab(0, "Today", .today); tab(1, "Pipeline", .path) }
            .padding(.horizontal, 4).padding(.bottom, 2).frame(minHeight: 58).background(KeyFace(fill: Look.plate, lip: 4))
    }
    private func tab(_ i: Int, _ name: String, _ icon: Icon) -> some View {
        let on = store.tab == i
        return Button { Buzz.turn(); withAnimation(UIStill.on ? nil : Look.arrive) { store.tab = i } } label: {
            VStack(spacing: 2) { IconView(icon); Text(name).font(.rf(13, .bold)).lineLimit(1).minimumScaleFactor(0.6) }
                .foregroundColor(on ? Look.cream : Look.lilac).frame(maxWidth: .infinity, minHeight: 50).contentShape(Rectangle())
                .overlay(alignment: .top) { if on { Circle().fill(Look.gold).frame(width: 9, height: 9).offset(x: 18, y: 3) } }
        }
        .buttonStyle(RowStyle()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("tab-" + name)
    }
}

struct CompanyScreen: View {
    var key: String
    @EnvironmentObject private var store: Store
    /// The page under this one.
    private var from: String {
        if let i = store.path.firstIndex(of: key), i > 0, store.path[i - 1] == "~settings" { return "Settings" }
        if let i = store.path.firstIndex(of: key), i > 0, let a = store.shown?.agencies.first(where: { $0.key == store.path[i - 1] }) { return a.name }
        return store.tab == 1 ? "Pipeline" : "Today"
    }
    var body: some View {
        let s = store.shown
        ZStack(alignment: .top) {
            Forest(time: s?.timeOfDay ?? .night, dark: .page)
            VStack(spacing: 0) {
                HStack {
                    Button { Buzz.key(); if !store.path.isEmpty { store.path.removeLast() } } label: { HStack(spacing: 4) { IconView(.back, size: 16); Text(from).lineLimit(1) } }
                        .buttonStyle(KeyStyle(kind: .plate)).accessibilityLabel("Back to " + from).accessibilityIdentifier("back")
                    Spacer()
                    if store.offline { Unreachable() }
                }
                .padding(.horizontal, 20).padding(.top, 10)
                Page { if key == "~settings", let s { SettingsPage(state: s) } else if key == "~done", let s { DoneLog(state: s) } else if let a = s?.agencies.first(where: { $0.key == key }) { AgencyPage(agency: a) } else if let c = s?.company(key, at: store.now) { CompanyPage(company: c) } }.padding(.top, 6)
            }
        }
    }
}

/// Asked once, when the app doesn't know where the Mac is.
struct FirstRun: View {
    @EnvironmentObject private var store: Store
    @State private var text = ""
    @State private var wrong = false
    var body: some View {
        ZStack {
            Forest(time: .night, dark: .clear)
            Sheet {
                Text("Where's your Mac?").font(.rf(22, .heavy)).accessibilityAddTraits(.isHeader)
                TextField("", text: $text, prompt: Text("Its Tailscale address").foregroundColor(Look.brown))
                    .font(.rf(16)).autocorrectionDisabled().submitLabel(.done).onSubmit(save)
                    #if os(iOS)
                    .keyboardType(.URL).textInputAutocapitalization(.never)
                    #endif
                    .padding(.horizontal, 10).frame(minHeight: 48).background(RoundedRectangle(cornerRadius: 10).fill(Look.card))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(wrong ? Look.rust : Color(hex: 0xCDB487), lineWidth: 2)).padding(.top, 10).accessibilityLabel("Its Tailscale address").accessibilityIdentifier("address")
                if wrong { Trouble("That isn't a full address.", ink: Look.rust) }
                Button(action: save) { HStack(spacing: 8) { IconView(.check); Text("Save") } }.buttonStyle(KeyStyle(kind: .gold, wide: true)).padding(.top, 12).disabled(text.isEmpty)
            }
            .padding(.horizontal, 28)
        }
    }
    private func save() {
        guard let mac = Mac(address: text) else { wrong = true; Buzz.trouble(); return }
        UserDefaults.standard.set(mac.address.absoluteString, forKey: SygnalistApp.setting)
        store.use(mac)
    }
}
