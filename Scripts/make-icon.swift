// Draws Resources/AppIcon.icns. Run it with `make icon`.
//
// macOS makes every size from this one picture, and gives it the system's
// tile shape and edge light. It only does that for RGB: a grey picture gets a frame.
import AppKit
import UniformTypeIdentifiers

let pixels = 512
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                              samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

func fill(_ rect: NSRect, radius: CGFloat, _ color: NSColor) {
    color.setFill()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}
fill(NSRect(x: 50, y: 50, width: 412, height: 412), radius: 93, NSColor(white: 0.11, alpha: 1))
fill(NSRect(x: 126, y: 236, width: 260, height: 40), radius: 20, NSColor(white: 1, alpha: 0.2))
fill(NSRect(x: 126, y: 236, width: 170, height: 40), radius: 20, .white)

// Flat shapes pack best without PNG's filters.
let png = NSMutableData()
let image = CGImageDestinationCreateWithData(png, UTType.png.identifier as CFString, 1, nil)!
let options = [kCGImagePropertyPNGDictionary: [kCGImagePropertyPNGCompressionFilter: IMAGEIO_PNG_NO_FILTERS]]
CGImageDestinationAddImage(image, bitmap.cgImage!, options as CFDictionary)
CGImageDestinationFinalize(image)

// An icns file is a list of parts, each with a four-letter name and its length.
// "ic14" is the 512-pixel picture.
func part(_ name: String, _ content: Data) -> Data {
    Data(name.utf8) + withUnsafeBytes(of: UInt32(content.count + 8).bigEndian) { Data($0) } + content
}
try part("icns", part("ic14", png as Data)).write(to: URL(fileURLWithPath: "Resources/AppIcon.icns"))
