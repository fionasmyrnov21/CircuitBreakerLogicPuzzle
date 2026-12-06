import SwiftUI

enum TraceDrawing {
    static func render(_ original: GraphicsContext, tile:Tile, point:CGPoint, size:CGFloat, angle:Double, live:Set<Direction>, selected:Bool, fault:Bool, phase:Double, accent:Color, satisfied:Bool = false) {
        var c=original
        c.translateBy(x:point.x,y:point.y)
        c.scaleBy(x:size/100,y:size/100)
        let active = !live.isEmpty, kind=tile.part
        let color = fault ? Ink.red : (active ? accent : Ink.amber)
        func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ fill:Color) { c.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(fill)) }
        func circle(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ fill:Color) { c.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(fill)) }
        func line(_ p:[CGPoint],_ col:Color,_ width:CGFloat) {
            var path=Path(); path.addLines(p); c.stroke(path,with:.color(col),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
        }
        let base=CGRect(x:-47,y:-47,width:94,height:94)
        let body=Cut(cut:7).path(in:base)
        c.fill(body,with:.color(kind == .empty ? Ink.bg.opacity(0.55) : (active ? Color(red:0.065,green:0.164,blue:0.177) : Ink.raised)))
        c.stroke(body,with:.color(selected ? Ink.amber : (fault ? Ink.red : Ink.line)),lineWidth:selected ? 2.8 : 1)
        if kind == .empty {
            for x in [-23.0,23.0] { for y in [-23.0,23.0] { circle(x,y,1.0,Ink.line) } }
            line([CGPoint(x:-4,y:0),CGPoint(x:4,y:0)],Ink.line,1)
            line([CGPoint(x:0,y:-4),CGPoint(x:0,y:4)],Ink.line,1)
            return
        }
        for (x,y) in [(-38.0,-38.0),(37.0,36.0)] {
            circle(x,y,tile.locked ? 2.4 : 1.4,tile.locked ? Ink.sub : Ink.line)
            if tile.locked { rect(x-1.6,y-0.45,3.2,0.9,Ink.bg) }
        }
        if kind == .damaged {
            for i in -2...2 { let x=CGFloat(i)*9; line([CGPoint(x:x-5,y:12),CGPoint(x:x+5,y:-12)],Ink.sub.opacity(0.36),2) }
            return
        }
        if kind == .source || kind == .receiver {
            let code = (tile.family == .ion ? "I" : "P") + String(tile.units)
            c.draw(Text(verbatim:code).font(.system(size:8,weight:.bold,design:.monospaced)).foregroundColor(color),at:CGPoint(x:27,y:-32))
        }
        c.rotate(by:.degrees(angle))
        let ports=kind.basePorts
        func endpoint(_ d:Direction,_ dist:CGFloat) -> CGPoint { CGPoint(x:CGFloat(d.dx)*dist,y:CGFloat(d.dy)*dist) }
        for d in ports {
            let on = live.contains(d.turned(tile.turn))
            let tint = fault ? Ink.red : (on ? accent : Color(red:0.73,green:0.51,blue:0.31))
            let end:CGFloat=(kind == .relay && !tile.on) ? 14 : 0
            let a=endpoint(d,49), b=endpoint(d,end)
            line([a,b],Ink.bg,15)
            if on { line([a,b],tint.opacity(0.20),15) }
            line([a,b],tint.opacity(0.65),9)
            line([a,b],tint,3.5)
            let pad=endpoint(d,38)
            if d.dx==0 { rect(pad.x-6,pad.y-3,12,6,tint) } else { rect(pad.x-3,pad.y-6,6,12,tint) }
            if on && phase>=0 {
                let v=endpoint(d,end+CGFloat(phase)*(48-end)); circle(v.x,v.y,2.4,Ink.paper)
            }
        }
        switch kind {
        case .source,.receiver:
            let tint = kind == .source ? accent : (satisfied ? Ink.green : (active ? Ink.red : Ink.amber))
            let r=CGRect(x:-21,y:-21,width:42,height:42)
            let shell=tile.family == .ion ? Path(roundedRect:r,cornerRadius:kind == .source ? 7 : 20) : Path { p in p.addLines([CGPoint(x:0,y:-25),CGPoint(x:25,y:0),CGPoint(x:0,y:25),CGPoint(x:-25,y:0)]);p.closeSubpath() }
            c.fill(shell,with:.color(Ink.bg)); c.stroke(shell,with:.color(tint),lineWidth:3.3)
            if kind == .source {
                var bolt=Path(); bolt.addLines([CGPoint(x:3,y:-14),CGPoint(x:-9,y:2),CGPoint(x:-2,y:2),CGPoint(x:-4,y:14),CGPoint(x:10,y:-3),CGPoint(x:2,y:-3)]); bolt.closeSubpath()
                c.fill(bolt,with:.color(tint))
            } else {
                c.stroke(Path(ellipseIn:CGRect(x:-11,y:-11,width:22,height:22)),with:.color(tint),lineWidth:2)
                circle(0,0,4,tint)
            }
        case .bridge:
            line([CGPoint(x:-12,y:0),CGPoint(x:12,y:0)],Ink.bg,16)
            line([CGPoint(x:-12,y:0),CGPoint(x:12,y:0)],live.contains(.east.turned(tile.turn)) ? accent : Ink.amber,5)
        case .relay:
            circle(-14,0,4,color); circle(14,0,4,color)
            line([CGPoint(x:-14,y:0),CGPoint(x:14,y:tile.on ? 0 : -14)],color,4)
        case .straight,.fixed,.elbow,.tee,.cross,.splitter:
            circle(0,0,7.4,Ink.bg); circle(0,0,5.6,color); circle(0,0,2.4,Ink.bg)
        default:
            let r=CGRect(x:-18,y:-15,width:36,height:30)
            c.fill(Path(roundedRect:r,cornerRadius:4),with:.color(Ink.bg))
            c.stroke(Path(roundedRect:r,cornerRadius:4),with:.color(color),lineWidth:2)
            c.draw(Text(verbatim:kind.mark).font(.system(size:16,weight:.bold,design:.monospaced)).foregroundColor(color),at:.zero)
            var p=Path(); p.addLines([CGPoint(x:22,y:-6),CGPoint(x:29,y:0),CGPoint(x:22,y:6)]); c.stroke(p,with:.color(color),lineWidth:3)
        }
    }
}
struct CircuitBoard: View {
    @ObservedObject var game:GameViewModel
    let inspect:(Int)->Void
    let press:(Int)->Void
    let reduced:Bool
    let doubleTap:Bool
    let accent:Color
    @Environment(\.scenePhase) var phase
    @State private var spinIndex:Int?
    @State private var spinDate=Date.distantPast
    @State private var spinFrom=0
    var body: some View {
        GeometryReader { g in
            let n=game.run.level.size, side=min(g.size.width,g.size.height), margin=side*0.055, cell=(side-margin-5)/CGFloat(n)
            ZStack(alignment:.topLeading) {
                Ink.bg
                TimelineView(.animation(minimumInterval:1/24,paused:reduced || phase != .active || game.paused || game.run.finished)) { time in
                    Canvas { c,_ in
                        for j in 0..<n {
                            let p=margin+(CGFloat(j)+0.5)*cell
                            let font=Font.system(size:min(9,cell*0.16),weight:.semibold,design:.monospaced)
                            c.draw(Text(String(UnicodeScalar(65+j)!)).font(font).foregroundColor(Ink.sub),at:CGPoint(x:p,y:margin/2))
                            c.draw(Text(String(j+1)).font(font).foregroundColor(Ink.sub),at:CGPoint(x:margin/2,y:p))
                        }
                        for (i,t) in game.run.frame.tiles.enumerated() {
                            let p=CGPoint(x:margin+(CGFloat(i%n)+0.5)*cell,y:margin+(CGFloat(i/n)+0.5)*cell)
                            let ports=Set(t.ports.filter { game.state.livePorts.contains(i*4+$0.rawValue) })
                            let age=time.date.timeIntervalSince(spinDate)
                            let fraction=1-pow(1-min(1,max(0,age/0.18)),3)
                            let angle = !reduced && spinIndex==i && age < 0.18 && t.turn==(spinFrom+1)%4 ? Double(spinFrom)*90+90*fraction : Double(t.turn)*90
                            TraceDrawing.render(c,tile:t,point:p,size:cell,angle:angle,live:ports,selected:game.hint?.index==i || game.run.level.slide.contains(i),fault:game.state.faults.contains(i),phase:reduced ? -1 : (time.date.timeIntervalSinceReferenceDate*0.8).truncatingRemainder(dividingBy:1),accent:accent,satisfied:game.state.powered.contains(i))
                        }
                    }
                }.accessibilityHidden(true)
                ForEach(game.run.frame.tiles.indices,id:\.self) { i in
                    let tile=game.run.frame.tiles[i], level=game.run.level
                    let destinations = game.run.mode == .sandbox ? Direction.allCases.compactMap{level.neighbor(i,$0)} : level.slide.filter{$0 != i}
                    TileTouchSurface(identifier:"tile-\(i)", label:level.address(i)+", "+tile.part.name,
                        value:(game.state.live.contains(i) ? "Live. " : "")+(tile.locked ? "Fixed. " : "")+tile.ports.map { ["north","east","south","west"][$0.rawValue] }.joined(separator:", "),
                        doubleTap:doubleTap, canSlide:(game.run.mode == .sandbox || level.slide.contains(i)) && tile.part != .empty,
                        press:{spinFrom=tile.turn;spinDate=Date();spinIndex=i;press(i)}, inspect:{inspect(i)},
                        drag:{ delta in
                            let x=i%n+Int((delta.x/cell).rounded()), y=i/n+Int((delta.y/cell).rounded())
                            if (0..<n).contains(x),(0..<n).contains(y) { game.slide(i,y*n+x) }
                        }, moveDestinations:destinations.map(level.address), accessibleSlide:{choice in
                            game.slide(i,destinations[choice])
                        }).frame(width:cell,height:cell)
                        .position(x:margin+(CGFloat(i%n)+0.5)*cell,y:margin+(CGFloat(i/n)+0.5)*cell)
                }
            }
        }.aspectRatio(1,contentMode:.fit)
    }
}

