//
//  AssetDetailView.swift
//  ItemCostTracker
//
//  物品详情：信息、残值曲线、收藏/退役/卖出、编辑与删除
//

import SwiftUI
import SwiftData
import Charts

struct AssetDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let item: AssetItem

    @ObservedObject private var display = DisplaySettings.shared
    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var showIconPicker = false
    @State private var draftIcon: String = ""
    @State private var draftCategory: ItemCategory = .digital

    /// 日均成本随使用天数的衰减走势（净成本固定，日均 = 净成本 ÷ 天数，连续采样保证曲线平滑）。
    private var chartPoints: [CostPoint] {
        let total = max(item.daysUsed, 1)
        let net = item.netCost
        guard net > 0 else { return [] }
        let steps = 60
        return (0...steps).map { i in
            let day = 1 + Double(total) * Double(i) / Double(steps)
            return CostPoint(day: day, value: net / day)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                infoCard
                chartCard
                noteCard
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("物品详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack {
                    Button { showEdit = true } label: {
                        Image(systemName: "pencil")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            AssetFormView(mode: .edit(item))
        }
        .sheet(isPresented: $showIconPicker) {
            IconPickerView(selected: $draftIcon, category: $draftCategory)
        }
        .onAppear { draftIcon = item.iconCode; draftCategory = item.category }
        .onChange(of: draftIcon) { _, newIcon in
            guard newIcon != item.iconCode else { return }
            item.iconCode = newIcon
            item.category = IconLibrary.category(for: newIcon)
            context.processPendingChanges()
            BackupManager.export(context: context)
        }
        .confirmationDialog("删除这件物品？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                context.delete(item)
                context.processPendingChanges()
                BackupManager.export(context: context)
                dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("该操作不可撤销。")
        }
    }

    // MARK: 头部

    private var header: some View {
        VStack(spacing: 12) {
            Button {
                showIconPicker = true
            } label: {
                ItemIconView(code: item.iconCode, size: 80)
            }
            .buttonStyle(.plain)

            Text(item.name)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                tag(Text(item.status.label), color: .green)
                Menu {
                    ForEach(ItemCategory.allCases) { cat in
                        Button(cat.label) {
                            guard item.category != cat else { return }
                            item.category = cat
                            context.processPendingChanges()
                            BackupManager.export(context: context)
                        }
                    }
                } label: {
                    tag(Text(item.category.label), color: .blue)
                }
                tag(Text(item.daysUsedText), color: .green)
            }

            HStack(spacing: 12) {
                Button {
                    item.isFavorite.toggle()
                    BackupManager.export(context: context)
                } label: {
                    Label(item.isFavorite ? "已收藏" : "收藏",
                          systemImage: item.isFavorite ? "star.fill" : "star")
                        .foregroundColor(item.isFavorite ? .yellow : .secondary)
                }
                .buttonStyle(.bordered)

                if item.status == .active {
                    Button {
                        markRetired()
                    } label: {
                        Label("退役", systemImage: "box")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func tag(_ text: Text, color: Color) -> some View {
        text
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.12))
            .foregroundColor(color)
            .clipShape(Capsule())
    }

    // MARK: 信息卡片

    private var infoCard: some View {
        VStack(spacing: 14) {
            infoRow(title: "购入时间", value: DateFormat.string(item.purchaseDate))
            infoRow(title: "购入价格", value: Money.string(item.purchasePrice))
            feeBlock
            warrantyRow
            infoRow(title: "退役时间", value: item.retirementDate.map { DateFormat.string($0) } ?? "—")
            infoRow(title: "二手售价", value: item.resalePrice > 0 ? Money.string(item.resalePrice) : "—")
        }
        .padding(18)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var warrantyRow: some View {
        HStack {
            Text("保修").foregroundColor(.secondary)
            Spacer()
            switch item.warrantyState {
            case .none:
                Text("无保修").bold()
            case .active:
                Text("在保 · \(DateFormat.string(item.warrantyEndDate!))")
                    .bold()
                    .foregroundColor(.green)
            case .expired:
                Text("已过保 · \(DateFormat.string(item.warrantyEndDate!))")
                    .bold()
                    .foregroundColor(.secondary)
            }
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundColor(.secondary)
            Spacer()
            Text(value).bold()
        }
    }

    @ViewBuilder
    private var feeBlock: some View {
        if !item.fees.isEmpty {
            VStack(spacing: 8) {
                HStack {
                    Text("附加费用").foregroundColor(.secondary)
                    Spacer()
                    Text(Money.string(item.extraCost)).bold()
                }
                ForEach(item.fees) { fee in
                    HStack {
                        Text("· \(fee.title)").foregroundColor(.secondary)
                        Spacer()
                        Text(Money.string(fee.amount))
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    // MARK: 曲线卡片

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("日均成本走势").foregroundColor(.secondary)
                Spacer()
                Text(Money.string(item.dailyCost)).bold()
            }

            Chart(chartPoints) { point in
                AreaMark(
                    x: .value("天数", point.day),
                    y: .value("日均", point.value)
                )
                .foregroundStyle(.green.opacity(0.08))
                .interpolationMethod(.monotone)

                LineMark(
                    x: .value("天数", point.day),
                    y: .value("日均", point.value)
                )
                .foregroundStyle(.green)
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            .frame(height: 180)
            .chartYScale(domain: 0...max(item.netCost, 1))
            .chartXAxisLabel("使用天数")
            .chartYAxisLabel("日均成本")
        }
        .padding(18)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: 备注

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("备注").bold()
            Text(item.note.isEmpty ? "无" : item.note)
                .foregroundColor(item.note.isEmpty ? .secondary : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: 操作

    private func markRetired() {
        item.status = .retired
        item.retirementDate = Date()
        context.processPendingChanges()
        BackupManager.export(context: context)
    }
}

struct CostPoint: Identifiable {
    let id = UUID()
    let day: Double
    let value: Double
}
