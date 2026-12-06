import SwiftUI

struct AtlasScreen: View {
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    @EnvironmentObject var prefs:Preferences
    @Environment(\.accessibilityReduceMotion) var motion
    @Environment(\.scenePhase) var phase
    @State private var sector = 0
    private let pins: [CGPoint] = [.init(x:0.31,y:0.60),.init(x:0.59,y:0.72),.init(x:0.74,y:0.52),.init(x:0.62,y:0.31),.init(x:0.39,y:0.34),.init(x:0.24,y:0.43),.init(x:0.81,y:0.65),.init(x:0.51,y:0.41),.init(x:0.45,y:0.56),.init(x:0.53,y:0.54)]
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Survey instruments")
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    TitleBlock(eyebrow:"Orbital cartography  /  A-01",title:"Station atlas")
                    ZStack {
                        Ink.panel; GridPaper(spacing:22)
                        GeometryReader { g in
                            let w=g.size.width,h=g.size.height
                            Art("Atlas").padding(.horizontal,5)
                            TimelineView(.animation(minimumInterval:1/12,paused:motion || prefs.reduced || phase != .active)) { time in
                                Canvas { ctx,_ in
                                    let a=motion || prefs.reduced ? 0.6 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:20)*0.314
                                    let rect=CGRect(x:w*0.07,y:h*0.18,width:w*0.86,height:h*0.65)
                                    ctx.stroke(Path(ellipseIn:rect),with:.color(Ink.sub.opacity(0.35)),style:StrokeStyle(lineWidth:0.7,dash:[3,5]))
                                    let p=CGPoint(x:rect.midX+cos(a)*rect.width/2,y:rect.midY+sin(a)*rect.height/2)
                                    ctx.fill(Path(ellipseIn:CGRect(x:p.x-2,y:p.y-2,width:4,height:4)),with:.color(Ink.cyan))
                                }
                            }.allowsHitTesting(false)
                            ForEach(pins.indices,id:\.self) { i in
                                let tint = sector==i ? Ink.amber : (ProgressionSystem.count(i,store.data)==10 ? Ink.green : Ink.sub)
                                Button { sector=i; nav.page = .deck(i) } label:{
                                    Text(digits(i+1)).font(.system(size:8,weight:.bold,design:.monospaced)).foregroundColor(sector==i ? Ink.bg : tint)
                                        .frame(width:22,height:16).background(sector==i ? tint : Ink.bg).overlay(Rectangle().strokeBorder(tint,lineWidth:0.8)).padding(5)
                                }.accessibilityLabel("Select "+nav.repo.decks[i].name).position(x:w*pins[i].x,y:h*pins[i].y)
                            }
                        }
                        VStack {
                            HStack { Mono("FIG. 02   TOPOLOGY",Ink.cyan,9); Spacer(); Image(systemName:"viewfinder").foregroundColor(Ink.sub) }
                            Spacer()
                            HStack { Mono("ASTERION  /  TOPSIDE",Ink.paper,8); Spacer(); Mono("10 NODES",Ink.sub,8) }
                        }.padding(12).allowsHitTesting(false)
                    }.frame(height:240).clipShape(Cut()).overlay(Cut().strokeBorderLike(Ink.line))
                    HStack { SectionLine(label:"Deck registry",trailing:digits(ProgressionSystem.cleared(store.data)/10)+" / 10 ONLINE") }
                    ForEach(0..<10,id:\.self) { i in
                        Button {
                            sector=i
                            nav.page = .deck(i)
                        } label:{
                            HStack(spacing:12) {
                                Mono(digits(i+1),sector==i ? Ink.amber : Ink.sub,14).frame(width:30)
                                Rectangle().fill(Ink.line).frame(width:1,height:26)
                                VStack(alignment:.leading,spacing:3) {
                                    Display(nav.repo.decks[i].name,21)
                                    Mono(nav.repo.decks[i].subsystem.uppercased(),Ink.sub,8)
                                }
                                Spacer()
                                let count=ProgressionSystem.count(i,store.data)
                                if i*10<=nav.nextIndex { Mono("\(count)/10",Ink.cyan,10) }
                                else { Image(systemName:"lock.fill").font(.system(size:11)).foregroundColor(Ink.sub) }
                                Image(systemName:"chevron.right").font(.system(size:10,weight:.bold)).foregroundColor(Ink.sub)
                            }.padding(.horizontal,12).padding(.vertical,9).background(i==sector ? Ink.raised : Ink.panel)
                        }.accessibilityLabel(nav.repo.decks[i].name)
                    }
                }.padding(.horizontal,18).padding(.vertical,9)
            }.scrollIndicators(.hidden)
        }.onAppear { sector=nav.nextIndex/10 }
    }
}
struct DeckScreen: View {
    var sector:Int
    @State private var lockedIndex:Int?
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Campaign archive",back:{nav.open(.atlas)})
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    ZStack(alignment:.bottomLeading) {
                        OrbitalPlate(name:"Hull")
                        LinearGradient(colors:[.clear,Ink.bg.opacity(0.94)],startPoint:.top,endPoint:.bottom)
                        VStack(alignment:.leading,spacing:3) { Tag(text:"DECK  "+digits(sector+1)+"  /  10"); Display(nav.repo.decks[sector].name.uppercased(),37,italic:true) }.padding(15)
                    }.frame(height:190).clipShape(Cut()).overlay(Cut().strokeBorderLike(Ink.line))
                    Text(nav.repo.decks[sector].story).font(.system(size:14)).foregroundColor(Ink.sub)
                    SectionLine(label:"Mission manifest",trailing:"\(ProgressionSystem.count(sector,store.data)) / 10 RESTORED")
                    ForEach(0..<10,id:\.self) { j in
                        let index=sector*10+j, l=nav.repo.levels[index], unlocked=index<=nav.nextIndex
                        let record=store.data.records[l.id]
                        Button { if unlocked { store.edit{$0.introduced=true}; nav.play(l,.campaign) } else { lockedIndex=index } } label:{
                            HStack(spacing:14) {
                                ZStack { Cut(cut:5).stroke(unlocked ? Ink.amber : Ink.line,lineWidth:1); Mono(digits(j+1),unlocked ? Ink.amber : Ink.sub,15) }.frame(width:40,height:37)
                                VStack(alignment:.leading,spacing:3) { Display(l.name,22); Mono(l.id+"   /   \(l.size) × \(l.size)",Ink.sub,9) }
                                Spacer()
                                if let record { Mono(clockText(record.time),Ink.green,10) }
                                Image(systemName:record != nil ? "checkmark.circle.fill" : (unlocked ? "arrow.up.right" : "lock.fill")).foregroundColor(unlocked ? Ink.amber : Ink.sub).font(.system(size:13))
                            }.padding(12).background(unlocked ? Ink.raised : Ink.panel)
                        }.accessibilityLabel(l.name+(unlocked ? "" : ", locked"))
                    }
                }.padding(18)
            }.scrollIndicators(.hidden)
        }.sheet(isPresented:Binding(get:{lockedIndex != nil},set:{if !$0{lockedIndex=nil}})) {
            if let index=lockedIndex {
                SheetFrame(title:nav.repo.levels[index].name) {
                    Tag(text:"LOCKED  /  "+nav.repo.levels[index].id)
                    Text("Complete "+nav.repo.levels[index-1].name+" to access this circuit.").foregroundColor(Ink.paper)
                    ActionKey(title:"Current mission"){lockedIndex=nil;nav.campaign()}
                }.presentationDetents([.medium])
            }
        }
    }
}
