import SwiftUI

// MARK: - 球服颜色

extension Color {
    /// 从 "#RRGGBB" / "RRGGBB" 构造
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}

/// 预置球服色板。颜色存 hex 字符串 —— SwiftUI 的 Color 不可 Codable,
/// 而归档比赛要能持久化。
enum KitPalette {
    struct Entry: Identifiable {
        let id = UUID()
        let name: String
        let hex: String
    }

    static let all: [Entry] = [
        Entry(name: "红",   hex: "E03131"),
        Entry(name: "蓝",   hex: "1C7ED6"),
        Entry(name: "天蓝", hex: "3BC9DB"),
        Entry(name: "白",   hex: "F1F3F5"),
        Entry(name: "黑",   hex: "343A40"),
        Entry(name: "黄",   hex: "FFD43B"),
        Entry(name: "绿",   hex: "2F9E44"),
        Entry(name: "橙",   hex: "E8590C"),
        Entry(name: "紫",   hex: "9C36B5"),
        Entry(name: "粉",   hex: "E64980"),
        Entry(name: "灰",   hex: "868E96"),
        Entry(name: "酒红", hex: "862E2E"),
    ]

    /// 每队最多选几色 —— 再多条纹就糊了,也超出"一眼认出两队"的用途
    static let maxPerTeam = 3

    static func color(_ hex: String) -> Color { Color(hex: hex) }

    /// 色板亮度够不够当深色背景上的文字/比分色。
    /// 黑、酒红这类深色直接用会看不见,得回退到语义色。
    static func isLight(_ hex: String) -> Bool {
        var s = hex
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF)
        let g = Double((v >> 8) & 0xFF)
        let b = Double(v & 0xFF)
        return 0.299 * r + 0.587 * g + 0.114 * b > 140
    }
}

// MARK: - 球服条纹(队色标识)

/// 队服颜色的小条纹组。队名已经承载语义,条纹是装饰性标识,
/// 对 VoiceOver 隐藏,避免重复朗读。
struct KitStripes: View {
    let colors: [String]
    var height: CGFloat = 14

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, hex in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(KitPalette.color(hex))
                    .overlay {
                        // 细描边:黑/深灰队色在深色背景上也要看得见轮廓
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .strokeBorder(.white.opacity(0.35), lineWidth: 0.75)
                    }
                    .frame(width: 6, height: height)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 球服颜色选择器

/// 主页队伍卡里的色板:点一下选中/取消,每队最多 maxPerTeam 色。
/// 选满后其余色块降透明度,不再响应。
struct KitPicker: View {
    @Binding var selection: [String]
    var maxCount: Int = KitPalette.maxPerTeam

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6),
                  spacing: 10) {
            ForEach(KitPalette.all) { entry in
                let selected = selection.contains(entry.hex)
                let full = selection.count >= maxCount && !selected
                Button {
                    if selected {
                        selection.removeAll { $0 == entry.hex }
                    } else if !full {
                        selection.append(entry.hex)
                    }
                } label: {
                    Circle()
                        .fill(KitPalette.color(entry.hex))
                        .overlay {
                            Circle().strokeBorder(.white.opacity(selected ? 0.9 : 0.25),
                                                  lineWidth: selected ? 2 : 1)
                        }
                        .overlay {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .bold))
                                    // 勾的颜色跟着色块亮度走,浅底黑勾、深底白勾
                                    .foregroundStyle(KitPalette.isLight(entry.hex)
                                                     ? Color.black.opacity(0.75) : .white)
                            }
                        }
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(PressableStyle())
                .opacity(full ? 0.35 : 1)
                .disabled(full)
                .accessibilityLabel(entry.name)
            }
        }
    }
}