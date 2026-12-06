import XCTest
@testable import Circuit_Breaker

@MainActor
final class StationTests:XCTestCase {
    func station() throws -> (Navigator,StationStore,URL) {
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store=StationStore(disk:PersistenceService(folder:temp))
        return (Navigator(try LevelRepository(),store),store,temp)
    }
    func solve(_ game:GameViewModel,file:StaticString=#filePath,line:UInt=#line) throws {
        let steps=try XCTUnwrap(CircuitSolver.solve(game.run.level,from:game.run.frame.tiles,seconds:5))
        for step in steps {
            switch step {
            case .rotate(let i),.toggle(let i):game.activate(i)
            case .slide(let i,let j):game.slide(i,j)
            }
        }
        XCTAssertTrue(game.run.finished,file:file,line:line)
    }
    func testProgressionTrainingAndSandbox() throws {
        let (nav,store,temp)=try station()
        defer{try? FileManager.default.removeItem(at:temp)}
        nav.launch(.sandbox);XCTAssertNil(nav.game)
        nav.launch(.training)
        try solve(try XCTUnwrap(nav.game))
        XCTAssertTrue(store.data.records.isEmpty)
        for i in 0..<10 {
            nav.play(nav.repo.levels[i],.campaign)
            let game=try XCTUnwrap(nav.game)
            if i==0 {game.showHint();XCTAssertNotNil(game.hint)}
            try solve(game)
        }
        XCTAssertEqual(ProgressionSystem.cleared(store.data),10)
        XCTAssertEqual(nav.nextIndex,10)
        XCTAssertEqual(store.data.hintCount,1)
        XCTAssertTrue(ProgressionSystem.achievementList(store.data)[2].2)
        nav.launch(.sandbox)
        let g=try XCTUnwrap(nav.game)
        XCTAssertEqual(g.run.mode,.sandbox)
        g.place(.straight,14,family:.ion,units:1,turn:0);g.place(.straight,15,family:.ion,units:1,turn:0)
        XCTAssertTrue(g.state.complete);XCTAssertFalse(g.run.finished)
        g.slide(15,21);XCTAssertFalse(g.state.complete);g.undo();XCTAssertTrue(g.state.complete)
        store.edit{$0.designs["Test board"]=g.run}
        nav.exitGame();nav.launch(.sandbox)
        XCTAssertEqual(nav.game?.run.frame.tiles,g.run.frame.tiles)
        XCTAssertEqual(store.disk.read().0.designs["Test board"]?.frame.tiles,g.run.frame.tiles)
        store.reset();XCTAssertTrue(store.data.records.isEmpty);XCTAssertTrue(store.data.designs.isEmpty)
    }
    func testDailyTrialsAndEndless() async throws {
        let (nav,store,temp)=try station()
        defer{try? FileManager.default.removeItem(at:temp)}
        for i in 0..<5 {nav.play(nav.repo.levels[i],.campaign);try solve(try XCTUnwrap(nav.game))}
        for mode in [Mode.daily,.timed,.endless] {
            nav.launch(mode)
            while nav.busy {await Task.yield()}
            let game=try XCTUnwrap(nav.game);XCTAssertEqual(game.run.mode,mode)
            try solve(game)
            let id=game.run.level.id, board=game.run.level.start
            XCTAssertNotNil(store.data.records[id]);nav.exitGame()
            nav.launch(mode,new:true)
            while nav.busy {await Task.yield()}
            if mode == .endless {XCTAssertNotEqual(nav.game?.run.level.id,id)}
            else {XCTAssertEqual(nav.game?.run.level.id,id);XCTAssertEqual(nav.game?.run.level.start,board)}
            nav.exitGame()
        }
        XCTAssertNotNil(store.data.records["daily-"+LevelRepository.day()])
    }
    func testResumeRestartSlideAndPause() throws {
        let (nav,store,temp)=try station()
        defer{try? FileManager.default.removeItem(at:temp)}
        let l=try XCTUnwrap(nav.repo.levels.first{$0.slide.count==2})
        nav.play(l,.campaign)
        let g=try XCTUnwrap(nav.game),a=l.slide[0],b=l.slide[1]
        g.slide(b,a);XCTAssertEqual(g.run.frame.moves,1)
        g.pause()
        let time=g.elapsed
        g.activate(a);XCTAssertEqual(g.run.frame.moves,1);XCTAssertEqual(g.elapsed,time)
        let restored=Navigator(nav.repo,StationStore(disk:store.disk))
        XCTAssertEqual(restored.game?.run.frame.tiles,g.run.frame.tiles)
        XCTAssertEqual(restored.game?.run.past.count,1)
        g.resume();g.restart();XCTAssertEqual(g.run.frame.moves,0);XCTAssertEqual(g.run.frame.tiles,l.start)
    }
    func testDiscardedPortraitIsRemoved() throws {
        let (_,store,temp)=try station()
        defer{try? FileManager.default.removeItem(at:temp)}
        try store.disk.prepare()
        let name=UUID().uuidString+".jpg", path=temp.appendingPathComponent(name)
        try Data([1]).write(to:path)
        XCTAssertTrue(store.updateProfile(Engineer(name:"Aster",portrait:name)))
        XCTAssertTrue(store.updateProfile(Engineer(name:"Aster",portrait:nil)))
        XCTAssertFalse(FileManager.default.fileExists(atPath:path.path))
        XCTAssertEqual(store.disk.read().0.engineer,Engineer(name:"Aster",portrait:nil))
    }
}

