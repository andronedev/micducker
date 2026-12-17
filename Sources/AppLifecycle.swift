import AppKit
import ServiceManagement

/// How the app starts, stays unique and restarts itself.
enum AppLifecycle {
    static let bundleID = Bundle.main.bundleIdentifier ?? "io.github.andronedev.micducker"

    /// True when the LaunchAgent from `make install` started us. launchd then
    /// handles login and restarts; otherwise the app registers as a login item.
    static var isLaunchAgent: Bool {
        ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"] == bundleID
    }

    private static var lockDescriptor: Int32 = -1

    /// Returns false when another copy of MicDucker is already running.
    static func claimSingleInstance() -> Bool {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/MicDucker/instance.lock")
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        lockDescriptor = open(url.path, O_CREAT | O_RDWR, 0o644)
        return lockDescriptor >= 0 && flock(lockDescriptor, LOCK_EX | LOCK_NB) == 0
    }

    /// Opens MicDucker at login when it was installed by hand (downloaded app).
    static func registerLoginItemIfNeeded() {
        guard !isLaunchAgent, Bundle.main.bundleURL.pathExtension == "app" else { return }
        let service = SMAppService.mainApp
        guard service.status != .enabled else { return }
        do {
            try service.register()
            Log.write("registered as a login item")
        } catch {
            Log.write("could not register as a login item: \(error.localizedDescription)")
        }
    }

    /// Starts a fresh copy and quits. Used once Accessibility access is granted,
    /// since a running process does not see the new permission.
    static func restart() -> Never {
        if !isLaunchAgent {
            // launchd restarts the LaunchAgent by itself; a downloaded app relaunches here.
            flock(lockDescriptor, LOCK_UN)
            close(lockDescriptor)
            let open = Process()
            open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            open.arguments = ["-n", Bundle.main.bundlePath]
            try? open.run()
            open.waitUntilExit()
        }
        exit(0)
    }
}
