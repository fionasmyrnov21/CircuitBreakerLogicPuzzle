import Foundation

struct SeedStream: RandomNumberGenerator {
    var value: UInt64
    mutating func next() -> UInt64 {
        value &+= 0x9E3779B97F4A7C15
        var z = value
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func index(_ count: Int) -> Int { Int(next() % UInt64(count)) }
    mutating func mix<T>(_ input: [T]) -> [T] {
        var a = input
        if a.count > 1 { for i in stride(from:a.count-1,through:1,by:-1) { a.swapAt(i,index(i+1)) } }
        return a
    }
}

enum ProceduralLevelGenerator {
    static func make(seed: UInt64, tier: Int, number: Int, name: String, fallback: Level? = nil,
                     cancelled: () -> Bool = { false }) -> Level? {
        guard (0..<10).contains(tier) else { return nil }
        var rng = SeedStream(value:seed)
        for _ in 0..<32 {
            if cancelled() { return nil }
            if let level = attempt(&rng,seed,tier,number,name), LevelValidator.valid(level), fitsDifficulty(level,tier:tier,number:number) { return level }
        }
        return fallback
    }
    static func fitsDifficulty(_ level:Level, tier:Int, number:Int) -> Bool {
        let expected = min(10,4+(tier+1)/2+(tier>2 && number%3==0 ? 1 : 0))
        guard level.size == expected, level.sector == tier, level.number == number else { return false }
        let required: [Part]
        switch tier {
        case 0: required = [.elbow,.straight]
        case 1: required = [.relay]
        case 2: required = [.diode,.fuse]
        case 3: required = [.resistor,.amplifier]
        case 4: required = [.converter]
        case 5: required = [.bridge]
        case 6: required = [.and,.or]
        case 7: required = [.not,.xor]
        case 8: required = [.fuse,.resistor,.converter,.amplifier]
        default: required = [.and,.xor,.or,.bridge,.converter]
        }
        guard level.solution.contains(where:{required.contains($0.part)}) else { return false }
        var aligned = level.start
        if let a=level.slide.first,let b=level.slide.last,aligned[a].part == .empty { aligned.swapAt(a,b) }
        let available=level.solution.filter(\.actionable).count
        let differences=aligned.indices.filter{!aligned[$0].matches(level.solution[$0])}.count
        return available >= 2 && differences >= min(available,2+tier+number%4)
    }
    private static func attempt(_ rng: inout SeedStream, _ seed: UInt64, _ tier: Int, _ number: Int, _ name: String) -> Level? {
        let n = min(10,4 + (tier+1)/2 + (tier > 2 && number % 3 == 0 ? 1 : 0))
        var level = Level(id:"field-\(seed)",name:name,sector:tier,number:number,size:n,start:[],solution:[])
        var board = Array(repeating:Tile(),count:n*n)
        let margin = tier >= 2 ? 2 : 1
        let y = margin+rng.index(n-margin-1), prefix = y*n, root = prefix+2
        let family: Signal = tier >= 2 && rng.index(2) == 1 ? .pulse : .ion
        var output = family, strength = 1
        func set(_ i: Int,_ part: Part,_ turn: Int = 0,_ locked: Bool = false,_ signal: Signal? = nil,_ units: Int = 1) {
            board[i] = Tile(part:part,turn:turn,locked:locked,family:signal ?? family,units:units)
        }
        set(prefix,.source,0,true)
        let special: Part
        switch tier {
        case 0: special = .straight
        case 1: special = .relay
        case 2: special = number % 2 == 0 ? .diode : .fuse
        case 3: special = number % 2 == 0 ? .resistor : .amplifier
        case 4: special = .converter
        case 5: special = .bridge
        case 6: special = number % 2 == 0 ? .and : .or
        case 7: special = number % 2 == 0 ? .xor : .not
        case 8: special = [.resistor,.amplifier,.converter,.fuse][number % 4]
        default: special = [.and,.xor,.or,.bridge,.converter][number % 5]
        }
        set(prefix+1,special)
        switch special {
        case .resistor: board[prefix].units = 3; strength = 2
        case .amplifier: strength = 2
        case .converter: output = family == .ion ? .pulse : .ion
        case .bridge:
            set(prefix+1-n,.source,1,true,.pulse)
            set(prefix+1+n,.receiver,1,true,.pulse)
        case .and,.or,.xor:
            set(prefix+1-2*n,.source,1,true)
            set(prefix+1-n,.relay,1)
            board[prefix+1-n].on = special != .xor
        case .fuse:
            set(prefix,.tee,3,true)
            set(prefix+n,.source,3,true,family,2)
            set(prefix-n,.relay,1)
            board[prefix-n].on = false
            set(prefix-2*n,.source,1,true)
            strength = 2
        case .not:
            set(prefix,.elbow,0,true)
            set(prefix-n,.relay,1)
            board[prefix-n].on = false
            set(prefix-2*n,.source,1,true)
        default: break
        }
        var parent = [root:-1], depth = [root:0], stack = [root]
        while let i = stack.last {
            let options = Direction.allCases.compactMap { level.neighbor(i,$0) }.filter { $0 % n >= 2 && parent[$0] == nil }
            if options.isEmpty { stack.removeLast(); continue }
            let j = options[rng.index(options.count)]
            parent[j] = i
            depth[j] = depth[i,default:0]+1
            stack.append(j)
        }
        let nonLeaves = Set(parent.values)
        var tails = parent.keys.filter { !nonLeaves.contains($0) && depth[$0,default:0] >= 2 }.sorted()
        tails = rng.mix(tails).sorted { depth[$0,default:0] > depth[$1,default:0] }
        let goals = Array(tails.prefix(tier < 2 ? 1 : (tier < 7 ? 2 : 3)))
        guard !goals.isEmpty else { return nil }
        var path = Set([root])
        for tail in goals {
            var j = tail
            while j >= 0 { path.insert(j); j = parent[j] ?? -1 }
        }
        func direction(_ a: Int,_ b: Int) -> Direction { Direction.allCases.first { level.neighbor(a,$0) == b }! }
        for i in path.sorted() {
            let prev = i == root ? prefix+1 : parent[i]!
            let incoming = direction(i,prev)
            let outgoing = Direction.allCases.filter { d in
                guard let j = level.neighbor(i,d) else { return false }
                return path.contains(j) && parent[j] == i
            }
            let ports = Set([incoming]+outgoing)
            if outgoing.isEmpty {
                set(i,.receiver,(incoming.rawValue+1)%4,true,output,strength)
            } else {
                let part: Part
                switch ports.count {
                case 4: part = .cross
                case 3: part = tier >= 5 ? .splitter : .tee
                default: part = ports.contains(incoming.opposite) ? .straight : .elbow
                }
                let turn = (0..<4).first { k in Set(part.basePorts.map { $0.turned(k) }) == ports }!
                set(i,part,turn)
                if part == .straight && tier >= 3 && rng.index(4) == 0 {
                    set(i,.diode,(incoming.rawValue+1)%4)
                }
            }
        }
        for i in board.indices where board[i].part == .empty && tier >= 2 && rng.index(9) == 0 { set(i,.damaged,0,true) }
        let rotation = rng.index(4)
        var rotated = board
        for i in board.indices {
            var x = i%n, v = i/n
            for _ in 0..<rotation { (x,v) = (n-1-v,x) }
            rotated[v*n+x] = board[i]
            rotated[v*n+x].turn = (board[i].turn+rotation)%4
        }
        board = rotated
        let mixed = rng.mix(board.indices.filter { board[$0].actionable })
        let options = mixed.filter { board[$0].part == .relay } + mixed.filter { board[$0].part != .relay }
        let count = min(options.count,2+tier+number%4)
        guard count >= 2 else { return nil }
        for i in options.dropFirst(count+min(3,tier)) where rng.index(3) != 0 {
            board[i].locked = true
            if board[i].part == .straight { board[i].part = .fixed }
        }
        level.solution = board
        for i in options.prefix(count) {
            if board[i].part == .relay { board[i].on.toggle() }
            else { board[i].turn = (board[i].turn+1+rng.index(board[i].part.period-1))%4 }
        }
        if tier >= 3 && number % 3 == 0 {
            for i in options.prefix(count) {
                if let j = Direction.allCases.compactMap({ level.neighbor(i,$0) }).first(where: { board[$0].part == .empty }) {
                    level.slide = [i,j]
                    board.swapAt(i,j)
                    break
                }
            }
        }
        level.start = board
        return level
    }
}

