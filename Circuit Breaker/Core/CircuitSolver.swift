import Foundation

enum RepairStep: Equatable {
    case rotate(Int), toggle(Int), slide(Int,Int)
    var index: Int {
        switch self { case .rotate(let i),.toggle(let i),.slide(let i,_): return i }
    }
    func apply(to tiles: inout [Tile]) {
        switch self {
        case .rotate(let i), .toggle(let i): tiles[i].activate()
        case .slide(let a,let b): tiles.swapAt(a,b)
        }
    }
}
enum HintSystem {
    static func restorationStep(_ board: [Tile], _ level: Level) -> RepairStep? {
        if level.slide.count == 2 {
            let a = level.slide[0], b = level.slide[1]
            if board[a].part == .empty && board[b].part == level.solution[a].part { return .slide(b,a) }
        }
        let state = CircuitEngine.evaluate(level,board)
        if state.complete { return nil }
        let candidates = board.indices.filter { board[$0].actionable && !board[$0].matches(level.solution[$0]) }
        let i = candidates.first { i in
            board[i].ports.contains { d in level.neighbor(i,d).map { state.live.contains($0) } ?? false }
        } ?? candidates.first
        return i.map { board[$0].part == .relay ? .toggle($0) : .rotate($0) }
    }
}
enum CircuitSolver {
    static func solve(_ level: Level, from tiles: [Tile], budget: Int = 1500, seconds: Double = 0.4,
                      cancelled: () -> Bool = { false }) -> [RepairStep]? {
        let until = ProcessInfo.processInfo.systemUptime + seconds
        var current = tiles, result = [RepairStep]()
        while result.count < budget && ProcessInfo.processInfo.systemUptime <= until && !cancelled() {
            if CircuitEngine.evaluate(level,current).complete { return result }
            guard let step = HintSystem.restorationStep(current,level) else { break }
            step.apply(to:&current)
            result.append(step)
        }
        guard !cancelled() else { return nil }
        var queue: [([Tile],[RepairStep])] = [(tiles,[])], head = 0, explored = result.count
        func key(_ b: [Tile]) -> [UInt8] { b.map { UInt8($0.turn % $0.part.period + ($0.on ? 4 : 0)) } }
        var seen: Set<[UInt8]> = [key(tiles)]
        while head < queue.count && explored < budget && ProcessInfo.processInfo.systemUptime < until && !cancelled() {
            let (board,path) = queue[head]
            head += 1
            for i in board.indices where board[i].actionable {
                guard explored < budget, ProcessInfo.processInfo.systemUptime < until, !cancelled() else { return nil }
                let step: RepairStep = board[i].part == .relay ? .toggle(i) : .rotate(i)
                var next = board
                step.apply(to:&next)
                explored += 1
                guard seen.insert(key(next)).inserted else { continue }
                if CircuitEngine.evaluate(level,next).complete { return path + [step] }
                queue.append((next,path + [step]))
            }
        }
        return nil
    }
}
enum LevelValidator {
    static func valid(_ level: Level) -> Bool {
        guard (4...10).contains(level.size), level.start.count == level.size*level.size,
              level.solution.count == level.start.count, level.slide.isEmpty || (level.slide.count == 2 && level.slide.allSatisfy(level.start.indices.contains)),
              level.solution.contains(where: { $0.part == .source }),
              level.solution.contains(where: { $0.part == .receiver }),
              CircuitEngine.evaluate(level,level.solution).complete,
              !CircuitEngine.evaluate(level,level.start).complete else { return false }
        var aligned = level.start
        if let a = level.slide.first, let b = level.slide.last, aligned[a].part == .empty { aligned.swapAt(a,b) }
        return aligned.indices.allSatisfy { i in
            let a = aligned[i], b = level.solution[i]
            return a.part == b.part && a.locked == b.locked && a.family == b.family && a.units == b.units &&
                (a.actionable || a.matches(b))
        }
    }
}

