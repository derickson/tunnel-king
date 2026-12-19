// Generates scripts/AppIcon.icns: a baseball on a tan "escape plan" background.
// Usage: swift scripts/make-icon.swift && iconutil -c icns build/AppIcon.iconset -o scripts/AppIcon.icns
import AppKit

func render(_ s: CGFloat) -> Data {
    let img = NSImage(size: NSSize(width: s, height: s))
    img.lockFocus()
    let ctx = NSGraphicsContext.current!.cgContext
    let bg = NSBezierPath(roundedRect: NSRect(x: s*0.05, y: s*0.05, width: s*0.9, height: s*0.9), xRadius: s*0.2, yRadius: s*0.2)
    NSGradient(starting: NSColor(red: 0.80, green: 0.71, blue: 0.52, alpha: 1),
               ending: NSColor(red: 0.55, green: 0.47, blue: 0.32, alpha: 1))!.draw(in: bg, angle: -90)
    let ball = NSRect(x: s*0.2, y: s*0.2, width: s*0.6, height: s*0.6)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s*0.02), blur: s*0.04, color: NSColor.black.withAlphaComponent(0.4).cgColor)
    NSColor(white: 0.97, alpha: 1).setFill(); NSBezierPath(ovalIn: ball).fill()
    ctx.restoreGState()
    ctx.saveGState()
    NSBezierPath(ovalIn: ball).addClip()
    NSColor(red: 0.75, green: 0.12, blue: 0.12, alpha: 1).setStroke()
    for dx in [-1.0, 1.0] {
        let p = NSBezierPath(); p.lineWidth = s*0.012
        let cx = ball.midX + CGFloat(dx) * s*0.5
        p.appendArc(withCenter: NSPoint(x: cx, y: ball.midY), radius: s*0.36,
                    startAngle: dx < 0 ? -50 : 130, endAngle: dx < 0 ? 50 : 230)
        p.stroke()
        for t in stride(from: -40.0, through: 40.0, by: 16.0) {
            let a = (dx < 0 ? t : 180 + t) * .pi / 180
            let c = NSPoint(x: cx + cos(a)*s*0.36, y: ball.midY + sin(a)*s*0.36)
            let tick = NSBezierPath(); tick.lineWidth = s*0.012
            tick.move(to: c); tick.line(to: NSPoint(x: c.x + cos(a)*s*0.05*CGFloat(-dx), y: c.y + sin(a)*s*0.05*CGFloat(-dx)))
            tick.stroke()
        }
    }
    ctx.restoreGState()
    img.unlockFocus()
    let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
    return rep.representation(using: .png, properties: [:])!
}

let dir = "build/AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
for (n, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! render(CGFloat(px)).write(to: URL(fileURLWithPath: "\(dir)/icon_\(n).png"))
}
