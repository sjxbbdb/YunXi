import SwiftUI

/// 用系统 Markdown 解析渲染聊天正文：加粗、行内代码、链接、代码块、引用与列表。
/// 只处理常见聊天场景，不引入第三方渲染依赖。
struct MarkdownText: View {
    let text: String
    let textColor: Color

    var body: some View {
        Text(markdown)
            .foregroundColor(textColor)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var markdown: AttributedString {
        var options = AttributedString.MarkdownParsingOptions()
        options.interpretedSyntax = .full
        var result = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        // 链接着色为主色，融入整体视觉。
        for run in result.runs where result[run.range].link != nil {
            result[run.range].foregroundColor = Color.yunxiAccent
        }
        return result
    }
}
