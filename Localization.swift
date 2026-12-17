import Foundation
func tr(_ key: String, _ arguments: String...) -> String {
  let value = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
  return arguments.isEmpty ? value : String(format: value, arguments: arguments)
}
enum DriverCheck {
  static func installed(in directories: [URL]) -> Bool {
    for directory in directories {
      let entries = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
      for entry in entries {
        let name = entry.lastPathComponent.lowercased()
        if (name.contains("pixlab") || name.contains("huawei")),
          let executable = Bundle(url: entry)?.executableURL,
          FileManager.default.isExecutableFile(atPath: executable.path) { return true }
      }
    }
    return false
  }
  static func message() -> String {
    let folders = FileManager.default.urls(for:.libraryDirectory, in:[.userDomainMask,.localDomainMask,.systemDomainMask]).map{$0.appendingPathComponent("Image Capture/Devices")}
    if installed(in:folders) {
      return tr("Сканер не найден. Проверьте USB или Wi-Fi и доступ к локальной сети. Убедитесь, что macOS видит сканер в «Захвате изображений», и нажмите «Повторить подключение».")
    }
    return tr("Сканер PixLab и драйвер Huawei ICA не обнаружены. Установите драйвер сканера для своей модели с сайта Huawei и нажмите «Повторить подключение».")
  }
}
