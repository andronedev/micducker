import AppKit

/// Sends the hardware Play/Pause key, which macOS routes to whatever is in
/// Now Playing (a browser tab, Music, Spotify...). Needs Accessibility access.
enum MediaKeys {
    static var canPost: Bool { CGPreflightPostEventAccess() }

    /// Shows the system prompt the first time; returns whether access is granted.
    @discardableResult
    static func requestAccess() -> Bool { CGRequestPostEventAccess() }

    static func playPause() {
        post(keyDown: true)
        post(keyDown: false)
    }

    private static func post(keyDown: Bool) {
        let state = keyDown ? 0xA : 0xB
        let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8, // NX_SUBTYPE_AUX_CONTROL_BUTTONS
            data1: (Int(NX_KEYTYPE_PLAY) << 16) | (state << 8),
            data2: -1
        )
        event?.cgEvent?.post(tap: .cghidEventTap)
    }
}
