import SwiftUI

// MARK: - 尺寸常量(iPhone 版)
//
// 这套 UI 最初是为 Apple Watch 小屏写的,字号/间距在 iPhone 上偏小偏挤。
// 集中在这里,方便统一调。

enum UIDesign {
    /// 卡片内边距
    static var cardPadding: CGFloat { 16 }
    /// 卡片圆角
    static var cardRadius: CGFloat { 20 }
    /// 页面左右留白
    static var pagePadding: CGFloat { 16 }
    /// 区块之间的间距
    static var sectionSpacing: CGFloat { 14 }
    /// 比分数字
    static var scoreSize: CGFloat { 46 }
    /// 比赛时钟
    static var clockSize: CGFloat { 62 }
    /// 胶囊按钮文字
    static var buttonFont: CGFloat { 16 }
    /// 胶囊按钮上下内边距(决定点击区域高度)
    static var buttonVerticalPadding: CGFloat { 14 }
}

// MARK: - 液态玻璃卡片

struct GlassCard<Content: View>: View {
    var padding: CGFloat = UIDesign.cardPadding
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(cardBackground)
    }

    private var cardBackground: some View {
        // 超薄膜材质 + 细描边:系统自动呈现玻璃质感
        RoundedRectangle(cornerRadius: UIDesign.cardRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: UIDesign.cardRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 1)
            )
    }
}

// MARK: - 胶囊按钮(苹果风格)

struct PillButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = .accentColor
    var filled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: UIDesign.buttonFont - 2, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: UIDesign.buttonFont, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(filled ? Color.black.opacity(0.85) : tint)
            .padding(.vertical, UIDesign.buttonVerticalPadding)
            .frame(maxWidth: .infinity)
            .background {
                if filled {
                    Capsule().fill(tint)
                } else {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().strokeBorder(tint.opacity(0.6), lineWidth: 1))
                }
            }
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - 按压反馈按钮样式

/// 注意:`.buttonStyle(.pressable)` 这种点语法只在部分调用点能推出重载,
/// label 类型复杂时 Swift 会去 `PrimitiveButtonStyle` 上找而报错。
/// 需要时写显式的 `PressableStyle()`。
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(), value: configuration.isPressed)
    }
}


// MARK: - 背景渐变(深色球场氛围)

struct PitchBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.05, green: 0.12, blue: 0.10),
                     Color(red: 0.02, green: 0.05, blue: 0.08)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}