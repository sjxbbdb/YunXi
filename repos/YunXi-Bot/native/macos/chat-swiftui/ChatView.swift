import SwiftUI
import AppKit

/// 主聊天窗口的本地 UI 状态（用 ObservableObject 承载，规避 @State 宏对 Xcode 工具链的依赖）。
final class ChatViewModel: ObservableObject {
    @Published var selectedSession: String?
    @Published var composerText: String = ""
    @Published var searchText: String = ""
    @Published var showSettings = false
    @Published var sidebarExpanded = true
}

/// 云熙主窗口 —— 「月下水面 / Liquid Glass」。
///
/// 三层：内容层（水光 + 消息）、功能层（玻璃侧栏、顶部胶囊、composer）、浮层（审批）。
/// 消息本身不铺液态玻璃；玻璃只属于浮在内容上的功能面。
struct ChatView: View {
    @ObservedObject private var service = ChatService.shared
    @Environment(\.openWindow) private var openWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var vm = ChatViewModel()
    @Namespace private var effortNamespace
    @Namespace private var sessionNamespace

    private let effortOptions: [(value: String, label: String)] = [
        ("auto", "自动"), ("on", "思考"), ("off", "不思考"),
    ]
    private let quickPrompts: [(text: String, icon: String)] = [
        ("陪我聊会儿", "bubble.left.and.bubble.right"),
        ("今天有点累", "moon.zzz"),
        ("哄我睡觉", "bed.double"),
    ]

    var body: some View {
        ZStack {
            LiquidBackdrop()

            HStack(spacing: 0) {
                sidebar
                    .padding(.leading, 14)
                    .padding(.vertical, 14)
                chatPane
                    .padding(.leading, 4)
                    .padding(.trailing, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 900, minHeight: 640)
        .background(Theme.background)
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
        .task {
            if service.connected { service.requestCapabilities() }
        }
    }

    // MARK: - 侧栏外框

    private var sidebar: some View {
        Group {
            if vm.sidebarExpanded { expandedSidebar } else { collapsedSidebar }
        }
        .frame(width: vm.sidebarExpanded ? Theme.sidebarExpanded : Theme.sidebarCollapsed)
        .frame(maxHeight: .infinity, alignment: .top)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: sidebarCorner, style: .continuous))
        .liquidGlassEdge(cornerRadius: sidebarCorner)
        .shadow(color: .black.opacity(0.28), radius: 28, x: 0, y: 14)
    }

    private var sidebarCorner: CGFloat {
        vm.sidebarExpanded ? Theme.radiusSidebar : 32
    }

    // MARK: - 展开侧栏

    private var expandedSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            brandHeader
                .padding(.top, 12)

            searchField
                .padding(.top, 12)
                .padding(.horizontal, 12)

            HStack(spacing: 6) {
                Text("最近会话")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                iconButton("square.and.pencil", help: "新会话") { newChat() }
            }
            .padding(.top, 16)
            .padding(.horizontal, 20)
            .padding(.bottom, 4)

            sessionList

            Spacer(minLength: 6)

