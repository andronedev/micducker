import CoreAudio
import Foundation

/// Listens briefly to what the Mac is playing, to tell real sound from silence.
/// Web browsers open and close their audio streams whether or not anything
/// plays, so an open stream is no proof that music is on.
///
/// Uses a Core Audio process tap: needs the "System Audio Recording Only"
/// permission. Nothing is recorded or kept; only the peak level is read.
enum AudioMeter {
    /// Anything above this peak (about -60 dBFS) counts as sound.
    static let audibleThreshold: Float = 0.001

    /// Starts a short global tap so macOS asks for the permission at launch
    /// rather than the first time someone talks.
    static func requestAccess() {
        _ = peak(excluding: [], over: 0.05)
    }

    /// A peak as text, in dBFS.
    static func decibels(_ peak: Float) -> String {
        peak > 0 ? String(format: "%.0f dB", 20 * log10(peak)) : "-inf dB"
    }

    /// The loudest sample played by every process but `excluded` during
    /// `duration`, or nil when the tap could not be set up.
    static func peak(excluding excluded: [AudioObjectID], over duration: TimeInterval) -> Float? {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
        description.isPrivate = true
        description.muteBehavior = .unmuted

        var tap = AudioObjectID(kAudioObjectUnknown)
        guard AudioHardwareCreateProcessTap(description, &tap) == noErr else { return nil }
        defer { AudioHardwareDestroyProcessTap(tap) }

        guard let tapUID = CoreAudioProperty.string(tap, kAudioTapPropertyUID) else { return nil }
        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "MicDucker meter",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: tapUID]],
        ]
        var device = AudioObjectID(kAudioObjectUnknown)
        guard AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &device) == noErr else {
            return nil
        }
        defer { AudioHardwareDestroyAggregateDevice(device) }

        let level = PeakLevel()
        var procID: AudioDeviceIOProcID?
        let queue = DispatchQueue(label: "micducker.meter")
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, device, queue) { _, input, _, _, _ in
            for buffer in UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)) {
                guard let data = buffer.mData else { continue }
                let samples = data.assumingMemoryBound(to: Float32.self)
                let count = Int(buffer.mDataByteSize) / MemoryLayout<Float32>.size
                for index in 0..<count { level.record(abs(samples[index])) }
            }
        }
        guard status == noErr, let procID else { return nil }
        defer { AudioDeviceDestroyIOProcID(device, procID) }

        guard AudioDeviceStart(device, procID) == noErr else { return nil }
        Thread.sleep(forTimeInterval: duration)
        AudioDeviceStop(device, procID)
        queue.sync {} // let the last buffer finish
        return level.value
    }
}

/// The running maximum, written on the audio queue and read once it has stopped.
private final class PeakLevel: @unchecked Sendable {
    private(set) var value: Float = 0
    func record(_ sample: Float) {
        if sample > value { value = sample }
    }
}
