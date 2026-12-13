#!/usr/bin/env swift
//
//  make-icon.swift — Generate a 1024×1024 icon.png from an SF Symbol.
//  Runs 100% offline. Outputs `icon.png` in the current directory by default.
//
//  Usage examples:
//      swift make-icon.swift
//          → defaults: lock.shield, white on blue
//
//      swift make-icon.swift key.fill
//          → custom symbol, default colors
//
//      swift make-icon.swift key.fill FFFFFF FF6B35
//          → custom symbol + foreground (white) + background (orange)
//
//      swift make-icon.swift terminal.fill 0EA5E9 0F172A icon.png
//          → all four args explicit
//
//  Find symbol names: open `/Applications/SF Symbols.app` (free download from Apple),
//  or browse https://developer.apple.com/sf-symbols/

import AppKit

let args = CommandLine.arguments
let symbolName = args.count > 1 ? args[1] : "lock.shield"
let fgHex      = args.count > 2 ? args[2] : "FFFFFF"
let bgHex      = args.count > 3 ? args[3] : "2563EB"
let outPath    = args.count > 4 ? args[4] : "icon.png"

func nscolor(hex: String) -> NSColor {
    var s = hex.uppercased()
    if s.hasPrefix("#") { s.removeFirst() }
    var rgb: UInt64 = 0
    Scanner(string: s).scanHexInt64(&rgb)
    return NSColor(
        red:   CGFloat((rgb >> 16) & 0xFF) / 255,
        green: CGFloat((rgb >> 8)  & 0xFF) / 255,
        blue:  CGFloat( rgb        & 0xFF) / 255,
        alpha: 1
    )
}

let size: CGFloat = 1024
let radius: CGFloat = size * 0.225  // macOS Big Sur+ icon corner radius

let canvas = NSImage(size: NSSize(width: size, height: size))
canvas.lockFocus()

// Background — rounded square
let bgPath = NSBezierPath(
    roundedRect: NSRect(x: 0, y: 0, width: size, height: size),
    xRadius: radius,
    yRadius: radius
)
nscolor(hex: bgHex).setFill()
bgPath.fill()

// Foreground — SF Symbol, tinted via destination-in mask
let pointSize = size * 0.5
let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)

guard let sym = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil),
      let configured = sym.withSymbolConfiguration(cfg)
else {
    fputs("❌ Symbol not found: \(symbolName)\n", stderr)
    fputs("   Veja nomes em: open /Applications/SF\\ Symbols.app\n", stderr)
    canvas.unlockFocus()
    exit(1)
}

let symSize = configured.size
let tinted = NSImage(size: symSize, flipped: false) { rect in
    nscolor(hex: fgHex).set()
    rect.fill()
    configured.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1.0)
    return true
}

let symRect = NSRect(
    x: (size - symSize.width) / 2,
    y: (size - symSize.height) / 2,
    width: symSize.width,
    height: symSize.height
)
tinted.draw(in: symRect)

canvas.unlockFocus()

// Encode PNG
guard let tiff = canvas.tiffRepresentation,
      let rep  = NSBitmapImageRep(data: tiff),
      let png  = rep.representation(using: .png, properties: [:])
else {
    fputs("❌ Falha ao codificar PNG\n", stderr)
    exit(1)
}

do {
    try png.write(to: URL(fileURLWithPath: outPath))
    print("✅ \(outPath) — \(Int(size))×\(Int(size))  symbol=\(symbolName)  fg=#\(fgHex)  bg=#\(bgHex)")
} catch {
    fputs("❌ Erro ao salvar: \(error)\n", stderr)
    exit(1)
}
