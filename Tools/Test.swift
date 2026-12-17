import PDFKit

@main struct Test {
  static func main() throws {
    let files = CommandLine.arguments.dropFirst().map {
      URL(fileURLWithPath: $0).standardizedFileURL
    }
    for file in files {
      let img = Imaging.load(file, limit: 30000)
      NSLog("loaded %d", img?.0.width ?? 0)
      if let img {
        NSLog("render %d", Imaging.render(img.0, Edit(turns: 1, brightness: 20))?.width ?? 0)
      }
    }
    let a = Sheet(url: files.first!)
    let b = Sheet(url: files.first!, edit: Edit(turns: 1, brightness: 20, contrast: 25))
    var c = Sheet(url: files.last!)
    c.selected = false
    let output = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString + ".pdf")
    defer { try? FileManager.default.removeItem(at: output) }
    let list = [a, c, b]
    let data = try JSONEncoder().encode(list)
    let decoded = try JSONDecoder().decode([Sheet].self, from: data)
    precondition(decoded == list)
    for pages in [list, [b, a], [b]] {
      try Imaging.export(pages, to: output)
      let pdf = PDFDocument(url: output)!
      let chosen = pages.filter(\.selected)
      precondition(pdf.pageCount == chosen.count)
      for (i, p) in chosen.enumerated() {
        let size = pdf.page(at: i)!.bounds(for: .mediaBox).size
        print(i, size)
        precondition((size.width > size.height) == (p.edit.turns == 1))
        precondition(abs(max(size.width, size.height) - 842) < 2)
      }
    }
    let session=Staging()
    try session.create()
    let tmp=session.directory.appendingPathComponent("driver.tiff")
    let rep=NSBitmapImageRep(data:try Data(contentsOf:files[0]))!
    try rep.tiffRepresentation!.write(to:tmp)
    let page=Sheet(url:tmp,memory:try session.read(tmp))
    session.clear()
    precondition(!FileManager.default.fileExists(atPath:tmp.path))
    precondition(page.load(240) != nil)
    try Imaging.export([page,a],to:output)
    precondition(PDFDocument(url:output)?.pageCount==2)
    precondition(Toner.ipp(" marker-types (1setOf keyword) = waste-toner,toner\n marker-levels (1setOf integer) = 12,64")?.percent==64)
    precondition(Toner.ipp(" marker-levels (integer) = -1")==nil)
    precondition(Toner.ipp(" printer-supply (octetString) = class=supplyThatIsConsumed;type=toner;maxcapacity=200;level=60;")?.percent==30)
    print("PASS: temporary TIFF, PDF, toner parser")
  }
}
