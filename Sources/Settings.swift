import Foundation

/// User settings, read from the app's defaults domain on every use so that
/// `defaults write` changes apply without a restart.
///
///     defaults write io.github.andronedev.micducker fadeOutDuration -float 1.0
enum Settings {
    private static let defaults = UserDefaults.standard

    /// Seconds the music takes to fade out once the microphone turns on.
    static var fadeOutDuration: TimeInterval { double("fadeOutDuration", default: 0.7) }

    /// Seconds the music takes to fade back in.
    static var fadeInDuration: TimeInterval { double("fadeInDuration", default: 1.8) }

    /// Seconds of silence from the microphone before the music comes back,
    /// so a short break between sentences does not restart it.
    static var resumeDelay: TimeInterval { double("resumeDelay", default: 1.0) }

    /// Pause the music with the Play/Pause key. When off, or without
    /// Accessibility access, the volume is only lowered to zero.
    static var pausesMedia: Bool { defaults.object(forKey: "pausesMedia") as? Bool ?? true }

    /// Apps that keep the microphone open in the background and should not
    /// count as someone speaking.
    static var ignoredMicrophoneApps: Set<String> {
        Set(defaults.stringArray(forKey: "ignoredMicrophoneApps") ?? []).union([
            "com.apple.CoreSpeech",
            "com.apple.assistantd",
            "com.apple.accessibility.heard",
            "com.apple.audiomxd",
            "com.apple.avconferenced",
            "com.apple.cmio.ContinuityCaptureAgent",
        ])
    }

    /// Apps whose sound is not music: system sounds and alerts.
    static var ignoredPlaybackApps: Set<String> {
        Set(defaults.stringArray(forKey: "ignoredPlaybackApps") ?? []).union([
            "systemsoundserverd",
            "com.apple.PowerChime",
            "com.apple.controlcenter",
        ])
    }

    private static func double(_ key: String, default value: Double) -> Double {
        defaults.object(forKey: key) as? Double ?? value
    }
}
