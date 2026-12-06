import Combine
import SwiftUI

enum BenchSheet: Identifiable {
    case pause, inspect(Int), tools, zoom, library
    var id:String { String(describing:self) }
}
struct Workbench: View {
    @ObservedObject var game:GameViewModel
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    @EnvironmentObject var prefs:Preferences
    @Environment(\.accessibilityReduceMotion) var motion
    @Environment(\.scenePhase) var phase
    @State private var sheet:BenchSheet?
    @State private var part:Part?
    @State private var family:Signal = .ion
    @State private var units=1
    @State private var turn=0
    @State private var designName=""
    @State private var zoom=1.6
    @State private var askRestart=false
    private var accent:Color { [Ink.cyan,Ink.green,Ink.amber][min(2,max(0,prefs.theme))] }
    private var sandbox:Bool { game.run.mode == .sandbox }
    var body: some View {
        Group {
            if game.run.finished { RestorationScreen(game:game) }
            else {
                VStack(spacing:0) {
                    Mast(label:game.run.mode.rawValue+" uplink",back:{nav.exitGame()},trailing:{open(.pause)},trailingSymbol:"pause.fill",trailingLabel:"Pause")
                    ScrollView {
                        VStack(alignment:.leading,spacing:13) {
                            HStack {
                                Mono(game.run.mode == .campaign ? "DECK "+digits(game.run.level.sector+1)+"   /   "+game.run.level.id : (game.run.mode == .daily ? "DAILY  /  "+String(game.run.level.id.suffix(10)) : game.run.mode.rawValue.uppercased()),Ink.amber,10)
                                Spacer(); Tag(text:sandbox ? "EDITOR" : "IN CIRCUIT",color:accent)
                            }
                            Display(game.run.level.name.uppercased(),38,italic:true)
                            HStack(spacing:10) {
                                Instrument(label:"Moves",value:digits(game.run.frame.moves))
                                Instrument(label:"Receivers",value:"\(game.state.powered.count) / \(game.state.receivers)",tint:accent)
                                TimelineView(.periodic(from:.now,by:1)) { _ in Instrument(label:"Time",value:clockText(game.elapsed)) }
                            }.padding(.horizontal,13).padding(.vertical,10).background(Ink.panel)
                            if game.run.mode == .timed {
                                HStack { Mono("TIME TO BEAT",Ink.amber,9); Spacer(); Mono(store.data.records[game.run.level.id].map{clockText($0.time)} ?? "FIRST ATTEMPT",Ink.paper,10) }
                            }
                            HStack { SectionLine(label:"Circuit board",trailing:"\(game.run.level.size) × \(game.run.level.size)"); Button { open(.zoom) } label:{Image(systemName:"arrow.up.left.and.arrow.down.right").font(.system(size:12)).foregroundColor(Ink.sub).padding(5)}.accessibilityLabel("Magnify board") }
                            board.overlay(Rectangle().strokeBorder(Ink.line,lineWidth:1))
                            HStack(spacing:8) {
                                smallKey("arrow.uturn.backward","Undo",!game.run.past.isEmpty){game.undo()}
                                smallKey("arrow.uturn.forward","Redo",!game.run.future.isEmpty){game.redo()}
                                if sandbox { smallKey("square.stack.3d.up","Parts",true){open(.tools)}; smallKey("tray","Designs",true){open(.library)} }
                                else { smallKey("lightbulb","Hint",true){game.showHint()}; smallKey("arrow.counterclockwise","Reset",true){askRestart=true} }
                            }
                            HStack(alignment:.top,spacing:10) {
                                Image(systemName:game.state.faults.isEmpty ? "waveform.path.ecg" : "exclamationmark.triangle").foregroundColor(game.state.faults.isEmpty ? accent : Ink.red)
                                VStack(alignment:.leading,spacing:4) {
                                    Mono(game.hint != nil ? "RESTORATION HINT" : (sandbox ? "WORKBENCH" : "ENGINEER NOTE"),accent,9)
                                    Text(guidance).font(.system(size:13)).foregroundColor(Ink.paper).fixedSize(horizontal:false,vertical:true)
                                }
                                Spacer(minLength:0)
                            }.padding(11).background(accent.opacity(0.055)).overlay(alignment:.leading){Rectangle().fill(accent).frame(width:2)}
                        }.padding(.horizontal,18).padding(.top,8).padding(.bottom,14)
                    }.scrollIndicators(.hidden)
                }
            }
        }.onAppear { game.resumeClock() }
        .onChange(of:phase) { p in if p == .active { game.resumeClock() } else { game.save() } }
        .onReceive(Timer.publish(every:12,on:.main,in:.common).autoconnect()){_ in if phase == .active { game.checkpoint() }}
        .onChange(of:game.run.finished){ done in if done { Feedback.shared.play(prefs,success:true); sheet=nil } }
        .sheet(item:$sheet,onDismiss:{if phase == .active { game.resume() }}) { item in sheetContent(item) }
        .alert("Restart this circuit?",isPresented:$askRestart) {
            Button("Cancel",role:.cancel){}
            Button("Restart",role:.destructive){game.restart()}
        } message:{Text("The board, timer and move history will return to their starting state.")}
    }
    private func open(_ item:BenchSheet) {
        if case .zoom = item { sheet=item }
        else { game.pause(); sheet=item }
    }
    private var board:some View {
        CircuitBoard(game:game,inspect:{open(.inspect($0))},press:{i in
            if sandbox,let part { game.place(part,i,family:family,units:units,turn:turn); Feedback.shared.play(prefs) }
            else if game.run.frame.tiles[i].actionable { game.activate(i); Feedback.shared.play(prefs) }
            else { open(.inspect(i)) }
        },reduced:motion || prefs.reduced,doubleTap:prefs.doubleTap,accent:accent)
    }
    private var guidance:String {
        let l=game.run.level
        if let hint=game.hint {
            switch hint {
            case .rotate(let i): return "Reference repair: turn "+l.address(i)+" clockwise once to align its trace with the archived route."
            case .toggle(let i): return "Reference repair: toggle the switch at "+l.address(i)+" to match the archived route."
            case .slide(let i,let j): return "Slide the component from "+l.address(i)+" into the marked berth at "+l.address(j)+"."
            }
        }
        if game.state.cycle { return "Feedback detected. Break the loop between directed components." }
        if !game.state.faults.isEmpty { return "Fuse tripped. Reduce the input to two units or less." }
        if let i=game.state.received.keys.sorted().first(where:{ (game.state.received[$0]?.total ?? 0)>0 && !game.state.powered.contains($0) }) {
            let t=game.run.frame.tiles[i]
            return "Receiver "+l.address(i)+" needs "+String(t.units)+" "+t.family.rawValue+" units. Hold the receiver to inspect its measured input."
        }
        if sandbox { return part.map { "Tap a socket to install "+$0.name.lowercased()+". Hold a part to inspect it." } ?? "Choose Parts to install components. Drag to move them, or tap to operate a trace." }
        if game.run.mode == .training { return "The current stops at B3. Turn its elbow clockwise to complete your first connection." }
        if !l.slide.isEmpty { return "The amber berths share a sliding part. Drag it into position, then align the traces." }
        if l.sector == 0 { return (prefs.doubleTap ? "Double-tap" : "Tap")+" a trace to rotate it. Connect the power cell to every circular receiver." }
        return nav.repo.decks[l.sector].lesson
    }
    private func smallKey(_ icon:String,_ title:String,_ enabled:Bool,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            HStack(spacing:5) {Image(systemName:icon).font(.system(size:12)); Mono(title.uppercased(),enabled ? Ink.paper : Ink.sub,9)}.frame(maxWidth:.infinity).frame(height:40).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line,lineWidth:0.7)).opacity(enabled ? 1 : 0.53)
        }.foregroundColor(Ink.paper).disabled(!enabled).accessibilityLabel(title)
    }
    @ViewBuilder private func sheetContent(_ item:BenchSheet)->some View {
        switch item {
        case .pause:
            SheetFrame(title:"Circuit paused") {
                Mono(game.run.level.id.uppercased(),Ink.amber)
                Display(game.run.level.name,32)
                HStack {Instrument(label:"Moves",value:digits(game.run.frame.moves));Instrument(label:"Elapsed",value:clockText(game.elapsed))}
                ActionKey(title:"Resume circuit"){sheet=nil}
                ActionKey(title:"Restart circuit",symbol:"arrow.counterclockwise",primary:false){sheet=nil; askRestart=true}
                ActionKey(title:"Save and exit",symbol:"tray.and.arrow.down",primary:false){sheet=nil; nav.exitGame()}
            }.presentationDetents([.medium,.large])
        case .inspect(let i):
            let t=game.run.frame.tiles[i]
            SheetFrame(title:t.part.name) {
                ComponentFigure(part:t.part)
                Mono("SOCKET "+game.run.level.address(i)+"   /   "+(game.state.live.contains(i) ? "LIVE" : "DARK"),accent)
                Text(t.part.note)
                if t.part == .receiver || t.part == .source { Mono(t.family.rawValue.uppercased()+"   /   \(t.units) SIGNAL UNITS",Ink.amber) }
                if let signal=game.state.received[i] {
                    Mono("MEASURED INPUT   I"+String(signal.ion)+"  /  P"+String(signal.pulse),game.state.powered.contains(i) ? Ink.green : Ink.amber)
                }
                if t.locked { Mono("BOLTED IN PLACE") }
            }.foregroundColor(Ink.paper).presentationDetents([.medium,.large])
        case .zoom:
            VStack {
                HStack { Display("BOARD LOUPE",27);Spacer();IconKey(symbol:"xmark",label:"Close"){ sheet=nil } }.padding()
                GeometryReader { g in ScrollView([.horizontal,.vertical]) { board.frame(width:g.size.width*zoom,height:g.size.width*zoom) } }
                HStack { Mono("ZOOM");Slider(value:$zoom,in:1...2.6);Mono(String(format:"%.1f×",zoom)) }.padding()
            }.background(Ink.bg).presentationDetents([.large])
        case .tools:
            SheetFrame(title:"Parts bench") {
                ActionKey(title:"Operate installed parts",primary:false){part=nil;sheet=nil}
                Picker("Signal family",selection:$family){ForEach(Signal.allCases,id:\.self){Text($0.rawValue.capitalized).tag($0)}}.pickerStyle(.segmented)
                Stepper("Signal strength   \(units)",value:$units,in:1...4)
                Stepper("Orientation   \(turn*90)°",value:$turn,in:0...3)
                ForEach(Part.allCases,id:\.self){ p in Button {part=p;sheet=nil} label:{HStack{Mono(p.mark,Ink.amber,15).frame(width:34);Text(p.name);Spacer();Image(systemName:"plus")}.frame(height:38)} }
            }
        case .library:
            SheetFrame(title:"Saved designs") {
                TextField("Design name",text:$designName).textFieldStyle(.roundedBorder)
                ActionKey(title:"Save design"){let name=designName.trimmingCharacters(in:.whitespacesAndNewlines);store.edit{$0.designs[name]=game.run};designName=""}.disabled(designName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                ForEach(store.data.designs.keys.sorted(),id:\.self){name in Button {if let r=store.data.designs[name]{sheet=nil;let next=GameViewModel(run:r,store:store);nav.game=next;next.save(keepTiming:true)}} label:{HStack{Image(systemName:"square.grid.3x3");Text(name);Spacer();Text("Load")}.padding(10)}}
            }
        }
    }
}
struct RestorationScreen: View {
    @ObservedObject var game:GameViewModel
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    @EnvironmentObject var prefs:Preferences
    @Environment(\.accessibilityReduceMotion) var motion
    @State private var revealed=false
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Restoration report",back:{nav.exitGame()})
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    ZStack {
                        Ink.panel; GridPaper()
                        Canvas {c,s in
                            let center=CGPoint(x:s.width/2,y:s.height/2)
                            for i in 0..<4 {
                                let d=CGFloat(48+i*17)
                                c.stroke(Path(ellipseIn:CGRect(x:center.x-d,y:center.y-d,width:2*d,height:2*d)),with:.color(Ink.green.opacity(0.45-Double(i)*0.07)),style:StrokeStyle(lineWidth:i==0 ? 2 : 1,dash:i%2==0 ? [] : [2,6]))
                            }
                            for i in 0..<32 { let a=Double(i)*Double.pi/16;let r=CGFloat(100+(i%3)*6);var p=Path();p.move(to:CGPoint(x:center.x+cos(a)*r,y:center.y+sin(a)*r));p.addLine(to:CGPoint(x:center.x+cos(a)*(r+5),y:center.y+sin(a)*(r+5)));c.stroke(p,with:.color(Ink.green),lineWidth:1) }
                        }.scaleEffect(revealed ? 1 : 0.84)
                        Image(systemName:"bolt.shield.fill").font(.system(size:64)).foregroundColor(Ink.green)
                        VStack { HStack{Mono("SYS  /  VERIFIED",Ink.green,9);Spacer();Mono(game.run.level.id.uppercased(),Ink.sub,9)};Spacer(); HStack{Spacer();Mono("CLOSED CIRCUIT",Ink.green,9)} }.padding(13)
                    }.frame(height:238).clipShape(Cut()).overlay(Cut().strokeBorderLike(Ink.line))
                    TitleBlock(eyebrow:game.run.level.name+"  /  Complete",title:"System restored")
                    HStack {Instrument(label:"Moves",value:digits(game.run.frame.moves));Instrument(label:"Time",value:clockText(game.run.seconds));Instrument(label:"Hints",value:digits(game.run.hints))}.padding(14).background(Ink.panel)
                    SectionLine(label:"Station recovery",trailing:"\(ProgressionSystem.cleared(store.data))%")
                    Meter(fraction:Double(ProgressionSystem.cleared(store.data))/100)
                    ActionKey(title:game.run.mode == .campaign && nav.nextIndex<100 && game.run.level.id != "CB-100" ? "Next circuit" : (game.run.mode == .endless ? "Next signal" : "Return to terminal")){
                        if game.run.mode == .campaign && game.run.level.id != "CB-100", let index=nav.repo.levels.firstIndex(where:{$0.id==game.run.level.id}) { nav.play(nav.repo.levels[min(99,index+1)],.campaign) }
                        else if game.run.mode == .endless { nav.launch(.endless,new:true) }
                        else { nav.exitGame() }
                    }
                    if game.run.mode == .campaign { ActionKey(title:"Deck manifest",symbol:"list.bullet",primary:false){nav.exitGame()} }
                }.padding(18)
            }
        }.onAppear {withAnimation(motion || prefs.reduced ? nil : .easeOut(duration:0.6)){revealed=true}}
    }
}

