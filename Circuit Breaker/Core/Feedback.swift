import Combine
import SwiftUI
import AVFoundation
import UIKit

@MainActor
final class Preferences: ObservableObject {
    @AppStorage("fx.sound") var sound = true
    @AppStorage("fx.volume") var volume = 0.5
    @AppStorage("fx.haptics") var haptics = true
    @AppStorage("fx.reduced") var reduced = false
    @AppStorage("display.highContrast") var contrast = false
    @AppStorage("control.doubleTap") var doubleTap = false
    @AppStorage("display.theme") var theme = 0
}
@MainActor
final class Feedback {
    static let shared = Feedback()
    private var player: AVAudioPlayer?
    private var waves = [Bool:Data]()
    func play(_ settings: Preferences,success: Bool = false) {
        if settings.haptics {
            if success { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            else { UIImpactFeedbackGenerator(style:.light).impactOccurred() }
        }
        guard settings.sound else { return }
        if waves[success] == nil { waves[success] = tone(success) }
        guard let data = waves[success] else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient,options:[.mixWithOthers])
            player = try AVAudioPlayer(data:data)
            player?.volume = Float(settings.volume)
            player?.play()
        } catch { player = nil }
    }
    private func tone(_ success: Bool) -> Data {
        let hz = 22050, n = success ? 7600 : 1600
        var data = Data()
        func word<T: FixedWidthInteger>(_ x:T) { var le = x.littleEndian; withUnsafeBytes(of:&le) { data.append(contentsOf:$0) } }
        func tag(_ s:String) { data.append(contentsOf:s.utf8) }
        tag("RIFF"); word(UInt32(36+n*2)); tag("WAVE"); tag("fmt "); word(UInt32(16)); word(UInt16(1)); word(UInt16(1))
        word(UInt32(hz)); word(UInt32(hz*2)); word(UInt16(2)); word(UInt16(16)); tag("data"); word(UInt32(n*2))
        for i in 0..<n {
            let t = Double(i)/Double(hz), f = success ? (i<n/2 ? 520.0 : 780.0) : 740.0
            let env = min(1,Double(i)/65)*exp(-Double(i)/Double(n)*4)
            word(Int16(sin(t*f*2*Double.pi)*env*9000))
        }
        return data
    }
}

