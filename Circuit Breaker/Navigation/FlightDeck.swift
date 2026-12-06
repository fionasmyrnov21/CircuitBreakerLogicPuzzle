import Combine
import SwiftUI

enum StationTab: String,CaseIterable {
    case command = "Command", atlas = "Station", manual = "Manual", profile = "Engineer"
    var glyph: String { switch self { case .command:return "square.grid.2x2.fill"; case .atlas:return "point.3.connected.trianglepath.dotted"; case .manual:return "book.closed"; case .profile:return "person.crop.square" } }
}
enum Page: Equatable { case tabs, intro, deck(Int), modes, settings, game }
@MainActor
final class Navigator: ObservableObject {
    @Published var tab: StationTab = .command
    @Published var page: Page = .tabs
    @Published var game: GameViewModel?
    @Published var busy = false
    private var work: Task<Void,Never>?
    private var generator: Task<Level?,Never>?
    let repo: LevelRepository
    let store: StationStore
    init(_ repo:LevelRepository,_ store:StationStore) {
        self.repo=repo
        self.store=store
        if let key=store.data.activeKey, let run=store.data.sessions[key], !run.finished {
            game=GameViewModel(run:run,store:store)
            page = .game
        }
    }
    func open(_ target:StationTab) { tab=target; page = .tabs }
    func play(_ level:Level,_ mode:Mode, fresh:Bool = false) {
        let saved=store.data.sessions[mode.rawValue]
        let run = !fresh && saved?.level.id == level.id && saved?.finished == false ? saved! : Run(level,mode)
        let model=GameViewModel(run:run,store:store)
        game=model
        page = .game
        model.save(keepTiming:true)
    }
    var nextIndex: Int { repo.levels.firstIndex { store.data.records[$0.id] == nil } ?? 99 }
    func campaign() {
        if !store.data.introduced { page = .intro }
        else { play(repo.levels[nextIndex],.campaign) }
    }
    func exitGame() {
        if let game { game.save() }
        store.edit { $0.activeKey = nil }
        if game?.run.mode == .campaign { page = .deck(game?.run.level.sector ?? 0) }
        else if game?.run.mode == .training { page = .intro }
        else { page = .modes }
        game=nil
    }
    func launch(_ mode:Mode, new:Bool = false) {
        let progress=ProgressionSystem.cleared(store.data)
        guard progress >= ProgressionSystem.required(mode) else { return }
        if mode == .training { play(repo.training(),.training,fresh:true); return }
        let day=LevelRepository.day()
        if !new, let run=store.data.sessions[mode.rawValue], !run.finished, mode != .daily || run.level.id == "daily-"+day {
            game=GameViewModel(run:run,store:store); page = .game; game?.save(keepTiming:true); return
        }
        if mode == .sandbox { play(repo.sandbox(),.sandbox,fresh:true); return }
        let expeditions = mode == .endless ? store.data.records.keys.filter{$0.hasPrefix("endless-")}.count : 0
        let tier = mode == .daily ? Int(LevelRepository.seed(day)%6) : min(9,max(progress/10,expeditions/4))
        let code: String
        switch mode {
        case .daily: code = "daily-"+day
        case .timed: code = "trial-"+String(tier)
        default: code = "endless-"+String(store.data.sequence+1)
        }
        let title = mode == .daily ? "Daily transmission" : (mode == .timed ? "Clock circuit" : "Deep field " + digits(store.data.sequence+1))
        let seed=LevelRepository.seed(code)
        let ordinal=Int(seed%10)+1, fallback=repo.levels[tier*10+Int(seed%10)]
        cancelGeneration()
        busy=true
        let gen=Task.detached(priority:.userInitiated) {
            ProceduralLevelGenerator.make(seed:seed,tier:tier,number:ordinal,name:title,fallback:fallback,cancelled:{Task.isCancelled})
        }
        generator=gen
        work=Task {
            let result=await gen.value
            guard !Task.isCancelled else { return }
            busy=false
            guard var level=result else { return }
            level.id=code
            level.name=title
            if mode == .endless { store.edit { $0.sequence += 1 } }
            play(level,mode,fresh:true)
        }
    }
    func cancelGeneration() { work?.cancel(); generator?.cancel(); busy=false }
}
struct TabBar: View {
    @EnvironmentObject var nav:Navigator
    var body: some View {
        HStack(spacing:0) {
            ForEach(StationTab.allCases,id:\.self) { t in
                Button { nav.open(t) } label: {
                    VStack(spacing:6) {
                        Rectangle().fill(nav.tab==t ? Ink.amber : Color.clear).frame(width:30,height:2)
                        Image(systemName:t.glyph).font(.system(size:17,weight:.medium)).frame(height:20)
                        Mono(t.rawValue.uppercased(),nav.tab==t ? Ink.amber : Ink.sub,8)
                    }.foregroundColor(nav.tab==t ? Ink.amber : Ink.sub).frame(maxWidth:.infinity).padding(.bottom,5)
                }.accessibilityLabel(t.rawValue)
            }
        }.background(Ink.bg).overlay(alignment:.top) { Rectangle().fill(Ink.line).frame(height:0.6) }
    }
}

