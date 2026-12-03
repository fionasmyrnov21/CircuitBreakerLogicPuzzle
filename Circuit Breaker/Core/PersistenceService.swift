import Foundation
import Combine

struct Engineer: Codable, Equatable { var name = "Field Engineer"; var portrait: String? }
struct Record: Codable {
    var moves: Int
    var time: Double
    var clears: Int
    var clean: Bool
}
struct SaveData: Codable {
    var version = 1
    var engineer = Engineer()
    var records = [String:Record]()
    var sessions = [String:Run]()
    var activeKey: String?
    var designs = [String:Run]()
    var totalSeconds = 0.0
    var hintCount = 0
    var sequence = 0
    var introduced = false
}
struct PersistenceService {
    let folder: URL
    init(folder: URL? = nil) {
        self.folder = folder ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Asterion",isDirectory:true)
    }
    var primary: URL { folder.appendingPathComponent("station-v1.json") }
    var backup: URL { folder.appendingPathComponent("station-v1.backup") }
    func prepare() throws { try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true) }
    func decode(_ data: Data) throws -> SaveData {
        let s = try JSONDecoder().decode(SaveData.self,from:data)
        let maxTime = 3_155_760_000.0
        guard s.version == 1, (0...maxTime).contains(s.totalSeconds),
              (0..<Int.max).contains(s.sequence), (0..<Int.max).contains(s.hintCount),
              s.records.values.allSatisfy({ (0...maxTime).contains($0.time) && $0.moves >= 0 && (1..<Int.max).contains($0.clears) }),
              s.engineer.portrait.map({ UUID(uuidString:URL(fileURLWithPath:$0).deletingPathExtension().lastPathComponent) != nil && !$0.contains("/") && $0.hasSuffix(".jpg") }) ?? true
              else { throw CocoaError(.fileReadCorruptFile) }
        func valid(_ tiles:[Tile],_ count:Int) -> Bool {
            tiles.count == count && tiles.allSatisfy { (0...3).contains($0.turn) && (1...99).contains($0.units) }
        }
        for r in Array(s.sessions.values)+Array(s.designs.values) {
            guard (4...10).contains(r.level.size), (0..<10).contains(r.level.sector),
                  (0...maxTime).contains(r.seconds), r.hints >= 0 else { throw CocoaError(.fileReadCorruptFile) }
            let count = r.level.size*r.level.size
            guard valid(r.level.start,count), valid(r.level.solution,count),
                  r.level.slide.allSatisfy({ (0..<count).contains($0) }),
                  r.level.slide.isEmpty || (r.level.slide.count == 2 && r.level.slide[0] != r.level.slide[1]),
                  ([r.frame]+r.past+r.future).allSatisfy({ (0..<Int.max).contains($0.moves) && valid($0.tiles,count) })
                  else { throw CocoaError(.fileReadCorruptFile) }
        }
        return s
    }
    func read() -> (SaveData,String?) {
        if let result = try? decode(Data(contentsOf:primary)) { return (result,nil) }
        if let copy = try? decode(Data(contentsOf:backup)) { return (copy,"Recovered your station from its backup.") }
        if FileManager.default.fileExists(atPath:primary.path) { return (SaveData(),"The local save could not be read. A new station is ready.") }
        return (SaveData(),nil)
    }
    func write(_ value: SaveData) throws {
        try prepare()
        let bytes = try JSONEncoder().encode(value)
        if let old = try? Data(contentsOf:primary), (try? decode(old)) != nil { try old.write(to:backup,options:.atomic) }
        try bytes.write(to:primary,options:.atomic)
    }
}
enum ProgressionSystem {
    static func required(_ mode: Mode) -> Int {
        switch mode { case .endless: return 1; case .daily: return 2; case .timed: return 5; case .sandbox: return 10; default: return 0 }
    }
    static func cleared(_ data: SaveData) -> Int { data.records.keys.filter { $0.hasPrefix("CB-") }.count }
    static func count(_ sector: Int,_ data: SaveData) -> Int {
        (1...10).filter { data.records[String(format:"CB-%03d",sector*10+$0)] != nil }.count
    }
    static func achievementList(_ data: SaveData) -> [(String,String,Bool,String)] {
        let n = cleared(data)
        return [("First light","Restore your first campaign circuit.",n>=1,"bolt.fill"),
                ("Unassisted","Clear a circuit without a hint.",data.records.values.contains { $0.clean },"scope"),
                ("Airlock certified","Restore Emergency Power.",n>=10,"shield.lefthalf.filled"),
                ("Signal specialist","Restore Communications.",n>=30,"antenna.radiowaves.left.and.right"),
                ("Logic operator","Restore Artificial Intelligence.",n>=80,"cpu"),
                ("Station keeper","Restore all ten decks.",n==100,"hexagon.fill")]
    }
}
@MainActor
final class StationStore: ObservableObject {
    @Published private(set) var data: SaveData
    @Published var notice: String?
    let disk: PersistenceService
    init(disk: PersistenceService = PersistenceService()) {
        self.disk = disk
        let read = disk.read()
        data = read.0
        notice = read.1
    }
    func edit(_ body: (inout SaveData) -> Void) {
        var next = data
        body(&next)
        do { try disk.write(next); data = next }
        catch { notice = "Station storage is unavailable. Check free space and try again." }
    }
    func finish(_ run: Run, elapsed: Double) {
        guard run.mode != .sandbox && run.mode != .training else { return }
        edit { s in
            s.totalSeconds += elapsed
            s.activeKey = run.mode.rawValue
            let key = run.level.id
            let old = s.records[key]
            s.records[key] = Record(moves:min(old?.moves ?? Int.max,run.frame.moves),
                                    time:min(old?.time ?? Double.greatestFiniteMagnitude,run.seconds),
                                    clears:(old?.clears ?? 0)+1,clean:(old?.clean ?? false) || run.hints==0)
            s.sessions[run.mode.rawValue] = run
        }
    }
    func updateProfile(_ profile: Engineer) -> Bool {
        let previous = data.engineer.portrait
        edit { $0.engineer = profile }
        let committed = data.engineer == profile
        let discarded = committed ? previous : profile.portrait
        if let discarded, discarded != data.engineer.portrait {
            do {
                let url = disk.folder.appendingPathComponent(discarded)
                if FileManager.default.fileExists(atPath:url.path) { try FileManager.default.removeItem(at:url) }
            } catch { notice = "Your ID was saved, but the old portrait could not be removed from local storage." }
        }
        return committed
    }
    func reset() {
        edit { state in let profile = state.engineer; state = SaveData(); state.engineer = profile }
        if let bytes = try? Data(contentsOf:disk.primary) { try? bytes.write(to:disk.backup,options:.atomic) }
    }
}

