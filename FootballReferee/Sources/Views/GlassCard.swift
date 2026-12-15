import SwiftUI

// MARK: - 液态玻璃卡片(watchOS 26 用原生 glass effect,旧版本回退到材质)

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(cardBackground)
    }

    @ViewBuilder
    private var cardBackground: some View {
        // watchOS 26+ 使用原生液态玻璃效果;旧版本回退到超薄膜材质
        if #available(watchOS 26.0, *) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                )
                .glassBackgroundEffect()
        } else {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.15), lineWidth: 1)
                )
        }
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
            HStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(filled ? Color.black.opacity(0.85) : tint)
            .padding(.vertical, 9)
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
        .buttonStyle(.pressable)
    }
}

// MARK: - 按压反馈按钮样式

private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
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