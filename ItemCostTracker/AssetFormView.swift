//
//  AssetFormView.swift
//  ItemCostTracker
//
//  新增 / 编辑物品表单，含图标选择器
//

import SwiftUI
import SwiftData

enum FormMode {
    case new
    case edit(AssetItem)
}

struct AssetFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let mode: FormMode

    // 草稿字段
    @State private var name: String = ""
    @State private var iconCode: String = "phone"
    @State private var category: ItemCategory = .digital
    @State private var status: ItemStatus = .active
    @State private var purchaseDate: Date = Date()
    @State private var purchasePriceText: String = ""
    @State private var feeDrafts: [FeeDraft] = []
    @State private var resalePriceText: String = ""
    @State private var retirementDate: Date? = nil
    @State private var warrantyEndDate: Date? = nil
    @State private var note: String = ""
    @State private var isFavorite: Bool = false

    @State private var showIconPicker = false

    private var editingItem: AssetItem? {
        if case .edit(let item) = mode { return item }
        return nil
    }

    init(mode: FormMode) {
        self.mode = mode
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("物品名称", text: $name)

                    Button {
                        showIconPicker = true
                    } label: {
                        HStack {
                            Text("图标")
                            Spacer()
                            ItemIconView(code: iconCode, size: 36)
                        }
                    }

                    Picker("分类", selection: $category) {
                        ForEach(ItemCategory.allCases) { cat in
                            Text(cat.label).tag(cat)
                        }
                    }

                    Picker("状态", selection: $status) {
                        ForEach(ItemStatus.allCases) { s in
                            Text(s.label).tag(s)
                        }
                    }
                }

                Section("金额与时间") {
                    DatePicker("购入时间", selection: $purchaseDate, displayedComponents: .date)
                        .datePickerStyle(.compact)
                    TextField("购入价格", text: $purchasePriceText)
                        .keyboardType(.decimalPad)

                    Toggle("有保修", isOn: Binding(
                        get: { warrantyEndDate != nil },
                        set: { on in warrantyEndDate = on ? (warrantyEndDate ?? Date()) : nil }
                    ))
                    if warrantyEndDate != nil {
                        DatePicker("保修截止日", selection: Binding(
                            get: { warrantyEndDate ?? Date() },
                            set: { warrantyEndDate = $0 }
                        ), displayedComponents: .date)
                        .datePickerStyle(.compact)
                    }

                    if status == .retired || status == .sold {
                        DatePicker("退役/卖出时间", selection: Binding(
                            get: { retirementDate ?? Date() },
                            set: { retirementDate = $0 }
                        ), displayedComponents: .date)
                        .datePickerStyle(.compact)
                        TextField("二手售价", text: $resalePriceText)
                            .keyboardType(.decimalPad)
                    }
                }

                Section("附加费用（保险 / 配件 / 维修等）") {
                    ForEach($feeDrafts) { $draft in
                        HStack(spacing: 10) {
                            TextField("费用名目，如 AppleCare+", text: $draft.title)
                            TextField("金额", text: $draft.amountText)
                                .keyboardType(.decimalPad)
                                .frame(width: 90)
                            Button(role: .destructive) {
                                feeDrafts.removeAll { $0.id == draft.id }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundColor(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button {
                        feeDrafts.append(FeeDraft())
                    } label: {
                        Label("添加一项", systemImage: "plus.circle")
                    }

                    if !feeDrafts.isEmpty {
                        HStack {
                            Text("附加费用合计").foregroundColor(.secondary)
                            Spacer()
                            Text(Money.string(feeTotal)).bold()
                        }
                    }
                }

                Section("备注") {
                    TextField("补充说明", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                    Toggle("收藏", isOn: $isFavorite)
                }
            }
            .navigationTitle(editingItem == nil ? "新增物品" : "编辑物品")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.isEmpty)
                }
            }
            .sheet(isPresented: $showIconPicker) {
                IconPickerView(selected: $iconCode, category: $category)
            }
            .onAppear(perform: populate)
        }
    }

    private func populate() {
        guard let item = editingItem else { return }
        name = item.name
        iconCode = item.iconCode
        category = item.category
        status = item.status
        purchaseDate = item.purchaseDate
        purchasePriceText = String(item.purchasePrice)
        feeDrafts = item.fees.map {
            FeeDraft(id: $0.id, title: $0.title,
                     amountText: $0.amount > 0 ? String($0.amount) : "")
        }
        resalePriceText = item.resalePrice > 0 ? String(item.resalePrice) : ""
        retirementDate = item.retirementDate
        warrantyEndDate = item.warrantyEndDate
        note = item.note
        isFavorite = item.isFavorite
    }

    private var feeTotal: Double {
        feeDrafts.reduce(0) { $0 + (Double($1.amountText) ?? 0) }
    }

    private func save() {
        let purchasePrice = Double(purchasePriceText) ?? 0
        let fees = feeDrafts
            .filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty || (Double($0.amountText) ?? 0) > 0 }
            .map { ExtraFee(id: $0.id,
                             title: $0.title.trimmingCharacters(in: .whitespaces),
                             amount: Double($0.amountText) ?? 0) }
        let resalePrice = Double(resalePriceText) ?? 0

        if let item = editingItem {
            item.name = name
            item.iconCode = iconCode
            item.category = category
            item.status = status
            item.purchaseDate = purchaseDate
            item.purchasePrice = purchasePrice
            item.fees = fees
            item.resalePrice = resalePrice
            item.retirementDate = retirementDate
            item.warrantyEndDate = warrantyEndDate
            item.note = note
            item.isFavorite = isFavorite
        } else {
            let newItem = AssetItem(
                name: name,
                iconCode: iconCode,
                category: category,
                status: status,
                purchaseDate: purchaseDate,
                purchasePrice: purchasePrice,
                fees: fees,
                resalePrice: resalePrice,
                retirementDate: retirementDate,
                warrantyEndDate: warrantyEndDate,
                note: note,
                isFavorite: isFavorite
            )
            context.insert(newItem)
        }
        context.processPendingChanges()
        BackupManager.export(context: context)
        dismiss()
    }
}

