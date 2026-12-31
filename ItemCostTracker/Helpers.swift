//
//  Helpers.swift
//  ItemCostTracker
//
//  格式化工具与通用小组件
//

import SwiftUI
import SwiftData

extension Color {
    /// 从 6 位十六进制字符串（如 "3B82F6"）构造颜色。
    init(hex: String) {
        let v = hex.replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: v).scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255
        let g = Double((rgb >> 8) & 0xFF) / 255
        let b = Double(rgb & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

enum Money {
    static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "CNY"
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        return f
    }()

    static func string(_ value: Double) -> String {
        formatter.string(from: NSNumber(value: value)) ?? "¥0"
    }
}

// MARK: - 外观主题

enum ThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @Published var mode: ThemeMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "themeMode") }
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: "themeMode") ?? ThemeMode.system.rawValue
        mode = ThemeMode(rawValue: raw) ?? .system
    }
}

enum DateFormat {
    static let short: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func string(_ date: Date) -> String {
        short.string(from: date)
    }
}

// MARK: - 使用时长显示方式

/// 使用时长的显示方式：原始天数（365天）或按真实日历拆分（1年1天）。
enum DayDisplayMode: String, CaseIterable, Identifiable {
    case days        // 365天
    case calendar    // 1年1天

    var id: String { rawValue }

    var label: String {
        switch self {
        case .days:     "纯天数"
        case .calendar: "年月日"
        }
    }

    var sample: String {
        switch self {
        case .days:     "365天"
        case .calendar: "1年1天"
        }
    }
}

final class DisplaySettings: ObservableObject {
    static let shared = DisplaySettings()

    @Published var dayMode: DayDisplayMode {
        didSet { UserDefaults.standard.set(dayMode.rawValue, forKey: "usageDayDisplayMode") }
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: "usageDayDisplayMode") ?? DayDisplayMode.days.rawValue
        dayMode = DayDisplayMode(rawValue: raw) ?? .days
    }
}

/// 使用时长文本：按当前设置输出「365天」或「1年1天」。
enum DayText {
    /// 起始日到截止日按真实日历拆分，自动适配大小月与闰年。
    /// 例：1月1日 → 2月4日 = 1月3天；闰年 367 天 = 1年1天。
    static func calendarString(from start: Date, to end: Date) -> String {
        let cal = Calendar.current
        let comps = cal.dateComponents(
            [.year, .month, .day],
            from: cal.startOfDay(for: start),
            to: cal.startOfDay(for: end)
        )
        let year = max(comps.year ?? 0, 0)
        let month = max(comps.month ?? 0, 0)
        let day = max(comps.day ?? 0, 0)

        var parts: [String] = []
        if year > 0 { parts.append("\(year)年") }
        if month > 0 { parts.append("\(month)月") }
        if day > 0 { parts.append("\(day)天") }
        return parts.isEmpty ? "0天" : parts.joined()
    }

    static func string(days: Int, from start: Date, to end: Date, mode: DayDisplayMode) -> String {
        guard days > 0 else { return "0天" }
        switch mode {
        case .days:     return "\(days)天"
        case .calendar: return calendarString(from: start, to: end)
        }
    }
}

extension AssetItem {
    /// 使用时长文本，跟随「我的 → 显示」中的设置。
    var daysUsedText: String {
        DayText.string(
            days: daysUsed,
            from: purchaseDate,
            to: usageEndDate,
            mode: DisplaySettings.shared.dayMode
        )
    }
}

/// 物品图标：二维平面手绘风 PNG，置于浅底圆角容器内，不使用写实照片。
struct ItemIconView: View {
    let code: String
    var size: CGFloat = 44

    private var assetName: String { IconLibrary.assetName(for: code) }

    var body: some View {
        Group {
            if UIImage(named: assetName) != nil {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "questionmark")
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: size, height: size)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22))
    }
}

// MARK: - 自动备份（本地 JSON，单文件覆盖，不占多余空间）

enum BackupManager {
    static let fileName = "物历备份.json"

    static var backupURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent(fileName)
    }

    /// 读取最近一次备份时间（优先取备份文件内的 exportedAt，兜底用文件修改时间）。
    static func lastBackupDate() -> Date? {
        guard FileManager.default.fileExists(atPath: backupURL.path) else { return nil }
        if let data = try? Data(contentsOf: backupURL),
           let decoded = try? JSONDecoder().decode(BackupFile.self, from: data) {
            return decoded.exportedAt
        }
        if let attr = try? FileManager.default.attributesOfItem(atPath: backupURL.path),
           let modified = attr[.modificationDate] as? Date {
            return modified
        }
        return nil
    }

    /// 把当前全部物品编码为备份文件并覆盖上一次备份。
    @discardableResult
    static func export(context: ModelContext) -> Bool {
        guard let items = try? context.fetch(FetchDescriptor<AssetItem>()) else { return false }
        let snapshots = items.map(AssetSnapshot.init)
        let backup = BackupFile(version: 1, exportedAt: Date(), items: snapshots)
        guard let data = try? JSONEncoder().encode(backup) else { return false }
        do {
            try data.write(to: backupURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
