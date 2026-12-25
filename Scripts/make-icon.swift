// Draws Resources/AppIcon.icns: swift Scripts/make-icon.swift, from the project folder.
import AppKit

let set = URL(fileURLWithPath: ".build/Sliver.iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale, unit = CGFloat(pixels) / 1024
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        func pill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, _ color: NSColor) {
            color.setFill()
            NSBezierPath(roundedRect: NSRect(x: x * unit, y: y * unit, width: w * unit, height: h * unit),
                         xRadius: radius * unit, yRadius: radius * unit).fill()
        }
        pill(100, 100, 824, 824, 186, NSColor(white: 0.11, alpha: 1))
        pill(252, 472, 520, 80, 40, NSColor(white: 1, alpha: 0.2))
        pill(252, 472, 340, 80, 40, .white)
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
    }
}
let make = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"),
                           arguments: ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"])
make.waitUntilExit()
