import AppKit
import SwiftUI

let boosty = URL(string: "https://boosty.to/podped")!
enum SupportReason: String, Identifiable {
  case manual, tenth
  var id: String { rawValue }
}
struct SupportPanel: View {
  let reason: SupportReason
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    VStack(spacing: 16) {
      HStack {
        Spacer()
        Button {
          dismiss()
        } label: {
          Image(systemName: "xmark").font(.headline).foregroundStyle(.secondary)
        }.buttonStyle(.plain).keyboardShortcut(.cancelAction).focusEffectDisabled().accessibilityLabel(tr("Закрыть"))
      }
      Image(systemName: "heart.fill").font(.system(size: 36)).foregroundStyle(.pink).frame(
        width: 74, height: 74
      ).background(.pink.opacity(0.09), in: Circle())
      Text(
        reason == .tenth ? tr("Понравилось приложение?\nПоддержи автора!") : tr("Поддержать разработчика")
      ).font(.title2.bold()).multilineTextAlignment(.center)
      Text(tr("PixScan разработан podped для удобного сканирования документов."))
        .multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(
          horizontal: false, vertical: true)
      Link(destination: boosty) {
        Label(tr("Поддержать на Boosty"), systemImage: "arrow.up.right").font(.headline).frame(
          width: 235, height: 40
        ).foregroundStyle(.white).background(blue, in: Capsule())
      }.buttonStyle(.plain).help(boosty.absoluteString)
      Button(reason == .tenth ? tr("Продолжить сканирование") : tr("Закрыть")) { dismiss() }.buttonStyle(
        .plain
      ).foregroundStyle(blue)
    }.padding(.horizontal, 24).padding(.bottom, 26).padding(.top, 16).frame(width: 390).background(
      paper)
  }
}

struct WindowControls: NSViewRepresentable {
  final class Host: NSView {
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let w = window else { return }
      Self.configure(w)
      DispatchQueue.main.async { [weak w] in if let w { Self.configure(w) } }
    }
    static func configure(_ w: NSWindow) {
      var behavior = w.collectionBehavior
      behavior.remove([.fullScreenPrimary, .fullScreenAuxiliary])
      behavior.insert(.fullScreenNone)
      w.collectionBehavior = behavior
      w.standardWindowButton(.zoomButton)?.isEnabled = false
    }
  }
  func makeNSView(context: Context) -> Host { Host() }
  func updateNSView(_ view: Host, context: Context) { if let w = view.window { Host.configure(w) } }
}

extension View {
 @ViewBuilder func pixScanWindow() -> some View {
   if #available(macOS 15, *) { self.windowFullScreenBehavior(.disabled) }
   else { self } // WindowControls applies AppKit restrictions on Sonoma.
 }
}
