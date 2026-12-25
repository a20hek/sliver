import AppKit

/// The one shape in the app: a thin rounded track with a rounded fill.
enum ProgressBar {
    /// Until it's over there's always a gap at the end, so 98% never looks like 100%.
    static func draw(in track: NSRect, filled fraction: Double, track trackColor: NSColor, fill: NSColor) {
        let radius = track.height / 2
        trackColor.setFill()
        NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius).fill()
        guard fraction > 0 else { return }
        var filled = track
        let widest = fraction < 1 ? track.width - 2 : track.width
        filled.size.width = min(max(track.height, track.width * fraction), widest)
        fill.setFill()
        NSBezierPath(roundedRect: filled, xRadius: radius, yRadius: radius).fill()
    }
}
