import AppKit
import SwiftUI

let blue = Color(red: 0.04, green: 0.34, blue: 1)
let paper = Color(red: 0.949, green: 0.953, blue: 0.961)
struct Pill: ButtonStyle {
  var primary = false
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: 13, weight: .medium)).lineLimit(1).padding(.horizontal, 19).frame(
      height: 38
    ).foregroundStyle(primary ? Color.white : blue).background(
      primary ? blue : Color.black.opacity(0.055), in: Capsule()
    ).opacity(enabled ? (c.isPressed ? 0.6 : 1) : 0.42)
  }
}
extension View {
  func card() -> some View {
    padding(20).frame(maxWidth: .infinity).background(
      .white, in: RoundedRectangle(cornerRadius: 18))
  }
}
struct Preview: View {
  let page: Sheet
  var limit = 350
  @State private var bitmap: CGImage?
  @State private var failed = false
  var body: some View {
    Group {
      if let bitmap {
        Image(decorative: bitmap, scale: 1).resizable().scaledToFit()
      } else if failed {
        Label(tr("Нет файла"), systemImage: "exclamationmark.triangle")
      } else {
        ProgressView()
      }
    }
    .task(id: page) {
      let p = page
      let l = limit
      let value = await Task.detached {
        p.load(l).flatMap { Imaging.render($0.0, p.edit) }
      }.value
      if !Task.isCancelled {
        bitmap = value
        failed = value == nil
      }
    }
  }
}
struct Editor: View {
  let page: Sheet
  let commit: (Edit) -> Void
  @Environment(\.dismiss) var dismiss
  @State var edit: Edit
  @State var ask = false
  @State var zoom = 1.0
  @State var input: CGImage?
  @State var output: CGImage?
  @State var failed = false
  init(page: Sheet, commit: @escaping (Edit) -> Void) {
    self.page = page
    self.commit = commit
    _edit = State(initialValue: page.edit)
  }
  func slider(_ label: String, _ icon: String, _ value: Binding<Double>) -> some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Label(label, systemImage: icon)
        Spacer()
        Text(value.wrappedValue.formatted(.number.precision(.fractionLength(0)))).monospacedDigit()
      }
      Slider(value: value, in: -100...100, step: 0.1).accessibilityLabel(label)
    }
  }
  @State var contrastOpen = false
  @State var brightnessOpen = false
  var body: some View {
    VStack(spacing: 12) {
      HStack {
        Button {
          dismiss()
        } label: {
          Image(systemName: "arrow.left").font(.title3)
        }
        Text(tr("Редактирование изображения")).font(.headline)
        Spacer()
        Button {
          zoom = max(1, zoom - 0.5)
        } label: {
          Image(systemName: "minus.magnifyingglass")
        }.disabled(zoom == 1)
        Button(zoom == 1 ? tr("Вписать") : "× " + zoom.formatted()) { zoom = 1 }
        Button {
          zoom = min(4, zoom + 0.5)
        } label: {
          Image(systemName: "plus.magnifyingglass")
        }.disabled(zoom == 4)
      }.buttonStyle(.plain)
      HStack(spacing: 20) {
        Button {
          contrastOpen = true
        } label: {
          Image(systemName: "circle.lefthalf.filled")
        }.help(tr("Контраст")).popover(isPresented: $contrastOpen) {
          slider(tr("Контраст"), "circle.lefthalf.filled", $edit.contrast).padding(20).frame(width: 330)
            .font(.body)
        }
        Button {
          brightnessOpen = true
        } label: {
          Image(systemName: "sun.max.fill")
        }.help(tr("Яркость")).popover(isPresented: $brightnessOpen) {
          slider(tr("Яркость"), "sun.max", $edit.brightness).padding(20).frame(width: 330).font(.body)
        }
        Button {
          edit.turns = (edit.turns + 1) % 4
        } label: {
          Image(systemName: "rotate.right")
        }.help(tr("Повернуть на 90°"))
          .contextMenu { Button(tr("Повернуть влево")) { edit.turns = (edit.turns + 3) % 4 } }
        if edit != Edit() {
          Button {
            edit = Edit()
          } label: {
            Image(systemName: "arrow.counterclockwise")
          }.help(tr("Сбросить правки"))
        }
      }.font(.title2).buttonStyle(.plain)
      GeometryReader { g in
        ScrollView([.horizontal, .vertical]) {
          if let output {
            Image(decorative: output, scale: 1).resizable().scaledToFit().frame(
              width: (g.size.width - 22) * zoom, height: (g.size.height - 22) * zoom
            ).padding(11)
          } else if failed {
            Text(tr("Оригинал недоступен"))
          } else {
            ProgressView()
          }
        }
      }
      HStack(spacing: 14) {
        Button {
          dismiss()
        } label: {
          Text(tr("ОТМЕНА")).frame(width: 115)
        }.keyboardShortcut(.cancelAction).buttonStyle(Pill())
        Button {
          if edit == page.edit { dismiss() } else { ask = true }
        } label: {
          Text(tr("ОК")).frame(width: 115)
        }.buttonStyle(Pill(primary: true)).disabled(output == nil)
      }
    }.padding(24).frame(width: 768, height: 490).background(paper).interactiveDismissDisabled(
      edit != page.edit
    )
    .alert(tr("Сохранить изменения?"), isPresented: $ask) {
      Button(tr("Отмена"), role: .cancel) {}
      Button(tr("Сохранить")) {
        commit(edit)
        dismiss()
      }
    }
    .task {
      let f = page
      input = await Task.detached { f.load(1900)?.0 }.value
      failed = input == nil
      if let input { output = Imaging.render(input, edit) }
    }
    .task(id: edit) {
      guard let input else { return }
      let e = edit
      try? await Task.sleep(nanoseconds: 25_000_000)
      guard !Task.isCancelled else { return }
      let image = await Task.detached { Imaging.render(input, e) }.value
      if !Task.isCancelled {
        output = image
        failed = image == nil
      }
    }
  }
}
struct Root: View {
  @ObservedObject var m: Scanner
  @StateObject var ink = Supply()
  @State var tab = 0
  @State var help = false
  @State var details = false
  @State var adding = false
  @Environment(\.openSettings) var openSettings
  @State var editor: Sheet?
  @State var prefs = false
  @State var clearing = false
  @State var removed: [Sheet]?
  var body: some View {
    VStack(spacing: 12) {
      HStack(spacing: 13) {
        if m.screen > 0 {
          Button {
            m.screen -= 1
          } label: {
            Image(systemName: "arrow.left")
          }.keyboardShortcut(.leftArrow, modifiers: .command)
        }
        if m.screen == 0 {
          Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 20, height: 20)
          Text("PixScan").font(.system(size: 13)).foregroundStyle(.secondary)
        } else {
          Text(
            m.screen == 2
              ? tr("Перетащите для сортировки страниц") : m.copyMode ? tr("Копирование") : tr("Сканирование")
          ).font(.headline)
        }
        if m.screen == 2 {
          Text(tr("Выбрано %@ из %@", String(describing: m.selected), String(describing: m.pages.count))).foregroundStyle(.secondary)
        }
        Spacer()
        if m.screen == 2 {
          if let old = removed {
            Button(tr("Вернуть")) {
              m.pages = old
              removed = nil
            }
          }
          Button {
            let all = m.selected == m.pages.count
            m.pages = m.pages.map {
              var p = $0
              p.selected = !all
              return p
            }
          } label: {
            Image(
              systemName: m.selected == m.pages.count && m.selected > 0
                ? "checkmark.square.fill" : "square")
          }.help(tr("Выбрать все или снять выделение")).disabled(m.pages.isEmpty)
          Button {
            removed = m.pages
            m.pages.removeAll { $0.selected }
            m.note = ""
          } label: {
            Image(systemName: "trash")
          }.disabled(m.selected == 0).help(tr("Убрать выбранные из подборки"))
        }
        if m.screen == 0 {
          Button {
            m.support = .manual
          } label: {
            Image(systemName: "heart.fill").font(.system(size: 15, weight: .medium)).frame(
              width: 22, height: 22
            ).contentShape(Rectangle())
          }.help(tr("Поддержать разработчика")).accessibilityLabel(tr("Поддержать разработчика"))
            .focusEffectDisabled()
        }
        Menu {
          Button(tr("Настройки")) { prefs = true }.keyboardShortcut(",", modifiers: .command)
          Button(tr("Добавить файлы…")) { m.addFiles() }
          Button(tr("Обновить уровень тонера")) { ink.refresh() }
          Button(tr("Советы")) { help = true }
        } label: {
          Image(systemName: "square.grid.2x2.fill")
        }.menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize().help(tr("Настройки"))
      }.buttonStyle(.plain).font(.system(size: 16))
      if m.screen == 2 { gallery } else { setup }
    }.padding(.horizontal, 24).padding(.bottom, 19).padding(.top, 10).frame(
      minWidth: 800, minHeight: 455
    ).background(paper)
      .onAppear { ink.refresh() }
      .onReceive(Timer.publish(every: 120, on: .main, in: .common).autoconnect()) { _ in
        if m.screen == 0 && !m.busy { ink.refresh() }
      }
      .background(WindowControls().frame(width: 0, height: 0))
      .sheet(item: $m.support) { reason in SupportPanel(reason: reason) }
      .sheet(isPresented: $help) { tips }
      .onChange(of: m.screen) { _, value in if value == 2 { m.copyMode = false }; if value == 1 { m.checkDiscovery() } }

