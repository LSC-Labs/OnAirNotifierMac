import AppKit
import Foundation

let outputDirectory = CommandLine.arguments.dropFirst().first ?? "Assets/AppIcon.iconset"
let outputURL = URL(fileURLWithPath: outputDirectory)
try? FileManager.default.removeItem(at: outputURL)
try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

let sizes: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for item in sizes {
    guard
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: item.pixels,
            pixelsHigh: item.pixels,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
    else {
        throw NSError(domain: "IconGeneration", code: 1)
    }

    bitmap.size = NSSize(width: item.pixels, height: item.pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    drawIcon(in: NSRect(x: 0, y: 0, width: item.pixels, height: item.pixels))
    NSGraphicsContext.restoreGraphicsState()

    guard
        let png = bitmap.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "IconGeneration", code: 1)
    }
    try png.write(to: outputURL.appendingPathComponent(item.name))
}

func drawIcon(in rect: NSRect) {
    let scale = rect.width / 1024.0

    func scaled(_ value: CGFloat) -> CGFloat {
        value * scale
    }

    let background = NSBezierPath(roundedRect: rect, xRadius: scaled(228), yRadius: scaled(228))
    NSColor(calibratedRed: 0.98, green: 0.985, blue: 0.99, alpha: 1).setFill()
    background.fill()

    let shadow = NSShadow()
    shadow.shadowBlurRadius = scaled(34)
    shadow.shadowOffset = NSSize(width: 0, height: -scaled(14))
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.20)
    shadow.set()

    let redPanel = NSBezierPath(roundedRect: NSRect(x: scaled(112), y: scaled(214), width: scaled(800), height: scaled(596)), xRadius: scaled(142), yRadius: scaled(142))
    NSColor(calibratedRed: 0.96, green: 0.02, blue: 0.03, alpha: 1).setFill()
    redPanel.fill()

    let innerPanel = NSBezierPath(roundedRect: NSRect(x: scaled(158), y: scaled(262), width: scaled(708), height: scaled(500)), xRadius: scaled(106), yRadius: scaled(106))
    NSColor(calibratedRed: 0.78, green: 0.0, blue: 0.02, alpha: 1).setFill()
    innerPanel.fill()

    let highlight = NSBezierPath(roundedRect: NSRect(x: scaled(186), y: scaled(626), width: scaled(652), height: scaled(74)), xRadius: scaled(37), yRadius: scaled(37))
    NSColor.white.withAlphaComponent(0.22).setFill()
    highlight.fill()

    NSColor.white.setStroke()
    let leftWaveOuter = NSBezierPath()
    leftWaveOuter.lineWidth = scaled(44)
    leftWaveOuter.move(to: NSPoint(x: scaled(338), y: scaled(362)))
    leftWaveOuter.curve(
        to: NSPoint(x: scaled(338), y: scaled(662)),
        controlPoint1: NSPoint(x: scaled(224), y: scaled(432)),
        controlPoint2: NSPoint(x: scaled(224), y: scaled(592))
    )
    leftWaveOuter.stroke()

    let rightWaveOuter = NSBezierPath()
    rightWaveOuter.lineWidth = scaled(44)
    rightWaveOuter.move(to: NSPoint(x: scaled(686), y: scaled(362)))
    rightWaveOuter.curve(
        to: NSPoint(x: scaled(686), y: scaled(662)),
        controlPoint1: NSPoint(x: scaled(800), y: scaled(432)),
        controlPoint2: NSPoint(x: scaled(800), y: scaled(592))
    )
    rightWaveOuter.stroke()

    let leftWaveInner = NSBezierPath()
    leftWaveInner.lineWidth = scaled(38)
    leftWaveInner.move(to: NSPoint(x: scaled(408), y: scaled(422)))
    leftWaveInner.curve(
        to: NSPoint(x: scaled(408), y: scaled(602)),
        controlPoint1: NSPoint(x: scaled(342), y: scaled(468)),
        controlPoint2: NSPoint(x: scaled(342), y: scaled(556))
    )
    leftWaveInner.stroke()

    let rightWaveInner = NSBezierPath()
    rightWaveInner.lineWidth = scaled(38)
    rightWaveInner.move(to: NSPoint(x: scaled(616), y: scaled(422)))
    rightWaveInner.curve(
        to: NSPoint(x: scaled(616), y: scaled(602)),
        controlPoint1: NSPoint(x: scaled(682), y: scaled(468)),
        controlPoint2: NSPoint(x: scaled(682), y: scaled(556))
    )
    rightWaveInner.stroke()

    let centerDot = NSBezierPath(ovalIn: NSRect(x: scaled(454), y: scaled(454), width: scaled(116), height: scaled(116)))
    NSColor.white.setFill()
    centerDot.fill()
    /*
    let text = "ON AIR" as NSString
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    text.draw(
        in: NSRect(x: scaled(156), y: scaled(134), width: scaled(712), height: scaled(112)),
        withAttributes: [
            .font: NSFont.systemFont(ofSize: scaled(88), weight: .black),
            .foregroundColor: NSColor(calibratedRed: 0.22, green: 0.02, blue: 0.03, alpha: 1),
            .paragraphStyle: paragraph,
            .kern: scaled(3)
        ]
    )
    */
}
