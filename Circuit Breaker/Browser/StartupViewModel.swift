import Foundation
import Combine

@MainActor
final class StartupViewModel: ObservableObject {
    @Published private(set) var route: StartupRoute = .loading
    private let store: EntryStore
    private let client: any EntryFetching
    private let parameters: EntryParameters
    private var hasStarted = false

    init(store: EntryStore, client: any EntryFetching, parameters: EntryParameters) {
        self.store = store
        self.client = client
        self.parameters = parameters
        let saved = store.load()
        if let saved { route = .content(saved.address) }
    }

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        guard route == .loading else { return }
        do {
            if let received = try await client.fetch(parameters), received.isValid {
                try store.save(received)
                route = .content(received.address)
            } else {
                route = .game
            }
        } catch {
            route = .game
        }
    }

    func openGame() { route = .game }
}

extension StartupViewModel {
    static func production() -> StartupViewModel {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-isolated-ui-test") || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            let client = TestEntryClient(address: ProcessInfo.processInfo.environment["TEST_ENTRY_ADDRESS"])
            let defaults = UserDefaults(suiteName: "CircuitBreaker.StartupTests")!
            if ProcessInfo.processInfo.arguments.contains("-new-station") { defaults.removeObject(forKey: "savedEntry") }
            let store = EntryStore(storage: defaults)
            return StartupViewModel(store: store, client: client, parameters: SystemParameters.current)
        }
        #endif
        return StartupViewModel(store: EntryStore(), client: EntryClient(), parameters: SystemParameters.current)
    }
}

#if DEBUG
private struct TestEntryClient: EntryFetching {
    let address: String?
    func fetch(_ parameters: EntryParameters) async throws -> SavedEntry? {
        address.map { SavedEntry(token: "test", address: $0) }
    }
}
#endif