      .disabled(m.busy || m.exporting)
      .overlay { if m.busy || m.exporting { progress } }
      .sheet(item: $editor) { page in
        Editor(page: page) { e in
          if let i = m.pages.firstIndex(where: { $0.id == page.id }) {
            m.savedIDs.remove(page.id)
            m.pages[i].edit = e
            m.note = tr("Правки сохранены в подборке")
            removed = nil
          }
        }
      }
      .sheet(isPresented: $prefs) { settings }
      .alert("PixScan", isPresented: Binding(get: { !m.error.isEmpty }, set: { _ in m.error = "" }))
    {
      Button(tr("ОК")) { m.error = "" }
    } message: {
      Text(m.error)
    }
      .alert(tr("Завершить подборку?"), isPresented: $clearing) {
        Button(tr("Отмена"), role: .cancel) {}
        Button(tr("Завершить")) {
          m.savedIDs = []
          m.pages = []
          m.screen = 0
          m.note = ""
          removed = nil
        }
      } message: {
        Text(
          m.unsaved
            ? tr("Есть временные страницы без сохранённого PDF. Если завершить сейчас, они будут потеряны.")
            : tr("Временные листы будут убраны. Сохранённые PDF, постоянные оригиналы и файлы с диска останутся.")
        )
      }
      .onChange(of: m.pages.count) { old, new in if new > old { removed = nil } }
      .preferredColorScheme(.light).tint(blue)
  }
  var progress: some View {
    ZStack {
      Color.black.opacity(0.1)
      VStack(spacing: 18) {
        HStack {
          Text(m.exporting ? tr("Сохранение PDF…") : m.cancelling ? tr("Отмена…") : tr("Сканирование…")).font(
            .headline)
          Spacer()
          if m.busy && !m.cancelling {
            if m.progress > 0 { Text("\(Int(m.progress)) %").monospacedDigit() }
            Button(tr("Отмена")) { m.cancel() }
          }
        }
        if m.progress > 0 && !m.cancelling {
          ProgressView(value: m.progress, total: 100)
        } else {
          ProgressView().progressViewStyle(.linear)
        }
      }.card().frame(width: 395).shadow(color: .black.opacity(0.13), radius: 12, y: 4)
    }
  }
  func art(_ name: String) -> Image {
    Image(
      nsImage: Bundle.main.url(forResource: name, withExtension: "png").flatMap {
        NSImage(contentsOf: $0)
      } ?? NSImage(systemSymbolName: "printer", accessibilityDescription: nil)!)
  }
  var toner: some View {
    Button {
      details = true
      if !ink.checking { ink.refresh() }
    } label: {
      VStack(alignment: .trailing, spacing: 2) {
        HStack(spacing: 4) {
          Image(systemName: "info.circle").font(.caption).foregroundStyle(.secondary)
          Text(ink.checking ? tr("Проверка…") : ink.result?.label ?? tr("Нет данных"))
            .foregroundStyle(
              ink.result == nil
                ? Color.secondary : (ink.result?.percent ?? 0) < 15 ? Color.orange : Color.green)
        }
        Text(tr("Уровень тонера")).font(.system(size: 10)).foregroundStyle(.secondary)
      }
    }.help(tr("Уровень тонера приведён для справки")).popover(isPresented: $details) {
      VStack(alignment: .leading, spacing: 12) {
        Text(tr("Чёрный картридж")).font(.headline)
        Text(ink.checking ? tr("Проверка…") : ink.result?.label ?? tr("Принтер не сообщил уровень тонера"))
        if let n = ink.result?.percent { ProgressView(value: Double(n), total: 100) }
        if let r = ink.result { Text(tr("Источник · ") + r.source) }
        if let checked = ink.checked {
          Text(tr("Проверено в ") + checked.formatted(date: .omitted, time: .standard)).foregroundStyle(
            .secondary)
        }
        queuePicker
        Button(tr("Обновить")) { ink.refresh() }.disabled(ink.checking)
      }.padding(20).frame(width: 320)
    }
  }
  var queuePicker: some View {
    Group {
      if !ink.names.isEmpty {
        Picker(tr("Принтер"), selection: Binding(get: { ink.current }, set: { ink.refresh($0) })) {
          ForEach(ink.names, id: \.self) { name in
            Text(name.replacingOccurrences(of: "_", with: " ")).tag(name)
          }
        }.disabled(ink.checking)
      } else {
        Text(tr("Нет очереди PixLab в macOS")).foregroundStyle(.secondary)
      }
    }
  }
  func action(_ copy: Bool) -> some View {
    Button {
      m.copyMode = copy
      m.screen = 1
    } label: {
      HStack {
        Text(copy ? tr("Копирование") : tr("Сканирование")).font(.system(size: 14))
        Spacer()
        Image(systemName: copy ? "plus.square.fill.on.square.fill" : "viewfinder").font(
          .system(size: 19, weight: .bold)
        ).foregroundStyle(copy ? Color.mint : Color.cyan)
      }.padding(.horizontal, 15).frame(maxWidth: .infinity, minHeight: 64).background(
        .white, in: RoundedRectangle(cornerRadius: 17))
    }
  }
  var setup: some View {
    HStack(spacing: 40) {
      VStack(spacing: 12) {
        if m.screen == 0 {
          art("printer").resizable().scaledToFit().frame(width: 205, height: 185)
          Menu {
            Button(tr("Повторить подключение")) {
              m.reconnect()
              ink.refresh()
            }
            Button(tr("Выбор принтера для тонера")) {
              tab = 1
              prefs = true
            }
          } label: {
            Text(
              ink.current.isEmpty
                ? (m.scanner?.name ?? "HUAWEI PixLab X1")
                : ink.current.replacingOccurrences(of: "_", with: " ")
            ).font(.system(size: 17, weight: .bold))
            Image(systemName: "chevron.down")
          }.menuStyle(.borderlessButton).fixedSize()
          Button(tr("ДОБАВИТЬ ПРИНТЕР")) {
            if let u = URL(
              string: "x-apple.systempreferences:com.apple.Print-Scan-Settings.extension")
            {
              NSWorkspace.shared.open(u)
            }
          }.foregroundStyle(blue)
        } else {
          art(m.copyMode ? "copy" : "scanner").resizable().scaledToFit().frame(height: 225)
          Text(
            m.copyMode
              ? tr("Положите оригинал на стекло и закройте крышку. После сканирования выберите принтер и число копий в окне печати.")
              : tr("Разместите один лист в области сканирования, закройте крышку, установите параметры сканирования и нажмите СКАНИРОВАТЬ.")
          ).font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            .frame(width: 300)
        }
      }.frame(maxWidth: .infinity)
      VStack(spacing: 12) {
        if m.screen == 0 {
          HStack {
            Text(m.ready ? tr("Режим ожидания") : m.scanner == nil ? tr("Поиск сканера…") : tr("Подключение…"))
              .font(.system(size: 16))
            Spacer()
            toner
          }.padding(.horizontal, 16).frame(height: 72).background(
            .white, in: RoundedRectangle(cornerRadius: 18))
          HStack(spacing: 12) {
            action(true)
            action(false)
          }
          VStack(alignment: .leading, spacing: 5) {
            HStack {
              Text(tr("Избранное")).bold()
              Spacer()
              if !m.pages.isEmpty {
                Button(tr("Страницы · %@", String(describing: m.pages.count))) { m.screen = 2 }.foregroundStyle(blue)
              }
            }.padding(.horizontal, 12)
            Button {
              help = true
            } label: {
              art("tips").resizable().scaledToFill().frame(height: 174).clipped().overlay(
                alignment: .bottomLeading
              ) {
                VStack(alignment: .leading, spacing: 3) {
                  Text(tr("Советы")).bold()
                  Text(tr("Начните работу с…")).font(.caption)
                }.padding(14)
              }.clipShape(RoundedRectangle(cornerRadius: 16))
            }
          }.padding(.top, 9)
        } else {
          Spacer()
          options
          if !m.copyMode {
            Button {
              m.screen = 2
            } label: {
              HStack {
                Text(tr("Посмотреть отсканированные файлы"))
                Spacer()
                Image(systemName: "chevron.right")
              }.card()
            }
          }
          if !m.ready { Button(tr("Повторить подключение")) { m.reconnect() }.foregroundStyle(blue) }
          Spacer()
          HStack {
            Button {
              m.screen = 0
            } label: {
              Text(tr("ОТМЕНА")).frame(width: 108)
            }.buttonStyle(Pill())
            scanButton
          }
        }
      }.frame(width: 350)
    }.frame(maxHeight: .infinity).padding(.horizontal, 6).buttonStyle(.plain)
  }
  var options: some View {
    VStack(spacing: 16) {
      Picker(tr("Цвета"), selection: $m.color) {
        Text(tr("Цветной")).tag(0)
        Text(tr("Оттенки серого")).tag(1)
        Text(tr("Чёрно-белый")).tag(2)
      }
      Picker(tr("Качество"), selection: $m.dpi) {
        Text(tr("Низкое · 300 dpi")).tag(300)
        Text(tr("Стандартное · 600 dpi")).tag(600)
        Text(tr("Высокое · 1200 dpi")).tag(1200)
      }
      Picker(tr("Размер области"), selection: $m.size) {
        ForEach(0..<4, id: \.self) { i in Text(sizes[i]).tag(i) }
      }
    }.card()
  }
  var settings: some View {
    HStack(spacing: 0) {
      VStack(spacing: 12) {
        ForEach(0..<3, id: \.self) { i in
          Button {
            tab = i
          } label: {
            Text([tr("Общие"), tr("Устройство"), tr("Сведения")][i]).fontWeight(tab == i ? .semibold : .regular)
              .frame(width: 138, height: 37).foregroundStyle(tab == i ? blue : .primary).background(
                tab == i ? blue.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 10))
          }.focusable(false).focusEffectDisabled()
        }
        Spacer()
      }.padding(14).frame(maxHeight: .infinity).background(.white)
      VStack(alignment: .leading, spacing: 14) {
        HStack {
          Text(tr("Настройки")).font(.headline)
          Spacer()
          Button {
            prefs = false
          } label: {
            Image(systemName: "xmark")
          }.keyboardShortcut(.cancelAction).focusEffectDisabled()
        }
        if tab == 0 {
          VStack(alignment: .leading, spacing: 11) {
            Text(tr("Сохранение документов")).bold()
            Text(tr("Отсканированные документы будут сохранены в")).foregroundStyle(.secondary)
            HStack {
              Text(m.location).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
              Spacer()
              Button(tr("ИЗМЕНИТЬ")) { m.chooseFolder() }.foregroundStyle(blue)
            }
            Divider()
            Toggle(tr("Сохранять оригиналы"), isOn: $m.keep).toggleStyle(.checkbox)
            Text(
              m.keep
                ? tr("Новые сканы остаются в папке в формате TIFF. PDF сохраняется отдельно.")
                : tr("Новые сканы хранятся в памяти до завершения подборки. На диске останется только PDF, если его сохранить.")
            ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }.card()
          Button(tr("Вернуть папку по умолчанию")) { m.location = base.path }.foregroundStyle(blue)
        } else if tab == 1 {
          VStack(alignment: .leading, spacing: 14) {
            Text(m.scanner?.name ?? "HUAWEI PixLab").bold()
            queuePicker
            toner
            Button(tr("Повторить подключение")) {
              m.reconnect()
              ink.refresh()
            }.foregroundStyle(blue)
          }.card()
        } else {
          VStack(alignment: .leading, spacing: 12) {
            Text("PixScan").bold()
            Text(
              tr("Неофициальная версия для macOS по образцу Huawei Print. Сканирование через драйвер ICA, копирование через системную печать.")
            )
          }.card()
          Spacer()
          VStack(alignment: .leading, spacing: 9) {
            Text(tr("Разработчик")).font(.headline)
            Text(tr("Реализовано podped для удобного сканирования документов.")).fixedSize(
              horizontal: false, vertical: true)
            Link(destination: boosty) {
              Label(tr("Поддержать на Boosty"), systemImage: "heart.fill").foregroundStyle(blue)
            }.help(boosty.absoluteString)
          }.card()
        }
        if tab != 2 { Spacer() }
      }.padding(24).frame(width: 515)
    }.buttonStyle(.plain).frame(height: 390).background(paper)
  }
  var tips: some View {
    VStack(alignment: .leading, spacing: 18) {
      Text(tr("Советы")).font(.title2.bold())
      Text(tr("1. Выберите «Сканирование» и положите лист лицевой стороной вниз."))
      Text(tr("2. Нажмите пробел для сканирования. Повторите для каждого листа."))
      Text(tr("3. Дважды нажмите на миниатюру для правки. Перетащите лист для сортировки."))
      Text(
        tr("4. Отметьте страницы и нажмите ⌘S. Без галочки «Сохранять оригиналы» останется только PDF.")
      )
      Button(tr("ГОТОВО")) { help = false }.buttonStyle(Pill(primary: true))
    }.padding(28).frame(width: 430)
  }
  var scanButton: some View {
    Button {
      m.scan()
    } label: {
      Text(m.screen == 2 ? tr("СКАНИРОВАТЬ ЕЩЁ") : m.copyMode ? tr("КОПИРОВАТЬ") : tr("СКАНИРОВАТЬ")).frame(
        minWidth: 110)
    }.keyboardShortcut(.space, modifiers: []).buttonStyle(Pill(primary: m.screen == 1)).disabled(
      !m.ready)
  }
  var gallery: some View {
    VStack(spacing: 12) {
      ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 10)], spacing: 14) {
          ForEach(Array(m.pages.enumerated()), id: \.element.id) { i, page in tile(page, i) }
        }.padding(.top, 16)
      }.overlay {
        if m.pages.isEmpty {
          VStack(spacing: 14) {
            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 48))
            Text(tr("Нет записей"))
            Button(tr("Добавить файлы…")) { m.addFiles() }.foregroundStyle(blue)
          }.foregroundStyle(.secondary)
        }
      }
      Text(m.note.isEmpty && m.unsaved ? tr("Есть несохранённые страницы") : m.note).font(.caption)
        .foregroundStyle(.secondary).lineLimit(1)
      HStack(spacing: 12) {
        Button(tr("ОТКРЫТЬ ПАПКУ")) { m.openFolder() }
        scanButton
        Button(tr("СОХРАНИТЬ КАК PDF")) { m.save() }.keyboardShortcut("s").disabled(m.selected == 0)
        Button {
          if m.pages.isEmpty && removed == nil { m.screen = 0 } else { clearing = true }
        } label: {
          Text(tr("ГОТОВО")).frame(width: 112)
        }.buttonStyle(Pill(primary: true))
      }.buttonStyle(Pill())
    }
  }
  func tile(_ page: Sheet, _ index: Int) -> some View {
    ZStack {
      Preview(page: page).padding(5)
      VStack {
        HStack {
          Text("\(index+1)").bold().padding(4).background(
            .white, in: RoundedRectangle(cornerRadius: 5))
          Spacer()
          Button {
            editor = page
          } label: {
            Image(systemName: "pencil").font(.caption).foregroundStyle(.secondary)
          }.help(tr("Редактировать"))
        }
        Spacer()
        HStack {
          if page.edit != Edit() {
            Image(systemName: "slider.horizontal.3").padding(4).background(.white)
          }
          Spacer()
          Button {
            toggle(page)
          } label: {
            Image(systemName: page.selected ? "checkmark.square.fill" : "square").font(.title2)
              .foregroundStyle(blue).background(.white)
          }
        }
      }.padding(6).buttonStyle(.plain)
    }.frame(width: 102, height: 144).background(.white, in: RoundedRectangle(cornerRadius: 6))
      .overlay {
        RoundedRectangle(cornerRadius: 2).stroke(.clear)
          .allowsHitTesting(false)
      }
      .contentShape(Rectangle()).onTapGesture(count: 2) { editor = page }.onTapGesture {
        toggle(page)
      }
      .draggable(page.id.uuidString).dropDestination(for: String.self) { ids, _ in
        guard let i = m.pages.firstIndex(where: { $0.id.uuidString == ids.first }),
          let j = m.pages.firstIndex(where: { $0.id == page.id }), i != j
        else { return false }
        var copy = m.pages
        let item = copy.remove(at: i)
        copy.insert(item, at: j)
        m.pages = copy
        removed = nil
        m.note = ""
        return true
      }
  }
  func toggle(_ page: Sheet) {
    if let i = m.pages.firstIndex(where: { $0.id == page.id }) { m.pages[i].selected.toggle() }
  }
}

class AppLife: NSObject, NSApplicationDelegate {
  let scanner = Scanner()
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if scanner.exporting || scanner.busy || scanner.unsaved {
      let alert = NSAlert()
      alert.messageText =
        scanner.busy || scanner.exporting
        ? tr("Операция ещё не завершена") : tr("Есть несохранённые страницы")
      alert.informativeText = tr("При выходе временные страницы без PDF будут потеряны.")
      alert.addButton(withTitle: tr("Вернуться"))
      alert.addButton(withTitle: tr("Выйти"))
      if alert.runModal() != .alertSecondButtonReturn {
        NSApp.windows.first(where: { $0.title.contains("PixScan") })?.makeKeyAndOrderFront(nil)
        return .terminateCancel
      }
    }
    scanner.stage?.clear()
    return .terminateNow
  }
}
@main struct PixScan: App {
  @NSApplicationDelegateAdaptor(AppLife.self) var life
  var body: some Scene {
    Window("PixScan", id: "main") { Root(m: life.scanner).pixScanWindow() }.defaultSize(width: 812, height: 470)
      .windowStyle(.hiddenTitleBar)
  }
}
