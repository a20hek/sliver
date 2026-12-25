import AppKit

/// The one shape in the app: a thin rounded track with a rounded fill.
enum ProgressBar {
    static func draw(in track: NSRect, filled fraction: Double, track trackColor: NSColor, fill: NSColor) {
        let radius = track.height / 2
        trackColor.setFill()
        NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius).fill()
        guard fraction > 0 else { return }
        var filled = track
        filled.size.width = width(filled: fraction, of: track.size)
        fill.setFill()
        NSBezierPath(roundedRect: filled, xRadius: radius, yRadius: radius).fill()
    }

    /// At least as wide as it's tall. Until it's over there's always a gap at the end, so 98% never
    /// looks like 100%.
    static func width(filled fraction: Double, of track: NSSize) -> CGFloat {
        guard fraction > 0 else { return 0 }
        return min(max(track.height, track.width * fraction), fraction < 1 ? track.width - 2 : track.width)
    }
}
