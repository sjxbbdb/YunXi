import SwiftUI
import AppKit

final class ComposerModel: ObservableObject {
    @Published var height: CGFloat = 44
}

/// 多行输入框：Enter 发送、Shift+Enter 换行、占位符、随内容自动增高。
struct ComposerView: View {
    @Binding var text: String
    let placeholder: String
    let isEnabled: Bool
    let onSubmit: () -> Void

    @StateObject private var model = ComposerModel()

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextView(
                text: $text,
                isEditable: isEnabled,
                onSubmit: onSubmit,
                onHeightChange: { newHeight in
                    DispatchQueue.main.async { model.height = newHeight }
                }
            )
            .frame(height: model.height)

            if text.isEmpty {
                Text(placeholder)
                    .font(.system(size: 14))
                    .foregroundColor(Color(nsColor: .placeholderTextColor))
                    .padding(.leading, 6)
                    .padding(.top, 8)
                    .allowsHitTesting(false)
            }
        }
        .onChange(of: text) { _, newValue in
            if newValue.isEmpty { model.height = 44 }
        }
    }
}

/// 包装 NSTextView，取得 Enter/Shift+Enter 的精确控制和内容高度回调。
private struct TextView: NSViewRepresentable {
    @Binding var text: String
    let isEditable: Bool
    let onSubmit: () -> Void
    let onHeightChange: (CGFloat) -> Void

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
        textView.textColor = .labelColor
        textView.insertionPointColor = Theme.accentNSColor
        textView.textContainerInset = NSSize(width: 0, height: 6)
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
                return 44
            }
            layout.ensureLayout(for: container)
            let used = layout.usedRect(for: container).height
            return min(120, max(44, used + 20))
        }
    }
}
