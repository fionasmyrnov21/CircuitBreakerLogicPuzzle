import Foundation

struct Strength: Equatable {
    var ion = 0
    var pulse = 0
    var total: Int { ion + pulse }
    subscript(_ family: Signal) -> Int {
        get { family == .ion ? ion : pulse }
        set { if family == .ion { ion = newValue } else { pulse = newValue } }
    }
    mutating func add(_ s: Strength) {
        ion = min(99, ion + s.ion)
        pulse = min(99, pulse + s.pulse)
    }
}
struct CircuitState {
    var live = Set<Int>()
    var livePorts = Set<Int>()
    var powered = Set<Int>()
    var faults = Set<Int>()
    var cycle = false
    var receivers = 0
    var received = [Int:Strength]()
    var complete: Bool { receivers > 0 && powered.count == receivers && faults.isEmpty && !cycle }
}
private struct PortGraph {
    var parent: [Int]
    init(_ count: Int) { parent = Array(0..<count) }
    mutating func root(_ port: Int) -> Int {
        var p = port
        while parent[p] != p { parent[p] = parent[parent[p]]; p = parent[p] }
        return p
    }
    mutating func link(_ a: Int, _ b: Int) {
        let x = root(a), y = root(b)
        parent[y] = x
    }
}
enum LogicGateSystem {
    static func output(_ part: Part, _ a: Bool, _ b: Bool, attached: Bool) -> Bool {
        switch part {
        case .and: return a && b
        case .or: return a || b
        case .not: return attached && !a
        case .xor: return a != b
        default: return false
        }
    }
}
enum OverloadDetector {
    static func trips(_ part: Part, _ strength: Strength) -> Bool { part == .fuse && strength.total > 2 }
}
enum SignalPropagationSystem {
    static func transmit(_ tile: Tile, _ input: Strength, _ second: Strength, attached: Bool) -> Strength {
        var out = input
        switch tile.part {
        case .resistor: out = Strength(ion: max(0,input.ion-1), pulse: max(0,input.pulse-1))
        case .amplifier:
            for f in Signal.allCases where input[f] > 0 { out[f] = min(4,input[f]+1) }
        case .converter: out = Strength(ion: input.pulse, pulse: input.ion)
        case .and,.or,.not,.xor:
            out = Strength()
            if LogicGateSystem.output(tile.part,input.total > 0,second.total > 0,attached: attached) { out[tile.family] = 1 }
        default: break
        }
        return out
    }
}
enum CircuitEngine {
    static func evaluate(_ level: Level, _ tiles: [Tile]) -> CircuitState {
        var state = CircuitState()
        guard tiles.count == level.size * level.size, !tiles.isEmpty else { return state }
        var graph = PortGraph(tiles.count * 4)
        var attached = Set<Int>()
        for (i,t) in tiles.enumerated() {
            let ports = t.ports.map { i*4+$0.rawValue }
            if t.part == .bridge {
                graph.link(i*4,i*4+2)
                graph.link(i*4+1,i*4+3)
            } else if !t.part.directed && (t.part != .relay || t.on), let first = ports.first {
                for p in ports.dropFirst() { graph.link(first,p) }
            }
            for d in t.ports where d == .east || d == .south {
                if let j = level.neighbor(i,d), tiles[j].ports.contains(d.opposite) {
                    let a = i*4+d.rawValue, b = j*4+d.opposite.rawValue
                    graph.link(a,b)
                    attached.insert(a)
                    attached.insert(b)
                }
            }
        }
        let roots = (0..<tiles.count*4).map { graph.root($0) }
        func port(_ i: Int, _ d: Direction) -> Int { i*4 + d.turned(tiles[i].turn).rawValue }
        func net(_ i: Int,_ d: Direction) -> Int { roots[port(i,d)] }
        var strengths = Array(repeating: Strength(), count: roots.count)
        var producers = [Int:[Int]](), consumers = [Int:[Int]]()
        let operators = tiles.indices.filter { tiles[$0].part.directed }
        for i in operators { producers[net(i,.east),default:[]].append(i) }
        var unresolved = [Int:Int]()
        for i in operators {
            var dependencies = Set(producers[net(i,.west)] ?? [])
            if tiles[i].part.basePorts.contains(.north) { dependencies.formUnion(producers[net(i,.north)] ?? []) }
            unresolved[i] = dependencies.count
            for j in dependencies { consumers[j,default:[]].append(i) }
        }
        for (i,t) in tiles.enumerated() where t.part == .source {
            var s = Strength()
            s[t.family] = t.units
            strengths[net(i,.east)].add(s)
        }
        var queue = operators.filter { unresolved[$0] == 0 }, head = 0
        while head < queue.count {
            let i = queue[head], t = tiles[i], a = strengths[net(i,.west)]
            head += 1
            if OverloadDetector.trips(t.part,a) { state.faults.insert(i) }
            else {
                let b = strengths[net(i,.north)]
                let out = SignalPropagationSystem.transmit(t,a,b,attached: attached.contains(port(i,.west)))
                strengths[net(i,.east)].add(out)
            }
            for j in consumers[i] ?? [] {
                unresolved[j,default:0] -= 1
                if unresolved[j] == 0 { queue.append(j) }
            }
        }
        if queue.count != operators.count {
            state.cycle = true
            state.faults.formUnion(operators.filter { (unresolved[$0] ?? 0) > 0 })
        }
        for (i,t) in tiles.enumerated() {
            for d in t.ports {
                let p = i*4+d.rawValue
                if strengths[roots[p]].total > 0 { state.live.insert(i); state.livePorts.insert(p) }
            }
            if t.part == .receiver {
                state.receivers += 1
                let input = strengths[net(i,.west)]
                state.received[i] = input
                if input[t.family] >= t.units { state.powered.insert(i) }
            }
        }
        return state
    }
}

