import Foundation

enum Direction: Int, CaseIterable, Codable {
    case north, east, south, west
    var opposite: Self { turned(2) }
    func turned(_ n: Int) -> Self { Self(rawValue: (rawValue + n + 4) % 4)! }
    var dx: Int { [0, 1, 0, -1][rawValue] }
    var dy: Int { [-1, 0, 1, 0][rawValue] }
}

enum Signal: String, Codable, CaseIterable { case ion, pulse }

enum Part: String, Codable, CaseIterable {
    case empty, source, straight, elbow, tee, cross, bridge, receiver, relay, fuse, resistor, diode, amplifier, and, or, not, xor, splitter, converter, fixed, damaged
    var name: String {
        switch self {
        case .empty: return "Vacant socket"
        case .source: return "Power cell"
        case .straight: return "Straight trace"
        case .elbow: return "Elbow trace"
        case .tee: return "T-junction"
        case .cross: return "Bus junction"
        case .bridge: return "Isolated bridge"
        case .receiver: return "Receiver"
        case .relay: return "Switch"
        case .fuse: return "Fuse"
        case .resistor: return "Resistor"
        case .diode: return "Diode"
        case .amplifier: return "Amplifier"
        case .and, .or, .not, .xor: return rawValue.uppercased() + " gate"
        case .splitter: return "Splitter"
        case .converter: return "Signal converter"
        case .fixed: return "Fixed trace"
        case .damaged: return "Burnt socket"
        }
    }
    var mark: String {
        switch self {
        case .empty: return "·"
        case .source: return "+"
        case .receiver: return "◎"
        case .straight, .fixed: return "━"
        case .elbow: return "┗"
        case .tee, .splitter: return "┳"
        case .cross: return "╋"
        case .bridge: return "╪"
        case .relay: return "S"
        case .fuse: return "F"
        case .resistor: return "R"
        case .diode: return "▷"
        case .amplifier: return "A"
        case .and: return "&"
        case .or: return "≥1"
        case .not: return "!"
        case .xor: return "=1"
        case .converter: return "Δ"
        case .damaged: return "×"
        }
    }
    var note: String {
        switch self {
        case .empty: return "An open berth. A sliding component can occupy its marked spare socket."
        case .source: return "Supplies the marked signal through its single outlet. Follow the bright trace away from the cell."
        case .receiver: return "Match the inlet, signal family and minimum strength to bring this terminal online."
        case .straight: return "Links two opposite ports. Turn the trace to carry a signal across a socket."
        case .elbow: return "Links two adjacent ports. Turn the elbow to bend the trace through a right angle."
        case .tee: return "Connects three adjacent ports to one electrical bus."
        case .cross: return "All four ports share one bus. Independent supplies on the same bus add their strengths."
        case .bridge: return "Two insulated channels cross. North connects to south and east connects to west."
        case .relay: return "Tap to open or close the switch. A closed switch carries both signal families."
        case .fuse: return "Passes up to two units. A stronger input trips the fuse and stops the output."
        case .resistor: return "Reduces each incoming signal by one unit. Zero strength cannot power a receiver."
        case .diode: return "Carries power in the arrow direction only. The output cannot drive the input."
        case .amplifier: return "Adds one unit to each live input family, up to four units."
        case .and: return "Both input pins must be live. The gate then emits one unit of the marked family."
        case .or: return "Either live input enables a one-unit output. Both may be live."
        case .not: return "Emits one unit while its attached input is dark. A live or disconnected input disables output."
        case .xor: return "Emits one unit only when exactly one of its two inputs is live."
        case .splitter: return "Distributes the bus to three ports. Each branch reads the full signal strength."
        case .converter: return "Exchanges ion and pulse between the marked inlet and outlet, preserving strength."
        case .fixed: return "A bolted straight trace. Align the adjacent components with its fixed ports."
        case .damaged: return "A fractured socket with no working ports. Route the signal around it."
        }
    }
    var basePorts: [Direction] {
        switch self {
        case .empty, .damaged: return []
        case .source: return [.east]
        case .receiver: return [.west]
        case .elbow: return [.north,.east]
        case .tee, .splitter: return [.west,.east,.south]
        case .cross, .bridge: return Direction.allCases
        case .and, .or, .xor: return [.west,.north,.east]
        default: return [.west,.east]
        }
    }
    var directed: Bool { [.fuse,.resistor,.diode,.amplifier,.and,.or,.not,.xor,.converter].contains(self) }
    var period: Int {
        switch self {
        case .empty,.cross,.bridge,.damaged: return 1
        case .straight,.fixed,.relay: return 2
        default: return 4
        }
    }
}

struct Tile: Codable, Equatable {
    var part: Part = .empty
    var turn = 0
    var locked = false
    var on = true
    var family: Signal = .ion
    var units = 1
    var ports: [Direction] { part.basePorts.map { $0.turned(turn) } }
    var rotatable: Bool { !locked && part.period > 1 && part != .fixed && part != .relay }
    var actionable: Bool { rotatable || (part == .relay && !locked) }
    mutating func activate() {
        if part == .relay && !locked { on.toggle() }
        else if rotatable { turn = (turn + 1) % 4 }
    }
    func matches(_ t: Tile) -> Bool {
        part == t.part && turn % part.period == t.turn % part.period && on == t.on
    }
}

struct Level: Codable, Equatable {
    var id: String
    var name: String
    var sector: Int
    var number: Int
    var size: Int
    var start: [Tile]
    var solution: [Tile]
    var slide: [Int] = []
    func neighbor(_ i: Int, _ d: Direction) -> Int? {
        let x = i % size + d.dx, y = i / size + d.dy
        return (0..<size).contains(x) && (0..<size).contains(y) ? y * size + x : nil
    }
    func address(_ i: Int) -> String { String(UnicodeScalar(65 + i % size)!) + String(i / size + 1) }
}
struct Deck: Codable {
    let name: String
    let subsystem: String
    let story: String
    let lesson: String
}
enum Mode: String, Codable, CaseIterable {
    case campaign = "Campaign", endless = "Endless", daily = "Daily Challenge", timed = "Time Attack", sandbox = "Sandbox", training = "Training"
}
struct Frame: Codable, Equatable {
    var tiles: [Tile]
    var moves: Int
}
struct Run: Codable {
    var level: Level
    var mode: Mode
    var frame: Frame
    var past: [Frame] = []
    var future: [Frame] = []
    var hints = 0
    var seconds: Double = 0
    var finished = false
    init(_ level: Level, _ mode: Mode) {
        self.level = level
        self.mode = mode
        frame = Frame(tiles: level.start, moves: 0)
    }
    mutating func change(_ tiles: [Tile]) {
        guard tiles != frame.tiles else { return }
        past.append(frame)
        future = []
        frame = Frame(tiles: tiles, moves: frame.moves + 1)
    }
    mutating func undo() { if let p = past.popLast() { future.append(frame); frame = p } }
    mutating func redo() { if let f = future.popLast() { past.append(frame); frame = f } }
}

