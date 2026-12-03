import Foundation
import Combine

@MainActor
final class GameViewModel: ObservableObject {
    @Published private(set) var run: Run
    @Published private(set) var state: CircuitState
    @Published var hint: RepairStep?
    @Published var paused = false
    private let store: StationStore
    private var started: Double?
    private var lastSave = 0.0
    init(run: Run,store: StationStore) {
        self.run = run
        self.store = store
        state = CircuitEngine.evaluate(run.level,run.frame.tiles)
    }
    var elapsed: Double { run.seconds + (started.map { max(0,ProcessInfo.processInfo.systemUptime-$0) } ?? 0) }
    func resumeClock() {
        if !paused && !run.finished && started == nil { started = ProcessInfo.processInfo.systemUptime }
    }
    private func settleClock() -> Double {
        guard let start = started else { return 0 }
        let delta = max(0,ProcessInfo.processInfo.systemUptime-start)
        run.seconds += delta
        started = nil
        return delta
    }
    func save(keepTiming: Bool = false) {
        let delta = settleClock()
        store.edit { s in
            s.sessions[run.mode.rawValue] = run
            s.activeKey = run.mode.rawValue
            s.totalSeconds += delta
        }
        lastSave = ProcessInfo.processInfo.systemUptime
        if keepTiming { resumeClock() }
    }
    func checkpoint() {
        if started != nil && ProcessInfo.processInfo.systemUptime-lastSave >= 12 { save(keepTiming:true) }
    }
    func pause() { paused = true; save() }
    func resume() { paused = false; resumeClock() }
    func activate(_ i: Int) {
        guard !run.finished, !paused, run.frame.tiles.indices.contains(i), run.frame.tiles[i].actionable else { return }
        var b = run.frame.tiles
        b[i].activate()
        update(b)
    }
    func slide(_ i: Int,_ j: Int) {
        guard i != j, run.frame.tiles.indices.contains(i), run.frame.tiles.indices.contains(j),
              !run.finished, !paused, run.frame.tiles[i].part != .empty,
              run.mode == .sandbox || (Set([i,j]) == Set(run.level.slide) && run.frame.tiles[j].part == .empty) else { return }
        var b = run.frame.tiles
        b.swapAt(i,j)
        update(b)
    }
    func place(_ part: Part,_ i: Int, family: Signal, units: Int, turn: Int) {
        guard run.mode == .sandbox && run.frame.tiles.indices.contains(i) else { return }
        var b = run.frame.tiles
        b[i] = Tile(part:part,turn:turn,locked:part == .fixed,family:family,units:units)
        update(b)
    }
    private func update(_ board: [Tile]) { run.change(board); refresh() }
    func undo() { guard !run.finished else { return }; run.undo(); refresh() }
    func redo() { guard !run.finished else { return }; run.redo(); refresh() }
    func restart() { save(); run = Run(run.level,run.mode); paused = false; refresh() }
    func showHint() {
        guard let step = HintSystem.restorationStep(run.frame.tiles,run.level) else { return }
        hint = step
        run.hints += 1
        store.edit { $0.hintCount += 1 }
        save(keepTiming:true)
    }
    private func refresh() {
        hint = nil
        state = CircuitEngine.evaluate(run.level,run.frame.tiles)
        if state.complete && run.mode != .sandbox && !run.finished {
            run.finished = true
            let delta = settleClock()
            if run.mode == .training {
                store.edit { $0.totalSeconds += delta; $0.sessions[run.mode.rawValue] = run }
            } else {
                store.finish(run,elapsed:delta)
            }
        } else { save(keepTiming:true) }
    }
}

