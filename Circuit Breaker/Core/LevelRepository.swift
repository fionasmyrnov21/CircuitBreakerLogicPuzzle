import Foundation

struct LevelRepository {
    let levels: [Level]
    let decks: [Deck]
    init(bundle: Bundle = .main) throws {
        func read<T: Decodable>(_ name: String,_ type: T.Type) throws -> T {
            guard let url = bundle.url(forResource:name,withExtension:"json") else { throw CocoaError(.fileNoSuchFile) }
            return try JSONDecoder().decode(type,from:Data(contentsOf:url))
        }
        levels = try read("Campaign",[Level].self)
        decks = try read("Decks",[Deck].self)
        guard levels.count == 100, decks.count == 10 else { throw CocoaError(.fileReadCorruptFile) }
    }
    static func day(_ date: Date = Date()) -> String {
        let calendar = Calendar(identifier:.gregorian)
        let c = calendar.dateComponents([.year,.month,.day],from:date)
        return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)
    }
    static func seed(_ string: String) -> UInt64 { string.utf8.reduce(14695981039346656037) { ($0 ^ UInt64($1)) &* 1099511628211 } }
    func training() -> Level {
        var l = levels[0]
        l.id = "workbench-training"
        l.name = "Trace training"
        l.start = l.solution
        l.start[9].turn = 3
        return l
    }
    func sandbox() -> Level {
        var l = levels[0]
        l.id = "sandbox"
        l.name = "Open workbench"
        l.size = 6
        l.start = Array(repeating:Tile(),count:36)
        l.start[12] = Tile(part:.source)
        l.start[13] = Tile(part:.straight)
        l.start[16] = Tile(part:.receiver)
        l.solution = l.start
        return l
    }
}

