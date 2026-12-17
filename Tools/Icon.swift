import AppKit

let space = CGColorSpaceCreateDeviceRGB()
for n in [16, 32, 128, 256, 512] {
  for scale in 1...2 {
    let w = n * scale
    let c = CGContext(
      data: nil, width: w, height: w, bitsPerComponent: 8, bytesPerRow: 0, space: space,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(w) / 1024, y: CGFloat(w) / 1024)
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ color: Int) {
      c.setFillColor(
        red: CGFloat(color >> 16) / 255, green: CGFloat((color >> 8) & 255) / 255,
        blue: CGFloat(color & 255) / 255, alpha: 1)
      c.addPath(
        CGPath(
          roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r,
          transform: nil))
      c.fillPath()
    }
    c.saveGState()
    c.addPath(
      CGPath(
        roundedRect: CGRect(x: 72, y: 72, width: 880, height: 880), cornerWidth: 200,
        cornerHeight: 200, transform: nil))
    c.clip()
    c.drawLinearGradient(
      CGGradient(
        colorsSpace: space,
        colors: [
          CGColor(red: 0.08, green: 0.75, blue: 1, alpha: 1),
          CGColor(red: 0.03, green: 0.18, blue: 0.87, alpha: 1),
        ] as CFArray, locations: nil)!, start: CGPoint(x: 300, y: 960), end: CGPoint(x: 700, y: 64),
      options: [])
    c.restoreGState()
    rect(203, 227, 618, 217, 72, 0x082e99)
    rect(203, 272, 618, 192, 65, 0xeeffff)
    rect(288, 362, 448, 403, 48, 0xffffff)
    rect(358, 633, 303, 29, 14, 0x358aff)
    rect(358, 560, 202, 29, 14, 0x97cefe)
    rect(196, 429, 632, 55, 26, 0x083baf)
    rect(196, 446, 632, 28, 14, 0x40f9e1)
    rect(677, 323, 61, 24, 12, 0x0b64fa)
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(
      to: URL(
        fileURLWithPath: "build/PixScan.iconset/icon_\(n)x\(n)" + (scale == 2 ? "@2x" : "") + ".png"
      ))
  }
}
func sizeData(_ n: Int) -> Data {
  var b = UInt32(n).bigEndian
  return withUnsafeBytes(of: &b) { Data($0) }
}
var payload = Data()
for (key, name) in [
  ("icp4", "16x16"), ("ic11", "16x16@2x"), ("icp5", "32x32"), ("ic12", "32x32@2x"),
  ("ic07", "128x128"), ("ic13", "128x128@2x"), ("ic08", "256x256"), ("ic14", "256x256@2x"),
  ("ic09", "512x512"), ("ic10", "512x512@2x"),
] {
  let png = try Data(contentsOf: URL(fileURLWithPath: "build/PixScan.iconset/icon_\(name).png"))
  payload += Data(key.utf8) + sizeData(png.count + 8) + png
}
try (Data("icns".utf8) + sizeData(payload.count + 8) + payload).write(
  to: URL(fileURLWithPath: "build/PixScan.icns"))
