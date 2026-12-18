import SwiftUI
import AppKit

/// 云熙设计 token。
///
/// 结构参照 Codex 桌面端设计系统（语义分层 / 4pt 间距网格 / 圆角阶梯 / 高程 / 字阶），
/// 品牌色保留云熙玫瑰·梅子。只取设计语言，不搬 Codex 的具体色值与代码。
enum Theme {
    // MARK: 品牌（云熙玫瑰，唯一保留的品牌色）
    static let accent = Color(red: 0.66, green: 0.33, blue: 0.42)
    static let accentDeep = Color(red: 0.54, green: 0.25, blue: 0.33)
    static let onAccent = Color.white
    static let accentNSColor = NSColor(calibratedRed: 0.66, green: 0.33, blue: 0.42, alpha: 1)

    // MARK: 深色表面（对照 Codex 桌面端实测色值，一比一）
    static let background = Color(red: 18/255, green: 18/255, blue: 21/255)      // #121215 主区
    static let surface = Color(red: 24/255, green: 24/255, blue: 27/255)         // #18181B 中间栏
    static let surfaceUnder = Color(red: 13/255, green: 13/255, blue: 15/255)    // 图标栏（更深）
    static let composerSurface = Color(red: 28/255, green: 28/255, blue: 31/255) // 输入区略抬升

    // MARK: 文本层级
    static let textPrimary = Color(red: 232/255, green: 233/255, blue: 234/255)  // #E8E9EA
    static let textSecondary = Color(red: 155/255, green: 155/255, blue: 160/255)
    static let textTertiary = Color(red: 108/255, green: 108/255, blue: 113/255)

    // MARK: 边框
    static let border = Color(red: 47/255, green: 48/255, blue: 50/255)          // #2F3032 分隔线
    static let borderSubtle = Color(red: 47/255, green: 48/255, blue: 50/255).opacity(0.55)

    // MARK: 圆角阶梯
    static let radiusSm: CGFloat = 8
    static let radiusMd: CGFloat = 12
    static let radiusLg: CGFloat = 16
    static let radiusBubble: CGFloat = 18
    static let radiusComposer: CGFloat = 16

    // MARK: 间距（4pt 网格）
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s6: CGFloat = 24

    // MARK: 字阶
    static let fontMeta: CGFloat = 9.5
    static let fontCaption: CGFloat = 11
    static let fontBody: CGFloat = 14
    static let fontCode: CGFloat = 12.5
    static let fontTitle: CGFloat = 15

    // MARK: 布局
    static let chatMaxWidth: CGFloat = 640  // 消息流/输入区居中约束宽度（Codex thread-content-max-width）

    // MARK: 高程（阴影）
    static let shadowComposer: (Color, CGFloat, CGFloat) = (Color.black.opacity(0.10), 12, 4)
    static let shadowCard: (Color, CGFloat, CGFloat) = (Color.black.opacity(0.08), 10, 3)
}

// 兼容别名：既有代码引用的 Color 扩展统一收敛到 Theme。
extension Color {
    static let yunxiAccent = Theme.accent
    static let yunxiAccentDeep = Theme.accentDeep
    static let assistantBubble = Theme.surface
    static let cardSurface = Theme.surface
    static let hairline = Theme.border
}

extension View {
    /// 输入区高程（Codex `elevation-composer`）。
    func elevationComposer() -> some View {
        let (c, r, y) = Theme.shadowComposer
        return shadow(color: c, radius: r, x: 0, y: y)
    }

    /// 卡片/浮层高程（Codex `elevation-prominent`）。
    func elevationCard() -> some View {
        let (c, r, y) = Theme.shadowCard
        return shadow(color: c, radius: r, x: 0, y: y)
    }

    /// 液态玻璃面板（macOS 26 Liquid Glass），圆角裁剪。
    func glassPanel(cornerRadius: CGFloat) -> some View {
        glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
