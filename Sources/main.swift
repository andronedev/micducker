import AppKit
import Foundation

let pollInterval: TimeInterval = 0.12

guard AppLifecycle.claimSingleInstance() else { exit(0) }
AppLifecycle.registerLoginItemIfNeeded()

let ducker = Ducker()
let hasAccess = MediaKeys.requestAccess()
AudioMeter.requestAccess()
Log.write("started (accessibility: \(hasAccess ? "granted" : "missing"))")

// Never leave the Mac muted: put the volume back on quit.
var signalSources: [DispatchSourceSignal] = []
for signalNumber in [SIGTERM, SIGINT, SIGHUP] {
    signal(signalNumber, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .global())
    source.setEventHandler {
        ducker.restoreVolume()
        exit(0)
    }
    source.resume()
    signalSources.append(source)
}

var lastAccessCheck = Date()

while true {
    ducker.tick()

    if !hasAccess, !ducker.isDucked, Date().timeIntervalSince(lastAccessCheck) > 5 {
        lastAccessCheck = Date()
        if AXIsProcessTrusted() {
            Log.write("accessibility granted, restarting")
            AppLifecycle.restart()
        }
    }
    Thread.sleep(forTimeInterval: pollInterval)
}
