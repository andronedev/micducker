import Foundation

/// Watches the microphone and ducks the music while someone is talking.
///
/// Microphone on, music playing: fade the volume out, press Pause, put the
/// volume back. Microphone off for `resumeDelay`: press Play at zero volume,
/// fade back in.
final class Ducker {
    private enum State {
        case idle
        case ducked(volume: Float, paused: Bool)
    }

    private var state = State.idle
    private var microphoneWasOn = false
    private var microphoneOffSince: Date?

    /// The volume before ducking, kept on disk so it survives a crash or a kill.
    private let savedVolume = SavedVolume()

    init() {
        if let volume = savedVolume.take() {
            OutputVolume.set(volume)
            Log.write("restored volume \(volume) left by a previous run")
        }
    }

    /// Puts the volume back if the music is ducked. Safe to call from a signal handler queue.
    func restoreVolume() {
        if let volume = savedVolume.take() { OutputVolume.set(volume) }
    }

    var isDucked: Bool {
        if case .ducked = state { return true }
        return false
    }

    func tick() {
        let processes = AudioProcesses.all()
        let ignored = Settings.ignoredMicrophoneApps
        let speakers = processes.filter {
            $0.isRecording && $0.pid != getpid() && !ignored.contains($0.bundleID)
        }
        let microphoneOn = !speakers.isEmpty

        if microphoneOn, !microphoneWasOn {
            microphoneOffSince = nil
            if case .idle = state { duck(speakers: speakers, processes: processes) }
        } else if !microphoneOn, microphoneWasOn {
            microphoneOffSince = Date()
        }
        microphoneWasOn = microphoneOn

        if case let .ducked(volume, paused) = state,
           let since = microphoneOffSince,
           Date().timeIntervalSince(since) >= Settings.resumeDelay {
            resume(volume: volume, paused: paused)
        }
    }

    private func duck(speakers: [AudioProcess], processes: [AudioProcess]) {
        let speakerApps = Set(speakers.map(\.appID))
        let ignored = Settings.ignoredPlaybackApps
        let players = processes.filter {
            $0.isPlaying && !$0.bundleID.isEmpty
                && !speakerApps.contains($0.appID) && !ignored.contains($0.bundleID)
        }
        let names = speakers.map(\.appID).joined(separator: ", ")
        guard !players.isEmpty else {
            Log.write("microphone on (\(names)), nothing playing")
            return
        }
        guard let volume = OutputVolume.get(), volume > 0.01 else {
            Log.write("microphone on (\(names)), output is silent or has no volume control")
            return
        }

        Log.write("microphone on (\(names)), ducking \(players.map(\.appID).joined(separator: ", "))")
        savedVolume.store(volume)
        OutputVolume.fade(to: 0, over: Settings.fadeOutDuration)

        let pause = Settings.pausesMedia && MediaKeys.canPost
        if pause {
            MediaKeys.playPause()
            Thread.sleep(forTimeInterval: 0.35) // let the player stop before sound comes back
            OutputVolume.set(volume)            // other sounds stay audible while paused
        }
        state = .ducked(volume: volume, paused: pause)
    }

    private func resume(volume: Float, paused: Bool) {
        Log.write("microphone off, fading back in")
        if paused {
            OutputVolume.set(0)
            MediaKeys.playPause()
            Thread.sleep(forTimeInterval: 0.25)
        }
        OutputVolume.fade(to: volume, over: Settings.fadeInDuration)
        OutputVolume.set(volume)
        _ = savedVolume.take()
        state = .idle
        microphoneOffSince = nil
    }
}

/// A one-value file holding the volume to put back.
private struct SavedVolume {
    private let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/MicDucker/saved-volume")

    func store(_ volume: Float) {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try? String(volume).write(to: url, atomically: true, encoding: .utf8)
    }

    /// Returns the stored volume, if any, and deletes it.
    func take() -> Float? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        try? FileManager.default.removeItem(at: url)
        return Float(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
