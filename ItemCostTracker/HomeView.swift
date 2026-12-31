//
//  HomeView.swift
//  ItemCostTracker
//  首页：汇总卡片 + 状态/分类筛选 + 排序 + 物品卡片网格
//

import SwiftUI
import SwiftData

// MARK: - 排序选项

enum SortOption: String, CaseIterable, Identifiable {
    case byDaily        // 按日均成本
    case byPurchaseDate // 按购买日期
    case byPurchasePrice // 按购买价格

    var id: String { rawValue }

    var label: String {
        switch self {
        case .byDaily:        return "日均成本"
        case .byPurchaseDate:  return "购买日期"
        case .byPurchasePrice: return "购买价格"
        }
    }
}

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query private var items: [AssetItem]

    @State private var statusFilter: ItemStatus? = nil
    @State private var categoryFilter: ItemCategory? = nil
    @State private var sortOption: SortOption = .byDaily
    @State private var sortAscending = false   // 默认降序（高→低），再点切换正序
    @State private var twoColumn = true

    private var filtered: [AssetItem] {
        let base = items.filter { item in
            if let statusFilter, item.status != statusFilter { return false }
            if let categoryFilter, item.category != categoryFilter { return false }
            return true
        }
        let sorted: [AssetItem]
        switch sortOption {
        case .byDaily:
            sorted = base.sorted { $0.dailyCost > $1.dailyCost }
        case .byPurchaseDate:
            sorted = base.sorted { $0.purchaseDate > $1.purchaseDate }
        case .byPurchasePrice:
            sorted = base.sorted { $0.purchasePrice > $1.purchasePrice }
        }
        return sortAscending ? sorted.reversed() : sorted
    }

    private var gridColumns: [GridItem] {
        let spacing: CGFloat = 12
        if twoColumn {
            return [GridItem(.flexible(), spacing: spacing),
                    GridItem(.flexible(), spacing: spacing)]
        }
        return [GridItem(.flexible(), spacing: spacing)]
    }

    // MARK: 汇总

    /// 资产估值合计（当前估算残值之和）
    private var assetTotal: Double {
        items.reduce(0) { $0 + $1.estimatedResidual }
    }

    /// 当前在役物品的日均成本之和（并行持有，各件日均相加）
    private var totalDailyCost: Double {
        items.filter { $0.status == .active }
            .reduce(0) { $0 + $1.dailyCost }
    }

    private var activeCount: Int   { items.filter { $0.status == .active }.count }
    private var retiredCount: Int  { items.filter { $0.status == .retired }.count }
    private var soldCount: Int     { items.filter { $0.status == .sold }.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryCard

                    statusTabs

                    categoryChips

                    LazyVGrid(columns: gridColumns,
                              spacing: 12) {
                        ForEach(filtered) { item in
                            NavigationLink {
                                AssetDetailView(item: item)
                            } label: {
                                AssetCardView(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 100)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: 汇总卡片

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("资产")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text(Money.string(assetTotal))
                .font(.system(size: 34, weight: .bold))

            HStack {
                summaryColumn(title: "总日均", value: Money.string(totalDailyCost))
                summaryColumn(title: "物品", value: "\(items.count) 件")
                summaryColumn(title: "已退役", value: "\(retiredCount + soldCount) 件")
            }

            Divider()

            HStack(spacing: 16) {
                statusDot(color: .green, text: "使用中 \(activeCount)")
                statusDot(color: .gray,  text: "已退役 \(retiredCount)")
                statusDot(color: .orange, text: "已卖出 \(soldCount)")
            }
            .font(.subheadline)
        }
        .padding(20)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
        .padding(.horizontal, 16)
    }

    private func summaryColumn(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text(value).font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusDot(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).foregroundColor(.secondary)
        }
    }

    // MARK: 状态 Tab

    private var statusTabs: some View {
        HStack(spacing: 20) {
            statusTab(title: "全部", selected: statusFilter == nil) { statusFilter = nil }
            ForEach(ItemStatus.allCases) { status in
                statusTab(title: status.label, selected: statusFilter == status) {
                    statusFilter = statusFilter == status ? nil : status
                }
            }
            Spacer()
            layoutButton
            sortMenu
        }
        .padding(.horizontal, 16)
    }

    private var layoutButton: some View {
        Button {
            twoColumn.toggle()
        } label: {
            Image(systemName: twoColumn ? "square.grid.2x2" : "list.bullet")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }

    private var sortMenu: some View {
        Menu {
            ForEach(SortOption.allCases) { option in
                Button {
                    if sortOption == option {
                        sortAscending.toggle()
                    } else {
                        sortOption = option
                        sortAscending = false
                    }
                } label: {
                    if sortOption == option {
                        Label(option.label,
                              systemImage: sortAscending ? "arrow.up" : "arrow.down")
                    } else {
                        Text(option.label)
                    }
                }
            }
        } label: {
            Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }

    private func statusTab(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(title)
                    .font(selected ? .headline : .subheadline)
                    .foregroundColor(selected ? .primary : .secondary)
                Capsule()
                    .fill(selected ? Color.green : Color.clear)
                    .frame(width: 24, height: 3)
            }
        }
    }

    // MARK: 分类胶囊

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                chip(title: "全部", selected: categoryFilter == nil) { categoryFilter = nil }
                ForEach(ItemCategory.allCases) { category in
                    chip(title: category.label, selected: categoryFilter == category) {
                        categoryFilter = categoryFilter == category ? nil : category
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func chip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(selected ? Color.green : Color(.secondarySystemBackground))
                .foregroundColor(selected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}

// MARK: - 物品卡片

struct AssetCardView: View {
    let item: AssetItem
    @ObservedObject private var display = DisplaySettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ItemIconView(code: item.iconCode, size: 52)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text(Money.string(item.dailyCost) + "/天")
                        .font(.system(size: 15, weight: .bold))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            HStack {
                Text("已用 \(item.daysUsedText)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 8)
                Text(item.status.label)
                    .font(.caption2)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Capsule())
            }
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }
}
