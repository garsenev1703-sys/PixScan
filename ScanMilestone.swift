import Foundation

struct ScanMilestone {
  let defaults: UserDefaults
  init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
  // The key stays unchanged across builds. The counter saturates after the invitation.
  func recordSuccess() -> Bool {
    let key = "support.completedScans"
    let count = defaults.integer(forKey: key)
    guard count < 10 else { return false }
    defaults.set(count + 1, forKey: key)
    return count == 9
  }
}
