import ImageCaptureCore
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

let sizes = [tr("A4 · 210 × 297 мм"), tr("A5 · 148 × 210 мм"), tr("B5 · 182 × 257 мм"), tr("Letter · 8,5 × 11″")]
let dims = [(210.0, 297.0), (148, 210), (182, 257), (215.9, 279.4)]
let base = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
  .appendingPathComponent("PixScan")
class Scanner: NSObject, ObservableObject, ICDeviceBrowserDelegate, ICScannerDeviceDelegate {
  @AppStorage("keepOriginals") var keep = false
  var stage: Staging?
  var copying = false
  @Published var copyMode = false
  @Published var savedIDs = Set<UUID>()
  var unsaved: Bool { pages.contains { $0.memory != nil && !savedIDs.contains($0.id) } }
  @Published var support: SupportReason?
  let browser = ICDeviceBrowser()
  @Published var scanner: ICScannerDevice?
  @Published var ready = false
  @Published var busy = false
  @Published var cancelling = false
  @Published var exporting = false
  @Published var progress = 0.0
  @Published var screen = 0
  @Published var error = ""
  @Published var note = ""
  @Published var pages = [Sheet]() {
    didSet {
      if let data = try? JSONEncoder().encode(pages.filter { $0.memory == nil }) {
        UserDefaults.standard.set(data, forKey: "session")
      }
    }
  }
  @AppStorage("color") var color = 0
  @AppStorage("dpi") var dpi = 300
  @AppStorage("paper") var size = 0
  @AppStorage("folder") var location = base.path
  var folder: URL { URL(fileURLWithPath: location, isDirectory: true) }
  var attempted = false
  var pending: URL?
  var timer: Timer?
  var ticket = UUID()
  var selected: Int { pages.filter(\.selected).count }
  override init() {
    super.init()
    if let data = UserDefaults.standard.data(forKey: "session"),
      let saved = try? JSONDecoder().decode([Sheet].self, from: data)
    {
      pages = saved
    }
    browser.delegate = self
    browser.browsedDeviceTypeMask = ICDeviceTypeMask(
      rawValue: ICDeviceTypeMask.scanner.rawValue | ICDeviceLocationTypeMask.local.rawValue
        | ICDeviceLocationTypeMask.remote.rawValue)!
    browser.start()
  }
  private var searchID = UUID()
  func checkDiscovery() {
    searchID = UUID()
    let id = searchID
    DispatchQueue.main.asyncAfter(deadline: .now()+10) { [weak self] in
      guard let self, self.searchID == id, self.screen == 1, self.scanner == nil,
            !self.ready, !self.busy, self.error.isEmpty else { return }
      self.error = DriverCheck.message()
    }
  }
  func reconnect() {
    let old = scanner
    old?.delegate = nil
    scanner = nil
    ready = false
    attempted = false
    old?.requestCloseSession()
    browser.stop()
    browser.start()
    checkDiscovery()
  }
  func deviceBrowser(_ browser: ICDeviceBrowser, didAdd d: ICDevice, moreComing: Bool) {
    guard !attempted, scanner == nil, let s = d as? ICScannerDevice, let n = s.name,
      n.localizedCaseInsensitiveContains("pixlab") || n.localizedCaseInsensitiveContains("huawei")
    else { return }
    attempted = true
    scanner = s
    s.delegate = self
    s.requestOpenSession()
    let key = UUID()
    ticket = key
    DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
      guard let self, self.ticket == key, !self.ready, self.scanner === s else { return }
      self.error = tr("Сканер не ответил. Закройте «Захват изображений» и повторите подключение.")
    }
  }
  func deviceBrowser(_ browser: ICDeviceBrowser, didRemove d: ICDevice, moreGoing: Bool) {
    didRemove(d)
  }
  func didRemove(_ d: ICDevice) {
    guard scanner === d else { return }
    if busy { error = tr("Связь потеряна. Предыдущие страницы сохранены.") }
    finish()
    scanner = nil
    ready = false
    attempted = false
  }
  func device(_ d: ICDevice, didOpenSessionWithError e: Error?) {
    guard scanner === d, let e else { return }
    error =
      tr("Не удалось подключиться. Закройте другие программы сканирования и повторите попытку.\n%@", String(describing: e.localizedDescription))
    d.delegate = nil
    scanner = nil
    ready = false
  }
  func device(_ d: ICDevice, didCloseSessionWithError e: Error?) { didRemove(d) }
  func deviceDidBecomeReady(_ d: ICDevice) { if scanner === d { ready = true } }
  func prepare() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }
  func openFolder() {
    do {
      try prepare()
      NSWorkspace.shared.open(folder)
    } catch { self.error = error.localizedDescription }
  }
  func chooseFolder() {
    let p = NSOpenPanel()
    p.canChooseDirectories = true
    p.canChooseFiles = false
    p.canCreateDirectories = true
    p.directoryURL = folder
    if p.runModal() == .OK, let url = p.url { location = url.path }
  }
  func addFiles() {
    let p = NSOpenPanel()
    p.allowedContentTypes = [.image]
    p.allowsMultipleSelection = true
    p.directoryURL = folder
    if p.runModal() == .OK {
      for url in p.urls {
        if Imaging.load(url, limit: 64) != nil {
          pages.append(Sheet(url: url))
        } else {
          error = tr("Не удалось открыть %@", String(describing: url.lastPathComponent))
        }
      }
      screen = 2
      note = ""
    }
  }
  func scan() {
    guard let s = scanner, ready, !busy, !exporting else { return }
    copying = copyMode && screen == 1
    do {
      if keep && !copying {
        try prepare()
        stage = nil
      } else {
        let dir = Staging()
        try dir.create()
        stage = dir
      }
    } catch {
      self.error = error.localizedDescription
      return
    }
    let u = s.selectedFunctionalUnit
    u.measurementUnit = .inches
    u.pixelDataType = [.RGB, .gray, .BW][color]
    let target = u.supportedResolutions.min(by: { abs($0 - dpi) < abs($1 - dpi) }) ?? dpi
    u.resolution = target
    let (w, h) = dims[size]
    let a = u.physicalSize
    u.scanArea = CGRect(x: 0, y: 0, width: min(w / 25.4, a.width), height: min(h / 25.4, a.height))
    s.transferMode = .fileBased
    s.downloadsDirectory = stage?.directory ?? folder
    s.documentName = "PixScan-" + UUID().uuidString
    s.documentUTI = "public.tiff"
    busy = true
    pending = nil
    cancelling = false
    progress = 0
    note = target == dpi ? "" : tr("Драйвер выбрал %@ dpi", String(describing: target))
    ticket = UUID()
    timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
      guard let self, self.busy, let unit = self.scanner?.selectedFunctionalUnit else { return }
      let value = Double(unit.scanProgressPercentDone)
      if value >= 1 && value <= 100 { self.progress = value }
    }
    s.requestScan()
  }
  func cancel() {
    guard busy, !cancelling else { return }
    cancelling = true
    let key = ticket
    scanner?.cancelScan()
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
      guard let self, self.busy, self.ticket == key else { return }
      self.finish()
      self.reconnect()
      self.note = tr("Сеанс прерван. Проверьте папку сканов.")
    }
  }
  func finish() {
    stage = nil
    copying = false
    timer?.invalidate()
    timer = nil
    busy = false
    cancelling = false
    pending = nil
    progress = 0
  }
  func scannerDevice(_ scanner: ICScannerDevice, didScanTo url: URL) {
    if scanner === self.scanner && busy { pending = url }
  }
  func scannerDevice(_ scanner: ICScannerDevice, didCompleteScanWithError e: Error?) {
    guard scanner === self.scanner, busy else { return }
    defer { finish() }
    if cancelling {
      note = tr("Сканирование отменено")
      return
    }
    if let e {
      error = e.localizedDescription
      return
    }
    guard let url = pending else {
      error = tr("Драйвер не передал читаемый скан. Проверьте папку оригиналов.")
      return
    }
    do {
      let sheet = Sheet(url: url, memory: try stage?.read(url))
      guard sheet.load(64) != nil else { throw CocoaError(.fileReadCorruptFile) }
      if copying {
        DispatchQueue.main.async { self.printCopy(sheet) }
      } else {
        pages.append(sheet)
        screen = 2
        if ScanMilestone().recordSuccess() { self.support = .tenth }
      }
    } catch { self.error = error.localizedDescription }
  }
  func printCopy(_ sheet: Sheet) {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString + ".pdf")
    defer { try? FileManager.default.removeItem(at: url) }
    do {
      try Imaging.export([sheet], to: url)
      guard let doc = PDFDocument(url: url),
        let op = doc.printOperation(
          for: NSPrintInfo.shared, scalingMode: .pageScaleToFit, autoRotate: true)
      else { throw CocoaError(.fileReadCorruptFile) }
      op.showsPrintPanel = true
      op.run()
    } catch { self.error = error.localizedDescription }
  }
  func save() {
    guard selected > 0, !busy, !exporting else { return }
    do { try prepare() } catch {
      self.error = error.localizedDescription
      return
    }
    let p = NSSavePanel()
    p.allowedContentTypes = [.pdf]
    p.directoryURL = folder
    let df = DateFormatter()
    df.dateFormat = "yyyy-MM-dd_HH-mm-ss"
    p.nameFieldStringValue = "PixScan_" + df.string(from: Date()) + ".pdf"
    guard p.runModal() == .OK, let url = p.url else { return }
    let list = pages
    exporting = true
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try Imaging.export(list, to: url) }
      DispatchQueue.main.async {
        self.exporting = false
        switch result {
        case .success:
          self.savedIDs.formUnion(list.filter { $0.selected }.map { $0.id })
          self.note = tr("Сохранено · ") + url.lastPathComponent
        case .failure(let e):
          self.error =
            tr("Не удалось сохранить PDF. Проверьте наличие оригиналов и место на диске.\n")
            + e.localizedDescription
        }
      }
    }
  }
}
