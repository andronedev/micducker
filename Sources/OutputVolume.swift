import AudioToolbox
import CoreAudio
import Foundation

/// The volume of the default output device, from 0 to 1.
enum OutputVolume {
    private static var device: AudioObjectID {
        CoreAudioProperty.value(
            AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice
        ) ?? AudioObjectID(kAudioObjectUnknown)
    }

    private static var address: AudioObjectPropertyAddress {
        CoreAudioProperty.address(
            kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioDevicePropertyScopeOutput
        )
    }

    /// Nil when the device has no software volume (some HDMI and USB outputs).
    static func get() -> Float? {
        var address = address
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &volume) == noErr else { return nil }
        return volume
    }

    static func set(_ volume: Float) {
        var address = address
        var value = Float32(min(max(volume, 0), 1))
        AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
    }

    /// Moves the volume to `target` along an ease-in-out curve. Blocks until done.
    static func fade(to target: Float, over duration: TimeInterval) {
        let start = get() ?? target
        let steps = max(1, Int(duration * 60))
        for step in 1...steps {
            let t = Double(step) / Double(steps)
            let eased = t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
            set(start + (target - start) * Float(eased))
            Thread.sleep(forTimeInterval: duration / Double(steps))
        }
    }
}
