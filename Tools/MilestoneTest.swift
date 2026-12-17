import Foundation

@main struct TestMilestone {
  static func main() {
    let suite = "PixScanTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    var triggers: [Int] = []
    for n in 1...100 {
      let prefs = UserDefaults(suiteName: suite)!
      if ScanMilestone(prefs).recordSuccess() { triggers.append(n) }
    }
    precondition(triggers == [10])
    print("PASS", triggers)
  }
}
