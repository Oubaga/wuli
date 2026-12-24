# 物历（ItemCostTracker）

个人自用 iOS App：记录每件购入物品，自动计算**日均使用成本**，跟踪「使用中 → 已退役 → 已卖出」全生命周期。

> 当前为**纯本地存储**：免费个人团队不支持 iCloud/CloudKit，故未开启同步；数据仅保存在本机，可在「我的」页导出 / 导入 JSON 备份。

## 功能

- 首页汇总：累计投入、总日均、物品数、退役/卖出件数
- 状态与分类筛选：全部 / 使用中 / 已退役 / 已卖出；电子数码、居家生活、服装箱包、出行交通、虚拟资产
- 物品卡片：手绘风图标、名称、¥/天、已用天数、状态胶囊，支持两列 / 单列切换与排序
- 详情页：完整信息、附加费用明细、日均成本衰减曲线（Swift Charts）、收藏、标记退役、编辑、删除
- 新增 / 编辑表单：图标选择器（按分类分组、选图自动归类）、状态、金额、**可罗列多项附加费用（保险/配件/维修等）**、保修截止日、退役/卖出日期、备注
- 深色 / 浅色 / 跟随系统主题；本地 JSON 备份与导入导出；下拉自动备份

## 计算口径

- 使用天数：使用中算到今天；退役/卖出算到退役日
- 净成本 = 购入价 + 附加费用合计 − 二手售价
- 日均成本 = 净成本 ÷ 使用天数
- 总日均 = Σ 净成本 ÷ Σ 使用天数
- 残值：使用中按购入价折算；退役取二手售价；卖出为 0

## 数据模型

- `AssetItem`：物品主记录；附加费用明细以 `feesData: Data`（JSON）持久化，`fees` 为编解码计算属性，每项含名目与金额，`extraCost` 为其合计。
- **升级不丢数据**：模型持久化字段尽量只增不删，避免触发 SwiftData 迁移失败；覆盖安装即可保留已录入物品。仅当 schema 出现破坏性变更（删字段/改类型）才需要清库重装。

## 技术栈

- SwiftUI + SwiftData（本地持久化）
- Swift Charts（成本曲线）
- 部署目标 iOS 17.0+

## 目录结构

```
ItemCostTracker/
├── ItemCostTracker.xcodeproj/
│   └── project.pbxproj
└── ItemCostTracker/
    ├── ItemCostTrackerApp.swift   # App 入口与 ModelContainer
    ├── Models.swift               # 物品模型、状态、分类、图标库
    ├── Helpers.swift              # 金额/日期格式化、图标组件、主题
    ├── ContentView.swift          # 底部标签栏与页面容器
    ├── HomeView.swift             # 首页汇总、筛选、卡片流
    ├── CategoryView.swift         # 统计 / 分类列表
    ├── AssetDetailView.swift      # 物品详情与曲线
    ├── AssetFormView.swift        # 新增/编辑表单与图标选择器
    ├── Assets.xcassets
    ├── ItemCostTracker.entitlements
    └── Info.plist
```

## 本地构建

1. 用 Xcode 打开 `ItemCostTracker.xcodeproj`（或整个项目文件夹）。
2. 在 **Signing & Capabilities** 里把 Team 换成你自己的开发者账号（个人团队即可），Bundle Identifier 改成你自己的唯一标识（如 `com.你的名字.itemcosttracker`）。
3. 顶部目的地选择已连接的 iPhone 或模拟器，点运行（▶️）编译安装。
4. 真机首次启动若提示证书未信任：设置 → 通用 → VPN与设备管理 → 信任开发者证书。

> 项目附带的 Team ID、Bundle ID 仅为原作者本机配置，clone 后请替换为你自己的，否则签名会报错。

## 后续开启 iCloud 同步（付费开发者账号后）

1. 把 `ItemCostTrackerApp.swift` 里的 `.none` 改回
   `ModelConfiguration(cloudKitDatabase: .private("iCloud.<你的bundle-id>"))`。
2. 在 Signing & Capabilities 重新添加 iCloud 能力并勾选 CloudKit，容器填同名 iCloud 标识。
3. 付费团队可正常生成含 iCloud 的描述文件。

## 图标资源

- 内置图标为二维平面手绘风 PNG，位于 `Assets.xcassets/icons/`，物品资源名 `icon_<code>`，分类资源名 `cat_<code>`；新增图标时在 `Models.swift` 的 `IconLibrary.all` 补一条 code 即可，分类由 `category` 字段决定。
- 主图标位于 `Assets.xcassets/AppIcon.appiconset/1024.png`。

## 开源协议

本项目基于 [MIT License](LICENSE) 开源，可自由使用、修改与分发，保留版权声明即可。
