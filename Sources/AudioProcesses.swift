import CoreAudio

/// A process the audio system (HAL) knows about, with what it is doing right now.
struct AudioProcess {
    let objectID: AudioObjectID
    let pid: pid_t
    let bundleID: String
    let isRecording: Bool
    let isPlaying: Bool

    /// The bundle ID of the app that owns this process: helper processes such as
    /// `com.example.app.helper.Renderer` belong to `com.example.app`.
    var appID: String {
        guard let range = bundleID.range(of: ".helper") else { return bundleID }
        return String(bundleID[..<range.lowerBound])
    }
}

enum AudioProcesses {
    /// Every process currently connected to the audio system.
    static func all() -> [AudioProcess] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var address = CoreAudioProperty.address(kAudioHardwarePropertyProcessObjectList)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else {
            return []
        }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &objects) == noErr else {
            return []
        }
        return objects.map { object in
            AudioProcess(
                objectID: object,
                pid: CoreAudioProperty.value(object, kAudioProcessPropertyPID) ?? 0,
                bundleID: CoreAudioProperty.string(object, kAudioProcessPropertyBundleID) ?? "",
                isRecording: (CoreAudioProperty.value(object, kAudioProcessPropertyIsRunningInput) as UInt32? ?? 0) != 0,
                isPlaying: (CoreAudioProperty.value(object, kAudioProcessPropertyIsRunningOutput) as UInt32? ?? 0) != 0
            )
        }
    }
}

/// Small helpers around the CoreAudio property API.
enum CoreAudioProperty {
    static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    /// Reads a plain value (integer, float, object ID). Returns nil on failure.
    static func value<T: BinaryInteger>(
        _ object: AudioObjectID,
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> T? {
        var address = address(selector, scope: scope)
        var result: T = 0
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutableBytes(of: &result) { buffer in
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, buffer.baseAddress!)
        }
        return status == noErr ? result : nil
    }

    static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector)
        var result: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr else { return nil }
        return result?.takeRetainedValue() as String?
    }
}
