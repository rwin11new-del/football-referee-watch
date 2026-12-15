import SwiftUI

/// iOS 伴侣壳应用:唯一职责是把 watchOS 应用携带到 iPhone,
/// 供「Watch」App 发现并安装到手表。本体仅显示安装指引。
@main
struct FootballRefereeCompanionApp: App {
    var body: some Scene {
        WindowGroup {
            InstructionsView()
        }
    }
}

struct InstructionsView: View {
    var body: some View {
        VStack(spacing: 16) {
            Text("⚽")
                .font(.system(size: 60))
            Text("足球裁判")
                .font(.system(size: 32, weight: .bold))
            Text("手表应用已随本应用打包。\n\n请打开 iPhone 上的「Watch」App →「我的手表」→ 在「可用应用」中安装「足球裁判」。")
                .font(.system(size: 15))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}