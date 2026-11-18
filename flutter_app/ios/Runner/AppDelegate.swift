import AVFoundation
import AVKit
import CoreLocation
import Flutter
import Speech
import UIKit
import UniformTypeIdentifiers
import UserNotifications
import Security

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
  private var ttsChannel: FlutterMethodChannel?
  private let synth = AVSpeechSynthesizer()
  private var currentUtterance: AVSpeechUtterance?
  private var accessing: URL?
  private let videos = UserDefaults(suiteName: "course-videos") ?? .standard
  private let daily = UserDefaults(suiteName: "daily-fortune") ?? .standard
  private var dailyChannel: FlutterMethodChannel?
  private var pendingLink: String?

  // 語音辨識
  private let audioEngine = AVAudioEngine()
  private var recognitionTask: SFSpeechRecognitionTask?
  private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
  private var recognized = ""
  private var listeningAlert: UIAlertController?
  private var tapInstalled = false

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
    }
    if let url = launchOptions?[.url] as? URL { pendingLink = url.absoluteString }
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
      if let ch = dailyChannel { ch.invokeMethod("openLink", arguments: url.absoluteString) }
      else { pendingLink = url.absoluteString }
      return true
    }
    return super.application(app, open: url, options: options)
  }

  // MARK: - 每日流日提醒

  private func dailyStatus(_ done: @escaping ([String: Any]) -> Void) {
    let entries = daily.array(forKey: "entries") as? [[String: Any]] ?? []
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
      ]
      DispatchQueue.main.async { done(out) }
    }
  }

  /// 依每則的日期排本機通知（iOS 最多 64 則待發通知，這裡最多排 60 則）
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
      for e in entries.prefix(60) {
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

  private func handleDaily(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "save":
      daily.set(args["notify"] as? Bool ?? false, forKey: "notify")
      daily.set(args["hour"] as? Int ?? 7, forKey: "hour")
      daily.set(args["minute"] as? Int ?? 30, forKey: "minute")
      daily.set(args["name"] as? String ?? "", forKey: "name")
      daily.set(args["entries"] as? [[String: Any]] ?? [], forKey: "entries")
      dailySchedule()
      dailyStatus { result($0) }
    case "clear":
      for k in ["notify", "hour", "minute", "name", "entries"] { daily.removeObject(forKey: k) }
      dailySchedule()
      result(true)
    case "status":
      dailyStatus { result($0) }
    case "requestPermission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
        DispatchQueue.main.async { self.dailySchedule(); result(ok) }
      }
    case "notifyNow":
      let entries = daily.array(forKey: "entries") as? [[String: Any]] ?? []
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
      result(["daily": false, "link": link])
      pendingLink = nil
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
    r?(k == "readBackup" ? nil : false)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let (r, k) = finishPick()
    guard let result = r else { return }
    guard let url = urls.first else { result(k == "readBackup" ? nil : false); return }
    switch k {
    case "export":
      result(true)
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
    guard let found = findVideo(episode) else { result(false); return }
    accessing = found.1
    let player = AVPlayer(url: found.0)
    let vc = AVPlayerViewController()
    vc.player = player
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    top?.present(vc, animated: true) {
      player.seek(to: CMTime(seconds: Double(seconds), preferredTimescale: 600)) { _ in player.play() }
    }
    result(true)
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
    let font = UIFont.systemFont(ofSize: 12)
    let footerFont = UIFont.systemFont(ofSize: 9)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
    let renderer = UIGraphicsPDFRenderer(bounds: page)
    var tooMany = false
    try renderer.writePDF(to: url) { ctx in
      var pageNumber = 0
      var y: CGFloat = 0
      func newPage() {
        if pageNumber > 0 {
          ("紫微斗數主題報告 · 第 \(pageNumber) 頁" as NSString)
            .draw(at: CGPoint(x: 40, y: 806), withAttributes: [.font: footerFont, .foregroundColor: UIColor.black])
        }
        pageNumber += 1
        ctx.beginPage()
        y = 36
      }
      newPage()
      for paragraph in text.components(separatedBy: "\n") {
        var line = Substring(paragraph)
        repeat {
          if tooMany { return }
          if y > 770 {
            newPage()
            if pageNumber > 1000 { tooMany = true; return }
          }
          // 依寬度 515pt 斷行（以字元為單位二分搜尋，不切開組合字元）
          var count = 0
          if !line.isEmpty {
            var lo = 1, hi = line.count
            while lo < hi {
              let mid = (lo + hi + 1) / 2
              if (String(line.prefix(mid)) as NSString).size(withAttributes: attrs).width <= 515 { lo = mid } else { hi = mid - 1 }
            }
            count = lo
          }
          (String(line.prefix(count)) as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: attrs)
          y += 18
          line = line.dropFirst(count)
        } while !line.isEmpty
      }
      ("紫微斗數主題報告 · 第 \(pageNumber) 頁" as NSString)
        .draw(at: CGPoint(x: 40, y: 806), withAttributes: [.font: footerFont, .foregroundColor: UIColor.black])
    }
    if tooMany {
      try? FileManager.default.removeItem(at: url)
      throw NSError(domain: "ziwei", code: 4, userInfo: [NSLocalizedDescriptionKey: "報告頁數過多"])
    }
  }
}
