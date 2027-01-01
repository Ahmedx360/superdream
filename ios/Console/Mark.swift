// Host-side catalog renderer for supplied PNGs and the independent default.
import AppKit
import ImageIO

let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let catalog = output.appendingPathComponent("Identity.xcassets")
let icon = catalog.appendingPathComponent("AppIcon.appiconset")
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
  data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 4096, space: rgb,
  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let bounds = CGRect(x: 0, y: 0, width: 1024, height: 1024)

if CommandLine.arguments.count == 3 {
  let url = URL(fileURLWithPath: CommandLine.arguments[2])
  guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
    CGImageSourceGetType(source) as String? == "public.png",
    CGImageSourceGetCount(source) == 1,
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
    properties[kCGImagePropertyPixelWidth] as? Int == 1024,
    properties[kCGImagePropertyPixelHeight] as? Int == 1024,
    let input = CGImageSourceCreateImageAtIndex(source, 0, nil),
    CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
  else {
    fputs("Expected a single 1024 × 1024 PNG icon.\n", stderr)
    exit(1)
  }
  // App icons must be opaque.
  ctx.setFillColor(CGColor(gray: 1, alpha: 1))
  ctx.fill(bounds)
  ctx.draw(input, in: bounds)
} else {
  // Three staggered keys on a midnight background.
  ctx.setFillColor(CGColor(red: 0.06, green: 0.12, blue: 0.20, alpha: 1))
  ctx.fill(bounds)
  let keys = [
    CGColor(red: 0.24, green: 0.82, blue: 0.75, alpha: 1),
    CGColor(red: 0.96, green: 0.95, blue: 0.84, alpha: 1),
    CGColor(red: 1, green: 0.58, blue: 0.38, alpha: 1),
  ]
  for (index, color) in keys.enumerated() {
    let rect = CGRect(x: 192 + index * 240, y: 212 + index * 100, width: 160, height: 400)
    ctx.setFillColor(color)
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 80, cornerHeight: 80, transform: nil))
    ctx.fillPath()
  }
}

try FileManager.default.createDirectory(at: icon, withIntermediateDirectories: true)
let image = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try image.representation(using: .png, properties: [:])!.write(
  to: icon.appendingPathComponent("Mark.png"), options: .atomic)
let info = ["version": 1, "author": "xcode"] as [String: Any]
let images = [
  ["filename": "Mark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"]
]
for (dir, object) in [
  (catalog, ["info": info] as [String: Any]), (icon, ["info": info, "images": images]),
] {
  try JSONSerialization.data(withJSONObject: object, options: .sortedKeys).write(
    to: dir.appendingPathComponent("Contents.json"), options: .atomic)
}
