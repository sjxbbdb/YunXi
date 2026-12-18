import SwiftUI
import AppKit

/// 主聊天窗口的本地 UI 状态（用 ObservableObject 承载，规避 @State 宏对 Xcode 工具链的依赖）。
final class ChatViewModel: ObservableObject {
    @Published var selectedSession: String?
    @Published var composerText: String = ""
    @Published var searchText: String = ""
    @Published var showSettings = false
}

/// 主聊天窗口：会话侧边栏 + 消息流 + 输入区 + 审批卡片。
struct ChatView: View {
    @ObservedObject private var service = ChatService.shared
    @Environment(\.openWindow) private var openWindow
    @StateObject private var vm = ChatViewModel()

    var body: some View {
        HStack(spacing: 0) {
            iconRail
            Divider()
            middleColumn
            Divider()
            chatColumn
        }
        .frame(minWidth: 820, minHeight: 620)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $vm.showSettings) {
            SettingsView(service: service)
        }
        .onChange(of: service.session) { _, newID in
            if vm.selectedSession != newID { vm.selectedSession = newID }
        }
        .onReceive(NotificationCenter.default.publisher(for: .yunxiNewChat)) { _ in
            service.newChat()
        }
        .onReceive(NotificationCenter.default.publisher(for: .yunxiOpenCapabilities)) { _ in
            openWindow(id: "capabilities")
        }
    }

    // MARK: 侧边栏

    // MARK: 三栏结构

    /// 最左侧常驻图标栏（首页/能力/设置 + 状态点）。
    private var iconRail: some View {
        VStack(spacing: Theme.s3) {
            AvatarView(size: 30, fontSize: 13)
                .padding(.top, Theme.s4)
            Spacer()
            railButton("bubble.left.and.bubble.right.fill", active: true, help: "对话")
            railButton("square.grid.2x2", active: false, help: "能力") { openWindow(id: "capabilities") }
            railButton("gearshape", active: false, help: "设置") { vm.showSettings = true }
            Spacer()
            Circle()
                .fill(service.connected ? Color.green.opacity(0.9) : Color.gray.opacity(0.5))
                .frame(width: 8, height: 8)
                .padding(.bottom, Theme.s4)
                .help(service.status)
        }
        .frame(width: 58)
        .background(Theme.surfaceUnder)
        .safeAreaPadding(.top, 8)
    }

    private func railButton(_ systemName: String, active: Bool, help: String, action: (() -> Void)? = nil) -> some View {
        Button(action: { action?() }) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: active ? .semibold : .regular))
                .foregroundColor(active ? Color.yunxiAccent : Theme.textSecondary)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(active ? Color.yunxiAccent.opacity(0.15) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }

    /// 中间会话栏：新会话 + 思考模式 + 搜索 + 会话记录。
    private var middleColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.s2) {
                Picker("", selection: $service.effort) {
                    Text("自动").tag("auto")
                    Text("思考").tag("on")
                    Text("不思考").tag("off")
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .onChange(of: service.effort) { _, v in service.setEffort(v) }
                Spacer()
                Button(action: { service.newChat() }) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundColor(Theme.textSecondary)
                .help("新会话")
            }
            .padding(.horizontal, Theme.s3)
            .padding(.top, Theme.s3)
            .padding(.bottom, Theme.s2)
            .safeAreaPadding(.top, 8)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textTertiary)
                TextField("搜索", text: $vm.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
            }
            .padding(Theme.s2)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
            .padding(.horizontal, Theme.s3)
            .padding(.bottom, Theme.s2)

            List(selection: $vm.selectedSession) {
                Section {
                    ForEach(filteredSessions) { session in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.hasHistory ? (session.preview.isEmpty ? "（无预览）" : session.preview) : "旧会话")
                                .font(.system(size: 12))
                                .lineLimit(1)
                            Text(meta(for: session))
                                .font(.system(size: 9.5))
                                .foregroundColor(Theme.textSecondary)
                        }
                        .padding(.vertical, 4)
                        .tag(session.id)
                    }
                } header: {
                    Text("最近")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.textSecondary)
                }
            }
            .listStyle(.sidebar)
            .onChange(of: vm.selectedSession) { _, newID in
                guard let newID, newID != service.session else { return }
                service.openSession(newID)
            }
        }
        .frame(width: 330)
        .background(Theme.surface)
    }

    private var filteredSessions: [ChatSession] {
        let q = vm.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return service.sessions }
        return service.sessions.filter { $0.preview.localizedCaseInsensitiveContains(q) }
    }

    private func meta(for session: ChatSession) -> String {
        if session.hasHistory {
            return "\(session.turns) 轮"
        }
        let date = Date(timeIntervalSince1970: session.updatedAt / 1000)
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return "\(session.turns) 轮 · \(f.string(from: date))"
    }

    // MARK: 主列

    private var chatColumn: some View {
        VStack(spacing: 0) {
            messageList
            composerArea
        }
        .background(Theme.background)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(service.messages) { message in
                        MessageRowView(message: message)
                    }
                    if service.busy {
                        TypingIndicatorView()
                    }
                    Color.clear.frame(height: 1).id("bottomAnchor")
                }
                .frame(maxWidth: Theme.chatMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Theme.s4)
                .padding(.vertical, Theme.s3)
            }
            .onChange(of: service.messages) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("bottomAnchor", anchor: .bottom)
                }
            }
            .onChange(of: service.busy) { _, busy in
                if busy {
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo("bottomAnchor", anchor: .bottom)
                    }
                }
            }
        }
    }

    private var composerArea: some View {
        VStack(spacing: 6) {
            if let approval = service.pendingApproval {
                ApprovalCardView(approval: approval) { allow in
                    service.respondApproval(approval.id, allow: allow)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack(alignment: .bottom, spacing: Theme.s2) {
                ComposerView(
                    text: $vm.composerText,
                    placeholder: "说点什么…",
                    isEnabled: service.connected,
                    onSubmit: send
                )
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(canSend ? Color.yunxiAccent : Color.gray.opacity(0.35)))
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .padding(.bottom, 4)
            }
            .padding(.horizontal, Theme.s4)
            .padding(.vertical, Theme.s2)
            .glassPanel(cornerRadius: Theme.radiusComposer)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusComposer, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 1)
            )
            .elevationComposer()
            Text("仅本机 · Enter 发送、Shift+Enter 换行")
                .font(.system(size: 9.5))
                .foregroundColor(Theme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)
                .padding(.bottom, 6)
        }
        .padding(.horizontal, Theme.s4)
        .padding(.top, Theme.s2)
        .frame(maxWidth: Theme.chatMaxWidth)
        .frame(maxWidth: .infinity)
        .animation(.easeInOut(duration: 0.18), value: service.pendingApproval?.id)
    }

    private var canSend: Bool {
        service.connected && !service.busy && !vm.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        let text = vm.composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, service.connected, !service.busy else { return }
        vm.composerText = ""
        service.send(text)
    }
}

