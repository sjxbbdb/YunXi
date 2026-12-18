import SwiftUI
import AppKit

final class ComposerModel: ObservableObject {
    @Published var height: CGFloat = 52
    @Published var focused = false
    let startedAt = Date()
}

/// 多行输入框：Enter 发送、Shift+Enter 换行、占位符、随内容自动增高。
struct ComposerView: View {
    @Binding var text: String
    let placeholder: String
    let isEnabled: Bool
    let onSubmit: () -> Void

    @StateObject private var model = ComposerModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextView(
                text: $text,
                isEditable: isEnabled,
                onSubmit: onSubmit,
                onHeightChange: { newHeight in
                    DispatchQueue.main.async { model.height = newHeight }
                },
                onFocusChange: { focused in
                    DispatchQueue.main.async { model.focused = focused }
                }
            )
            .frame(height: model.height)

            if text.isEmpty {
                if model.focused || !isEnabled || reduceMotion {
                    Text(placeholder)
                        .font(.system(size: Theme.fontBody))
                        .foregroundColor(Color(hex: 0x85868B))
                        .padding(.leading, 6)
                        .allowsHitTesting(false)
                } else {
                    TypingPlaceholder(startedAt: model.startedAt)
                        .padding(.leading, 6)
                        .allowsHitTesting(false)
                }
            }
        }
        .onChange(of: text) { _, newValue in
            if newValue.isEmpty { model.height = 52 }
        }
    }
}

/// 包装 NSTextView，取得 Enter/Shift+Enter 的精确控制和内容高度回调。
private struct TextView: NSViewRepresentable {
    @Binding var text: String
    let isEditable: Bool
    let onSubmit: () -> Void
    let onHeightChange: (CGFloat) -> Void
    let onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder

        let textView = NSTextView()
        textView.isRichText = false
        textView.isEditable = isEditable
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.font = .systemFont(ofSize: Theme.fontBody)
        textView.textColor = NSColor(calibratedWhite: 0.96, alpha: 1)
        textView.insertionPointColor = Theme.accentNSColor
        textView.textContainerInset = .zero
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.delegate = context.coordinator

        scroll.documentView = textView
        context.coordinator.textView = textView
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let textView = scroll.documentView as? NSTextView else { return }
        textView.isEditable = isEditable
        if textView.string != text {
            textView.string = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TextView
        weak var textView: NSTextView?

        init(_ parent: TextView) { self.parent = parent }

        func textDidBeginEditing(_ notification: Notification) {
            parent.onFocusChange(true)
        }

        func textDidEndEditing(_ notification: Notification) {
            parent.onFocusChange(false)
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
            parent.onHeightChange(measure(textView))
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                if NSEvent.modifierFlags.contains(.shift) {
                    textView.insertNewlineIgnoringFieldEditor(nil)
                    return true
                }
                parent.onSubmit()
                return true
            }
            return false
        }

        private func measure(_ textView: NSTextView) -> CGFloat {
            guard let container = textView.textContainer, let layout = textView.layoutManager else {
                return 52
            }
            layout.ensureLayout(for: container)
            let used = layout.usedRect(for: container).height
            return min(180, max(52, used + 16))
        }
    }
}

/// 复刻 Prompt Composer 源码里的打字 placeholder：
/// 初始 900ms 后逐字打出示例 → 停留 2.2s → 每 14ms 删 3 个字 → 停 380ms 换下一条。
/// 源码用 setTimeout 链；这里用时间函数 + TimelineView，不依赖 @State 宏。
private struct TypingPlaceholder: View {
    let startedAt: Date

    private static let prompts = [
        "今天有点累，陪我说说话吧…",
        "帮我记一下明早九点的会…",
        "讲个温柔的睡前故事，哄我睡觉…",
        "我最近总是睡不好，你怎么看？",
    ]

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 0.03)) { context in
            let elapsed = context.date.timeIntervalSince(startedAt)
            let state = Self.typedState(at: elapsed)
            let caretOn = Int(elapsed / 0.5) % 2 == 0
            let shown: Text = caretOn
                ? Text("\(Text(state.text))\(Text("▏").foregroundColor(Theme.accent))")
                : Text(state.text)
            shown
                .font(.system(size: Theme.fontBody))
                .foregroundColor(Color(hex: 0x85868B))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static func typedState(at elapsed: Double) -> (text: String, active: Bool) {
        guard elapsed > 0.9, !prompts.isEmpty else { return ("", false) }
        var cursor = elapsed - 0.9
        var index = 0

        // 安全上限：正常永远不会接近；避免异常时间戳时 while 跑飞。
        while index < prompts.count * 200 {
            let full = prompts[index % prompts.count]
            let count = full.count
            let typingDuration = Double(count) * 0.035
            if cursor < typingDuration {
                let shown = min(count, Int(cursor / 0.035) + 1)
                return (String(full.prefix(shown)), true)
            }
            cursor -= typingDuration

            // 打完停 2.2 秒。
            if cursor < 2.2 { return (full, false) }
            cursor -= 2.2

            // 每 14ms 删 3 个字。
            let steps = (count + 2) / 3
            let deletingDuration = Double(steps) * 0.014
            if cursor < deletingDuration {
                let removed = Int(cursor / 0.014) + 1
                return (String(full.prefix(max(0, count - removed * 3))), true)
            }
            cursor -= deletingDuration

            // 删空后停 380ms，再换下一条。
            if cursor < 0.38 { return ("", false) }
            cursor -= 0.38
            index += 1
        }
        return ("", false)
    }
}
