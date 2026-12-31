//
//  Models.swift
//  ItemCostTracker
//
//  数据模型、生命周期状态、分类与内置图标库
//

import Foundation
import SwiftData

// MARK: - 生命周期状态

enum ItemStatus: String, Codable, CaseIterable, Identifiable {
    case active   // 使用中
    case retired  // 已退役
    case sold     // 已卖出

    var id: String { rawValue }

    var label: String {
        switch self {
        case .active:  return "使用中"
        case .retired: return "已退役"
        case .sold:    return "已卖出"
        }
    }

    var badge: String {
        switch self {
        case .active:  return "服役中"
        case .retired: return "已退役"
        case .sold:    return "已卖出"
        }
    }
}

// MARK: - 分类

enum ItemCategory: String, Codable, CaseIterable, Identifiable {
    case digital  // 电子数码
    case home     // 家居家电
    case apparel  // 服装箱包
    case transport // 出行交通
    case virtual  // 虚拟资产

    var id: String { rawValue }

    var label: String {
        switch self {
        case .digital:  return "电子数码"
        case .home:     return "居家生活"
        case .apparel:  return "服装箱包"
        case .transport: return "出行交通"
        case .virtual:  return "虚拟资产"
        }
    }

    /// 分类代表图标在 Assets 中的资源名（cat_ 前缀）
    var categoryIcon: String {
        switch self {
        case .digital:  return "cat_digital"
        case .home:     return "cat_home"
        case .apparel:  return "cat_apparel"
        case .transport: return "cat_transport"
        case .virtual:  return "cat_virtual"
        }
    }
}

// MARK: - 内置图标库

/// 图标条目：code 存入数据库，assetName 对应 Assets.xcassets 中的手绘 PNG。
struct IconEntry: Identifiable {
    let code: String
    let label: String
    let category: ItemCategory
    var assetName: String { "icon_" + code }
    var id: String { code }
}

enum IconLibrary {
    static let all: [IconEntry] = [
        // 电子数码
        IconEntry(code: "phone",      label: "手机",        category: .digital),
        IconEntry(code: "laptop",      label: "笔记本电脑",  category: .digital),
        IconEntry(code: "tablet",    label: "平板",        category: .digital),
        IconEntry(code: "camera",     label: "相机",        category: .digital),
        IconEntry(code: "watch",      label: "手表",        category: .digital),
        IconEntry(code: "earbuds",    label: "无线耳机",    category: .digital),
        IconEntry(code: "headphones", label: "头戴耳机",    category: .digital),
        IconEntry(code: "gamepad",    label: "游戏手柄",    category: .digital),
        IconEntry(code: "console",    label: "掌机",        category: .digital),
        IconEntry(code: "drone",      label: "无人机",      category: .digital),
        IconEntry(code: "mouse",      label: "鼠标",        category: .digital),
        IconEntry(code: "keyboard",   label: "键盘",        category: .digital),
        IconEntry(code: "speaker",    label: "音箱",        category: .digital),
        IconEntry(code: "powerbank",  label: "充电宝",      category: .digital),
        IconEntry(code: "lens",       label: "镜头",        category: .digital),
        IconEntry(code: "harddrive",  label: "移动硬盘",    category: .digital),
        IconEntry(code: "sdcard",     label: "SD 卡",      category: .digital),
        IconEntry(code: "microphone", label: "麦克风",      category: .digital),
        IconEntry(code: "wired",      label: "有线耳机",    category: .digital),
        IconEntry(code: "flash",      label: "闪光灯",      category: .digital),
        IconEntry(code: "charger",    label: "充电器",      category: .digital),
        IconEntry(code: "projector",  label: "投影仪",      category: .digital),
        // 居家生活
        IconEntry(code: "home",       label: "居家",        category: .home),
        IconEntry(code: "ricecooker", label: "电饭煲",      category: .home),
        IconEntry(code: "coffee",     label: "咖啡机",      category: .home),
        IconEntry(code: "grinder",     label: "磨豆机",      category: .home),
        IconEntry(code: "toothbrush",  label: "牙刷",        category: .home),
        IconEntry(code: "guitar",     label: "吉他",        category: .home),
        // 服装箱包
        IconEntry(code: "tshirt",     label: "上衣",        category: .apparel),
        IconEntry(code: "pants",      label: "裤子",        category: .apparel),
        IconEntry(code: "shoes",      label: "工装靴",      category: .apparel),
        IconEntry(code: "backpack",   label: "背包",        category: .apparel),
        IconEntry(code: "suitcase",    label: "行李箱",      category: .apparel),
        IconEntry(code: "glasses",    label: "眼镜",        category: .apparel),
        // 出行交通
        IconEntry(code: "car",        label: "汽车",        category: .transport),
        IconEntry(code: "scooter",    label: "电动车",      category: .transport),
        // 虚拟资产
        IconEntry(code: "virtual",    label: "虚拟资产",    category: .virtual),
        // 其他（兜底）
        IconEntry(code: "misc",       label: "其他",        category: .digital),
    ]

