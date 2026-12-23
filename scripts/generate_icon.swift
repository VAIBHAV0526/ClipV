#!/usr/bin/env swift
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Generates a crisp macOS-style ClipV app icon (.icns) directly via CoreGraphics + ImageIO.
let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build-assets/ClipV.icns"
let outputURL = URL(fileURLWithPath: outputPath)
let fm = FileManager.default

try fm.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS icon safe inset (~9.5%)
    let inset = s * 0.095
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = cardRect.width * 0.225
    let bgPath = CGPath(roundedRect: cardRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Drop shadow behind main squircle
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.022),
        blur: s * 0.055,
        color: CGColor(red: 0.05, green: 0.08, blue: 0.22, alpha: 0.35)
    )
    ctx.addPath(bgPath)
    ctx.setFillColor(CGColor(red: 0.25, green: 0.32, blue: 0.96, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Gradient background: electric indigo -> vibrant cyan
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    let gradColors = [
        CGColor(red: 0.35, green: 0.34, blue: 0.97, alpha: 1.0),
        CGColor(red: 0.14, green: 0.62, blue: 0.96, alpha: 1.0),
        CGColor(red: 0.11, green: 0.80, blue: 0.93, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 0.58, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
            options: []
        )
    }

    // Subtle top specular glow
    let glowColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.28),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.34, y: s * 0.82),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.34, y: s * 0.82),
            endRadius: s * 0.52,
            options: []
        )
    }
    ctx.restoreGState()

    // Back stacked clipboard sheet (depth illusion)
    let backSheet = CGRect(x: s * 0.31, y: s * 0.21, width: s * 0.43, height: s * 0.51)
    let backPath = CGPath(roundedRect: backSheet, cornerWidth: s * 0.055, cornerHeight: s * 0.055, transform: nil)
    ctx.saveGState()
    ctx.translateBy(x: s * 0.52, y: s * 0.46)
    ctx.rotate(by: -0.10)
    ctx.translateBy(x: -s * 0.52, y: -s * 0.46)
    ctx.addPath(backPath)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.38))
    ctx.fillPath()
    ctx.restoreGState()

    // Front clipboard sheet
    let sheetRect = CGRect(x: s * 0.255, y: s * 0.19, width: s * 0.47, height: s * 0.55)
    let sheetPath = CGPath(roundedRect: sheetRect, cornerWidth: s * 0.058, cornerHeight: s * 0.058, transform: nil)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.015),
        blur: s * 0.035,
        color: CGColor(red: 0.04, green: 0.1, blue: 0.3, alpha: 0.26)
    )
    ctx.addPath(sheetPath)
    ctx.setFillColor(CGColor(red: 0.99, green: 0.995, blue: 1.0, alpha: 0.97))
    ctx.fillPath()
    ctx.restoreGState()

    // Clipboard top clip pill
    let clipRect = CGRect(x: s * 0.385, y: s * 0.695, width: s * 0.21, height: s * 0.088)
    let clipPath = CGPath(roundedRect: clipRect, cornerWidth: s * 0.044, cornerHeight: s * 0.044, transform: nil)
    ctx.saveGState()
    ctx.addPath(clipPath)
    ctx.setFillColor(CGColor(red: 0.19, green: 0.28, blue: 0.72, alpha: 0.95))
    ctx.fillPath()
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.65))
    ctx.setLineWidth(max(1.0, s * 0.008))
    ctx.addPath(clipPath)
    ctx.strokePath()
    ctx.restoreGState()

    // Stylized "V" emblem inside the sheet (nod to Win+V / ⇧⌘V)
    ctx.saveGState()
    let vPath = CGMutablePath()
    vPath.move(to: CGPoint(x: s * 0.375, y: s * 0.56))
    vPath.addLine(to: CGPoint(x: s * 0.49, y: s * 0.325))
    vPath.addLine(to: CGPoint(x: s * 0.605, y: s * 0.56))
    ctx.addPath(vPath)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setLineWidth(max(2.0, s * 0.068))
    ctx.setStrokeColor(CGColor(red: 0.28, green: 0.36, blue: 0.95, alpha: 1.0))
    ctx.strokePath()
    ctx.restoreGState()

    // Subtle accent dot under V
    let dotSize = s * 0.046
    let dotRect = CGRect(x: s * 0.49 - dotSize / 2, y: s * 0.242, width: dotSize, height: dotSize)
    ctx.setFillColor(CGColor(red: 0.12, green: 0.74, blue: 0.94, alpha: 1.0))
    ctx.fillEllipse(in: dotRect)

    return ctx.makeImage()
}

let sizes = [16, 32, 128, 256, 512, 1024]
guard let destination = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    UTType.icns.identifier as CFString,
    sizes.count,
    nil
) else {
    fputs("Failed to create ICNS image destination\n", stderr)
    exit(1)
}

for px in sizes {
    guard let img = renderIcon(size: px) else {
        fputs("Failed to render \(px)px icon\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(destination, img, nil)
}

guard CGImageDestinationFinalize(destination) else {
    fputs("Failed to finalize ICNS file at \(outputPath)\n", stderr)
    exit(1)
}

// Clean up any leftover iconset directory from older runs
try? fm.removeItem(atPath: "build-assets/icon.iconset")
print("Generated \(outputPath)")
