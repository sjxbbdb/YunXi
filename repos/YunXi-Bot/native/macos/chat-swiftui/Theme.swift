import SwiftUI
import AppKit

extension Color {
    /// `0xRRGGBB` 十六进制色值；只用于 UI token，集中放进 Theme。
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

/// 云熙设计 token —— 「月下水面 / Liquid Glass」。
///
/// 玻璃只属于浮在内容上的功能层（侧栏、顶部胶囊、composer）；消息内容不铺玻璃。
/// 原生 `glassEffect` 负责材质、折射与高光，这里只定义颜色、字阶和圆角。
enum Theme {
    // MARK: 背景（内容层）
    static let inkTop = Color(hex: 0x041114)
    static let inkMid = Color(hex: 0x072326)
    static let inkLow = Color(hex: 0x0C3534)
    static let inkBottom = Color(hex: 0x16453F)
    static let seamTeal = Color(hex: 0x3ADBC6)
    static let seamGold = Color(hex: 0xF5C49D)
    static let seamViolet = Color(hex: 0x8B7FCF)

    // MARK: 品牌（来自 composer 源码的 Ember accent：只用于选中项与发送键）
    static let accent = Color(hex: 0xF49D70)
    static let accentDeep = Color(hex: 0xE07A45)
    static let accentSoft = Color(hex: 0xFCC8A6)
    static let onAccent = Color(hex: 0x3A1606)
    static let accentNSColor = NSColor(calibratedRed: 0xF4 / 255, green: 0x9D / 255, blue: 0x70 / 255, alpha: 1)

    // MARK: 文本层级
    static let textPrimary = Color(hex: 0xF5F5F6)
    static let textSecondary = Color(hex: 0xA3A3AB)
    static let textTertiary = Color(hex: 0x85868B)

    // MARK: 表面 / 分隔（兼容旧代码的 token 名）
    static let background = Color(hex: 0x06191C)
    static let surface = Color(hex: 0x0C2A2D)
    static let surfaceUnder = Color(hex: 0x061619)
    static let composerSurface = Color(hex: 0x0A2325)
    static let border = Color(hex: 0xD6E4FF, alpha: 0.13)
    static let borderSubtle = Color.white.opacity(0.08)
    static let glassFallback = Color(hex: 0x0E2A2D)

    // MARK: 圆角阶梯
    static let radiusSm: CGFloat = 8
    static let radiusMd: CGFloat = 12
    static let radiusLg: CGFloat = 16
    static let radiusBubble: CGFloat = 20
    static let radiusComposer: CGFloat = 26
    static let radiusSidebar: CGFloat = 26
    static let radiusCapsule: CGFloat = 999

    // MARK: 间距（4pt 网格）
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s6: CGFloat = 24
    static let s8: CGFloat = 32

    // MARK: 字阶
    static let fontMeta: CGFloat = 10
    static let fontCaption: CGFloat = 11.5
    static let fontBody: CGFloat = 16
    static let fontCode: CGFloat = 12.5
    static let fontTitle: CGFloat = 16

    // MARK: 布局
    static let chatMaxWidth: CGFloat = 720
    static let sidebarExpanded: CGFloat = 260
    static let sidebarCollapsed: CGFloat = 68

    // MARK: 高程
    static let shadowComposer: (Color, CGFloat, CGFloat) = (Color.black.opacity(0.50), 35, 24)
    static let shadowCard: (Color, CGFloat, CGFloat) = (Color.black.opacity(0.24), 18, 8)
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
    /// 输入区高程。
    func elevationComposer() -> some View {
        let (c, r, y) = Theme.shadowComposer
        return shadow(color: c, radius: r, x: 0, y: y)
    }

    /// 卡片/浮层高程。
    func elevationCard() -> some View {
        let (c, r, y) = Theme.shadowCard
        return shadow(color: c, radius: r, x: 0, y: y)
    }

    /// 液态玻璃面板（macOS 26 Liquid Glass），圆角裁剪。
    func glassPanel(cornerRadius: CGFloat) -> some View {
        glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    /// 玻璃边缘：顶部/左上柔和高光，底部渐弱。只做点缀，不替代系统材质。
    func liquidGlassEdge(cornerRadius: CGFloat, strength: Double = 1) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.34 * strength),
                            Color.white.opacity(0.08 * strength),
                            Color.white.opacity(0.03 * strength),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
        }
    }
}
