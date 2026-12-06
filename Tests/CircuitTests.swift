import XCTest
import UIKit
@testable import Circuit_Breaker

final class CircuitTests:XCTestCase {
    func fixture(_ tiles:[Int:Tile],size:Int=4)->Level {
        var board=Array(repeating:Tile(),count:size*size)
        for (i,t) in tiles { board[i]=t }
        return Level(id:"bench",name:"Bench",sector:0,number:1,size:size,start:board,solution:board)
    }
    func testRotationAndNeighbors() {
        var t=Tile(part:.elbow)
        let ports=t.ports
        for _ in 0..<4{ t.activate() }
        XCTAssertEqual(t.ports,ports)
        t.locked=true;t.activate();XCTAssertEqual(t.turn,0)
        let l=fixture([:])
        XCTAssertNil(l.neighbor(3,.east));XCTAssertNil(l.neighbor(0,.north))
        XCTAssertEqual(l.neighbor(5,.south),9);XCTAssertEqual(l.neighbor(5,.west),4)
    }
    func testPropagationPolarityAndFamilies() {
        var l=fixture([4:Tile(part:.source),5:Tile(part:.diode),6:Tile(part:.straight),7:Tile(part:.receiver)])
        XCTAssertTrue(CircuitEngine.evaluate(l,l.start).complete)
        l.start[5].turn=2;XCTAssertFalse(CircuitEngine.evaluate(l,l.start).complete)
        l.start[5]=Tile(part:.converter);XCTAssertFalse(CircuitEngine.evaluate(l,l.start).complete)
        l.start[7].family = .pulse;XCTAssertTrue(CircuitEngine.evaluate(l,l.start).complete)
        l.start[6].turn=1;XCTAssertFalse(CircuitEngine.evaluate(l,l.start).complete)
    }
    func testIndependentCrossingAndBusJunction() {
        var l=fixture([4:Tile(part:.source),5:Tile(part:.bridge),6:Tile(part:.receiver),1:Tile(part:.source,turn:1,family:.pulse),9:Tile(part:.receiver,turn:1,family:.pulse)])
        XCTAssertTrue(CircuitEngine.evaluate(l,l.start).complete)
        l.start[6].family = .pulse
        XCTAssertEqual(CircuitEngine.evaluate(l,l.start).powered,[9])
        l.start[5].part = .cross
        XCTAssertTrue(CircuitEngine.evaluate(l,l.start).complete)
    }
    func testGateTruthTablesAndOrdering() {
        for p in [Part.and,.or,.xor,.not] {
            for a in [true,false] { for b in [true,false] {
                let l=fixture([4:Tile(part:a ? .source : .straight),1:Tile(part:b ? .source : .straight,turn:1),5:Tile(part:p),6:Tile(part:.diode),7:Tile(part:.receiver)])
                let expected=p == .and ? a && b : p == .or ? a || b : p == .not ? !a : a != b
                XCTAssertEqual(CircuitEngine.evaluate(l,l.start).complete,expected,"\(p) \(a) \(b)")
            }}
        }
        let disconnected=fixture([5:Tile(part:.not),6:Tile(part:.receiver)])
        XCTAssertFalse(CircuitEngine.evaluate(disconnected,disconnected.start).complete)
    }
    func testOverloadAndConditioning() {
        var l=fixture([4:Tile(part:.source,units:3),5:Tile(part:.fuse),6:Tile(part:.amplifier),7:Tile(part:.receiver,units:3)])
        XCTAssertEqual(CircuitEngine.evaluate(l,l.start).faults,[5])
        l.start[4].units=2;XCTAssertTrue(CircuitEngine.evaluate(l,l.start).complete)
        l.start[5].part = .resistor;XCTAssertFalse(CircuitEngine.evaluate(l,l.start).complete)
        l.start[7].units=2;XCTAssertTrue(CircuitEngine.evaluate(l,l.start).complete)
    }
    func testDirectedFeedbackAndPassiveLoop() {
        var l=fixture([0:Tile(part:.elbow,turn:1),1:Tile(part:.diode),2:Tile(part:.elbow,turn:2),6:Tile(part:.elbow,turn:3),5:Tile(part:.straight),4:Tile(part:.elbow)])
        XCTAssertTrue(CircuitEngine.evaluate(l,l.start).cycle)
        l.start[1].part = .straight;XCTAssertFalse(CircuitEngine.evaluate(l,l.start).cycle)
    }
    func testUndoRedoAndBranch() {
        let l=fixture([4:Tile(part:.source),5:Tile(part:.elbow)])
        var r=Run(l,.campaign), b=r.frame.tiles
        b[5].activate();r.change(b);r.undo();XCTAssertEqual(r.frame.tiles,l.start)
        r.redo();XCTAssertEqual(r.frame.moves,1);XCTAssertEqual(r.frame.tiles,b)
        r.undo();b[5].activate();r.change(b);XCTAssertTrue(r.future.isEmpty)
    }
    func testFullCampaignAndHints() throws {
        let repo=try LevelRepository()
        var layouts=Set<String>()
        for (index,l) in repo.levels.enumerated() {
            XCTAssertEqual(l.sector,index/10);XCTAssertEqual(l.number,index%10+1)
            XCTAssertTrue(LevelValidator.valid(l),l.id)
            var grid=l.solution.map{$0.part.rawValue}, rotations=[String]()
            for _ in 0..<4 {
                rotations.append(grid.joined(separator:","))
                grid=(0..<grid.count).map{grid[(l.size-1-$0%l.size)*l.size+$0/l.size]}
            }
            XCTAssertTrue(layouts.insert(rotations.min()!).inserted,l.id)
            let steps=try XCTUnwrap(CircuitSolver.solve(l,from:l.start,seconds:10),l.id)
            var b=l.start
            for step in steps {
                XCTAssertEqual(step,HintSystem.restorationStep(b,l))
                step.apply(to:&b)
            }
            XCTAssertTrue(CircuitEngine.evaluate(l,b).complete,l.id)
        }
        XCTAssertEqual(layouts.count,100)
    }
    func testThousandProceduralSeeds() throws {
        for i in 0..<1000 {
            let tier=i%10, number=(i/10)%10+1, seed=UInt64(9837+i*491)
            let l=try XCTUnwrap(ProceduralLevelGenerator.make(seed:seed,tier:tier,number:number,name:"Test"))
            XCTAssertTrue(LevelValidator.valid(l))
            XCTAssertTrue(ProceduralLevelGenerator.fitsDifficulty(l,tier:tier,number:number))
            XCTAssertEqual(l.sector,tier)
            XCTAssertEqual(l.size,min(10,4+(tier+1)/2+(tier>2 && number%3==0 ? 1 : 0)))
            if i%31==0 {
                XCTAssertEqual(ProceduralLevelGenerator.make(seed:seed,tier:tier,number:number,name:"Test"),l)
                XCTAssertNotNil(CircuitSolver.solve(l,from:l.start,seconds:10))
            }
        }
    }
    func testCancellationAndSearchBudget() throws {
        let l=try LevelRepository().levels[0]
        XCTAssertNil(CircuitSolver.solve(l,from:l.start,budget:0))
        XCTAssertNil(CircuitSolver.solve(l,from:l.start,cancelled:{true}))
        XCTAssertNil(ProceduralLevelGenerator.make(seed:2,tier:3,number:1,name:"Test",cancelled:{true}))
        var other=l
        other.solution=other.start
        XCTAssertNotNil(CircuitSolver.solve(other,from:other.start,seconds:3))
    }
    func testSaveRestoreBackupAndProfile() throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let disk=PersistenceService(folder:folder)
        var s=SaveData();let l=try LevelRepository().levels[0]
        s.engineer.name="Ada";s.sessions["Campaign"]=Run(l,.campaign);s.activeKey="Campaign"
        s.records[l.id]=Record(moves:2,time:12,clears:1,clean:true);try disk.write(s)
        s.engineer.name="Sol";try disk.write(s)
        XCTAssertEqual(disk.read().0.engineer.name,"Sol")
        XCTAssertEqual(disk.read().0.sessions["Campaign"]?.frame.tiles,l.start)
        XCTAssertEqual(disk.read().0.records[l.id]?.moves,2)
        try Data([0,8,2]).write(to:disk.primary)
        XCTAssertEqual(disk.read().0.engineer.name,"Ada")
        XCTAssertNotNil(disk.read().1)
    }
    func testPortraitCropAndUnsupportedImage() throws {
        XCTAssertThrowsError(try ProfileService.preview(Data([1,2])))
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:folder)}
        let img=UIGraphicsImageRenderer(size:CGSize(width:400,height:250)).image {ctx in UIColor.orange.setFill();ctx.fill(CGRect(x:0,y:0,width:400,height:250))}
        let preview=try ProfileService.preview(try XCTUnwrap(img.pngData()))
        let path=try ProfileService.crop(preview,scale:2,offset:CGSize(width:0.3,height:0.1),folder:folder)
        let saved=try XCTUnwrap(UIImage(contentsOfFile:folder.appendingPathComponent(path).path)?.cgImage)
        XCTAssertEqual(saved.width,512);XCTAssertEqual(saved.height,512)
    }
}

