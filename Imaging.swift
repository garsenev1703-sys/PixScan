import AppKit
import ImageIO
import PDFKit

struct Edit: Codable, Equatable {
  var turns = 0
  var brightness = 0.0
  var contrast = 0.0
}
struct Sheet: Identifiable, Codable, Equatable {
  var id = UUID()
  let url: URL
  var edit = Edit()
  var selected = true
  var memory:Data?=nil
  enum CodingKeys:String,CodingKey{case id,url,edit,selected}
  func load(_ limit:Int)->(CGImage,CGFloat)?{Imaging.load(url,limit:limit,memory:memory)}

}
enum Imaging {
  static func load(_ url: URL, limit: Int,memory:Data?=nil) -> (CGImage, CGFloat)? {
    let raw:CGImageSource?
 if let memory{raw=CGImageSourceCreateWithData(memory as CFData,nil)}else{raw=CGImageSourceCreateWithURL(url as CFURL,nil)}
 guard let source=raw else{return nil}
    let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any]
    let dpi = props?[kCGImagePropertyDPIWidth as String] as? CGFloat ?? 300
    let opts: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceThumbnailMaxPixelSize: limit, kCGImageSourceCreateThumbnailWithTransform: true,
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) else {
      return nil
    }
    return (image, dpi > 0 ? dpi : 300)
  }
  static func render(_ input: CGImage, _ edit: Edit) -> CGImage? {
    if edit == Edit() { return input }
    let odd = edit.turns % 2 == 1
    let w = odd ? input.height : input.width
    let h = odd ? input.width : input.height
    guard
      let c = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
      let ptr = c.data?.assumingMemoryBound(to: UInt8.self)
    else { return nil }
    c.setFillColor(gray: 1, alpha: 1)
    c.fill(CGRect(x: 0, y: 0, width: w, height: h))
    c.translateBy(x: CGFloat(w) / 2, y: CGFloat(h) / 2)
    c.rotate(by: -CGFloat(edit.turns) * CGFloat.pi / 2)
    c.interpolationQuality = .none
    c.draw(
      input,
      in: CGRect(
        x: -CGFloat(input.width) / 2, y: -CGFloat(input.height) / 2, width: CGFloat(input.width),
        height: CGFloat(input.height)))
    if edit.brightness != 0 || edit.contrast != 0 {
      let lut = (0...255).map { v -> UInt8 in
        let scaled = (Double(v) - 127.5) * (1 + edit.contrast / 100)
        return UInt8(clamping: Int((scaled + 127.5 + edit.brightness * 1.275).rounded()))
      }
      for i in stride(from: 0, to: w * h * 4, by: 4) {
        for j in i...i + 2 { ptr[j] = lut[Int(ptr[j])] }
      }
    }
    return c.makeImage()
  }
  static func export(_ sheets: [Sheet], to url: URL) throws {
    let list = sheets.filter(\.selected)
    guard !list.isEmpty else { throw CocoaError(.fileReadNoSuchFile) }
    let temp = url.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).pdf")
    defer { try? FileManager.default.removeItem(at: temp) }
    guard let pdf = CGContext(temp as CFURL, mediaBox: nil, nil) else {
      throw CocoaError(.fileWriteUnknown)
    }
    for sheet in list {
      try autoreleasepool {
        guard let (input, dpi) = sheet.load(30000),
          let image = render(input, sheet.edit)
        else { throw CocoaError(.fileReadCorruptFile) }
        var box = CGRect(
          x: 0, y: 0, width: CGFloat(image.width) * 72 / dpi,
          height: CGFloat(image.height) * 72 / dpi)
        pdf.beginPage(mediaBox: &box)
        pdf.setFillColor(gray: 1, alpha: 1)
        pdf.fill(box)
        pdf.draw(image, in: box)
        pdf.endPage()
      }
    }
    pdf.closePDF()
    guard PDFDocument(url: temp)?.pageCount == list.count else {
      throw CocoaError(.fileWriteUnknown)
    }
    if FileManager.default.fileExists(atPath: url.path) {
      _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
    } else {
      try FileManager.default.moveItem(at: temp, to: url)
    }
  }
}