            sidebarFooter
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var brandHeader: some View {
        HStack(spacing: 9) {
            BrandMarkView(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("云熙")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 5, height: 5)
                        .shadow(color: statusColor.opacity(0.8), radius: 4)
                    Text(statusLine)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            iconButton("sidebar.left", help: "收起侧栏") {
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86)) {
                    vm.sidebarExpanded = false
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            TextField("", text: $vm.searchText, prompt: Text("搜索会话").foregroundColor(Theme.textSecondary))
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.accent)
            if !vm.searchText.isEmpty {
                Button {
                    vm.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                }
                .buttonStyle(.plain)
                .help("清空搜索")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.white.opacity(0.085))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 1)
        )
    }

    private var sessionList: some View {
        ScrollView {
            LazyVStack(spacing: 3) {
                if filteredSessions.isEmpty {
                    Text(vm.searchText.isEmpty ? "还没有会话" : "没有找到会话")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 26)
                } else {
                    ForEach(filteredSessions) { session in
                        sessionRow(session)
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 2)
            .padding(.bottom, 10)
        }
        .scrollIndicators(.never)
    }

    private func sessionRow(_ session: ChatSession) -> some View {
        let selected = (vm.selectedSession ?? service.session) == session.id
        return Button {
            guard !service.busy, session.id != service.session else { return }
            if reduceMotion {
                vm.selectedSession = session.id
            } else {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    vm.selectedSession = session.id
                }
            }
            service.openSession(session.id)
        } label: {
            HStack(alignment: .center, spacing: 9) {
                Circle()
                    .fill(selected ? Theme.accent : Color.white.opacity(0.28))
                    .frame(width: 5, height: 5)
                    .shadow(color: Theme.accent.opacity(selected ? 0.9 : 0), radius: 5)
                VStack(alignment: .leading, spacing: 3) {
                    Text(sessionTitle(session))
                        .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        .foregroundStyle(Theme.textPrimary.opacity(selected ? 1 : 0.88))
                        .lineLimit(1)
                    Text(meta(for: session))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.accent.opacity(0.24), Theme.accent.opacity(0.075)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 17, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.33), Color.white.opacity(0.05)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.7
                                )
                        )
                        .matchedGeometryEffect(id: "sessionSelection", in: sessionNamespace)
                        .shadow(color: Theme.accent.opacity(0.16), radius: 9, x: 0, y: 4)
                }
            }
        }
        .buttonStyle(.plain)
        .help(sessionTitle(session))
    }

    private var sidebarFooter: some View {
        VStack(spacing: 10) {
            Rectangle()
                .fill(Color.white.opacity(0.09))
                .frame(height: 0.7)
                .padding(.horizontal, 14)
            HStack(spacing: 4) {
                iconButton("square.grid.2x2", help: "云熙的能力") {
                    openWindow(id: "capabilities")
                }
                iconButton("gearshape", help: "设置") { vm.showSettings = true }
                Spacer(minLength: 4)
                Text("Qwen4 · 512K")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .help("本机 Qwen4-35B-A3B 无审查 AD-4bit · 512K")
            }
            .padding(.horizontal, 14)
        }
        .padding(.bottom, 14)
    }

    // MARK: - 收起侧栏

    private var collapsedSidebar: some View {
        VStack(spacing: 10) {
            BrandMarkView(size: 34)
                .padding(.top, 12)
            iconButton("square.and.pencil", help: "新会话") { newChat() }
            iconButton("square.grid.2x2", help: "云熙的能力") { openWindow(id: "capabilities") }
            Spacer()
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)
                .shadow(color: statusColor.opacity(0.8), radius: 4)
                .help(statusLine)
            iconButton("sidebar.right", help: "展开侧栏") {
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86)) {
                    vm.sidebarExpanded = true
                }
            }
            iconButton("gearshape", help: "设置") { vm.showSettings = true }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 14)
    }

    // MARK: - 会话数据 / 文案

    private var filteredSessions: [ChatSession] {
        let q = vm.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return service.sessions }
        return service.sessions.filter { $0.preview.localizedCaseInsensitiveContains(q) }
    }

    private func sessionTitle(_ session: ChatSession) -> String {
        guard session.hasHistory else { return "旧会话" }
        return session.preview.isEmpty ? "（无预览）" : session.preview
    }

    private func meta(for session: ChatSession) -> String {
        guard session.updatedAt > 0 else { return "\(session.turns) 轮" }
        let date = Date(timeIntervalSince1970: session.updatedAt / 1000)
        let f = DateFormatter()
        f.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "M月d日"
        return "\(session.turns) 轮 · \(f.string(from: date))"
    }

    private var statusLine: String {
        if service.busy { return "正在回复…" }
        if service.connected { return "在线 · 本机" }
        return service.status
    }

    private var statusColor: Color {
        service.connected ? Color(hex: 0x8FECCB) : Color(hex: 0xF2B58E)
    }

    // MARK: - 主聊天区

    private var chatPane: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                messageList
                headerPill
                    .padding(.top, 10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            composerArea
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    Color.clear.frame(height: 48)
                    if showEmptyState {
                        emptyState
                    } else {
                        ForEach(service.messages) { message in
                            MessageRowView(message: message)
                        }
                        if service.busy {
                            TypingIndicatorView()
                        }
                    }
                    Color.clear.frame(height: 1).id("bottomAnchor")
                }
                .frame(maxWidth: Theme.chatMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 26)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.never)
            // 滚动边缘淡出：正文滑到顶部胶囊/交通灯后面时不硬切。
            .overlay(alignment: .top) {
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0x031114).opacity(0.96), location: 0.0),
                        .init(color: Color(hex: 0x031114).opacity(0.78), location: 0.52),
                        .init(color: Color(hex: 0x031114).opacity(0.0), location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 92)
                .allowsHitTesting(false)
            }
            .onChange(of: service.messages) { _, _ in
                withAnimation(.easeOut(duration: 0.16)) {
                    proxy.scrollTo("bottomAnchor", anchor: .bottom)
                }
            }
            .onChange(of: service.busy) { _, busy in
                if busy {
                    withAnimation(.easeOut(duration: 0.16)) {
                        proxy.scrollTo("bottomAnchor", anchor: .bottom)
                    }
                }
            }
        }
    }

    private var showEmptyState: Bool {
        !service.busy && service.messages.allSatisfy { $0.role == .system }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.20))
                    .frame(width: 88, height: 88)
                    .blur(radius: 20)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Theme.accentSoft, Theme.accentDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.36), lineWidth: 0.8))
                    .shadow(color: Theme.accent.opacity(0.42), radius: 16, x: 0, y: 5)
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.95))
            }
            Text(service.connected ? "云熙在。" : "正在唤醒云熙…")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(service.connected ? "随便说点什么，今晚从这里开始。" : service.status)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 112)
        .padding(.bottom, 40)
    }

    // MARK: - 顶部玻璃胶囊（云熙 / 思考档位）

    private var headerPill: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Theme.accentSoft, Theme.accent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 8, height: 8)
                .shadow(color: Theme.accent.opacity(0.9), radius: 6)
            Text("云熙")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Capsule()
                .fill(Color.white.opacity(0.17))
                .frame(width: 1, height: 15)
                .padding(.horizontal, 1)
            HStack(spacing: 2) {
                ForEach(effortOptions, id: \.value) { option in
                    let selected = service.effort == option.value
                    Button {
                        guard !selected else { return }
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                            service.setEffort(option.value)
                        }
                    } label: {
                        Text(option.label)
                            .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? Theme.onAccent : Theme.textSecondary)
                            .padding(.horizontal, 11)
                            .frame(height: 25)
                            .background {
                                if selected {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Theme.accentSoft, Theme.accent],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .matchedGeometryEffect(id: "effortPill", in: effortNamespace)
                                        .shadow(color: Theme.accent.opacity(0.32), radius: 8, x: 0, y: 2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(option.value == "auto" ? "由云熙自行决定是否思考" : (option.value == "on" ? "显示思考" : "不思考，直接回答"))
                }
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 5)
        .padding(.vertical, 5)
        .glassEffect(.regular, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.36), Color.white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
        )
        .shadow(color: .black.opacity(0.22), radius: 18, x: 0, y: 8)
        .animation(.spring(response: 0.30, dampingFraction: 0.84), value: service.effort)
    }

    // MARK: - Composer

    private var composerArea: some View {
        VStack(spacing: 10) {
            if let approval = service.pendingApproval {
                ApprovalCardView(approval: approval) { allow in
                    service.respondApproval(approval.id, allow: allow)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            composerBox
            HStack(spacing: 5) {
                kbd("Enter")
                Text("发送 ·")
                kbd("Shift + Enter")
                Text("换行 · 仅本机")
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Theme.textSecondary)
            .padding(.bottom, 2)
        }
        .padding(.horizontal, 26)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .frame(maxWidth: Theme.chatMaxWidth + 52)
        .frame(maxWidth: .infinity)
        .animation(.easeInOut(duration: 0.2), value: service.pendingApproval?.id)
    }

    private var composerBox: some View {
        VStack(alignment: .leading, spacing: 20) {
            ComposerView(
                text: $vm.composerText,
                placeholder: "和云熙说点什么…",
                isEnabled: service.connected,
                onSubmit: send
            )
            composerToolbar
        }
        .padding(.leading, 24)
        .padding(.top, 22)
        .padding(.trailing, 18)
        .padding(.bottom, 16)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusComposer, style: .continuous)
                .fill(Color(hex: 0x202024).opacity(0.62))
        )
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: Theme.radiusComposer, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusComposer, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.16), location: 0.0),
                            .init(color: Theme.border, location: 0.14),
                            .init(color: Theme.border, location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.50), radius: 35, x: 0, y: 24)
    }

    private var composerToolbar: some View {
        HStack(spacing: 8) {
            modelChip
            if vm.composerText.isEmpty && !service.busy && service.connected {
                ForEach(quickPrompts, id: \.text) { prompt in
                    quickPromptChip(prompt)
                }
            }
            Spacer(minLength: 4)
            attachButton
            sendButton
        }
    }

    private var modelChip: some View {
        HStack(spacing: 7) {
            Image(systemName: "cpu")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.accent)
            Text("Qwen4 · 512K")
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .foregroundStyle(Color(hex: 0xA3A3AA))
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.055), lineWidth: 0.6)
        )
        .help("本机 Qwen4-35B-A3B 无审查 AD-4bit · 512K")
    }

    private func quickPromptChip(_ prompt: (text: String, icon: String)) -> some View {
        Button {
            quickSend(prompt.text)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: prompt.icon)
                    .font(.system(size: 11, weight: .medium))
                Text(prompt.text)
                    .font(.system(size: 12.5, weight: .medium))
            }
            .foregroundStyle(Color(hex: 0x9D9DA4))
            .padding(.leading, 9)
            .padding(.trailing, 11)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.085), Color.white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.06), lineWidth: 0.6)
            )
        }
        .buttonStyle(.plain)
        .disabled(service.busy || !service.connected)
        .help(prompt.text)
    }

    private var attachButton: some View {
        Image(systemName: "paperclip")
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Color(hex: 0xA6A6AD).opacity(0.55))
            .frame(width: 34, height: 34)
            .help("附件：下一版接入")
            .accessibilityHidden(true)
    }

    private var sendButton: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !canSend || reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let pulse = (canSend && !reduceMotion) ? (0.5 + 0.5 * sin(t * 2 * Double.pi / 2.4)) : 0
            let glow = CGFloat(pulse)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(canSend ? Theme.onAccent : Color.white.opacity(0.32))
                    .frame(width: 38, height: 38)
                    .background {
                        if canSend {
                            Circle().fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xFCC8A6), Color(hex: 0xF49D70), Color(hex: 0xE07A45)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        } else {
                            Circle().fill(Color.white.opacity(0.085))
                        }
                    }
                    .overlay(
                        Circle().strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(canSend ? 0.55 : 0.06), Color.white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.8
                        )
                    )
                    .shadow(
                        color: Color(red: 224 / 255, green: 122 / 255, blue: 69 / 255)
                            .opacity(canSend ? 0.42 + 0.12 * pulse : 0),
                        radius: 16 + 10 * glow,
                        x: 0,
                        y: 4
                    )
                    .scaleEffect(canSend ? 1 : 0.96)
                    .animation(.easeOut(duration: 0.18), value: canSend)
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .help("发送")
            .accessibilityLabel("发送")
        }
    }

    private func kbd(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(Color(hex: 0xE2E2E7))
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color(hex: 0x141418).opacity(0.70))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
            )
    }

    private var canSend: Bool {
        service.connected && !service.busy
            && !vm.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        let text = vm.composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, service.connected, !service.busy else { return }
        vm.composerText = ""
        service.send(text)
    }

    private func quickSend(_ prompt: String) {
        guard service.connected, !service.busy else { return }
        vm.composerText = prompt
        send()
    }

    private func newChat() {
        guard service.connected, !service.busy else { return }
        service.newChat()
    }

    // MARK: - 小按钮

    private func iconButton(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white.opacity(0.065)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.055), lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

