//
//  ContentView.swift
//  ItemCostTracker
//  底部标签栏：首页 / 统计 / 我的
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject private var theme = ThemeManager.shared
    @State private var selectedTab = 0
    @State private var showNewItem = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case 0: HomeView()
                case 1: StatsView()
                default: ProfileView()
                }
            }

            CustomTabBar(selected: $selectedTab, onAdd: { showNewItem = true })
        }
        .preferredColorScheme(theme.mode.scheme)
        .sheet(isPresented: $showNewItem) {
            AssetFormView(mode: .new)
        }
    }
}

// MARK: - 自定义底部栏：三枚胶囊 + 独立圆形加号

struct CustomTabBar: View {
    @Binding var selected: Int
    let onAdd: () -> Void

    private let tabs: [(label: String, icon: String)] = [
        ("首页", "house.fill"),
        ("统计", "chart.bar.fill"),
        ("我的", "person.fill")
    ]

    var body: some View {
        HStack(spacing: 12) {
            // 胶囊栏：首页 / 统计 / 我的
            HStack(spacing: 4) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                    let active = selected == index
                    Button {
                        selected = index
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 17))
                            Text(tab.label)
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundColor(active ? .green : .secondary)
                    }
                }
            }
            .padding(4)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.08), radius: 10, y: 2)

            // 独立圆形加号
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.title2.bold())
                    .foregroundColor(.white)
                    .frame(width: 52, height: 52)
                    .background(Color.green)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }
}

// MARK: - 统计页（含分类概览）

struct StatsView: View {
    @Query private var items: [AssetItem]

    private var activeCount: Int { items.filter { $0.status == .active }.count }
    private var assetTotal: Double { items.reduce(0) { $0 + $1.estimatedResidual } }
    private var totalDailyCost: Double {
        items.filter { $0.status == .active }.reduce(0) { $0 + $1.dailyCost }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryStrip

                    VStack(spacing: 12) {
                        ForEach(ItemCategory.allCases) { cat in
                            let catItems = items.filter { $0.category == cat }
                            categoryRow(cat: cat, items: catItems)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.vertical, 16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 12) {
            statBox(title: "资产", value: Money.string(assetTotal))
            statBox(title: "总日均", value: Money.string(totalDailyCost))
            statBox(title: "在役", value: "\(activeCount) 件")
        }
        .padding(.horizontal, 16)
    }

    private func statBox(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Text(value).font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func categoryRow(cat: ItemCategory, items catItems: [AssetItem]) -> some View {
        let net = catItems.reduce(0) { $0 + $1.netCost }
        return NavigationLink {
            CategoryDetailView(category: cat)
        } label: {
            HStack(spacing: 14) {
                CategoryIconView(code: cat.categoryIcon, size: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text(cat.label).font(.headline).lineLimit(1)
                    Text("\(catItems.count) 件 · 净投入 \(Money.string(net))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(14)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 分类二级列表

struct CategoryDetailView: View {
    let category: ItemCategory
    @Query private var items: [AssetItem]

    private var catItems: [AssetItem] {
        items.filter { $0.category == category }
            .sorted { $0.dailyCost > $1.dailyCost }
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12)],
                      spacing: 12) {
                ForEach(catItems) { item in
                    NavigationLink {
                        AssetDetailView(item: item)
                    } label: {
                        AssetCardView(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(category.label)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 我的（备份 / 导入导出）

struct ProfileView: View {
    @Environment(\.modelContext) private var context
    @Query private var items: [AssetItem]
    @ObservedObject private var theme = ThemeManager.shared
    @ObservedObject private var display = DisplaySettings.shared

    @State private var showImporter = false
    @State private var importMessage: String?
    @State private var showImportAlert = false
    @State private var lastBackup: Date? = BackupManager.lastBackupDate()

    private var backupURL: URL? {
        BackupManager.backupURL
    }

    /// 时长显示效果的预览：优先用库内第一件物品的真实数据，无数据时用示例日期。
    private var previewText: String {
        if let sample = items.first {
            return DayText.string(
                days: sample.daysUsed,
                from: sample.purchaseDate,
                to: sample.usageEndDate,
                mode: display.dayMode
            )
        }
        let cal = Calendar.current
        let start = cal.date(from: DateComponents(year: 2024, month: 1, day: 1)) ?? Date()
        let end = cal.date(byAdding: .day, value: 34, to: start) ?? start
        return DayText.string(days: 34, from: start, to: end, mode: display.dayMode)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 外观
                    VStack(alignment: .leading, spacing: 10) {
                        Text("外观")
                            .font(.headline)
                        Picker("深色模式", selection: $theme.mode) {
                            ForEach(ThemeMode.allCases) { mode in
                                Text(mode.label).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 显示
                    VStack(alignment: .leading, spacing: 10) {
                        Text("显示")
                            .font(.headline)

                        Toggle("使用时长按年月显示", isOn: Binding(
                            get: { display.dayMode == .calendar },
                            set: { display.dayMode = $0 ? .calendar : .days }
                        ))

                        Text("开启后按真实日历拆分，例如「1年1天」「1月3天」，自动适配大小月与闰年；关闭则显示「365天」。")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("当前效果：\(previewText)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // 数据备份
                    VStack(alignment: .leading, spacing: 10) {
                        Text("数据备份")
                            .font(.headline)
                        Text("所有物品仅保存在本机。在本页下拉即可自动备份；换机或误删后可通过「导入」恢复。")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        if let lastBackup {
                            Text("最近备份：\(DateFormat.string(lastBackup)) \(lastBackup.formatted(date: .omitted, time: .shortened))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else {
                            Text("尚未备份过")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        HStack(spacing: 12) {
                            if let url = backupURL {
                                ShareLink(
                                    item: url,
                                    preview: SharePreview("物历备份.json")
                                ) {
                                    Label("导出备份", systemImage: "square.and.arrow.up")
                                }
                                .buttonStyle(.bordered)
                            }

                            Button {
                                showImporter = true
                            } label: {
                                Label("导入备份", systemImage: "square.and.arrow.down")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("关于")
                            .font(.headline)
                        Text("物历 · 记录每件物品的投入与日均成本。当前为纯本地存储版本。")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                if BackupManager.export(context: context) {
                    lastBackup = BackupManager.lastBackupDate()
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result: result)
            }
            .alert(importMessage ?? "", isPresented: $showImportAlert) {
                Button("好", role: .cancel) {}
            }
            .onAppear { lastBackup = BackupManager.lastBackupDate() }
        }
    }

    // MARK: 导入

    private func handleImport(result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importMessage = "导入失败：\(error.localizedDescription)"
            showImportAlert = true
        case .success(let urls):
            guard let url = urls.first else { return }
            importBackup(from: url)
        }
    }

    private func importBackup(from url: URL) {
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(BackupFile.self, from: data)

            let existing = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
            var updated = 0
            var inserted = 0

            for snap in decoded.items {
                if let e = existing[snap.id] {
                    snap.apply(to: e)
                    updated += 1
                } else {
                    context.insert(snap.makeItem())
                    inserted += 1
                }
            }

            BackupManager.export(context: context)
            lastBackup = BackupManager.lastBackupDate()
            importMessage = "导入完成：更新 \(updated) 件，新增 \(inserted) 件。原有其他物品未被删除。"
            showImportAlert = true
        } catch {
            importMessage = "备份文件无法识别：\(error.localizedDescription)"
            showImportAlert = true
        }
    }
}
