import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import simd

private typealias V = SIMD3<Double>
private let white = V(0.82,0.82,0.73), steel = V(0.33,0.40,0.42), dark = V(0.12,0.16,0.18)
private let gold = V(0.99,0.57,0.18), copper = V(0.69,0.34,0.17), blue = V(0.15,0.34,0.43)
private let ice = V(0.20,0.91,0.97), light = simd_normalize(V(-5,-6,9))
private func sat(_ x: Double) -> Double { max(0,min(1,x)) }
private func fract(_ x: Double) -> Double { x-floor(x) }
private func hash(_ x: Int,_ y: Int) -> Double {
    var a = UInt32(truncatingIfNeeded:x) &* 0x85ebca6b ^ UInt32(truncatingIfNeeded:y) &* 0xc2b2ae35
    a ^= a >> 16
    a = a &* 0x27d4eb2d
    return Double(a ^ (a >> 15)) / 4294967295
}
private func noise(_ x: Double,_ y: Double) -> Double {
    let a = Int(floor(x)), b = Int(floor(y)), u = fract(x), v = fract(y)
    let s = u*u*(3-2*u), t = v*v*(3-2*v)
    return (hash(a,b)*(1-s)+hash(a+1,b)*s)*(1-t)+(hash(a,b+1)*(1-s)+hash(a+1,b+1)*s)*t
}
private func fbm(_ x: Double,_ y: Double) -> Double {
    noise(x,y)*0.51+noise(x*2.03+25,y*2.03)*0.27+noise(x*4.12,y*4.12+9)*0.14+noise(x*8.3,y*8.3)*0.08
}
private struct Shape {
    var c: V, h: V, m: simd_double3x3, color: V
    var style: Int, cylinder: Bool
    var extent: V { abs(m.columns.0)*h.x + abs(m.columns.1)*h.y + abs(m.columns.2)*h.z }
    func hit(_ o: V,_ d: V,_ far: Double) -> (Double,V,V)? {
        let p = m.transpose*(o-c), v = m.transpose*d
        var distance = far, normal = V.zero
        if cylinder {
            let a = v.x*v.x+v.y*v.y, b = p.x*v.x+p.y*v.y, k = b*b-a*(p.x*p.x+p.y*p.y-h.x*h.x)
            if a > 0.0000001 && k >= 0 {
                let t = (-b-sqrt(k))/a, z = p.z+t*v.z
                if t > 0.001 && t < distance && abs(z) <= h.z {
                    distance = t
                    normal = simd_normalize(V(p.x+t*v.x,p.y+t*v.y,0))
                }
            }
            if abs(v.z)>0.000001 {
                let z = v.z < 0 ? h.z : -h.z, t = (z-p.z)/v.z
                let x = p.x+t*v.x, y = p.y+t*v.y
                if t>0.001 && t<distance && x*x+y*y <= h.x*h.x { distance=t; normal=V(0,0,z>0 ? 1 : -1) }
            }
        } else {
            var near = -1e8, end = far
            for j in 0..<3 {
                if abs(v[j]) < 0.0000001 { if abs(p[j])>h[j] { return nil }; continue }
                let a = (-h[j]-p[j])/v[j], b = (h[j]-p[j])/v[j]
                if min(a,b)>near { near=min(a,b); normal = .zero; normal[j] = v[j]<0 ? 1 : -1 }
                end = min(end,max(a,b))
                if near>end { return nil }
            }
            if near>0.001 && near<far { distance=near }
        }
        guard distance < far else { return nil }
        return (distance,m*normal,p+v*distance)
    }
}
private struct Node { var lo: V; var hi: V; var left = -1; var right = -1; var ids: [Int] }
private final class Scene {
    var forms = [Shape](), nodes = [Node]()
    func add(_ c: V,_ h: V,_ tint: V,_ style: Int = 0,_ angle: Double = 0,_ cyl: Bool = false,_ tilt: Double = 0) {
        let m = simd_double3x3(simd_quatd(angle:angle,axis:V(0,0,1))*simd_quatd(angle:tilt,axis:V(0,1,0)))
        forms.append(Shape(c:c,h:h,m:m,color:tint,style:style,cylinder:cyl))
    }
    func bar(_ a: V,_ b: V,_ r: Double,_ tint: V) {
        let axis = b-a, m = simd_double3x3(simd_quatd(from:V(0,0,1),to:simd_normalize(axis)))
        forms.append(Shape(c:(a+b)/2,h:V(r,r,simd_length(axis)/2),m:m,color:tint,style:0,cylinder:true))
    }
    @discardableResult func tree(_ ids: [Int]) -> Int {
        var lo = V(repeating:1e6), hi = -lo
        for i in ids { let s=forms[i], e=s.extent; lo=simd_min(lo,s.c-e); hi=simd_max(hi,s.c+e) }
        let ix=nodes.count
        nodes.append(Node(lo:lo-V(repeating:0.001),hi:hi+V(repeating:0.001),ids:ids.count<6 ? ids : []))
        if ids.count>=6 {
            let e=hi-lo, k=e.x>e.y && e.x>e.z ? 0 : (e.y>e.z ? 1 : 2)
            let sorted=ids.sorted { forms[$0].c[k]<forms[$1].c[k] }, half=ids.count/2
            let l=tree(Array(sorted[..<half])), r=tree(Array(sorted[half...]))
            nodes[ix].left=l; nodes[ix].right=r
        }
        return ix
    }
    func cast(_ o: V,_ d: V,_ maxDist: Double = 100,_ shadow: Bool = false) -> (Int,Double,V,V)? {
        let inv=V(1,1,1)/d
        var limit=maxDist, result: (Int,Double,V,V)?, stack=[0]
        while let i=stack.popLast() {
            let n=nodes[i], a=(n.lo-o)*inv, b=(n.hi-o)*inv, low=simd_min(a,b), high=simd_max(a,b)
            if max(low.x,low.y,low.z,0)>min(high.x,high.y,high.z,limit) { continue }
            if n.left >= 0 { stack.append(n.left); stack.append(n.right); continue }
            for j in n.ids {
                if let (t,normal,p)=forms[j].hit(o,d,limit) {
                    result=(j,t,normal,p); limit=t
                    if shadow { return result }
                }
            }
        }
        return result
    }
}
private func station() -> Scene {
    let s=Scene()
    for ring in 0..<2 {
        let r = ring == 0 ? 3.8 : 2.45, z = ring == 0 ? -0.15 : 1.05
        for i in 0..<48 {
            let a=Double(i)*Double.pi/24, u=V(cos(a),sin(a),0), c=u*r+V(0,0,z)
            s.add(c,V(r*0.068,ring==0 ? 0.39 : 0.23,ring==0 ? 0.29 : 0.16), i%7<2 ? gold : (i%6==0 ? steel : white),1,a+Double.pi/2)
            s.add(c+u*(ring==0 ? 0.396 : 0.234),V(r*0.048,0.025,0.071),dark,0,a+Double.pi/2)
            if i%4 != 0 { s.add(c+u*(ring==0 ? 0.425 : 0.261),V(r*0.038,0.016,0.029),ice,3,a+Double.pi/2) }
            if i%3==0 {
                s.add(c+V(0,0,ring==0 ? 0.32 : 0.19),V(0.085,0.28,0.038),steel,1,a+Double.pi/2)
                s.bar(u*0.64+V(0,0,z-0.18),u*(r-0.27)+V(0,0,z-0.13),0.065,steel)
                if i%6==0 { s.bar(u*0.66+V(0,0,z+0.38),u*(r-0.2)+V(0,0,z),0.085,white) }
            }
        }
    }
    for i in 0..<22 {
        let z=Double(i)*0.20-2.1, r = (i<4 || i>17) ? 0.47 : (i%4 == 0 ? 0.95 : 0.83)
        s.add(V(0,0,z),V(r,r,0.098),i%4==0 ? dark : (i%6<2 ? gold : white),1,0,true)
    }
    for i in 0..<8 {
        let a=Double(i)*Double.pi/4, u=V(cos(a),sin(a),0)
        s.add(u*0.88+V(0,0,0.18),V(0.13,0.19,0.82),i%2==0 ? copper : steel,1,a)
    }
    s.add(V(0,0,2.4),V(0.27,0.27,0.29),steel,1,0,true)
    s.bar(V(0,0,2.6),V(0,0,3.8),0.043,white)
    s.add(V(0,0,3.82),V(0.07,0.07,0.06),gold,3,0,true)
    for side in [-1.0,1.0] {
        s.bar(V(side*0.6,0,-0.65),V(side*6.8,0,-0.65),0.115,gold)
        for k in 0..<4 {
            let x=side*(4.28+Double(k)*0.67)
            for t in [-1.0,1.0] {
                s.add(V(x,t*1.04,-0.67),V(0.306,0.98,0.066),copper,0)
                s.add(V(x,t*1.04,-0.59),V(0.279,0.945,0.023),k%2==0 ? blue : V(0.24,0.37,0.46),2)
            }
        }
        for k in 0..<4 {
            let y=side*(1.55+Double(k)*0.52)
            s.add(V(0,y,-0.60),V(0.37,0.37,0.30),k%3==0 ? copper : white,1,Double.pi/2,true,Double.pi/2)
        }
    }
    return s
}
private func cell() -> Scene {
    let s=Scene()
    for j in -1...1 {
        let x=Double(j)*0.78
        s.add(V(x,0,0),V(0.4,0.4,1.12),gold,1,0,true)
        for z in [-1.04,-0.87,0.84,1.02] { s.add(V(x,0,z),V(0.43,0.43,0.07),dark,1,0,true) }
        s.add(V(x,0,1.22),V(0.23,0.23,0.16),steel,1,0,true)
        s.add(V(x,0,1.40),V(0.16,0.16,0.08),copper,1,0,true)
    }
    for z in [-0.77,0.64] { s.add(V(0,0,z),V(1.24,0.47,0.12),white,1) }
    s.add(V(0,-0.46,-0.03),V(0.67,0.10,0.39),dark,1)
    for j in 0..<5 { s.add(V(Double(j)*0.20-0.4,-0.574,0.035),V(0.065,0.018,0.16),ice,3) }
    return s
}
private func background(_ x: Double,_ y: Double,_ variant: Int) -> V {
    let neb=fbm(x*4.1+3,y*5.7+1)
    var c=V(0.024,0.047,0.071)+V(0.055,0.103,0.119)*pow(neb,2)
    let cx = variant==0 ? 0.88 : 0.10, cy = variant==0 ? -0.30 : -0.76, r = variant==0 ? 0.84 : 1.05
    let px=x-cx, py=y-cy, len=sqrt(px*px+py*py), edge=len-r
    c += V(0.28,0.14,0.065)*exp(-abs(edge)*38)
    if edge < 0 {
        let z=sqrt(max(0,1-(len/r)*(len/r))), lat=(py*0.92+px*0.38)/r
        let gas=fbm(px*13+z*2,lat*54+2*noise(px*7,py*7))
        let belt=(sin(lat*53+gas*2.5)+sin(lat*117+gas*4.9)*0.36)*0.09
        let shade=sat(0.38 - px*0.72+py*0.21+z*0.19)
        c=(V(0.52,0.33,0.19)+V(0.48,0.38,0.30)*(gas+belt))*shade
        c += V(0.44,0.32,0.19)*exp(edge*190)
    } else {
        let xx=x*300, yy=y*300, a=Int(floor(xx)), b=Int(floor(yy))
        if hash(a,b)>0.986 {
            let dx=fract(xx)-0.5, dy=fract(yy)-0.5
            c += V(0.8,0.87,0.89)*(exp(-(dx*dx+dy*dy)*38)*hash(a+13,b))
        }
    }
    return c
}
private func render(_ sc: Scene,_ file: String,_ w: Int,_ h: Int,_ span: Double,_ center: V,_ camera: V,_ kind: Int) {
    sc.nodes=[]
    sc.tree(Array(sc.forms.indices))
    let look=simd_normalize(camera), right=simd_normalize(simd_cross(V(0,0,1),look)), up=simd_cross(look,right)
    let ptr=UnsafeMutablePointer<UInt8>.allocate(capacity:w*h*4)
    defer { ptr.deallocate() }
    DispatchQueue.concurrentPerform(iterations:h) { row in
        for col in 0..<w {
            let x=(Double(col)+0.5)/Double(w), y=(Double(row)+0.5)/Double(h), ht=Double(h)/Double(w)
            let o=center+right*((x-0.5)*span)+up*((0.5-y)*span*ht)+look*28
            var color = kind==2 ? V.zero : background(x,y*ht,kind), alpha: UInt8 = kind==2 ? 0 : 255
            if let (id,t,n,local)=sc.cast(o,-look) {
                alpha=255
                let form=sc.forms[id], p=o-look*t
                let shadow=sc.cast(p+n*0.004,light,25,true) != nil
                let nd=max(0,simd_dot(light,n)), ambient=0.36+0.13*n.z
                var mat=form.color
                let u=abs(n.z)>0.7 ? local.x : (form.cylinder ? atan2(local.y,local.x)*form.h.x : local.x+local.y)
                let v=abs(n.z)>0.7 ? local.y : local.z
                if form.style==1 || form.style==2 {
                    let a = u*(form.style==2 ? 9 : 3.2), b=v*(form.style==2 ? 5 : 4.4)
                    let seam=min(fract(a),1-fract(a),fract(b),1-fract(b))
                    mat *= (form.style==2 && seam<0.042) ? 1.62 : (seam<0.030 ? 0.65 : 0.9+0.14*hash(Int(floor(a))+id,Int(floor(b))))
                }
                let halfVector=simd_normalize(look+light)
                color=mat*(ambient+(shadow ? 0.0 : nd*0.84))+V(0.11,0.17,0.19)*pow(1-max(0,simd_dot(n,look)),3)
                if !shadow { color += V(0.21,0.20,0.16)*pow(max(0,simd_dot(n,halfVector)),22) }
                if form.style==3 { color=mat*1.1 }
            }
            let k=(row*w+col)*4, grain=(hash(col,row)-0.5)*0.012
            for j in 0..<3 { ptr[k+j] = UInt8(sat(color[j]+grain)*255) }
            ptr[k+3]=alpha
        }
    }
    let ctx=CGContext(data:ptr,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    let dst=CGImageDestinationCreateWithURL(URL(fileURLWithPath:file) as CFURL,UTType.png.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(dst,ctx.makeImage()!,nil)
    precondition(CGImageDestinationFinalize(dst))
}
@main
struct RenderArtwork {
    static func main() {
        let root="Circuit Breaker/Resources/"
        render(station(),root+"Orbital.png",1180,940,14.4,V(0,0,0.2),V(5,-9,5.9),0)
        render(station(),root+"Hull.png",1080,620,9.4,V(0.35,0,0.5),V(-4,-9,3.6),1)
        render(station(),root+"Atlas.png",980,760,14.6,V(0,0,0.1),V(1.8,-7,11),2)
        render(cell(),root+"Cell.png",700,640,4.0,V(0,0,0.12),V(3.2,-6.5,3.6),2)
    }
}

