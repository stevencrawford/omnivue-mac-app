// Generates Resources/StatusBarIcon.png, a monochrome (template) menu bar icon
// based on the app icon's ring + dot mark. Alpha defines the shape so macOS
// renders it white in the dark menu bar and black in the light menu bar.
// Output is 54x54 (18pt @3x); NSImage scales it down for @1x/@2x.
// Usage: swift make-status-icon.swift <output.png>
import AppKit

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "StatusBarIcon.png"
let scale: CGFloat = 3
let canvas: CGFloat = 18 * scale
let center = canvas / 2

let image = NSImage(size: NSSize(width: canvas, height: canvas))
image.lockFocus()

// Ring: outer radius 8pt, stroke 2pt (matches the app icon proportions).
let ringRadius: CGFloat = 8 * scale
let ringWidth: CGFloat = 2 * scale
let ring = NSBezierPath(ovalIn: NSRect(
    x: center - ringRadius, y: center - ringRadius,
    width: ringRadius * 2, height: ringRadius * 2
))
ring.lineWidth = ringWidth
NSColor.white.setStroke()
ring.stroke()

// Dot: radius 2.4pt (0.3x the ring radius, matching the app icon).
let dotRadius: CGFloat = 2.4 * scale
let dot = NSBezierPath(ovalIn: NSRect(
    x: center - dotRadius, y: center - dotRadius,
    width: dotRadius * 2, height: dotRadius * 2
))
NSColor.white.setFill()
dot.fill()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to render status icon\n", stderr)
    exit(1)
}
try! png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")