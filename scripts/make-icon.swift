// Generates Resources/AppIcon.png (1024x1024) and Resources/AppIcon.icns
// for the status bar app bundle, rasterized from Resources/app_icon.svg
// (the colored omnivue app icon). The .icns is built with /usr/bin/iconutil.
// Usage: swift make-icon.swift [<input.svg>]
// Run as a one-off build tool.
import AppKit

let args = CommandLine.arguments
let defaultInput = "Resources/app_icon.svg"
let input = args.count >= 2 ? args[1] : defaultInput
let pngOutput = "Resources/AppIcon.png"
let icnsOutput = "Resources/AppIcon.icns"

guard let svg = NSImage(contentsOfFile: input) else {
    fputs("Failed to load \(input)\n", stderr)
    exit(1)
}

// name -> pixel size for each icns representation.
let iconset: [(name: String, size: CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func renderPNG(size: CGFloat, to url: URL) throws {
    let pixels = Int(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else {
        fputs("Failed to create bitmap rep\n", stderr)
        exit(1)
    }
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    svg.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to render PNG\n", stderr)
        exit(1)
    }
    try png.write(to: url)
}

let fm = FileManager.default
let iconsetDir = fm.temporaryDirectory.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try? fm.removeItem(at: iconsetDir)
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: iconsetDir) }

for entry in iconset {
    try renderPNG(size: entry.size, to: iconsetDir.appendingPathComponent(entry.name))
}

let pngURL = URL(fileURLWithPath: pngOutput)
try renderPNG(size: 1024, to: pngURL)

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconsetDir.path, "-o", icnsOutput]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    fputs("iconutil failed\n", stderr)
    exit(1)
}

print("Wrote \(pngOutput) and \(icnsOutput)")
