// Generates Resources/StatusBarIcon.png, a monochrome (template) menu bar icon
// rasterized from Resources/logo.svg (the white version of the app logo).
// Alpha defines the shape so macOS renders it white in the dark menu bar and
// black in the light menu bar. Output is 54x54 (18pt @3x).
// Usage: swift make-status-icon.swift [<input.svg>] <output.png>
import AppKit

let args = CommandLine.arguments
let defaultInput = "Resources/logo.svg"
let defaultOutput = "StatusBarIcon.png"

let input: String
let output: String
if args.count >= 3 {
    input = args[1]
    output = args[2]
} else if args.count == 2 {
    input = defaultInput
    output = args[1]
} else {
    input = defaultInput
    output = defaultOutput
}

let scale: CGFloat = 3
let canvas: CGFloat = 18 * scale

guard let svg = NSImage(contentsOfFile: input) else {
    fputs("Failed to load \(input)\n", stderr)
    exit(1)
}

let pixels = Int(canvas)
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else {
    fputs("Failed to create bitmap rep\n", stderr)
    exit(1)
}
rep.size = NSSize(width: canvas, height: canvas)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
svg.draw(in: NSRect(x: 0, y: 0, width: canvas, height: canvas))
NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to render status icon\n", stderr)
    exit(1)
}
try! png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
