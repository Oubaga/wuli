//
//  CategoryView.swift
//  ItemCostTracker
//  分类代表图标组件
//

import SwiftUI
import SwiftData

/// 分类代表图标：白底圆角卡，资源缺失时兜底问号。
struct CategoryIconView: View {
    let code: String
    var size: CGFloat = 48

    var body: some View {
        Group {
            if UIImage(named: code) != nil {
                Image(code)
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
