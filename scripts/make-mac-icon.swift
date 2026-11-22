// Makes the macOS app icon sizes from the 1024-pixel iOS icon.
//
// Usage: swift scripts/make-mac-icon.swift <source-1024.png> <output-dir>
//
// The iOS icon is a full-bleed square. A Mac icon sits inside Apple's icon grid: the artwork is
// scaled to 824 x 824 on a transparent 1024 x 1024 canvas and clipped to a rounded rectangle with a
// 185.4 corner radius (both at 1024 scale). The script writes mac-<size>.png and mac-<size>@2x.png for
// 16, 32, 128, 256 and 512 points. CoreGraphics and ImageIO only.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("make-mac-icon: \(message)\n".utf8))
    exit(1)
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else { fail("usage: swift scripts/make-mac-icon.swift <source-1024.png> <output-dir>") }
let sourceURL = URL(fileURLWithPath: arguments[1])
let outputURL = URL(fileURLWithPath: arguments[2], isDirectory: true)

guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
      let artwork = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fail("cannot read \(sourceURL.path)") }
guard artwork.width == 1024, artwork.height == 1024 else {
    fail("source must be 1024 x 1024, found \(artwork.width) x \(artwork.height)")
}

let canvas: CGFloat = 1024
let tile: CGFloat = 824
let cornerRadius: CGFloat = 185.4
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

/// Draws the icon at `pixels` square: transparent outside the rounded tile.
func render(pixels: Int) -> CGImage {
    guard let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fail("cannot create a \(pixels)-pixel context") }
    context.interpolationQuality = .high
    let scale = CGFloat(pixels) / canvas
    context.scaleBy(x: scale, y: scale)
    let inset = (canvas - tile) / 2
    let rect = CGRect(x: inset, y: inset, width: tile, height: tile)
    context.addPath(CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
    context.clip()
    context.draw(artwork, in: rect)
    guard let image = context.makeImage() else { fail("cannot render \(pixels) pixels") }
    return image
}

func write(_ image: CGImage, to url: URL) {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fail("cannot write \(url.path)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fail("cannot finish \(url.path)") }
}

try? FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    write(render(pixels: points), to: outputURL.appendingPathComponent("mac-\(points).png"))
    write(render(pixels: points * 2), to: outputURL.appendingPathComponent("mac-\(points)@2x.png"))
}
print("make-mac-icon: wrote 10 files to \(outputURL.path)")