    static func label(for code: String) -> String {
        all.first(where: { $0.code == code })?.label ?? "物品"
    }

    static func category(for code: String) -> ItemCategory {
        all.first(where: { $0.code == code })?.category ?? .digital
    }

    static func assetName(for code: String) -> String {
        all.first(where: { $0.code == code })?.assetName ?? "icon_misc"
    }
}

// MARK: - 附加费用明细

/// 一笔附加费用：如 AppleCare+、耳机壳、维修、配件等。
struct ExtraFee: Codable, Identifiable, Hashable {
    var id: UUID
    var title: String
    var amount: Double

    init(id: UUID = UUID(), title: String, amount: Double) {
        self.id = id
        self.title = title
        self.amount = amount
    }
}

// MARK: - 物品模型

@Model
final class AssetItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var iconCode: String
    var categoryRaw: String
    var statusRaw: String
    var purchaseDate: Date
    var purchasePrice: Double
    private var feesData: Data     // 附加费用明细以 JSON 持久化（SwiftData 不直接存嵌套结构数组）
    var resalePrice: Double      // 二手出售价格
    var expectedEndDate: Date?   // 预计退役日期（用于折旧与进度条）
    var retirementDate: Date?    // 实际退役 / 卖出日期
    var warrantyEndDate: Date?   // 保修截止日（nil = 无保修）
    var note: String
    var isFavorite: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        iconCode: String,
        category: ItemCategory,
        status: ItemStatus,
        purchaseDate: Date,
        purchasePrice: Double,
        fees: [ExtraFee] = [],
        resalePrice: Double = 0,
        expectedEndDate: Date? = nil,
        retirementDate: Date? = nil,
        warrantyEndDate: Date? = nil,
        note: String = "",
        isFavorite: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.iconCode = iconCode
        self.categoryRaw = category.rawValue
        self.statusRaw = status.rawValue
        self.purchaseDate = purchaseDate
        self.purchasePrice = purchasePrice
        self.feesData = (try? JSONEncoder().encode(fees)) ?? Data()
        self.resalePrice = resalePrice
        self.expectedEndDate = expectedEndDate
        self.retirementDate = retirementDate
        self.warrantyEndDate = warrantyEndDate
        self.note = note
        self.isFavorite = isFavorite
        self.createdAt = createdAt
    }

    // MARK: 枚举桥接

    var category: ItemCategory {
        get { ItemCategory(rawValue: categoryRaw) ?? .digital }
        set { categoryRaw = newValue.rawValue }
    }

    var status: ItemStatus {
        get { ItemStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    // MARK: 计算属性

    /// 使用截止日：使用中算到今天，退役/卖出算到退役日。
    var usageEndDate: Date {
        (status == .active) ? Date() : (retirementDate ?? Date())
    }

    /// 已使用天数。使用中算到今天，退役/卖出算到退役日。
    var daysUsed: Int {
        let days = Calendar.current.dateComponents([.day], from: purchaseDate, to: usageEndDate).day ?? 0
        return max(days, 0)
    }

    // MARK: 附加费用明细（JSON 编解码）

    var fees: [ExtraFee] {
        get { (try? JSONDecoder().decode([ExtraFee].self, from: feesData)) ?? [] }
        set { feesData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    /// 附加费用合计（保险/配件/维修/保养等明细之和）
    var extraCost: Double {
        fees.reduce(0) { $0 + $1.amount }
    }

    /// 净成本 = 购入价 + 额外支出 − 二手售价
    var netCost: Double {
        max(purchasePrice + extraCost - resalePrice, 0)
    }

    /// 日均成本 = 净成本 ÷ 使用天数
    var dailyCost: Double {
        guard daysUsed > 0 else { return 0 }
        return netCost / Double(daysUsed)
    }

    // MARK: 保修状态

    enum WarrantyState {
        case none      // 无保修
        case active    // 在保
        case expired   // 已过保
    }

    var warrantyState: WarrantyState {
        guard let w = warrantyEndDate else { return .none }
        return Date() <= w ? .active : .expired
    }

    /// 预计总使用天数（依据预计退役日）
    var plannedLifespanDays: Int? {
        guard let expectedEndDate else { return nil }
        let days = Calendar.current.dateComponents([.day], from: purchaseDate, to: expectedEndDate).day ?? 0
        return max(days, 1)
    }

    /// 折旧进度 0~1
    var progress: Double {
        guard let total = plannedLifespanDays, total > 0 else { return 0 }
        return min(max(Double(daysUsed) / Double(total), 0), 1)
    }

    /// 剩余天数（相对预计退役日）
    var remainingDays: Int? {
        guard let expectedEndDate else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: expectedEndDate).day ?? 0
        return max(days, 0)
    }

    /// 当前估算残值（直线折旧到预计退役日；退役/卖出后取二手售价或 0）
    var estimatedResidual: Double {
        switch status {
        case .active:
            guard let total = plannedLifespanDays, total > 0 else { return purchasePrice }
            let ratio = max(1 - progress, 0)
            return max(purchasePrice * ratio, 0)
        case .retired:
            return resalePrice
        case .sold:
            return 0
        }
    }
}

// MARK: - 备份快照（导出 / 导入用）

/// 可编码的物品快照，字段与持久化模型一一对应，用于本地 JSON 备份与恢复。
struct AssetSnapshot: Codable, Identifiable {
    var id: UUID
    var name: String
    var iconCode: String
    var categoryRaw: String
    var statusRaw: String
    var purchaseDate: Date
    var purchasePrice: Double
    var fees: [ExtraFee]
    var resalePrice: Double
    var retirementDate: Date?
    var warrantyEndDate: Date?
    var note: String
    var isFavorite: Bool
    var createdAt: Date

    init(from item: AssetItem) {
        self.id = item.id
        self.name = item.name
        self.iconCode = item.iconCode
        self.categoryRaw = item.categoryRaw
        self.statusRaw = item.statusRaw
        self.purchaseDate = item.purchaseDate
        self.purchasePrice = item.purchasePrice
        self.fees = item.fees
        self.resalePrice = item.resalePrice
        self.retirementDate = item.retirementDate
        self.warrantyEndDate = item.warrantyEndDate
        self.note = item.note
        self.isFavorite = item.isFavorite
        self.createdAt = item.createdAt
    }

    /// 写回已有物品（按 id 匹配），保留其模型对象引用。
    func apply(to item: AssetItem) {
        item.name = name
        item.iconCode = iconCode
        item.categoryRaw = categoryRaw
        item.statusRaw = statusRaw
        item.purchaseDate = purchaseDate
        item.purchasePrice = purchasePrice
        item.fees = fees
        item.resalePrice = resalePrice
        item.retirementDate = retirementDate
        item.warrantyEndDate = warrantyEndDate
        item.note = note
        item.isFavorite = isFavorite
    }

    /// 由快照构造全新物品。
    func makeItem() -> AssetItem {
        AssetItem(
            id: id,
            name: name,
            iconCode: iconCode,
            category: ItemCategory(rawValue: categoryRaw) ?? .digital,
            status: ItemStatus(rawValue: statusRaw) ?? .active,
            purchaseDate: purchaseDate,
            purchasePrice: purchasePrice,
            fees: fees,
            resalePrice: resalePrice,
            retirementDate: retirementDate,
            warrantyEndDate: warrantyEndDate,
            note: note,
            isFavorite: isFavorite,
            createdAt: createdAt
        )
    }
}

/// 备份文件顶层结构：版本号 + 快照数组，便于后续格式演进。
struct BackupFile: Codable {
    var version: Int
    var exportedAt: Date
    var items: [AssetSnapshot]
}
