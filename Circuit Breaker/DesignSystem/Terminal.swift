import SwiftUI

enum Ink {
    static let bg = Color(red:0.027,green:0.050,blue:0.073)
    static let panel = Color(red:0.056,green:0.090,blue:0.115)
    static let raised = Color(red:0.092,green:0.135,blue:0.157)
    static let line = Color(red:0.173,green:0.231,blue:0.251)
    static let paper = Color(red:0.918,green:0.942,blue:0.918)
    static let sub = Color(red:0.61,green:0.686,blue:0.706)
    static let amber = Color(red:1,green:0.665,blue:0.295)
    static let cyan = Color(red:0.24,green:0.88,blue:0.91)
    static let green = Color(red:0.36,green:0.95,blue:0.65)
    static let red = Color(red:1,green:0.35,blue:0.39)
}
func digits(_ n: Int) -> String { String(format:"%02d",n) }
func clockText(_ value: Double) -> String {
    let n = Int(max(0,value))
    return String(format:"%02d:%02d",n/60,n%60)
}
struct Cut: Shape {
    var cut: CGFloat = 12
    func path(in r: CGRect) -> Path {
        var p=Path()
        p.move(to:CGPoint(x:r.minX,y:r.minY)); p.addLine(to:CGPoint(x:r.maxX,y:r.minY))
        p.addLine(to:CGPoint(x:r.maxX,y:r.maxY-cut)); p.addLine(to:CGPoint(x:r.maxX-cut,y:r.maxY))
        p.addLine(to:CGPoint(x:r.minX,y:r.maxY)); p.closeSubpath()
        return p
    }
}
struct Mono: View {
    let value: String
    var color: Color
    var size: CGFloat
    init(_ value: String,_ color: Color = Ink.sub,_ size: CGFloat = 10) { self.value=value; self.color=color; self.size=size }
    var body: some View { Text(verbatim:value).font(.system(size:size,weight:.semibold,design:.monospaced)).tracking(size*0.095).foregroundColor(color) }
}
struct Display: View {
    let value: String
    var size: CGFloat
    var italic: Bool
    init(_ value: String,_ size: CGFloat = 36,italic: Bool = false) { self.value=value; self.size=size; self.italic=italic }
    var body: some View { Text(verbatim:value).font(.custom(italic ? "AvenirNextCondensed-HeavyItalic" : "AvenirNextCondensed-Heavy",fixedSize:size)).tracking(-size*0.038).foregroundColor(Ink.paper).fixedSize(horizontal:false,vertical:true) }
}
struct BrandMark: View {
    var color = Ink.amber
    var body: some View {
        Canvas { ctx,s in
            var c=ctx
            c.scaleBy(x:s.width/42,y:s.height/40)
            let polygons: [[CGPoint]] = [[CGPoint(x:18,y:3),CGPoint(x:39,y:3),CGPoint(x:34,y:10),CGPoint(x:20,y:10),CGPoint(x:9,y:26),CGPoint(x:14,y:33),CGPoint(x:8,y:39),CGPoint(x:0,y:26)],
                                          [CGPoint(x:24,y:15),CGPoint(x:40,y:15),CGPoint(x:25,y:37),CGPoint(x:12,y:37),CGPoint(x:17,y:30),CGPoint(x:22,y:30),CGPoint(x:28,y:22),CGPoint(x:19,y:22)]]
            for a in polygons { var p=Path(); p.addLines(a); p.closeSubpath(); c.fill(p,with:.color(color)) }
        }.accessibilityHidden(true)
    }
}
struct GridPaper: View {
    var spacing: CGFloat = 22
    var body: some View {
        Canvas { c,s in
            var p=Path()
            for x in stride(from:0,to:s.width,by:spacing) { p.move(to:CGPoint(x:x,y:0)); p.addLine(to:CGPoint(x:x,y:s.height)) }
            for y in stride(from:0,to:s.height,by:spacing) { p.move(to:CGPoint(x:0,y:y)); p.addLine(to:CGPoint(x:s.width,y:y)) }
            c.stroke(p,with:.color(Ink.line.opacity(0.39)),lineWidth:0.55)
        }.accessibilityHidden(true)
    }
}
struct Art: View {
    let name: String
    init(_ name: String) { self.name=name }
    var body: some View {
        GeometryReader { g in
            if let img=ArtworkCache.image(name) {
                Image(uiImage:img).resizable().aspectRatio(contentMode:.fit).frame(width:g.size.width,height:g.size.height)
            }
        }.accessibilityHidden(true)
    }
}
enum ArtworkCache {
    static let cache = NSCache<NSString,UIImage>()
    static func image(_ name:String) -> UIImage? {
        if let item=cache.object(forKey:name as NSString) { return item }
        guard let url=Bundle.main.url(forResource:name,withExtension:"png"), let im=UIImage(contentsOfFile:url.path) else { return nil }
        cache.setObject(im,forKey:name as NSString)
        return im
    }
}
struct OrbitalPlate: View {
    let name: String
    var align: Alignment = .center
    var body: some View {
        GeometryReader { g in
            if let img=ArtworkCache.image(name) {
                Image(uiImage:img).resizable().aspectRatio(contentMode:.fill).frame(width:g.size.width,height:g.size.height,alignment:align).clipped()
            }
        }.accessibilityHidden(true)
    }
}
struct IconKey: View {
    let symbol: String
    let label: String
    var tint = Ink.paper
    var action: () -> Void
    var body: some View {
        Button(action:action) { Image(systemName:symbol).font(.system(size:15,weight:.semibold)).foregroundColor(tint).frame(width:42,height:40).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line,lineWidth:0.8)) }
            .accessibilityLabel(label)
    }
}
struct ActionKey: View {
    let title: String
    var symbol = "arrow.up.right"
    var primary = true
    let action: () -> Void
    var body: some View {
        Button(action:action) {
            HStack(spacing:12) {
                if primary { Image(systemName:"arrowtriangle.right.fill").font(.system(size:13)) }
                Text(verbatim:title.uppercased()).font(.custom("AvenirNextCondensed-Bold",fixedSize:18)).tracking(1.1)
                Spacer()
                Image(systemName:symbol).font(.system(size:15,weight:.bold))
            }.padding(.horizontal,18).frame(height:52).foregroundColor(primary ? Ink.bg : Ink.paper)
                .background(Cut(cut:9).fill(primary ? Ink.amber : Ink.raised)).overlay(Cut(cut:9).strokeBorderLike(primary ? Ink.amber : Ink.line))
        }.accessibilityLabel(title)
    }
}
extension Shape {
    func strokeBorderLike(_ color:Color) -> some View { stroke(color,lineWidth:0.8) }
}
struct SectionLine: View {
    var label: String
    var trailing = ""
    var body: some View {
        HStack(spacing:9) {
            Rectangle().fill(Ink.amber).frame(width:3,height:9)
            Mono(label.uppercased(),Ink.paper)
            Rectangle().fill(Ink.line).frame(height:0.7)
            if !trailing.isEmpty { Mono(trailing,Ink.sub,9) }
        }
    }
}
struct Mast: View {
    var label: String
    var symbol = "chevron.left"
    var back: (() -> Void)?
    var trailing: (() -> Void)?
    var trailingSymbol = "slider.horizontal.3"
    var trailingLabel = "Settings"
    var body: some View {
        HStack(spacing:10) {
            if let back { IconKey(symbol:symbol,label:"Back",action:back) }
            else { BrandMark().frame(width:32,height:31) }
            VStack(alignment:.leading,spacing:1) {
                Text("ASTERION").font(.system(size:14,weight:.heavy)).tracking(2.4).foregroundColor(Ink.paper)
                Mono(label.uppercased(),Ink.sub,8)
            }
            Spacer()
            if let trailing { IconKey(symbol:trailingSymbol,label:trailingLabel,action:trailing) }
            else { HStack(spacing:6) { Circle().fill(Ink.cyan).frame(width:5,height:5); Mono("LOCAL LINK",Ink.sub,8) } }
        }.padding(.horizontal,19).frame(height:53)
    }
}
struct TitleBlock: View {
    let eyebrow: String, title: String
    var body: some View {
        VStack(alignment:.leading,spacing:3) { Mono(eyebrow.uppercased(),Ink.amber,10); Display(title.uppercased(),41,italic:true) }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct Tag: View {
    let text: String
    var color = Ink.amber
    var body: some View { Mono(text,color,9).padding(.horizontal,7).padding(.vertical,4).background(color.opacity(0.10)).overlay(Rectangle().strokeBorder(color.opacity(0.44),lineWidth:0.7)) }
}
struct Instrument: View {
    let label: String, value: String
    var tint = Ink.paper
    var body: some View {
        VStack(alignment:.leading,spacing:3) {
            Mono(label.uppercased(),Ink.sub,8)
            Text(verbatim:value).font(.system(size:19,weight:.bold,design:.monospaced)).foregroundColor(tint).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct Meter: View {
    let fraction: Double
    var segments = 30
    var body: some View {
        HStack(spacing:3) {
            ForEach(0..<segments,id:\.self) { i in Rectangle().fill(Double(i)<fraction*Double(segments) ? Ink.cyan : Ink.line).frame(maxWidth:.infinity) }
        }.frame(height:5)
    }
}
struct SheetFrame<Content:View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack {
            Ink.bg.ignoresSafeArea()
            VStack(spacing:10) {
                HStack { Display(title.uppercased(),29,italic:true); Spacer(); IconKey(symbol:"xmark",label:"Close"){dismiss()} }
                ScrollView { VStack(alignment:.leading,spacing:17) { content }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,20) }
            }.padding(20)
        }.preferredColorScheme(.dark)
    }
}

