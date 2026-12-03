import SwiftUI

struct ComponentFigure: View {
    var part:Part
    var body: some View {
        ZStack {
            Ink.panel; GridPaper(spacing:18)
            Canvas { c,s in
                let mid=CGPoint(x:s.width*0.52,y:s.height*0.5)
                for k in 0..<2 {
                    let r=min(s.height*0.36,s.width*0.25)+CGFloat(k)*8
                    c.stroke(Path(ellipseIn:CGRect(x:mid.x-r,y:mid.y-r,width:2*r,height:2*r)),with:.color(Ink.sub.opacity(0.35)),style:StrokeStyle(lineWidth:0.6,dash:k==0 ? [4,5] : []))
                }
                if part != .source {
                    TraceDrawing.render(c,tile:Tile(part:part),point:mid,size:min(s.height*0.68,s.width*0.45),angle:0,live:Set(part.basePorts),selected:false,fault:false,phase:0.45,accent:Ink.cyan)
                }
            }
            if part == .source { Art("Cell").padding(.vertical,4) }
            VStack {
                HStack { Mono("TECHNICAL PLATE",Ink.cyan,8); Spacer(); Image(systemName:"viewfinder").font(.system(size:14)).foregroundColor(Ink.sub) }
                Spacer()
                HStack { Mono("AST / ENG",Ink.sub,8); Spacer(); Mono(part == .source ? "ISOMETRIC" : "PLAN VIEW",Ink.sub,8) }
            }.padding(12)
        }.frame(height:183).clipShape(Cut()).overlay(Cut().strokeBorderLike(Ink.line))
    }
}
struct ManualScreen: View {
    @EnvironmentObject var nav:Navigator
    @State private var selected:Part = .source
    @State private var index=false
    let parts=Part.allCases.filter{$0 != .empty}
    private var code:String { "EL-"+digits((parts.firstIndex(of:selected) ?? 0)+1) }
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Reference archive",trailing:{index=true},trailingSymbol:"list.bullet",trailingLabel:"Component index")
            ScrollView {
                VStack(alignment:.leading,spacing:15) {
                    TitleBlock(eyebrow:"Engineering archive  /  Vol. 01",title:"Field manual")
                    HStack { Mono("COMPONENT INDEX",Ink.sub,9); Spacer(); Mono(digits((parts.firstIndex(of:selected) ?? 0)+1)+" / 20",Ink.cyan,9) }
                    ScrollViewReader { reader in
                        ScrollView(.horizontal,showsIndicators:false) {
                            HStack(spacing:7) {
                                ForEach(parts,id:\.self) { p in
                                    Button { selected=p } label:{
                                        Mono(p.name.uppercased(),p==selected ? Ink.bg : Ink.sub,9).padding(.horizontal,11).frame(height:32).background(p==selected ? Ink.amber : Ink.panel)
                                    }.id(p)
                                }
                            }
                        }.onChange(of:selected) { p in reader.scrollTo(p,anchor:.center) }
                    }
                    ComponentFigure(part:selected)
                    HStack(alignment:.firstTextBaseline) { Display(selected.name.uppercased(),34,italic:true); Spacer(); Tag(text:code,color:Ink.cyan) }
                    Text(selected.note).font(.system(size:16)).foregroundColor(Ink.paper).fixedSize(horizontal:false,vertical:true)
                    SectionLine(label:"Specifications")
                    HStack { Instrument(label:"Ports",value:digits(selected.basePorts.count)); Instrument(label:"Rotation",value:selected == .fixed || selected == .source || selected == .receiver || selected.period==1 ? "FIXED" : (selected == .relay ? "SWITCH" : "90°")); Instrument(label:"Class",value:selected.directed ? "LOGIC" : (selected == .source ? "SUPPLY" : "PASSIVE")) }.padding(13).background(Ink.panel)
                    ActionKey(title:"Browse all components",symbol:"list.bullet",primary:false){index=true}
                    ActionKey(title:"Practice controls",symbol:"scope",primary:false){nav.launch(.training)}
                }.padding(18)
            }.scrollIndicators(.hidden)
        }.sheet(isPresented:$index) {
            SheetFrame(title:"Component index") {
                ForEach(Array(parts.enumerated()),id:\.offset) { i,p in
                    Button { selected=p;index=false } label:{HStack{Mono("EL-"+digits(i+1),Ink.amber,10);Text(p.name);Spacer();Image(systemName:"arrow.up.right")}.frame(height:35)}.foregroundColor(Ink.paper)
                }
            }
        }
    }
}