// MARK: - 头像

struct AvatarView: View {
    let size: CGFloat
    let fontSize: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(Color.yunxiAccent)
            Text("熙")
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 消息行

struct MessageRowView: View {
    let message: ChatMessage

    var body: some View {
        switch message.role {
        case .system:
            Text(message.text)
                .font(.system(size: Theme.fontCaption))
                .foregroundColor(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .textSelection(.enabled)
                .padding(.vertical, Theme.s1)
        case .user:
            HStack(alignment: .top) {
                Spacer(minLength: 70)
                MarkdownText(text: message.text, textColor: Theme.onAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.radiusBubble, style: .continuous)
                            .fill(Color.yunxiAccent)
                    )
            }
        case .assistant:
            HStack(alignment: .top, spacing: Theme.s2) {
                AvatarView(size: 26, fontSize: 11)
                MarkdownText(text: message.text, textColor: Theme.textPrimary)
                    .frame(maxWidth: 620, alignment: .leading)
                Spacer(minLength: 60)
            }
        }
    }
}

// MARK: - 打字指示

final class TypingModel: ObservableObject {
    @Published var active = false
}

struct TypingIndicatorView: View {
    @StateObject private var model = TypingModel()

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Color.yunxiAccent)
                    .frame(width: 6, height: 6)
                    .opacity(model.active ? 0.3 : 1)
                    .animation(
                        .easeInOut(duration: 0.6).repeatForever().delay(Double(i) * 0.18),
                        value: model.active
                    )
            }
            Text("云熙正在想…")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .padding(.leading, 48)
        .padding(.vertical, 8)
        .onAppear { model.active = true }
    }
}

// MARK: - 审批卡片

struct ApprovalCardView: View {
    let approval: PendingApproval
    let onRespond: (Bool) -> Void

    private var detail: String {
        var d = approval.reason
        if let specifier = approval.specifier, !specifier.isEmpty {
            d += " · 对象：\(specifier)"
        }
        return d
    }

    private var bodyText: String {
        let body = approval.preview ?? approval.arguments
        return body.isEmpty ? "（无预览）" : body
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("需要你确认 · \(approval.tool)（\(approval.capability)）")
                .font(.system(size: 12, weight: .semibold))
            Text(detail)
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
                .lineLimit(1)
            Text(bodyText)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(.secondary)
                .lineLimit(6)
            HStack {
                Spacer()
                Button("拒绝") { onRespond(false) }
                    .controlSize(.small)
                Button("允许") { onRespond(true) }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.yunxiAccent)
            }
        }
        .padding(12)
        .glassPanel(cornerRadius: Theme.radiusLg)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 1)
        )
        .elevationCard()
    }
}

// MARK: - 设置

struct SettingsView: View {
    @ObservedObject var service: ChatService

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s4) {
            Text("设置").font(.system(size: 20, weight: .semibold))
            if let c = service.capabilities {
                VStack(alignment: .leading, spacing: Theme.s2) {
                    row("人格 persona.md", ByteCountFormatter.string(fromByteCount: Int64(c.identity.personaBytes), countStyle: .file))
                    row("使用者画像 profile.md", ByteCountFormatter.string(fromByteCount: Int64(c.identity.profileBytes), countStyle: .file))
                    row("数据目录", c.home)
                    row("模型", c.bot.model)
                    row("平台", c.platform)
                    row("值守进程", c.system.daemon.alive ? "运行中" : "未运行")
                }
                .font(.system(size: 12))
            } else {
                Text("正在读取…").font(.system(size: 12)).foregroundColor(Theme.textSecondary)
            }
            Text("人格与画像通过对话中的 identity_update 修改，先展示、逐次确认。")
                .font(.system(size: 11))
                .foregroundColor(Theme.textTertiary)
            Spacer()
        }
        .padding(Theme.s6)
        .frame(width: 460, height: 380)
        .background(Theme.background)
        .preferredColorScheme(.dark)
        .onAppear { service.requestCapabilities() }
    }

    private func row(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: Theme.s2) {
            Text(key).foregroundColor(Theme.textSecondary).frame(width: 140, alignment: .leading)
            Text(value).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
