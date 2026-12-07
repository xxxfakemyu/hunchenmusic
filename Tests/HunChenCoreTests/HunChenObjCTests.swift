#if os(macOS)
import AVFoundation
import HunChenObjC
import Testing

/// The engine leans on `HunChenCatchException` to survive AVFAudio's
/// NSExceptions; prove it really catches one rather than trusting the shim.
@Suite struct HunChenObjCTests {
    @Test func catchesAnAVFAudioException() {
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        // Never attached: AVFAudio's "required condition is false" raise.
        let exception = HunChenCatchException {
            engine.connect(player, to: engine.mainMixerNode, format: nil)
        }
        #expect(exception?.name.rawValue == "com.apple.coreaudio.avfaudio")
    }

    @Test func returnsNilWhenNothingIsRaised() {
        var ran = false
        #expect(HunChenCatchException { ran = true } == nil)
        #expect(ran)
    }
}
#endif
