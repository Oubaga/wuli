//
//  ItemCostTrackerApp.swift
//  ItemCostTracker
//
//  App 入口：SwiftData + CloudKit iCloud 同步
//

import SwiftUI
import SwiftData

@main
struct ItemCostTrackerApp: App {
    let container: ModelContainer

    init() {
        do {
            // 免费个人团队不支持 iCloud/CloudKit，当前使用纯本地存储。
            // 升级付费开发者账号后，可改回：
            // ModelConfiguration(cloudKitDatabase: .private("iCloud.com.oubaga.itemcosttracker"))
            let config = ModelConfiguration(cloudKitDatabase: .none)
            container = try ModelContainer(
                for: AssetItem.self,
                configurations: config
            )
        } catch {
            // 本地库异常时退回内存容器，避免启动白屏；数据不持久化，重装即可恢复。
            let memory = ModelConfiguration(isStoredInMemoryOnly: true)
            if let memoryContainer = try? ModelContainer(for: AssetItem.self, configurations: memory) {
                container = memoryContainer
            } else {
                fatalError("数据容器初始化失败")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(container)
    }
}
