import Foundation
import UIKit
import ImageIO

enum ProfileService {
    static func preview(_ data:Data) throws -> Data {
        guard let source=CGImageSourceCreateWithData(data as CFData,nil),
              CGImageSourceGetCount(source) > 0, CGImageSourceGetType(source) != nil,
              let image=CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:1536
              ] as CFDictionary),
              let result=UIImage(cgImage:image).jpegData(compressionQuality:0.9) else { throw CocoaError(.fileReadCorruptFile) }
        return result
    }
    static func crop(_ data:Data,scale:Double,offset:CGSize,folder:URL) throws -> String {
        guard let image=UIImage(data:data), let cg=image.cgImage else { throw CocoaError(.fileReadCorruptFile) }
        let w=Double(cg.width),h=Double(cg.height),factor=min(w,h)/max(1,scale)
        let x=min(w-factor,max(0,(w-factor)/2-offset.width*factor)), y=min(h-factor,max(0,(h-factor)/2-offset.height*factor))
        guard let cut=cg.cropping(to:CGRect(x:x,y:y,width:factor,height:factor)) else { throw CocoaError(.fileReadCorruptFile) }
        let format=UIGraphicsImageRendererFormat()
        format.scale=1
        format.opaque=true
        let box=CGRect(x:0,y:0,width:512,height:512)
        let output=UIGraphicsImageRenderer(size:box.size,format:format).jpegData(withCompressionQuality:0.82){_ in UIImage(cgImage:cut).draw(in:box)}
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let name=UUID().uuidString+".jpg"
        try output.write(to:folder.appendingPathComponent(name),options:.atomic)
        return name
    }
}