// MARK: - 品牌标记

/// 侧栏品牌 mark：来自 Liquid Glass Expandable Sidebar 的 `gn-sidebar-mark`
/// （34×34，圆角 11，选中色底 + 内高光）。
struct BrandMarkView: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.accentSoft, Theme.accentDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text("熙")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(Theme.onAccent)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                .strokeBorder(Color.white.opacity(0.38), lineWidth: 0.7)
        )
        .shadow(color: Theme.accentDeep.opacity(0.35), radius: size * 0.3, x: 0, y: 2)
    }
}

// MARK: - 头像

struct AvatarView: View {
    let size: CGFloat
    let fontSize: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Theme.accentSoft, Theme.accent],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text("熙")
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Color.white.opacity(0.36), lineWidth: 0.7))
        .shadow(color: Theme.accent.opacity(0.34), radius: size * 0.32, x: 0, y: 2)
    }
}

// MARK: - 消息行

final class MessageRowModel: ObservableObject {
    @Published var hovering = false
    @Published var copied = false
}

struct MessageRowView: View {
    let message: ChatMessage
    @StateObject private var state = MessageRowModel()

    var body: some View {
        switch message.role {
        case .system:
            systemRow
        case .user:
            userRow
        case .assistant:
            assistantRow
        }
    }

