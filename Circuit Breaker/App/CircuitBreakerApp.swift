import SwiftUI

@main
@MainActor
struct CircuitBreakerApp: App {
    @UIApplicationDelegateAdaptor(OrientationDelegate.self) private var orientationDelegate
    @StateObject private var store:StationStore
    @StateObject private var prefs=Preferences()
    @StateObject private var startup = StartupViewModel.production()
    @Environment(\.scenePhase) private var scenePhase
    private let repo:LevelRepository?
    init() {
        var disk=PersistenceService()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-isolated-ui-test") {
            disk=PersistenceService(folder:disk.folder.appendingPathComponent("UI-test"))
            if ProcessInfo.processInfo.arguments.contains("-new-station") { try? FileManager.default.removeItem(at:disk.folder) }
        }
        #endif
        _store=StateObject(wrappedValue:StationStore(disk:disk))
        repo=try? LevelRepository()
    }
    var body: some Scene {
        WindowGroup {
            Group {
                switch startup.route {
                case .loading:
                    ZStack {
                        Ink.bg.ignoresSafeArea()
                        ProgressView().tint(Ink.amber).accessibilityLabel("Loading")
                    }
                case .content(let address):
                    BrowserPage(address: address, openGame: startup.openGame)
                case .game:
                    gameRoot
                }
            }
            .task { await startup.start() }
            .onChange(of: scenePhase) { phase in
                if phase == .background { ContentSession.shared.saveForBackground() }
            }
        }
    }

    @ViewBuilder private var gameRoot: some View {
        if let repo {
            FlightRoot(repo: repo, store: store)
                .environmentObject(store)
                .environmentObject(prefs)
                .environment(\.locale, Locale(identifier: "en_US"))
                .preferredColorScheme(.dark)
                .tint(Ink.amber)
        } else {
            ZStack {
                Ink.bg.ignoresSafeArea()
                Text("The station archive could not be opened. Reinstall the app to restore its mission files.")
                    .foregroundColor(Ink.paper).padding()
            }
        }
    }
}
struct FlightRoot: View {
    @StateObject var nav:Navigator
    @ObservedObject var store:StationStore
    @EnvironmentObject var prefs:Preferences
    init(repo:LevelRepository,store:StationStore) {
        self.store=store
        _nav=StateObject(wrappedValue:Navigator(repo,store))
    }
    var body: some View {
        ZStack {
            Ink.bg.ignoresSafeArea()
            switch nav.page {
            case .tabs:
                VStack(spacing:0) {
                    switch nav.tab {
                    case .command: CommandScreen()
                    case .atlas: AtlasScreen()
                    case .manual: ManualScreen()
                    case .profile: EngineerScreen()
                    }
                    TabBar()
                }
            case .intro: IntroScreen()
            case .deck(let sector): DeckScreen(sector:sector)
            case .modes: ModesScreen()
            case .settings: SettingsScreen()
            case .game: if let game=nav.game { Workbench(game:game).id(ObjectIdentifier(game)) }
            }
        }.environmentObject(nav).buttonStyle(.plain)
        .contrast(prefs.contrast ? 1.18 : 1)
        .statusBarHidden(true)
        .alert("Station storage",isPresented:Binding(get:{store.notice != nil},set:{if !$0 { store.notice=nil }})) {
            Button("Dismiss"){store.notice=nil}
        } message:{Text(store.notice ?? "")}
    }
}
