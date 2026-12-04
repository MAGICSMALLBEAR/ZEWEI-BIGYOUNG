import AVFoundation
import AVKit
import CoreLocation
import Flutter
import LocalAuthentication
import PhotosUI
import Speech
import UIKit
import UniformTypeIdentifiers
import UserNotifications
import Security
import WidgetKit

/// 原生橋接：與 Android MainActivity.kt 相同的兩條通道
/// - tw.dageng.ziwei/device：檔案、PDF、影片、時區、城市搜尋、語音辨識
/// - tw.dageng.ziwei/tts：語音朗讀（不受檔案選擇的 pending 鎖影響）
/// - tw.dageng.ziwei/daily：每日流日提醒（本機通知，一次排好未來最多 60 天）、命盤連結（ziwei://）
@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate, UIDocumentPickerDelegate, AVSpeechSynthesizerDelegate {
  private var pending: FlutterResult?
  private var pendingKind = ""
  private var pendingEpisode = 0
  private var pendingTemp: URL?
  /// 他家命盤截圖：從「照片」選圖（PHPicker 不需要相簿權限）
  private var pendingImage: FlutterResult?
  private var ttsChannel: FlutterMethodChannel?
  private let synth = AVSpeechSynthesizer()
  private var currentUtterance: AVSpeechUtterance?
  private var accessing: URL?
  private let videos = UserDefaults(suiteName: "course-videos") ?? .standard
  private let daily = UserDefaults(suiteName: "daily-fortune") ?? .standard
  private let followupsStore = UserDefaults(suiteName: "followup-reminders") ?? .standard
  private var dailyChannel: FlutterMethodChannel?
  private var pendingLink: String?
  private var launchedFromDaily = false
  private var launchedFromFollowups = false

  // 語音辨識與講解錄音
  private let audioEngine = AVAudioEngine()
  private var recognitionTask: SFSpeechRecognitionTask?
  private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
  private var recognized = ""
  private var listeningAlert: UIAlertController?
  private var tapInstalled = false
  private var audioRecorder: AVAudioRecorder?
  private var audioPlayer: AVAudioPlayer?
  private var recordingPath: String = ""
  private var recordingStart: Date?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let messenger = controller.binaryMessenger
      FlutterMethodChannel(name: "tw.dageng.ziwei/secrets", binaryMessenger: messenger)
        .setMethodCallHandler { [weak self] call, result in self?.handleSecrets(call, result) }
      let tts = FlutterMethodChannel(name: "tw.dageng.ziwei/tts", binaryMessenger: messenger)
      tts.setMethodCallHandler { [weak self] call, result in self?.handleTts(call, result) }
      ttsChannel = tts
      synth.delegate = self
      FlutterMethodChannel(name: "tw.dageng.ziwei/device", binaryMessenger: messenger)
        .setMethodCallHandler { [weak self] call, result in self?.handleDevice(call, result) }
      let dailyCh = FlutterMethodChannel(name: "tw.dageng.ziwei/daily", binaryMessenger: messenger)
      dailyCh.setMethodCallHandler { [weak self] call, result in self?.handleDaily(call, result) }
      dailyChannel = dailyCh
      FlutterMethodChannel(name: "tw.dageng.ziwei/audio", binaryMessenger: messenger)
        .setMethodCallHandler { [weak self] call, result in self?.handleAudio(call, result) }
      UNUserNotificationCenter.current().delegate = self
    }
    if let url = launchOptions?[.url] as? URL {
      if url.scheme == "ziwei" && url.host == "daily" {
        launchedFromDaily = true
      } else {
        pendingLink = url.absoluteString
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func handleSecrets(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "tw.dageng.ziwei.credentials", kSecAttrAccount as String: "credentials"]
    if call.method == "read" {
      var request = query
      request[kSecReturnData as String] = true
      request[kSecMatchLimit as String] = kSecMatchLimitOne
      var found: CFTypeRef?
      let status = SecItemCopyMatching(request as CFDictionary, &found)
      if status == errSecItemNotFound { result(nil) }
      else if status == errSecSuccess, let data = found as? Data, let value = String(data: data, encoding: .utf8) { result(value) }
      else { result(FlutterError(code: "credentials", message: "Unable to read device credential store", details: status)) }
    } else if call.method == "write" {
      guard let args = call.arguments as? [String: Any], let value = args["value"] as? String,
            let data = value.data(using: .utf8) else { result(FlutterError(code: "credentials", message: "Invalid credential data", details: nil)); return }
      let attributes: [String: Any] = [kSecValueData as String: data,
        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
      var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
      if status == errSecItemNotFound {
        status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
      }
      if status == errSecSuccess { result(nil) }
      else { result(FlutterError(code: "credentials", message: "Unable to save device credential store", details: status)) }
    } else { result(FlutterMethodNotImplemented) }
  }

  // MARK: - 命盤連結（ziwei://chart#…）

  override func application(_ app: UIApplication, open url: URL,
                            options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    if url.scheme == "ziwei" {
      if url.host == "daily" {
        if let ch = dailyChannel { ch.invokeMethod("openDaily", arguments: nil) }
        else { launchedFromDaily = true }
      } else {
        if let ch = dailyChannel { ch.invokeMethod("openLink", arguments: url.absoluteString) }
        else { pendingLink = url.absoluteString }
      }
      return true
    }
    return super.application(app, open: url, options: options)
  }

  // MARK: - 每日流日提醒

  private func dailyStatus(_ done: @escaping ([String: Any]) -> Void) {
    let entries = SharedDailyStore.loadEntries().entries
    let gs = SharedDailyStore.groupStatus()
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let ok = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
      let out: [String: Any] = [
        "notify": self.daily.bool(forKey: "notify"),
        "hour": self.daily.object(forKey: "hour") as? Int ?? 7,
        "minute": self.daily.object(forKey: "minute") as? Int ?? 30,
        "name": self.daily.string(forKey: "name") ?? "",
        "days": entries.count,
        "lastDate": entries.last?["date"] as? String ?? "",
        "permission": ok,
        "widgetGroupReady": gs.ready,
        "widgetGroupId": gs.groupId,
      ]
      DispatchQueue.main.async { done(out) }
    }
  }

  /// 依每則的日期排本機通知（iOS 最多 64 則待發通知：每日流日最多 48 則，保留 16 則給待回驗通知）
  private func dailySchedule() {
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { reqs in
      center.removePendingNotificationRequests(withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix("daily-") })
      guard self.daily.bool(forKey: "notify") else { return }
      let hour = self.daily.object(forKey: "hour") as? Int ?? 7
      let minute = self.daily.object(forKey: "minute") as? Int ?? 30
      let name = self.daily.string(forKey: "name") ?? ""
      let entries = self.daily.array(forKey: "entries") as? [[String: Any]] ?? []
      let now = Date()
      var cal = Calendar(identifier: .gregorian)
      cal.timeZone = .current
      for e in entries.prefix(48) {
        guard let date = e["date"] as? String else { continue }
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { continue }
        var dc = DateComponents()
        dc.year = parts[0]; dc.month = parts[1]; dc.day = parts[2]; dc.hour = hour; dc.minute = minute
        guard let fire = cal.date(from: dc), fire > now else { continue }
        let content = UNMutableNotificationContent()
        content.title = e["title"] as? String ?? "今日流日運勢"
        content.body = e["body"] as? String ?? ""
        if !name.isEmpty { content.subtitle = name }
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
        center.add(UNNotificationRequest(identifier: "daily-" + date, content: content, trigger: trigger))
      }
    }
  }

  private func followupStatus(_ done: @escaping ([String: Any]) -> Void) {
    let dates = followupsStore.array(forKey: "dates") as? [[String: Any]] ?? []
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let ok = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
      let out: [String: Any] = [
        "enabled": self.followupsStore.bool(forKey: "enabled"),
        "hour": self.followupsStore.object(forKey: "hour") as? Int ?? 9,
        "minute": self.followupsStore.object(forKey: "minute") as? Int ?? 0,
        "scheduled": min(dates.count, 16),
        "nextDate": dates.first?["date"] as? String ?? "",
        "permission": ok,
      ]
      DispatchQueue.main.async { done(out) }
    }
  }

  private func followupSchedule() {
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { reqs in
      center.removePendingNotificationRequests(withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix("followup-") })
      guard self.followupsStore.bool(forKey: "enabled") else { return }
      let hour = self.followupsStore.object(forKey: "hour") as? Int ?? 9
      let minute = self.followupsStore.object(forKey: "minute") as? Int ?? 0
      let dates = self.followupsStore.array(forKey: "dates") as? [[String: Any]] ?? []
      let now = Date()
      var cal = Calendar(identifier: .gregorian)
      cal.timeZone = .current
      for d in dates.prefix(16) {
        guard let date = d["date"] as? String else { continue }
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { continue }
        var dc = DateComponents()
        dc.year = parts[0]; dc.month = parts[1]; dc.day = parts[2]; dc.hour = hour; dc.minute = minute
        guard let fire = cal.date(from: dc), fire > now else { continue }
        let content = UNMutableNotificationContent()
        content.title = d["title"] as? String ?? "紫微斗數回驗提醒"
        content.body = d["body"] as? String ?? "今天有待回驗項目到期，開啟 App 查看並記錄應驗結果。"
        content.userInfo = ["openFollowups": true]
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: false)
        center.add(UNNotificationRequest(identifier: "followup-" + date, content: content, trigger: trigger))
      }
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if response.notification.request.content.userInfo["openFollowups"] as? Bool == true {
      if let ch = dailyChannel {
        ch.invokeMethod("openFollowups", arguments: nil)
      } else {
        launchedFromFollowups = true
      }
    }
    completionHandler()
  }

  private func handleDaily(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "save":
      let notify = args["notify"] as? Bool ?? false
      let hour = args["hour"] as? Int ?? 7
      let minute = args["minute"] as? Int ?? 30
      let name = args["name"] as? String ?? ""
      let entries = args["entries"] as? [[String: Any]] ?? []
      SharedDailyStore.save(notify: notify, hour: hour, minute: minute, name: name, entries: entries)
      dailySchedule()
      if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
      dailyStatus { result($0) }
    case "clear":
      SharedDailyStore.clear()
      dailySchedule()
      if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
      result(true)
    case "status":
      dailyStatus { result($0) }
    case "requestPermission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
        DispatchQueue.main.async { self.dailySchedule(); self.followupSchedule(); result(ok) }
      }
    case "saveFollowups":
      followupsStore.set(args["enabled"] as? Bool ?? false, forKey: "enabled")
      followupsStore.set(args["hour"] as? Int ?? 9, forKey: "hour")
      followupsStore.set(args["minute"] as? Int ?? 0, forKey: "minute")
      followupsStore.set(args["dates"] as? [[String: Any]] ?? [], forKey: "dates")
      followupSchedule()
      followupStatus { result($0) }
    case "followupStatus":
      followupStatus { result($0) }
    case "notifyFollowupNow":
      let content = UNMutableNotificationContent()
      content.title = "紫微斗數回驗提醒"
      content.body = "這是回驗待辦測試通知（使用通用標題，不含命盤姓名或筆記）。"
      content.userInfo = ["openFollowups": true]
      content.sound = .default
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
      UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "followup-test", content: content, trigger: trigger))
      followupStatus { result($0["permission"] as? Bool ?? false) }
    case "notifyNow":
      let entries = SharedDailyStore.loadEntries().entries
      let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"
      let today = f.string(from: Date())
      let e = entries.first { ($0["date"] as? String) == today }
      let content = UNMutableNotificationContent()
      content.title = e?["title"] as? String ?? "今日流日運勢"
      content.body = e?["body"] as? String ?? "已超過預先算好的天數，打開 App 即可更新。"
      content.sound = .default
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
      UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "daily-test", content: content, trigger: trigger))
      dailyStatus { result($0["permission"] as? Bool ?? false) }
    case "launchAction":
      let link: Any = pendingLink ?? NSNull()
      result(["daily": launchedFromDaily, "followups": launchedFromFollowups, "link": link])
      pendingLink = nil
      launchedFromDaily = false
      launchedFromFollowups = false
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var top: UIViewController? {
    var vc = window?.rootViewController
    while let next = vc?.presentedViewController { vc = next }
    return vc
  }

  private func fail(_ result: FlutterResult, _ code: String, _ message: String) {
    result(FlutterError(code: code, message: message, details: nil))
  }

  // MARK: - 語音朗讀

  private func handleTts(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "speak":
      let text = (args["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      let lang = args["language"] as? String ?? "zh-TW"
      let rate = args["rate"] as? Double ?? 1.0
      guard !text.isEmpty else { result(false); return }
      guard let voice = [lang, "zh-TW", "zh-HK", "zh-CN"].lazy.compactMap({ AVSpeechSynthesisVoice(language: $0) }).first
      else { fail(result, "tts_lang", "裝置未安裝中文語音，請到「設定 → 輔助使用 → 朗讀內容 → 聲音」下載"); return }
      try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
      try? AVAudioSession.sharedInstance().setActive(true)
      if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
      let utterance = AVSpeechUtterance(string: text)
      utterance.voice = voice
      let r = AVSpeechUtteranceDefaultSpeechRate * Float(rate)
      utterance.rate = min(max(r, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
      currentUtterance = utterance
      synth.speak(utterance)
      result(true)
    case "stop":
      currentUtterance = nil
      synth.stopSpeaking(at: .immediate)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// 只回報目前這段朗讀結束；換段時被取消的舊段不回報，避免按鈕狀態跳回
  private func utteranceEnded(_ utterance: AVSpeechUtterance) {
    guard utterance === currentUtterance else { return }
    currentUtterance = nil
    ttsChannel?.invokeMethod("onDone", arguments: nil)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    utteranceEnded(utterance)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    utteranceEnded(utterance)
  }

  // MARK: - 裝置功能

  private func handleDevice(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if pending != nil { fail(result, "busy", "請先完成目前的檔案選擇"); return }
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "timeZones":
      result(TimeZone.knownTimeZoneIdentifiers.sorted())
    case "timeZoneOffset":
      timeZoneOffset(args, result)
    case "searchCities":
      searchCities(args["query"] as? String ?? "", result)
    case "biometricAvailable":
      let ctx = LAContext()
      var err: NSError?
      result(ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err))
    case "biometricAuth":
      let reason = args["reason"] as? String ?? "驗證身分以解鎖紫微斗數"
      let ctx = LAContext()
      var err: NSError?
      guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
        result(false)
        return
      }
      ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
        DispatchQueue.main.async { result(ok) }
      }
    case "saveText":
      let name = args["name"] as? String ?? "ziwei-backup.json"
      let data = Data((args["text"] as? String ?? "").utf8)
      export(name: name, result) { try data.write(to: $0) }
    case "savePdf":
      let name = args["name"] as? String ?? "ziwei-report.pdf"
      let text = args["text"] as? String ?? ""
      export(name: name, result) { try Self.writePdf(text, to: $0) }
    case "createPdf":
      let text = args["text"] as? String ?? ""
      DispatchQueue.global(qos: .userInitiated).async {
        let url = FileManager.default.temporaryDirectory
          .appendingPathComponent("ziwei-report-\(Int(Date().timeIntervalSince1970 * 1000)).pdf")
        do {
          try Self.writePdf(text, to: url)
          DispatchQueue.main.async { result(url.path) }
        } catch {
          DispatchQueue.main.async { self.fail(result, "pdf", error.localizedDescription) }
        }
      }
    case "readBackup":
      let types: [UTType] = args["csv"] as? Bool == true ? [.commaSeparatedText, .plainText, .data] : [.json, .plainText, .data]
      pick(kind: "readBackup", types: types, asCopy: true, result)
    case "readXlsx":
      let xlsxType = UTType(filenameExtension: "xlsx") ?? .data
      pick(kind: "readXlsx", types: [xlsxType, .data], asCopy: true, result)
    case "readImage":
      var config = PHPickerConfiguration()
      config.filter = .images
      config.selectionLimit = 1
      let picker = PHPickerViewController(configuration: config)
      picker.delegate = self
      pendingImage = result
      top?.present(picker, animated: true)
    case "chooseVideoFolder":
      pick(kind: "videoFolder", types: [.folder], asCopy: false, result)
    case "chooseVideo":
      pendingEpisode = args["episode"] as? Int ?? 0
      pick(kind: "video", types: [.movie, .video, .mpeg4Movie, .quickTimeMovie], asCopy: false, result)
    case "playVideo":
      playVideo(episode: args["episode"] as? Int ?? 0, seconds: args["seconds"] as? Int ?? 0, result)
    case "recognizeSpeech":
      recognizeSpeech(language: args["language"] as? String ?? "zh-TW",
                      prompt: args["prompt"] as? String ?? "請說出出生生辰（西元／民國、月日時分、性別）", result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func timeZoneOffset(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let id = args["zone"] as? String, TimeZone.knownTimeZoneIdentifiers.contains(id),
          let zone = TimeZone(identifier: id)
    else { fail(result, "device", "不認識的 IANA 時區"); return }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = zone
    var c = DateComponents()
    c.year = args["year"] as? Int; c.month = args["month"] as? Int; c.day = args["day"] as? Int
    c.hour = args["hour"] as? Int; c.minute = args["minute"] as? Int
    guard let date = cal.date(from: c) else { fail(result, "device", "日期時間無效"); return }
    result(zone.secondsFromGMT(for: date) / 60)
  }

  private func searchCities(_ raw: String, _ result: @escaping FlutterResult) {
    let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard (1...200).contains(query.count) else { fail(result, "device", "請輸入城市名稱"); return }
    CLGeocoder().geocodeAddressString(query, in: nil, preferredLocale: Locale(identifier: "zh_Hant_TW")) { marks, error in
      if let error = error as? CLError, error.code == .geocodeFoundNoResult { result([]); return }
      if let error = error { self.fail(result, "geocoder", error.localizedDescription); return }
      let rows: [[String: Any]] = (marks ?? []).prefix(8).compactMap { m in
        guard let loc = m.location else { return nil }
        var parts: [String] = []
        for p in [m.locality, m.administrativeArea, m.country] { if let p = p, !parts.contains(p) { parts.append(p) } }
        return ["name": parts.isEmpty ? query : parts.joined(separator: " · "),
                "longitude": loc.coordinate.longitude, "latitude": loc.coordinate.latitude,
                "country": m.isoCountryCode ?? ""]
      }
      result(rows)
    }
  }

  // MARK: 檔案選擇（UIDocumentPicker）

  /// 先寫到暫存檔，再讓使用者選擇儲存位置（「儲存到檔案」）
  private func export(name: String, _ result: @escaping FlutterResult, write: @escaping (URL) throws -> Void) {
    let safe = name.replacingOccurrences(of: "/", with: "_")
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString)")
    let url = dir.appendingPathComponent(safe.isEmpty ? "ziwei.txt" : safe)
    pending = result
    pendingKind = "export"
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try write(url)
        DispatchQueue.main.async {
          self.pendingTemp = dir
          let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
          picker.delegate = self
          self.top?.present(picker, animated: true)
        }
      } catch {
        DispatchQueue.main.async {
          self.pending = nil
          try? FileManager.default.removeItem(at: dir)
          self.fail(result, "file", error.localizedDescription)
        }
      }
    }
  }

  private func pick(kind: String, types: [UTType], asCopy: Bool, _ result: @escaping FlutterResult) {
    pending = result
    pendingKind = kind
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: asCopy)
    picker.delegate = self
    picker.allowsMultipleSelection = false
    top?.present(picker, animated: true)
  }

  private func finishPick() -> (FlutterResult?, String) {
    let r = pending, k = pendingKind
    pending = nil; pendingKind = ""
    if let dir = pendingTemp { try? FileManager.default.removeItem(at: dir); pendingTemp = nil }
    return (r, k)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let (r, k) = finishPick()
    r?((k == "readBackup" || k == "readXlsx") ? nil : false)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let (r, k) = finishPick()
    guard let result = r else { return }
    guard let url = urls.first else { result((k == "readBackup" || k == "readXlsx") ? nil : false); return }
    switch k {
    case "export":
      result(true)
    case "readXlsx":
      DispatchQueue.global(qos: .userInitiated).async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
          let size = (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
          if size > 10 * 1024 * 1024 { throw NSError(domain: "ziwei", code: 1, userInfo: [NSLocalizedDescriptionKey: ".xlsx 檔案超過 10 MB"]) }
          let data = try Data(contentsOf: url)
          DispatchQueue.main.async { result(FlutterStandardTypedData(bytes: data)) }
        } catch {
          DispatchQueue.main.async { self.fail(result, "file", error.localizedDescription) }
        }
      }
    case "readBackup":
      DispatchQueue.global(qos: .userInitiated).async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
          let size = (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
          if size > 20 * 1024 * 1024 { throw NSError(domain: "ziwei", code: 1, userInfo: [NSLocalizedDescriptionKey: "備份超過 20 MB"]) }
          let data = try Data(contentsOf: url)
          guard let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "ziwei", code: 2, userInfo: [NSLocalizedDescriptionKey: "備份不是 UTF-8 文字"])
          }
          DispatchQueue.main.async { result(text) }
        } catch {
          DispatchQueue.main.async { self.fail(result, "file", error.localizedDescription) }
        }
      }
    case "videoFolder", "video":
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      do {
        let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        videos.set(bookmark, forKey: k == "videoFolder" ? "folder" : "video-\(pendingEpisode)")
        result(true)
      } catch {
        fail(result, "file", error.localizedDescription)
      }
    default:
      result(false)
    }
  }

  // MARK: 影片

  private func resolve(_ key: String) -> URL? {
    guard let data = videos.data(forKey: key) else { return nil }
    var stale = false
    guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
    else { videos.removeObject(forKey: key); return nil }
    if stale, url.startAccessingSecurityScopedResource() {
      if let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
        videos.set(fresh, forKey: key)
      }
      url.stopAccessingSecurityScopedResource()
    }
    return url
  }

  /// 回傳影片網址與需要保持授權的範圍（單檔或資料夾）
  private func findVideo(_ episode: Int) -> (URL, URL)? {
    if let single = resolve("video-\(episode)") {
      let scoped = single.startAccessingSecurityScopedResource()
      if FileManager.default.isReadableFile(atPath: single.path) { return (single, single) }
      if scoped { single.stopAccessingSecurityScopedResource() }
      videos.removeObject(forKey: "video-\(episode)")
    }
    guard let folder = resolve("folder") else { return nil }
    let scoped = folder.startAccessingSecurityScopedResource()
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    let pattern = try? NSRegularExpression(pattern: "^0?\(episode)[_\\s-].*\\.(mp4|m4v|mov|mkv|webm)$", options: [.caseInsensitive])
    for name in names.sorted() {
      let range = NSRange(name.startIndex..., in: name)
      if pattern?.firstMatch(in: name, range: range) != nil {
        return (folder.appendingPathComponent(name), folder)
      }
    }
    if scoped { folder.stopAccessingSecurityScopedResource() }
    return nil
  }

  private func playVideo(episode: Int, seconds: Int, _ result: @escaping FlutterResult) {
    accessing?.stopAccessingSecurityScopedResource()
    accessing = nil
    guard let found = findVideo(episode) else { result(["played": false]); return }
    accessing = found.1
    let player = AVPlayer(url: found.0)
    let vc = CoursePlayerViewController()
    vc.player = player
    var replied = false
    vc.onClose = { [weak player] in
      guard !replied else { return }
      replied = true
      let cur = player.map { CMTimeGetSeconds($0.currentTime()) } ?? Double(seconds)
      let pos = cur.isFinite ? max(0, Int(cur.rounded(.down))) : seconds
      result(["played": true, "seconds": pos, "wantNote": false])
    }
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    top?.present(vc, animated: true) {
      player.seek(to: CMTime(seconds: Double(seconds), preferredTimescale: 600)) { _ in player.play() }
    }
  }

  private final class CoursePlayerViewController: AVPlayerViewController {
    var onClose: (() -> Void)?
    override func viewDidDisappear(_ animated: Bool) {
      super.viewDidDisappear(animated)
      if isBeingDismissed || presentingViewController == nil {
        onClose?()
        onClose = nil
      }
    }
  }

  // MARK: 語音辨識

  private func recognizeSpeech(language: String, prompt: String, _ result: @escaping FlutterResult) {
    pending = result
    pendingKind = "speech"
    SFSpeechRecognizer.requestAuthorization { status in
      DispatchQueue.main.async {
        guard status == .authorized else {
          self.finishSpeech(error: ("no_speech_service", "未允許語音辨識，請到「設定 → 隱私權 → 語音辨識」開啟"))
          return
        }
        AVAudioSession.sharedInstance().requestRecordPermission { granted in
          DispatchQueue.main.async {
            guard granted else {
              self.finishSpeech(error: ("no_speech_service", "未允許使用麥克風，請到「設定 → 隱私權 → 麥克風」開啟"))
              return
            }
            self.startListening(language: language, prompt: prompt)
          }
        }
      }
    }
  }

  private func startListening(language: String, prompt: String) {
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) ?? SFSpeechRecognizer(locale: Locale(identifier: "zh-TW")),
          recognizer.isAvailable
    else { finishSpeech(error: ("no_speech_service", "此裝置目前無法使用語音辨識")); return }
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
      try session.setActive(true, options: .notifyOthersOnDeactivation)
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      recognitionRequest = request
      recognized = ""
      let input = audioEngine.inputNode
      input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
        request.append(buffer)
      }
      tapInstalled = true
      audioEngine.prepare()
      try audioEngine.start()
      recognitionTask = recognizer.recognitionTask(with: request) { [weak self] res, err in
        guard let self = self else { return }
        DispatchQueue.main.async {
          if let res = res {
            self.recognized = res.bestTranscription.formattedString
            self.listeningAlert?.message = self.recognized.isEmpty ? "正在聆聽…" : self.recognized
            if res.isFinal { self.finishSpeech(error: nil) }
          } else if err != nil {
            self.finishSpeech(error: nil)
          }
        }
      }
      let alert = UIAlertController(title: prompt, message: "正在聆聽…", preferredStyle: .alert)
      alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
        self.listeningAlert = nil
        self.recognized = ""
        self.finishSpeech(error: nil)
      })
      alert.addAction(UIAlertAction(title: "完成", style: .default) { _ in
        self.listeningAlert = nil
        self.finishSpeech(error: nil)
      })
      listeningAlert = alert
      top?.present(alert, animated: true)
    } catch {
      finishSpeech(error: ("no_speech_service", "無法啟動麥克風：\(error.localizedDescription)"))
    }
  }

  private func finishSpeech(error: (String, String)?) {
    if audioEngine.isRunning { audioEngine.stop() }
    if tapInstalled { audioEngine.inputNode.removeTap(onBus: 0); tapInstalled = false }
    recognitionRequest?.endAudio()
    recognitionTask?.cancel()
    recognitionTask = nil
    recognitionRequest = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    if let alert = listeningAlert, alert.presentingViewController != nil { alert.dismiss(animated: true) }
    listeningAlert = nil
    guard pendingKind == "speech", let result = pending else { return }
    pending = nil; pendingKind = ""
    if let e = error { fail(result, e.0, e.1) } else { result(recognized) }
  }

  // MARK: PDF（A4，與 Android 版相同版面）

  static func writePdf(_ text: String, to url: URL) throws {
    guard text.count <= 2_000_000 else {
      throw NSError(domain: "ziwei", code: 3, userInfo: [NSLocalizedDescriptionKey: "報告過長"])
    }
    let page = CGRect(x: 0, y: 0, width: 595, height: 842)
    let bodyAttrs: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(ofSize: 11.5),
      .foregroundColor: UIColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1),
    ]
    let titleAttrs: [NSAttributedString.Key: Any] = [
      .font: UIFont.boldSystemFont(ofSize: 16),
      .foregroundColor: UIColor(red: 0.12, green: 0.10, blue: 0.09, alpha: 1),
    ]
    let headingAttrs: [NSAttributedString.Key: Any] = [
      .font: UIFont.boldSystemFont(ofSize: 13),
      .foregroundColor: UIColor(red: 0.42, green: 0.31, blue: 0.18, alpha: 1),
    ]
    let footerAttrs: [NSAttributedString.Key: Any] = [
      .font: UIFont.systemFont(ofSize: 9),
      .foregroundColor: UIColor(red: 0.43, green: 0.41, blue: 0.38, alpha: 1),
    ]
    let ruleColor = UIColor(red: 0.83, green: 0.78, blue: 0.70, alpha: 1)
    let paragraphs = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    let firstTitle = paragraphs.first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?.trimmingCharacters(in: .whitespaces) ?? "紫微斗數報告"
    let docTitle = String(firstTitle.prefix(28))
    let noStartPunct: Set<Character> = Set("，。、；：！？）》」』】.,;:!?)]}")
    let renderer = UIGraphicsPDFRenderer(bounds: page)
    var tooMany = false
    try renderer.writePDF(to: url) { ctx in
      var pageNumber = 0
      var y: CGFloat = 0
      func drawRule(at ry: CGFloat) {
        ctx.cgContext.setStrokeColor(ruleColor.cgColor)
        ctx.cgContext.setLineWidth(0.8)
        ctx.cgContext.move(to: CGPoint(x: 40, y: ry))
        ctx.cgContext.addLine(to: CGPoint(x: 555, y: ry))
        ctx.cgContext.strokePath()
      }
      func drawFooter() {
        drawRule(at: 794)
        ("\(docTitle) · 第 \(pageNumber) 頁" as NSString)
          .draw(at: CGPoint(x: 40, y: 804), withAttributes: footerAttrs)
      }
      func newPage() {
        if pageNumber > 0 { drawFooter() }
        pageNumber += 1
        ctx.beginPage()
        y = 38
      }
      func drawWrapped(_ raw: String, attrs: [NSAttributedString.Key: Any], lineHeight: CGFloat) {
        var line = Substring(raw)
        repeat {
          if tooMany { return }
          if y > 770 {
            newPage()
            if pageNumber > 1000 { tooMany = true; return }
          }
          var count = 0
          if !line.isEmpty {
            var lo = 1, hi = line.count
            while lo < hi {
              let mid = (lo + hi + 1) / 2
              if (String(line.prefix(mid)) as NSString).size(withAttributes: attrs).width <= 515 { lo = mid } else { hi = mid - 1 }
            }
            count = lo
            if count < line.count && count > 2 {
              let nextChar = line[line.index(line.startIndex, offsetBy: count)]
              if noStartPunct.contains(nextChar) { count -= 1 }
            }
          }
          (String(line.prefix(count)) as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: attrs)
          y += lineHeight
          line = line.dropFirst(count)
        } while !line.isEmpty
      }
      newPage()
      var seenTitle = false
      for paragraph in paragraphs {
        if tooMany { return }
        let trimmed = paragraph.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
          if y > 46 { y += 8 }
          continue
        }
        if !seenTitle {
          seenTitle = true
          drawWrapped(trimmed, attrs: titleAttrs, lineHeight: 22)
          drawRule(at: y + 2)
          y += 10
          continue
        }
        if trimmed.count >= 4 && trimmed.allSatisfy({ "─━-=".contains($0) }) {
          if y > 765 { newPage() }
          drawRule(at: y + 4)
          y += 12
          continue
        }
        let isHeading = (trimmed.hasPrefix("【") && trimmed.contains("】")) || trimmed.hasPrefix("===")
        if isHeading {
          if y > 700 { newPage() }
          else if y > 48 { y += 10 }
          drawWrapped(trimmed, attrs: headingAttrs, lineHeight: 20)
          drawRule(at: y + 1)
          y += 6
          continue
        }
        drawWrapped(paragraph, attrs: bodyAttrs, lineHeight: 17.5)
      }
      drawFooter()
    }
    if tooMany {
      try? FileManager.default.removeItem(at: url)
      throw NSError(domain: "ziwei", code: 4, userInfo: [NSLocalizedDescriptionKey: "報告頁數過多"])
    }
  }

  // MARK: - 講解錄音與播放（tw.dageng.ziwei/audio）

  private func handleAudio(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "startRecording":
      let path = args["path"] as? String ?? ""
      let maxMs = min(max(args["maxDurationMs"] as? Double ?? 3600000, 1000), 3600000)
      guard !path.isEmpty else {
        fail(result, "audio", "缺少錄音輸出路徑")
        return
      }
      AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
        DispatchQueue.main.async {
          guard let self = self else { return }
          guard granted else {
            result(["ok": false, "reason": "未授予麥克風權限，請到系統設定開啟"])
            return
          }
          self.stopRecordingInternal()
          do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let url = URL(fileURLWithPath: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let settings: [String: Any] = [
              AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
              AVSampleRateKey: 44100,
              AVNumberOfChannelsKey: 1,
              AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
            ]
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.record(forDuration: maxMs / 1000.0)
            self.audioRecorder = rec
            self.recordingPath = path
            self.recordingStart = Date()
            result(["ok": true, "mimeType": "audio/mp4", "ext": "m4a"])
          } catch {
            self.fail(result, "audio", error.localizedDescription)
          }
        }
      }
    case "stopRecording":
      result(stopRecordingInternal())
    case "startPlayback":
      let path = args["path"] as? String ?? ""
      guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else {
        result(["ok": false, "reason": "找不到音訊檔案"])
        return
      }
      audioPlayer?.stop()
      audioPlayer = nil
      do {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .spokenAudio, options: [])
        try session.setActive(true)
        let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
        player.prepareToPlay()
        player.play()
        audioPlayer = player
        result(["ok": true, "durationMs": Int(player.duration * 1000)])
      } catch {
        fail(result, "audio", error.localizedDescription)
      }
    case "pausePlayback":
      audioPlayer?.pause()
      result(nil)
    case "resumePlayback":
      audioPlayer?.play()
      result(nil)
    case "seekPlayback":
      let pos = max(0.0, (args["positionMs"] as? Double ?? 0) / 1000.0)
      if let p = audioPlayer {
        p.currentTime = min(pos, p.duration)
      }
      result(nil)
    case "stopPlayback":
      audioPlayer?.stop()
      audioPlayer = nil
      result(nil)
    case "getPlaybackPosition":
      if let p = audioPlayer {
        result([
          "positionMs": Int(p.currentTime * 1000),
          "durationMs": Int(p.duration * 1000),
          "playing": p.isPlaying,
        ])
      } else {
        result(["positionMs": 0, "durationMs": 0, "playing": false])
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @discardableResult
  private func stopRecordingInternal() -> [String: Any] {
    let dur = recordingStart.map { max(0, Int(Date().timeIntervalSince($0) * 1000)) } ?? 0
    let path = recordingPath
    audioRecorder?.stop()
    audioRecorder = nil
    recordingPath = ""
    recordingStart = nil
    return ["path": path, "durationMs": dur]
  }
}

// 他家命盤截圖：回傳 JPEG 位元組（經 UIImage 重新編碼，HEIC 也能讀，拍攝位置等中繼資料一併去除）
extension AppDelegate: PHPickerViewControllerDelegate {
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let result = pendingImage else { return }
    pendingImage = nil
    guard let provider = results.first?.itemProvider, provider.canLoadObject(ofClass: UIImage.self) else {
      result(nil)
      return
    }
    provider.loadObject(ofClass: UIImage.self) { object, error in
      let data = (object as? UIImage)?.jpegData(compressionQuality: 0.9)
      DispatchQueue.main.async {
        if let data = data {
          result(FlutterStandardTypedData(bytes: data))
        } else {
          result(FlutterError(code: "image", message: error?.localizedDescription ?? "無法讀取這張圖片", details: nil))
        }
      }
    }
  }
}
