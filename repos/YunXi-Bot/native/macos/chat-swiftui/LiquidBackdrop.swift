import SwiftUI
import AppKit

/// 云熙的内容层背景：「月下水面」。
///
/// 直接复刻 [Suraj Gaud 的 Liquid Glass](https://21st.dev/@suraj-xd/components/liquid-glass)：
/// - 原始水纹图（Resources/water-texture.jpg，1480×1480）
/// - 源码 `@keyframes moveBackground`：60s 线性走 -1000%（10 个图块高度）
///   → 等价于每 6s 走一个图块；这里用 3 块循环实现，避免一次叠 12 张图。
/// - 原图很亮，叠一层深青 scrim 和暗角，让长聊天正文保持可读；玻璃的折射才看得见。
struct LiquidBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let waterTexture: NSImage? = {
        guard let url = Bundle.main.url(forResource: "water-texture", withExtension: "jpg"),
              let image = NSImage(contentsOf: url) else { return nil }
        return image
    }()

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let side = max(w, h)

            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
                let phase = (t.truncatingRemainder(dividingBy: 6.0)) / 6.0
                let shift = CGFloat(phase) * side

                ZStack(alignment: .topLeading) {
                    Color(hex: 0x041114)

                    if let water = Self.waterTexture {
                        VStack(spacing: 0) {
                            ForEach(0..<3, id: \.self) { _ in
                                Image(nsImage: water)
                                    .resizable()
                                    .interpolation(.high)
                                    .frame(width: side, height: side)
                                    .clipped()
                            }
                        }
                        .frame(width: side, height: side * 3, alignment: .top)
                        .offset(x: (w - side) / 2, y: -shift)
                        .saturation(0.86)
                    } else {
                        LinearGradient(
                            colors: [Theme.inkTop, Theme.inkMid, Theme.inkLow, Theme.inkBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }

                    // 深青 scrim：既保留水光纹理，又让长段白色正文有足够对比。
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: 0x020D10).opacity(0.90), location: 0.0),
                            .init(color: Color(hex: 0x031416).opacity(0.73), location: 0.36),
                            .init(color: Color(hex: 0x05201F).opacity(0.64), location: 0.72),
                            .init(color: Color(hex: 0x0A2B27).opacity(0.72), location: 1.0),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    // 原图只有青绿；补一点暖珊瑚/暮紫，让 Ember 玻璃与界面有颜色可折射。
                    RadialGradient(
                        colors: [Theme.accent.opacity(0.15), .clear],
                        center: UnitPoint(x: 0.12, y: 0.98),
                        startRadius: 0,
                        endRadius: 520
                    )
                    RadialGradient(
                        colors: [Color(hex: 0x8B7FCF).opacity(0.13), .clear],
                        center: UnitPoint(x: 0.88, y: 0.10),
                        startRadius: 0,
                        endRadius: 560
                    )

                    // 暗角 + 上下压暗，保证浮层边缘清楚。
                    RadialGradient(
                        colors: [Color.clear, Color.black.opacity(0.42)],
                        center: .center,
                        startRadius: min(w, h) * 0.30,
                        endRadius: max(w, h) * 0.78
                    )
                    LinearGradient(
                        colors: [Color.black.opacity(0.24), Color.clear, Color.black.opacity(0.28)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .frame(width: w, height: h)
                .clipped()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