    private var systemRow: some View {
        Text(message.text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Theme.textSecondary)
            .textSelection(.enabled)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.black.opacity(0.18)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 0.5))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 2)
    }

    private var userRow: some View {
        HStack(alignment: .top, spacing: 0) {
            Spacer(minLength: 76)
            MarkdownText(text: message.text, textColor: Theme.onAccent)
                .font(.system(size: 15, weight: .regular))
                .padding(.horizontal, 15)
                .padding(.vertical, 10)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 22,
                        bottomLeadingRadius: 22,
                        bottomTrailingRadius: 8,
                        topTrailingRadius: 22,
                        style: .continuous
                    )
                    .fill(
                        LinearGradient(
                            colors: [Theme.accentSoft, Theme.accent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 22,
                        bottomLeadingRadius: 22,
                        bottomTrailingRadius: 8,
                        topTrailingRadius: 22,
                        style: .continuous
                    )
                    .strokeBorder(Color.white.opacity(0.32), lineWidth: 0.7)
                )
                .shadow(color: .black.opacity(0.15), radius: 12, x: 0, y: 6)
        }
    }

    private var assistantRow: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(size: 26, fontSize: 11)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 6) {
                MarkdownText(text: message.text, textColor: Theme.textPrimary)
                    .font(.system(size: 15, weight: .regular))
                    .lineSpacing(4)
                    .shadow(color: .black.opacity(0.58), radius: 8, x: 0, y: 1)
                    .frame(maxWidth: 620, alignment: .leading)
                if state.hovering {
                    Button {
                        copyText()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: state.copied ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 10, weight: .medium))
                            Text(state.copied ? "已复制" : "复制")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(Theme.textTertiary)
                        .padding(.horizontal, 6)
                        .frame(height: 22)
                        .background(Capsule().fill(Color.white.opacity(0.055)))
                    }
                    .buttonStyle(.plain)
                    .help("复制这条回复")
                    .transition(.opacity)
                }
            }
            Spacer(minLength: 50)
        }
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.15)) { state.hovering = inside }
        }
    }

    private func copyText() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(message.text, forType: .string)
        state.copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            state.copied = false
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
        HStack(alignment: .center, spacing: 12) {
            AvatarView(size: 26, fontSize: 11)
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 6, height: 6)
                        .scaleEffect(model.active ? 1.0 : 0.68)
                        .opacity(model.active ? 1.0 : 0.32)
                        .animation(
                            .easeInOut(duration: 0.62)
                                .repeatForever(autoreverses: true)
                                .delay(Double(i) * 0.17),
                            value: model.active
                        )
                }
                Text("云熙正在想…")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.leading, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                Text("需要你确认 · \(approval.tool)")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(approval.capability)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2)
            Text(bodyText)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(5)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.black.opacity(0.22)))
            HStack(spacing: 8) {
                Spacer()
                Button("拒绝") { onRespond(false) }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Capsule().fill(Color.white.opacity(0.09)))
                Button("允许") { onRespond(true) }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 14)
                    .frame(height: 28)
                    .background(Capsule().fill(Theme.accent))
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .liquidGlassEdge(cornerRadius: 20)
        .shadow(color: .black.opacity(0.26), radius: 20, x: 0, y: 10)
    }
}

// MARK: - 设置

struct SettingsView: View {
    @ObservedObject var service: ChatService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("设置")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Button("完成") { dismiss() }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(Capsule().fill(Theme.accent))
                }
                if let c = service.capabilities {
                    VStack(alignment: .leading, spacing: 12) {
                        row("人格 persona.md", ByteCountFormatter.string(fromByteCount: Int64(c.identity.personaBytes), countStyle: .file))
                        row("使用者画像 profile.md", ByteCountFormatter.string(fromByteCount: Int64(c.identity.profileBytes), countStyle: .file))
                        row("数据目录", c.home)
                        row("模型", c.bot.model)
                        row("平台", c.platform)
                        row("值守进程", c.system.daemon.alive ? "运行中" : "未运行")
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.white.opacity(0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.7)
                    )
                } else {
                    Text("正在读取…")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
                Text("人格与画像通过对话中的 identity_update 修改，先展示、逐次确认。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
            }
            .padding(26)
        }
        .frame(width: 480, height: 400)
        .preferredColorScheme(.dark)
        .onAppear { service.requestCapabilities() }
    }

    private func row(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(key)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 132, alignment: .leading)
            Text(value)
                .foregroundStyle(Theme.textPrimary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12))
    }
}
