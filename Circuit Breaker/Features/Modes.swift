import SwiftUI

struct ModeArt: View {
    let kind:Int
    let tint:Color
    var body: some View {
        Canvas { ctx,s in
            var c=ctx
            c.scaleBy(x:s.width/110,y:s.height/78)
            func line(_ points:[CGPoint],_ color:Color,_ width:CGFloat=1) {
                var p=Path(); p.addLines(points); c.stroke(p,with:.color(color),lineWidth:width)
            }
            for i in 0..<12 {
                let t=Double(i)/11
                var pts=[CGPoint]()
                for j in 0...100 {
                    let a=Double(j)*Double.pi/50
                    let x:Double, y:Double
                    switch kind {
                    case 0:
                        x=53+40*cos(a)/(1+pow(sin(a),2)); y=36+36*sin(a)*cos(a)/(1+pow(sin(a),2)) + t*9
                    case 1:
                        let r=11+t*24
                        x=53+r*cos(a); y=40+sin(a)*r*(0.39+t*0.48)
                    case 2:
                        x=15+t*76+sin(a)*4; y=39+(1-t)*sin(a)*31
                    default:
                        let edge=Double(j)/100*4, part=Int(edge)%4, f=edge-floor(edge)
                        let corners=[CGPoint(x:13,y:38),CGPoint(x:55,y:18),CGPoint(x:95,y:37),CGPoint(x:55,y:57)]
                        let p=corners[part],q=corners[(part+1)%4]
                        x=p.x+(q.x-p.x)*f; y=p.y+(q.y-p.y)*f+t*12-6
                    }
                    pts.append(CGPoint(x:x,y:y))
                }
                line(pts,tint.opacity(0.23+0.70*t),i==11 ? 1.6 : 0.8)
            }
        }.accessibilityHidden(true)
    }
}
struct ModesScreen: View {
    @EnvironmentObject var nav:Navigator
    @EnvironmentObject var store:StationStore
    @State private var lockedMode:Mode?
    let modes:[Mode]=[.endless,.daily,.timed,.sandbox]
    let descriptions=["Uncharted, seed-built circuits.","One shared circuit per local date.","Race your best time on a fixed circuit.","Build and test your own schematics."]
    let colors=[Ink.cyan,Ink.amber,Ink.green,Color(red:0.72,green:0.62,blue:0.98)]
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Auxiliary programs",back:{nav.cancelGeneration(); nav.open(.command)})
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    TitleBlock(eyebrow:"Operations  /  Program directory",title:"Game modes")
                    ForEach(modes.indices,id:\.self) { i in
                        let m=modes[i], required=ProgressionSystem.required(m), n=ProgressionSystem.cleared(store.data)
                        let available=n>=required
                        Button { if available { nav.launch(m) } else { lockedMode=m } } label:{
                            HStack(spacing:12) {
                                ZStack { GridPaper(spacing:12); ModeArt(kind:i,tint:colors[i]) }.frame(width:84,height:84).background(colors[i].opacity(0.045))
                                VStack(alignment:.leading,spacing:5) {
                                    Mono("PROGRAM  /  "+digits(i+1),colors[i],8)
                                    Display(m.rawValue,25)
                                    Text(descriptions[i]).font(.system(size:12)).foregroundColor(Ink.sub).fixedSize(horizontal:false,vertical:true)
                                    Mono(available ? "LAUNCH  ↗" : "UNLOCK  ·  \(n)/\(required) CLEARED",available ? colors[i] : Ink.sub,8)
                                }
                                Spacer(minLength:0)
                                Image(systemName:available ? "arrow.up.right" : "lock").font(.system(size:11)).foregroundColor(Ink.sub)
                            }.padding(11).background(Cut().fill(Ink.panel)).overlay(Cut().strokeBorderLike(Ink.line))
                        }.disabled(nav.busy).accessibilityLabel(m.rawValue)
                    }
                    if nav.busy { HStack { ProgressView(); Mono("ASSEMBLING CIRCUIT"); Spacer(); Button("Cancel"){nav.cancelGeneration()} } }
                    if let daily=store.data.records["daily-"+LevelRepository.day()] { Mono("DAILY BEST   "+clockText(daily.time)+"   /   \(daily.moves) MOVES",Ink.cyan) }
                    if let best=store.data.records["trial-"+String(min(9,ProgressionSystem.cleared(store.data)/10))] { Mono("TIME ATTACK BEST   "+clockText(best.time),Ink.green) }
                }.padding(18)
            }
        }.sheet(isPresented:Binding(get:{lockedMode != nil},set:{if !$0{lockedMode=nil}})) {
            if let mode=lockedMode, let i=modes.firstIndex(of:mode) {
                SheetFrame(title:mode.rawValue) {
                    ModeArt(kind:i,tint:colors[i]).frame(height:90)
                    Text(descriptions[i]).foregroundColor(Ink.paper)
                    Text("Restore "+String(ProgressionSystem.required(mode))+" campaign circuits to enable this program.").foregroundColor(Ink.sub)
                    ActionKey(title:"Return to campaign") { lockedMode=nil; nav.campaign() }
                }.presentationDetents([.medium])
            }
        }
    }
}
