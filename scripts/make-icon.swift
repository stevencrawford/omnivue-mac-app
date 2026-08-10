// Generates Resources/AppIcon.png (1024x1024) for the status bar app bundle.
// Usage: swift make-icon.swift <output.png>
// Run as a one-off build tool; the .icns is derived from this PNG.
import AppKit

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
let size: CGFloat = 1024

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

let rect = NSRect(x: 0, y: 0, width: size, height: size)

let background = NSBezierPath(roundedRect: rect, xRadius: size * 0.22, yRadius: size * 0.22)
NSColor(calibratedRed: 0.16, green: 0.30, blue: 0.62, alpha: 1).setFill()
background.fill()

let ring = NSBezierPath(ovalIn: NSRect(x: size * 0.30, y: size * 0.30, width: size * 0.40, height: size * 0.40))
ring.lineWidth = size * 0.06
NSColor.white.setStroke()
ring.stroke()

let dot = NSBezierPath(ovalIn: NSRect(x: size * 0.44, y: size * 0.44, width: size * 0.12, height: size * 0.12))
NSColor(calibratedRed: 0.30, green: 0.78, blue: 0.40, alpha: 1).setFill()
dot.fill()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to render icon\n", stderr)
    exit(1)
}
try! png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
