import SwiftUI
import WidgetKit

struct DailyFortuneEntry: TimelineEntry {
  let date: Date
  let gregorianDate: String
  let weekday: String
  let lunar: String
  let dayGz: String
  let ming: String
  let grade: String
  let hua: String
  let yi: String
  let ji: String
  let name: String
  let isExpired: Bool
}

struct DailyFortuneProvider: TimelineProvider {
  func placeholder(in context: Context) -> DailyFortuneEntry {
    DailyFortuneEntry(
      date: Date(),
      gregorianDate: "12月04日",
      weekday: "週五",
      lunar: "十月廿六",
      dayGz: "甲子",
      ming: "流日命宮在午",
      grade: "吉",
      hua: "祿：廉貞  權：破軍  科：武曲  忌：太陽",
      yi: "宜：規劃、談合作",
      ji: "忌：衝動簽約",
      name: "",
      isExpired: false
    )
  }

  func getSnapshot(in context: Context, completion: @escaping (DailyFortuneEntry) -> Void) {
    completion(loadTodayEntry() ?? placeholder(in: context))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<DailyFortuneEntry>) -> Void) {
    let loaded = SharedDailyStore.loadEntries()
    let now = Date()
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .current

    let f = DateFormatter()
    f.calendar = cal
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = .current
    f.dateFormat = "yyyy-MM-dd"

    let todayStr = f.string(from: now)
    var timelineEntries: [DailyFortuneEntry] = []

    for raw in loaded.entries {
      guard let dateStr = raw["date"] as? String else { continue }
      if dateStr < todayStr { continue }
      let parts = dateStr.split(separator: "-").compactMap { Int($0) }
      guard parts.count == 3 else { continue }
      var dc = DateComponents()
      dc.year = parts[0]
      dc.month = parts[1]
      dc.day = parts[2]
      dc.hour = 0
      dc.minute = 1
      guard let entryDate = cal.date(from: dc) else { continue }
      let effectiveDate = dateStr == todayStr ? now : entryDate
      timelineEntries.append(makeEntry(date: effectiveDate, dateStr: dateStr, raw: raw, name: loaded.name))
      if timelineEntries.count >= 7 { break }
    }

    if timelineEntries.isEmpty {
      let expired = DailyFortuneEntry(
        date: now,
        gregorianDate: formatShortDate(now),
        weekday: weekdayLabel(now),
        lunar: "",
        dayGz: "",
        ming: "",
        grade: "",
        hua: "",
        yi: "",
        ji: "",
        name: loaded.name,
        isExpired: true
      )
      let nextRefresh = cal.date(byAdding: .hour, value: 4, to: now) ?? now.addingTimeInterval(14400)
      completion(Timeline(entries: [expired], policy: .after(nextRefresh)))
      return
    }

    let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
    let reloadAt = cal.date(byAdding: .minute, value: 2, to: nextDay) ?? nextDay
    completion(Timeline(entries: timelineEntries, policy: .after(reloadAt)))
  }

  private func loadTodayEntry() -> DailyFortuneEntry? {
    let loaded = SharedDailyStore.loadEntries()
    let todayStr = SharedDailyStore.todayString()
    if let raw = loaded.entries.first(where: { ($0["date"] as? String) == todayStr }) {
      return makeEntry(date: Date(), dateStr: todayStr, raw: raw, name: loaded.name)
    }
    return nil
  }

  private func makeEntry(date: Date, dateStr: String, raw: [String: Any], name: String) -> DailyFortuneEntry {
    let parts = dateStr.split(separator: "-").compactMap { Int($0) }
    var shortDate = dateStr
    var wd = ""
    if parts.count == 3 {
      shortDate = String(format: "%d/%02d", parts[1], parts[2])
      var dc = DateComponents()
      dc.year = parts[0]
      dc.month = parts[1]
      dc.day = parts[2]
      if let d = Calendar(identifier: .gregorian).date(from: dc) {
        wd = weekdayLabel(d)
      }
    }
    let ming = (raw["ming"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let grade = (raw["grade"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let lunar = (raw["lunar"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let dayGz = (raw["dayGz"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let hua = (raw["hua"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let yi = (raw["yi"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let ji = (raw["ji"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return DailyFortuneEntry(
      date: date,
      gregorianDate: shortDate,
      weekday: wd,
      lunar: lunar,
      dayGz: dayGz,
      ming: ming,
      grade: grade,
      hua: hua,
      yi: yi,
      ji: ji,
      name: name,
      isExpired: false
    )
  }

  private func formatShortDate(_ d: Date) -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.dateFormat = "M/dd"
    return f.string(from: d)
  }

  private func weekdayLabel(_ d: Date) -> String {
    let w = Calendar(identifier: .gregorian).component(.weekday, from: d)
    let names = ["週日", "週一", "週二", "週三", "週四", "週五", "週六"]
    return (w >= 1 && w <= 7) ? names[w - 1] : ""
  }
}

struct DailyWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: DailyFortuneEntry

  private var gradeColor: Color {
    switch entry.grade {
    case "大吉": return Color(red: 0.12, green: 0.55, blue: 0.25)
    case "吉": return Color(red: 0.18, green: 0.48, blue: 0.72)
    case "凶": return Color(red: 0.72, green: 0.18, blue: 0.18)
    default: return Color(red: 0.55, green: 0.43, blue: 0.24)
    }
  }

  var body: some View {
    Group {
      if entry.isExpired {
        VStack(alignment: .leading, spacing: 6) {
          HStack {
            Text("紫微斗數 · 今日流日")
              .font(.caption.bold())
              .foregroundColor(.secondary)
            Spacer()
            Text("\(entry.gregorianDate) \(entry.weekday)")
              .font(.caption2)
              .foregroundColor(.secondary)
          }
          Spacer()
          Text("請開啟紫微斗數 App 更新未來 60 天流日")
            .font(.footnote)
            .foregroundColor(.primary)
          Spacer()
        }
      } else if family == .systemSmall {
        VStack(alignment: .leading, spacing: 4) {
          HStack(alignment: .center) {
            Text("\(entry.gregorianDate) \(entry.weekday)")
              .font(.caption2.bold())
              .foregroundColor(.secondary)
            Spacer()
            if !entry.grade.isEmpty {
              Text(entry.grade)
                .font(.caption2.bold())
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(gradeColor.opacity(0.16))
                .foregroundColor(gradeColor)
                .cornerRadius(4)
            }
          }
          Text(entry.ming.isEmpty ? "今日流日" : entry.ming)
            .font(.subheadline.bold())
            .lineLimit(2)
          if !entry.lunar.isEmpty || !entry.dayGz.isEmpty {
            Text([entry.lunar, entry.dayGz.isEmpty ? "" : "\(entry.dayGz)日"].filter { !$0.isEmpty }.joined(separator: " · "))
              .font(.caption2)
              .foregroundColor(.secondary)
              .lineLimit(1)
          }
          Spacer(minLength: 2)
          if !entry.hua.isEmpty {
            Text(entry.hua)
              .font(.caption2)
              .foregroundColor(.primary)
              .lineLimit(2)
          }
        }
      } else {
        VStack(alignment: .leading, spacing: 4) {
          HStack(alignment: .center, spacing: 6) {
            Text("\(entry.gregorianDate) \(entry.weekday)")
              .font(.caption.bold())
              .foregroundColor(.secondary)
            if !entry.lunar.isEmpty || !entry.dayGz.isEmpty {
              Text([entry.lunar, entry.dayGz.isEmpty ? "" : "\(entry.dayGz)日"].filter { !$0.isEmpty }.joined(separator: " "))
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
            }
            Spacer()
            if !entry.name.isEmpty {
              Text(entry.name)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
            }
            if !entry.grade.isEmpty {
              Text(entry.grade)
                .font(.caption2.bold())
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(gradeColor.opacity(0.16))
                .foregroundColor(gradeColor)
                .cornerRadius(4)
            }
          }
          Text(entry.ming.isEmpty ? "今日流日運勢" : entry.ming)
            .font(.subheadline.bold())
            .lineLimit(1)
          if !entry.hua.isEmpty {
            Text(entry.hua)
              .font(.caption)
              .foregroundColor(.primary)
              .lineLimit(1)
          }
          Spacer(minLength: 2)
          if !entry.yi.isEmpty {
            Text(entry.yi)
              .font(.caption2)
              .foregroundColor(Color(red: 0.14, green: 0.50, blue: 0.24))
              .lineLimit(1)
          }
          if !entry.ji.isEmpty {
            Text(entry.ji)
              .font(.caption2)
              .foregroundColor(Color(red: 0.72, green: 0.22, blue: 0.18))
              .lineLimit(1)
          }
        }
      }
    }
    .padding(family == .systemSmall ? 12 : 14)
    .widgetURL(URL(string: "ziwei://daily"))
  }
}

@main
struct DailyWidget: Widget {
  let kind: String = "DailyWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: DailyFortuneProvider()) { entry in
      if #available(iOS 17.0, *) {
        DailyWidgetView(entry: entry)
          .containerBackground(.fill.tertiary, for: .widget)
      } else {
        DailyWidgetView(entry: entry)
      }
    }
    .configurationDisplayName("今日流日運勢")
    .description("顯示今日流日命宮、四化與宜忌摘要")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
