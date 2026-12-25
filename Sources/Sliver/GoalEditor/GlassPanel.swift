import AppKit

/// A clear, borderless window that floats over everything and takes the keyboard without taking you
/// out of the app you're in.
final class GlassPanel: NSPanel {
    var onLosingKeyboard: (() -> Void)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false // The glass casts its own.
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    /// Borderless windows refuse the keyboard unless asked.
    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        onLosingKeyboard?()
    }
}
