import AppKit

// Renders a 1024x1024 PNG icon: macOS-style rounded square with a blue gradient, a white shield and a green checkmark.
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let inset: CGFloat = 100
let rect = NSRect(x: inset, y: inset, width: CGFloat(size) - 2 * inset, height: CGFloat(size) - 2 * inset)
let bg = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)
let gradient = NSGradient(starting: NSColor(calibratedRed: 0.16, green: 0.50, blue: 0.98, alpha: 1),
                          ending: NSColor(calibratedRed: 0.10, green: 0.27, blue: 0.78, alpha: 1))!
gradient.draw(in: bg, angle: -90)

// Shield
let shield = NSBezierPath()
shield.move(to: NSPoint(x: 512, y: 830))
shield.curve(to: NSPoint(x: 770, y: 740), controlPoint1: NSPoint(x: 600, y: 800), controlPoint2: NSPoint(x: 690, y: 770))
shield.line(to: NSPoint(x: 770, y: 520))
shield.curve(to: NSPoint(x: 512, y: 200), controlPoint1: NSPoint(x: 770, y: 380), controlPoint2: NSPoint(x: 660, y: 260))
shield.curve(to: NSPoint(x: 254, y: 520), controlPoint1: NSPoint(x: 364, y: 260), controlPoint2: NSPoint(x: 254, y: 380))
shield.line(to: NSPoint(x: 254, y: 740))
shield.curve(to: NSPoint(x: 512, y: 830), controlPoint1: NSPoint(x: 334, y: 770), controlPoint2: NSPoint(x: 424, y: 800))
shield.close()
NSColor.white.setFill()
shield.fill()

// Checkmark
let check = NSBezierPath()
check.move(to: NSPoint(x: 380, y: 520))
check.line(to: NSPoint(x: 480, y: 415))
check.line(to: NSPoint(x: 650, y: 610))
check.lineWidth = 62
check.lineCapStyle = .round
check.lineJoinStyle = .round
NSColor(calibratedRed: 0.13, green: 0.62, blue: 0.33, alpha: 1).setStroke()
check.stroke()

NSGraphicsContext.restoreGraphicsState()
let png = rep.representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: out))
