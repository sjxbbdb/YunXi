import SwiftUI
import AppKit

final class CapabilityViewModel: ObservableObject {
    @Published var selected = 0
}

/// “云熙的能力”窗口：把 chat-server 的能力快照按类别摊开。
/// 只读展示，不提供绕过审批的开关，操作仍走对话与审批链路。
struct CapabilityView: View {
    @ObservedObject private var service = ChatService.shared
    @StateObject private var vm = CapabilityViewModel()

    private static let capabilityOrder = ["只读", "写入", "执行", "网络", "不可逆", "未知"]
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    var body: some View {
        VStack(spacing: 0) {
            header
            Picker("", selection: $vm.selected) {
                Text("概览").tag(0)
                Text(toolsLabel).tag(1)
                Text(memoryLabel).tag(2)
                Text(tasksLabel).tag(3)
                Text("台账").tag(4)
                Text("系统").tag(5)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            ScrollView {
                content
                    .padding(16)
            }
        }
        .frame(minWidth: 720, minHeight: 540)
        .background(Theme.background)
        .preferredColorScheme(.dark)
        .onAppear { service.requestCapabilities() }
    }

    // MARK: 头部

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("云熙的能力").font(.system(size: 20, weight: .semibold))
                if let c = service.capabilities {
                    Text("v\(c.version) · \(c.home)")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else {
                    Text("正在读取后端能力…")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            Button("刷新") { service.requestCapabilities() }
                .controlSize(.small)
            Button("打开数据目录") {
                if let home = service.capabilities?.home {
                    NSWorkspace.shared.open(URL(fileURLWithPath: home))
                }
            }
            .controlSize(.small)
        }
        .padding(16)
    }

    private var toolsLabel: String { "工具 \(service.capabilities?.tools.total ?? 0)" }
    private var memoryLabel: String { "记忆 \(service.capabilities?.memory.total ?? 0)" }
    private var tasksLabel: String {
        let c = service.capabilities?.tasks
        return "任务 \((c?.jobs.count ?? 0) + (c?.doTasks.count ?? 0))"
    }

    // MARK: 内容

    @ViewBuilder
    private var content: some View {
        if let c = service.capabilities {
            switch vm.selected {
            case 0: overview(c)
            case 1: tools(c)
            case 2: memory(c)
            case 3: tasks(c)
            case 4: ledger(c)
            default: system(c)
            }
        } else {
            hint("正在读取后端能力…")
        }
    }

    // MARK: 概览

    private func overview(_ c: Capabilities) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            hint("陪伴型常驻 Agent · 对话、记忆、任务、工具审批共用同一条台账与权限链。")

            card {
                HStack(alignment: .top, spacing: 24) {
                    metric("\(c.tools.total)", "工具")
                    metric("\(c.memory.total)", "记忆")
                    metric("\(c.tasks.jobs.count)", "定时任务")
                    metric("\(c.tasks.doTasks.count)", "目标任务")
                    metric("\(c.ledger.events)", "台账事件")
                    metric("\(c.memory.knowledgeDocuments)", "知识文档")
                }
            }

            section("运行状态")
            let effort = ["auto": "自动", "on": "始终开", "off": "关"][c.bot.effort] ?? c.bot.effort
            card {
                row("模型", c.bot.model)
                row("思考", effort)
                row("当前会话", "\(c.bot.session) · \(c.bot.turns) 轮")
                row("会话总数", "\(c.bot.sessionCount)")
                row("最近会话", c.bot.latestSession.map { "\($0) · \(c.bot.latestTurns ?? 0) 轮" } ?? "（无）")
            }

            section("身份资料")
            card {
                row("人格 persona.md", ByteCountFormatter.string(fromByteCount: Int64(c.identity.personaBytes), countStyle: .file))
                row("使用者画像 profile.md", ByteCountFormatter.string(fromByteCount: Int64(c.identity.profileBytes), countStyle: .file))
                hint("身份修改只通过 identity_read / identity_update，先展示、逐次确认，再备份保存。")
            }

            section("能力链路")
            card {
                row("对话", "在线 · \(c.bot.model)")
                row("目标任务", "\(c.tasks.doTasks.count) 个（do）")
                row("定时作业", "\(c.tasks.jobs.count) 个（add）")
                row("主动陪伴", c.system.daemon.alive ? "值守运行中" : "值守未运行")
                row("邮件巡览", c.system.mailConfigured ? "已配置" : "未配置")
            }

            section("能力分组")
            let caps = c.tools.byCapability.map { "\($0.label) \($0.count)" }.joined(separator: " · ")
            card {
                hint(caps)
                hint("只读默认放行；写入、执行、网络默认询问；不可逆永远人工，且“总是允许”无效。")
            }
        }
    }

    // MARK: 工具

    private func tools(_ c: Capabilities) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            hint("共 \(c.tools.total) 个工具（含 MCP \(c.tools.mcpCount) 个）。默认免问只适用于只读；具体执行仍受规则与审批约束。")
            if !c.tools.mcpProblems.isEmpty {
                card {
                    hint("MCP 问题：\n" + c.tools.mcpProblems.joined(separator: "\n"))
                }
            }

            let groups = Dictionary(grouping: c.tools.items, by: \.capability)
            let orderedLabels = Self.capabilityOrder + groups.keys.filter { !Self.capabilityOrder.contains($0) }.sorted()
            ForEach(orderedLabels, id: \.self) { label in
                if let items = groups[label], !items.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        section("\(label) · \(items.count)")
                        ForEach(items.sorted(by: { $0.name < $1.name })) { tool in
                            toolRow(tool)
                        }
                    }
                }
            }
        }
    }

    private func toolRow(_ tool: ToolItem) -> some View {
        let color: Color
        switch tool.capability {
        case "只读": color = .green
        case "写入": color = .orange
        case "执行": color = .red
        case "网络": color = .blue
        case "不可逆": color = .purple
        default: color = .gray
        }
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(tool.name).font(.system(size: 11, design: .monospaced))
                badge(tool.capability, color: color)
                badge(tool.approval == "auto" ? "免问" : "默认询问", color: tool.approval == "auto" ? .green : .orange)
                if tool.privateIo { badge("私有参数", color: .gray) }
            }
            hint(tool.description)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
    }

    // MARK: 记忆

    private func memory(_ c: Capabilities) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            let kinds = c.memory.byKind.map { "\($0.label) \($0.count)" }.joined(separator: " · ")
            hint("长期记忆 \(c.memory.total) 条" + (kinds.isEmpty ? "" : "：\(kinds)") + "。记忆由台账投影，可忘但有记录；画像候选需人工接受。")
            card {
                row("待确认候选", "\(c.memory.pendingTotal)")
                row("待跟进事项", "\(c.memory.followups)")
                row("知识文档", "\(c.memory.knowledgeDocuments)")
            }

            if !c.memory.pending.isEmpty {
                section("待确认的记忆候选")
                ForEach(c.memory.pending) { item in
                    card {
                        badge(item.kind, color: .orange)
                        paragraph(item.text)
                        hint("来源 #\(item.sourceSeq)：「\(item.quote)」")
                        hint("在终端用 yunxi-bot memory --accept \(item.id) 确认，或 --reject \(item.id) 拒绝。")
                    }
                }
            }

            if c.memory.recent.isEmpty {
                card {
                    hint("还没有已确认的长期记忆。可用 yunxi-bot remember 或在对话中让她记住。")
                }
            } else {
                section("最近记忆")
                ForEach(c.memory.recent) { item in
                    card {
                        HStack(spacing: 6) {
                            badge(item.kind, color: .teal)
                            hint("权重 \(item.weight) · \(Self.dateFormatter.string(from: Date(timeIntervalSince1970: item.createdAt / 1000)))")
                        }
                        paragraph(item.text)
                    }
                }
            }
        }
    }

    // MARK: 任务

    private func tasks(_ c: Capabilities) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            hint("定时作业直接执行 argv，不经过生成模型；目标任务（do）由模型拆解、逐步执行，均写入台账。")

            section("定时作业 · \(c.tasks.jobs.count)")
            if c.tasks.jobs.isEmpty {
                card {
                    hint("还没有定时作业。终端 yunxi-bot add <名称> --every 3600 -- <命令> 可以创建。")
                }
            } else {
                ForEach(c.tasks.jobs) { job in
                    card {
                        HStack(spacing: 6) {
                            Text(job.name).font(.system(size: 12, weight: .semibold, design: .monospaced))
                            badge(job.state, color: job.state.contains("失败") || job.state.contains("停用") ? .red : .green)
                        }
                        hint("\(job.trigger) · \(job.irreversible ? "不可逆（逐次批准）" : "常规")")
                        hint(job.command, mono: true)
                        if let err = job.lastError {
                            hint("上次错误：\(err)")
                        }
                    }
                }
            }

            section("目标任务 · \(c.tasks.doTasks.count)")
            if c.tasks.doTasks.isEmpty {
                card {
                    hint("还没有用 do 提交过任务。")
                }
            } else {
                ForEach(c.tasks.doTasks) { task in
                    card {
                        HStack(spacing: 6) {
                            Text(task.goal).font(.system(size: 12)).lineLimit(2)
                            badge(task.state, color: .blue)
                        }
                        hint("\(task.id) · 步骤 \(task.done)/\(task.steps) 完成 · 失败 \(task.failed) · 跳过 \(task.skipped)")
                    }
                }
            }
        }
    }

    // MARK: 台账

    private func ledger(_ c: Capabilities) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            let rate = c.cost.cacheHitRate.map { String(format: "%.1f%%", $0 * 100) } ?? "未知"
            hint("台账只追加、可重建状态；以下是从 \(c.ledger.events) 条事件实时投影。")
            card {
                row("模型调用", "\(c.cost.calls) 次（思考 \(c.cost.thinkingCalls)）")
                row("Token", "入 \(Self.grouped(c.cost.promptTokens)) / 出 \(Self.grouped(c.cost.completionTokens))")
                row("缓存命中", "\(rate) · 命中 \(Self.grouped(c.cost.cacheHitTokens))")
                row("累计花费", String(format: "¥%.4f（缓存省 ¥%.4f）", c.cost.total, c.cost.saved))
                row("台账体积", ByteCountFormatter.string(fromByteCount: Int64(c.ledger.bytes), countStyle: .file))
            }

            section("事件类型 Top 12")
            card {
                ForEach(c.ledger.topKinds) { item in
                    kvRow(item.kind, "\(item.count)")
                }
            }

            section("最近事件")
            card {
                ForEach(c.ledger.recent) { event in
                    kvRow("#\(event.seq) \(event.kind)", Self.dateFormatter.string(from: Date(timeIntervalSince1970: event.at / 1000)))
                }
            }
            hint("完整台账：\(c.system.ledgerPath)")
        }
    }

    // MARK: 系统

    private func system(_ c: Capabilities) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            section("常驻与自启")
            let daemonState = c.system.daemon.alive ? "运行中" : (c.system.daemon.lockPresent ? "锁存在，进程未运行" : "未运行")
            card {
                row("值守进程", daemonState + (c.system.daemon.pid.map { " · pid \($0)" } ?? ""))
                row("登录自启", c.system.autostart.registered ? "已注册" : "未注册")
                if let path = c.system.autostart.path {
                    hint(path, mono: true)
                }
            }

            section("本地服务")
            card {
                ForEach(c.system.services) { service in
                    kvRow("\(service.listening ? "●" : "○") \(service.name) : \(service.port)", service.listening ? "已监听" : "未启动（按需）")
                }
            }

            section("运行环境")
            card {
                row("平台", c.platform)
                row("数据目录", c.home)
                row("邮件巡检", c.system.mailConfigured ? "已配置" : "未配置")
                row("可回显会话", "\(c.system.chatUiSessions)")
                row("本地模型", c.system.models.isEmpty ? "（无）" : c.system.models.joined(separator: " · "))
            }

            section("打开")
            HStack(spacing: 8) {
                Button("数据目录") { NSWorkspace.shared.open(URL(fileURLWithPath: c.home)) }
                Button("人格文件") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: c.home + "/persona.md")]) }
                Button("画像文件") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: c.home + "/profile.md")]) }
                Button("台账") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: c.system.ledgerPath)]) }
            }
            .controlSize(.small)
            hint("面板只读：修改人格/画像走 identity_update，执行动作走对话审批；不会从这里绕过权限。")
        }
    }

    // MARK: - 组件

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassPanel(cornerRadius: Theme.radiusMd)
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusMd, style: .continuous).strokeBorder(Theme.border, lineWidth: 1))
    }

    private func section(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
            .padding(.top, 4)
    }

    private func hint(_ text: String, mono: Bool = false) -> some View {
        Text(text)
            .font(mono ? .system(size: 10, design: .monospaced) : .system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(key)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(width: 96, alignment: .leading)
            Text(value)
                .font(.system(size: 11))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func kvRow(_ key: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(key)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 10.5))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))
        }
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.system(size: 20, weight: .semibold))
            Text(label).font(.system(size: 10)).foregroundColor(.secondary)
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.12)))
    }

    private static func grouped(_ number: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}
