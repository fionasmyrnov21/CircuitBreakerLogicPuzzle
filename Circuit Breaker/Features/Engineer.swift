import SwiftUI
import PhotosUI

struct SuitPatch: View {
    var body: some View {
        Canvas { ctx,s in
            var c=ctx
            c.scaleBy(x:s.width/120,y:s.height/120)
            func poly(_ pts:[CGPoint],_ col:Color,_ rim:Color = .clear) {
                var p=Path();p.addLines(pts);p.closeSubpath();c.fill(p,with:.color(col));c.stroke(p,with:.color(rim),lineWidth:1.6)
            }
            func pts(_ a:[Double])->[CGPoint] {stride(from:0,to:a.count,by:2).map{CGPoint(x:a[$0],y:a[$0+1])}}
            poly(pts([60,3,111,30,111,87,60,117,9,87,9,30]),Ink.bg,Ink.amber)
            poly(pts([60,10,104,34,104,83,60,109,16,83,16,34]),Ink.raised,Ink.line)
            poly(pts([24,85,32,75,45,71,77,71,91,76,98,86,60,106]),Ink.amber)
            poly(pts([40,71,32,61,33,40,40,29,53,22,69,22,83,30,89,44,86,62,77,73,71,82,52,84]),Ink.paper,Ink.bg)
            poly(pts([41,39,53,32,72,33,82,39,83,51,75,62,58,66,42,60,37,48]),Ink.bg,Ink.sub)
            poly(pts([42,41,53,35,70,36,77,40,58,40,43,51]),Ink.cyan.opacity(0.8))
            poly(pts([51,69,64,70,77,65,73,74,60,79,51,76]),Ink.line)
            for x in [30.0,84.0] { poly(pts([x,43,x+6,42,x+6,59,x,61]),Ink.amber,Ink.bg) }
            poly(pts([38,79,49,85,46,95,37,90]),Ink.bg)
            poly(pts([82,78,73,85,76,96,85,90]),Ink.bg)
        }.accessibilityLabel("Engineer flight patch")
    }
}
enum PersonnelSheet:String,Identifiable {case edit,achievements,statistics;var id:String{rawValue}}
struct EngineerScreen: View {
    @EnvironmentObject var store:StationStore
    @EnvironmentObject var nav:Navigator
    @State private var sheet:PersonnelSheet?
    var body: some View {
        VStack(spacing:0) {
            Mast(label:"Personnel registry",trailing:{nav.page = .settings})
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    TitleBlock(eyebrow:"Crew manifest  /  Flight division",title:"Engineer ID")
                    ZStack {
                        Ink.panel;GridPaper(spacing:19)
                        VStack(spacing:12) {
                            HStack{Mono("ASTERION  /  CREW ACCESS",Ink.amber,9);Spacer();Image(systemName:"wave.3.right").foregroundColor(Ink.sub)}
                            HStack(spacing:15) {
                                if let name=store.data.engineer.portrait,let img=UIImage(contentsOfFile:store.disk.folder.appendingPathComponent(name).path) {
                                    Image(uiImage:img).resizable().scaledToFill().frame(width:96,height:96).clipped()
                                } else {SuitPatch().frame(width:99,height:99)}
                                VStack(alignment:.leading,spacing:4) {
                                    Mono("CALLSIGN",Ink.sub,8)
                                    Display(store.data.engineer.name,26)
                                    Tag(text:"REPAIR DIVISION",color:Ink.cyan)
                                }
                                Spacer(minLength:0)
                            }
                            HStack {
                                Canvas {c,s in var x:CGFloat=0;for i in 0..<45{let w=CGFloat((i*7+i/3)%3+1);c.fill(Path(CGRect(x:x,y:0,width:w,height:s.height)),with:.color(Ink.paper));x+=w+1.6} }.frame(width:133,height:15)
                                Spacer();Mono("CB  /  04-17",Ink.sub,9)
                            }
                        }.padding(15)
                    }.clipShape(Cut()).overlay(Cut().strokeBorderLike(Ink.line))
                    ActionKey(title:"Edit engineer ID",symbol:"pencil",primary:false){sheet = .edit}
                    SectionLine(label:"Service record",trailing:"OFFLINE")
                    HStack{Instrument(label:"Decks",value:"\(ProgressionSystem.cleared(store.data)/10)/10");Instrument(label:"Circuits",value:digits(ProgressionSystem.cleared(store.data)));Instrument(label:"Recovery",value:"\(ProgressionSystem.cleared(store.data))%",tint:Ink.cyan)}.padding(14).background(Ink.panel)
                    HStack(spacing:10){OperationCard(icon:"hexagon",title:"Distinctions",detail:"ACHIEVEMENTS",accent:Ink.amber){sheet = .achievements};OperationCard(icon:"chart.bar",title:"Flight log",detail:"STATISTICS",accent:Ink.cyan){sheet = .statistics}}
                }.padding(18)
            }.scrollIndicators(.hidden)
        }.sheet(item:$sheet){ s in
            switch s {
            case .edit:ProfileEditor()
            case .achievements:
                SheetFrame(title:"Distinctions"){
                    ForEach(Array(ProgressionSystem.achievementList(store.data).enumerated()),id:\.offset){_,item in
                        HStack(spacing:12){Image(systemName:item.3).foregroundColor(item.2 ? Ink.amber : Ink.sub).frame(width:35);VStack(alignment:.leading){Display(item.0,22);Text(item.1).font(.caption).foregroundColor(Ink.sub)};Spacer();Image(systemName:item.2 ? "checkmark" : "lock").foregroundColor(item.2 ? Ink.green : Ink.sub)}.padding(10).background(Ink.panel)
                    }
                }
            case .statistics:
                SheetFrame(title:"Flight log"){
                    let records=store.data.records
                    HStack{Instrument(label:"Solutions",value:String(records.values.reduce(0){$0+$1.clears}));Instrument(label:"Hints used",value:String(store.data.hintCount));Instrument(label:"Play time",value:clockText(store.data.totalSeconds))}
                    SectionLine(label:"Personal bests")
                    if records.isEmpty { Text("Restore a circuit to record your first personal best.").foregroundColor(Ink.sub) }
                    ForEach(records.keys.sorted(),id:\.self){key in if let r=records[key]{HStack{Mono(key.uppercased(),Ink.paper);Spacer();Mono("\(r.moves) MOVES");Mono(clockText(r.time),Ink.cyan)}.padding(.vertical,5)}}
                }
            }
        }
    }
}
struct ProfileEditor: View {
    @EnvironmentObject var store:StationStore
    @Environment(\.dismiss) var dismiss
    @State private var name=""
    @FocusState private var editingName:Bool
    @State private var photo:PhotosPickerItem?
    @State private var preview:Data?
    @State private var cached:UIImage?
    @State private var remove=false
    @State private var zoom=1.0
    @State private var offset=CGSize.zero
    @State private var anchor=CGSize.zero
    @State private var message=""
    @State private var busy=false
    private let side:CGFloat=192
    var body: some View {
        SheetFrame(title:"Edit engineer ID") {
            Mono("CALLSIGN",Ink.amber)
            HStack {
                TextField("Field Engineer",text:$name).focused($editingName).submitLabel(.done).onSubmit{editingName=false}
                if !name.isEmpty { Button { name=""; editingName=true } label:{Image(systemName:"xmark.circle.fill").foregroundColor(Ink.sub).padding(6)}.accessibilityLabel("Clear callsign") }
            }.padding(.horizontal,10).frame(height:44).background(Ink.raised)
            HStack {Spacer(); ZStack {
                Ink.panel
                if let img=cached {
                    let f=max(side/img.size.width,side/img.size.height)*zoom
                    Image(uiImage:img).resizable().frame(width:img.size.width*f,height:img.size.height*f).offset(x:offset.width*side,y:offset.height*side)
                } else {SuitPatch().padding(12)}
            }.frame(width:side,height:side).clipped().contentShape(Rectangle()).gesture(DragGesture().onChanged{v in
                guard preview != nil else{return}
                offset=clamped(CGSize(width:anchor.width+v.translation.width/side,height:anchor.height+v.translation.height/side))
            }.onEnded{_ in anchor=offset});Spacer() }
            PhotosPicker(selection:$photo,matching:.images){Label(cached == nil ? "Select photo" : "Replace photo",systemImage:"photo.on.rectangle").frame(maxWidth:.infinity).frame(height:42).background(Ink.raised)}
            if preview != nil { HStack{Mono("CROP ZOOM");Slider(value:$zoom,in:1...3)};Text("Drag the image to frame your portrait.").font(.caption).foregroundColor(Ink.sub) }
            if cached != nil { Button("Remove photo",role:.destructive){photo=nil;preview=nil;cached=nil;remove=true} }
            if !message.isEmpty {Text(message).font(.caption).foregroundColor(Ink.amber)}
            ActionKey(title:busy ? "Processing" : "Save ID"){save()}.disabled(busy)
        }.onAppear {
            name=store.data.engineer.name
            if let p=store.data.engineer.portrait {cached=UIImage(contentsOfFile:store.disk.folder.appendingPathComponent(p).path)}
        }.task(id:photo) {
            guard let item=photo else{busy=false;return}
            busy=true
            do {
                guard let bytes=try await item.loadTransferable(type:Data.self) else{throw CocoaError(.fileReadCorruptFile)}
                let data=try await Task.detached{try ProfileService.preview(bytes)}.value
                guard !Task.isCancelled else{return}
                preview=data;cached=UIImage(data:data);remove=false;zoom=1;offset = .zero;anchor = .zero;message=""
            } catch { if !Task.isCancelled {message="This image could not be opened. Choose another photo."} }
            if !Task.isCancelled {busy=false}
        }.onChange(of:zoom){_ in offset=clamped(offset);anchor=offset}
    }
    private func clamped(_ o:CGSize)->CGSize {
        guard let im=cached else{return .zero}
        let f=max(side/im.size.width,side/im.size.height)*zoom
        let x=max(0,(im.size.width*f/side-1)/2),y=max(0,(im.size.height*f/side-1)/2)
        return CGSize(width:min(x,max(-x,o.width)),height:min(y,max(-y,o.height)))
    }
    private func save() {
        busy=true
        let cropped=preview,scale=zoom,shift=offset,folder=store.disk.folder
        Task {
            do {
                var file=remove ? nil : store.data.engineer.portrait
                if let cropped {file=try await Task.detached{try ProfileService.crop(cropped,scale:scale,offset:shift,folder:folder)}.value}
                let clean=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(28))
                let engineer=Engineer(name:clean.isEmpty ? "Field Engineer" : clean,portrait:file)
                if store.updateProfile(engineer) {dismiss()} else {message="Your ID could not be saved."}
            } catch {message="The portrait could not be saved. Check free space and try again."}
            busy=false
        }
    }
}

