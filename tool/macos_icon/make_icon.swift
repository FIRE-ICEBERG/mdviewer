// Builds the macOS app icon master from the full-bleed square artwork.
//
// Template (Apple macOS icon grid, 1024 x 1024 canvas):
//   - transparent canvas
//   - artwork scaled into an 824 x 824 rounded rectangle, corner radius 185,
//     centered (100 px inset) and clipped to that shape
//   - drop shadow: black at 30% opacity, 28 px blur, offset 0 x -12 px
//
// Run from the repository root:
//   swift tool/macos_icon/make_icon.swift assets/icons/app_icon.png assets/icons/app_icon_macos.png
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count == 3 else {
  FileHandle.standardError.write(Data("usage: make_icon.swift <input.png> <output.png>\n".utf8))
  exit(2)
}
guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, nil),
  let art = CGImageSourceCreateImageAtIndex(src, 0, nil)
else {
  FileHandle.standardError.write(Data("cannot read \(args[1])\n".utf8))
  exit(1)
}

let size = 1024
let inset: CGFloat = 100
let side: CGFloat = 824
let radius: CGFloat = 185
let rect = CGRect(x: inset, y: inset, width: side, height: side)
let shape = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

guard let ctx = CGContext(
  data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
  space: CGColorSpace(name: CGColorSpace.sRGB)!,
  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
else { exit(1) }
ctx.interpolationQuality = .high

// Shadow pass: fill the shape so the shadow is cast, then draw the art on top.
// CoreGraphics' y axis points up, so "-12" is downward on screen.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28,
  color: CGColor(gray: 0, alpha: 0.3))
ctx.addPath(shape)
ctx.setFillColor(CGColor(gray: 0, alpha: 1))
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(shape)
ctx.clip()
ctx.draw(art, in: rect)
ctx.restoreGState()

guard let out = ctx.makeImage(),
  let dest = CGImageDestinationCreateWithURL(
    URL(fileURLWithPath: args[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { exit(1) }
CGImageDestinationAddImage(dest, out, nil)
guard CGImageDestinationFinalize(dest) else { exit(1) }