// MARK: - 表单草稿（费用项，字符串金额便于输入）

struct FeeDraft: Identifiable {
    let id: UUID
    var title: String
    var amountText: String

    init(id: UUID = UUID(), title: String = "", amountText: String = "") {
        self.id = id
        self.title = title
        self.amountText = amountText
    }
}

// MARK: - 图标选择器

/// 图标展示分组（按真实分类归类，仅用于选择界面，不改变数据库存储的 code）
struct IconGroup: Identifiable {
    let id: String
    let title: String
    let codes: [String]
}

private var iconGroups: [IconGroup] {
    func codes(_ c: ItemCategory) -> [String] {
        IconLibrary.all.filter { $0.category == c }.map { $0.code }
    }
    var groups = [
        IconGroup(id: "digital",   title: ItemCategory.digital.label,   codes: codes(.digital)),
        IconGroup(id: "home",      title: ItemCategory.home.label,      codes: codes(.home)),
        IconGroup(id: "apparel",   title: ItemCategory.apparel.label,   codes: codes(.apparel)),
        IconGroup(id: "transport", title: ItemCategory.transport.label, codes: codes(.transport)),
        IconGroup(id: "virtual",  title: ItemCategory.virtual.label,  codes: codes(.virtual)),
    ]
    groups.append(IconGroup(id: "misc", title: "其他", codes: ["misc"]))
    return groups
}

struct IconPickerView: View {
    @Binding var selected: String
    @Binding var category: ItemCategory
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.adaptive(minimum: 72), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(iconGroups) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(group.title)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                LazyVGrid(columns: columns, spacing: 12) {
                                    ForEach(group.codes, id: \.self) { code in
                                        Button {
                                            selected = code
                                            category = IconLibrary.category(for: code)
                                            dismiss()
                                        } label: {
                                            VStack(spacing: 6) {
                                                ItemIconView(code: code, size: 44)
                                                Text(IconLibrary.label(for: code))
                                                    .font(.caption2)
                                                    .foregroundColor(selected == code ? .white : .secondary)
                                            }
                                            .frame(width: 72, height: 84)
                                            .background(selected == code ? Color.green : Color(.secondarySystemBackground))
                                            .clipShape(RoundedRectangle(cornerRadius: 14))
                                        }
                                        .id("icon-\(code)")
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .onAppear {
                    proxy.scrollTo("icon-\(selected)", anchor: .center)
                }
            }
            .navigationTitle("选择图标")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
