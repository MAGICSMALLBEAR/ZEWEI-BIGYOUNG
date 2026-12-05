import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// 主 App（Runner）與桌面小工具（DailyWidget）共用的流日儲存層。
/// 只依賴 Foundation 與 WidgetKit（可編入 APPLICATION_EXTENSION_API_ONLY=YES 的 WidgetKit Extension），
/// 並採動態 App Group 解析，避免免費 Apple ID 側載重簽改變 Bundle ID 後無法讀寫共用容器。
enum SharedDailyStore {
  static let fallbackSuiteName = "daily-fortune"
  private static let payloadKey = "shared_daily_payload_v1"

  static func mainBundleId() -> String {
    let bid = Bundle.main.bundleIdentifier ?? "tw.dageng.ziwei"
    if bid.hasSuffix(".DailyWidget") {
      return String(bid.dropLast(".DailyWidget".count))
    }
    return bid
  }

  static func candidateGroupIds() -> [String] {
    var out: [String] = []
    let dynamicGroup = "group.\(mainBundleId())"
    out.append(dynamicGroup)
    if dynamicGroup != "group.tw.dageng.ziwei" {
      out.append("group.tw.dageng.ziwei")
    }
    return out
  }

  static func resolveGroup() -> (groupId: String?, defaults: UserDefaults?) {
    let fm = FileManager.default
    for gid in candidateGroupIds() {
      if fm.containerURL(forSecurityApplicationGroupIdentifier: gid) != nil,
         let ud = UserDefaults(suiteName: gid) {
        return (gid, ud)
      }
    }
    return (nil, nil)
  }

  static func groupStatus() -> (ready: Bool, groupId: String) {
    let resolved = resolveGroup()
    if let gid = resolved.groupId {
      return (true, gid)
    }
    return (false, candidateGroupIds().first ?? "group.tw.dageng.ziwei")
  }

  static func save(notify: Bool, hour: Int, minute: Int, name: String, entries: [[String: Any]]) {
    let fallback = UserDefaults(suiteName: fallbackSuiteName) ?? .standard
    fallback.set(notify, forKey: "notify")
    fallback.set(hour, forKey: "hour")
    fallback.set(minute, forKey: "minute")
    fallback.set(name, forKey: "name")
    fallback.set(entries, forKey: "entries")

    let payload: [String: Any] = [
      "notify": notify,
      "hour": hour,
      "minute": minute,
      "name": name,
      "entries": entries,
    ]
    if let data = try? JSONSerialization.data(withJSONObject: payload, options: []) {
      fallback.set(data, forKey: payloadKey)
      if let shared = resolveGroup().defaults {
        shared.set(data, forKey: payloadKey)
        shared.set(name, forKey: "name")
        shared.synchronize()
      }
    }
  }

  static func clear() {
    let fallback = UserDefaults(suiteName: fallbackSuiteName) ?? .standard
    for k in ["notify", "hour", "minute", "name", "entries", payloadKey] {
      fallback.removeObject(forKey: k)
    }
    if let shared = resolveGroup().defaults {
      shared.removeObject(forKey: payloadKey)
      shared.removeObject(forKey: "name")
      shared.synchronize()
    }
  }

  static func loadEntries() -> (name: String, entries: [[String: Any]]) {
    if let shared = resolveGroup().defaults,
       let data = shared.data(forKey: payloadKey),
       let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
      let name = obj["name"] as? String ?? ""
      let entries = obj["entries"] as? [[String: Any]] ?? []
      return (name, entries)
    }
    let fallback = UserDefaults(suiteName: fallbackSuiteName) ?? .standard
    if let data = fallback.data(forKey: payloadKey),
       let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
      let name = obj["name"] as? String ?? ""
      let entries = obj["entries"] as? [[String: Any]] ?? []
      return (name, entries)
    }
    let name = fallback.string(forKey: "name") ?? ""
    let entries = fallback.array(forKey: "entries") as? [[String: Any]] ?? []
    return (name, entries)
  }

  static func todayString(_ date: Date = Date()) -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = .current
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: date)
  }
}

extension SharedDailyStore {
  /// 請桌面小工具重新讀取資料。
  /// 刻意放在這裡而不是 AppDelegate.swift：AppDelegate 匯入 PhotosUI，同一檔再匯入 WidgetKit（連帶 SwiftUI）
  /// 會載入 PhotosUI＋SwiftUI 的交叉匯入覆蓋層，Xcode 26 編譯時找不到 PHPickerViewController 等型別。
  static func reloadWidgets() {
    #if canImport(WidgetKit)
    if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
    #endif
  }
}
