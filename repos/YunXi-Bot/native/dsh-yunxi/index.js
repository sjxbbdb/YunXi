// 云熙主模式 · Host half
//
// 负责：
//   - 给 DSH Client 的云熙 main 页提供同源桥接（/yunxi-bridge/*）
//   - 启动 / 回收现有的 YunXi-Bot chat-server（本地 Qwen4 陪伴对话）
//   - 维护一份 UI 可直接渲染的 state 快照（messages / status / busy / route）
//
// Worker（DSH Agent Teams / CUA）的派工将在下一阶段接进这个 Host。

import { spawn } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"

export const inject = ["webServer", "agents", "subagents"]

const BRIDGE = "/yunxi-bridge"

function findRepoRoot() {
  const home = os.homedir()
  const candidates = []
  const push = (p) => {
    if (!p) return
    const resolved = path.resolve(p)
    if (!candidates.includes(resolved)) candidates.push(resolved)
  }

  push(process.env.YUNXI_REPO_ROOT)
  push(process.cwd())
  push(path.join(home, "Documents", "deepseek-harness", "default-workspace", "YunXi", "repos", "YunXi-Bot"))
  push(path.join(home, "Desktop", "YunXi bot"))

  for (const base of [process.cwd(), process.env.YUNXI_REPO_ROOT].filter(Boolean)) {
    let cur = path.resolve(base)
    for (let i = 0; i < 8; i += 1) {
      push(cur)
      const parent = path.dirname(cur)
      if (parent === cur) break
      cur = parent
    }
  }

  for (const candidate of candidates) {
    try {
      if (fs.existsSync(path.join(candidate, "target", "release", "yunxi-bot"))) return candidate
    } catch {
      // ignore unreadable candidate
    }
  }
  return null
}

function readJson(req) {
  return new Promise((resolve, reject) => {
    let data = ""
    let size = 0
    req.on("data", (chunk) => {
      size += chunk.length
      if (size > 1024 * 1024) {
        reject(new Error("request body too large"))
        req.destroy()
        return
      }
      data += chunk
    })
    req.on("end", () => {
      if (!data.trim()) {
        resolve({})
        return
      }
      try {
        resolve(JSON.parse(data))
      } catch (error) {
        reject(error)
      }
    })
    req.on("error", reject)
  })
}

function writeJson(res, status, value) {
  const body = JSON.stringify(value)
  res.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
    "content-length": Buffer.byteLength(body),
  })
  res.end(body)
}

export function apply(ctx) {
  const state = {
    connected: false,
    status: "正在唤醒云熙…",
    effort: "auto",
    busy: false,
    streaming: false,
    route: null,
    worker: null,
    messages: [],
  }

  let child = null
  let started = false
  let bootAttempted = false
  let exited = false
  let stdoutBuffer = ""
  let stderrBuffer = ""
  let firstStatePollLogged = false
  let statePollCount = 0
  let clientPollCount = 0
  let streamingId = null
  let serial = 0
  let workerActivation = null
  let workerSeq = 0
  let repoRoot = null
  let dataDir = null
  let logPath = null

  const nextId = (prefix = "m") => {
    serial += 1
    return `${prefix}-${Date.now()}-${serial}`
  }

  const appendLog = (line) => {
    try {
      if (!logPath) return
      fs.mkdirSync(path.dirname(logPath), { recursive: true })
      fs.appendFileSync(logPath, `${new Date().toISOString()} ${line}\n`)
    } catch {
      // logging must never break chat
    }
  }

  const snapshot = () => ({
    connected: state.connected,
    status: state.status,
    effort: state.effort,
    busy: state.busy,
    streaming: state.streaming,
    route: state.route,
    worker: state.worker ? { ...state.worker } : null,
    messages: state.messages.map((m) => ({ ...m })),
  })

  const notice = (text) => {
    state.messages.push({ id: nextId("notice"), role: "notice", text: String(text) })
  }

  const writeChat = (object) => {
    if (!child || !child.stdin || child.stdin.destroyed) {
      notice("聊天后端还没连上。请点「重试」，或确认「启动云熙聊天」已经拉起了本机模型。")
      return false
    }
    try {
      child.stdin.write(`${JSON.stringify(object)}\n`)
      return true
    } catch (error) {
      notice(`无法写入聊天后端：${error.message}`)
      return false
    }
  }

  const handleEvent = (event) => {
    const type = String(event.type ?? "")
    switch (type) {
      case "ready": {
        state.connected = true
        state.status = "在线"
        state.busy = false
        state.streaming = false
        streamingId = null
        exited = false
        break
      }
      case "history": {
        const rows = Array.isArray(event.messages) ? event.messages : []
        for (const row of rows) {
          if (!row || typeof row !== "object") continue
          state.messages.push({
            id: nextId("history"),
            role: row.role === "user" ? "user" : "assistant",
            text: String(row.text ?? ""),
          })
        }
        break
      }
      case "effort": {
        const value = String(event.value ?? "auto")
        if (value === "auto" || value === "on" || value === "off") state.effort = value
        break
      }
      case "route": {
        state.route = {
          mode: String(event.mode ?? "chat"),
          model: String(event.model ?? ""),
          thinking: Boolean(event.thinking),
          local: Boolean(event.local),
          tools: Boolean(event.tools),
          agent: String(event.agent ?? ""),
          adapter: String(event.adapter ?? ""),
          classified: String(event.classified ?? ""),
        }
        break
      }
      case "delta": {
        const chunk = String(event.text ?? "")
        if (!chunk) break
        if (!streamingId) {
          streamingId = nextId("assistant")
          state.messages.push({ id: streamingId, role: "assistant", text: chunk })
        } else {
          const current = state.messages.find((m) => m.id === streamingId)
          if (current) current.text += chunk
        }
        state.streaming = true
        state.busy = true
        break
      }
      case "reply": {
        const text = String(event.text ?? "")
        const id = streamingId
        streamingId = null
        state.streaming = false
        state.busy = false
        if (id) {
          const current = state.messages.find((m) => m.id === id)
          if (current) current.text = text
          else if (text) state.messages.push({ id: nextId("assistant"), role: "assistant", text })
        } else if (text) {
          state.messages.push({ id: nextId("assistant"), role: "assistant", text })
        }
        break
      }
      case "error": {
        state.busy = false
        state.streaming = false
        streamingId = null
        notice(String(event.message ?? "这一轮没有成功。"))
        break
      }
      case "session": {
        // 云熙主模式当前是一封长对话；若后端切换 session，就当作新对话处理。
        state.messages = []
        state.busy = false
        state.streaming = false
        streamingId = null
        state.status = "在线"
        break
      }
      default:
        break
    }
  }

  const flushStdout = () => {
    let newline = stdoutBuffer.indexOf("\n")
    while (newline !== -1) {
      const line = stdoutBuffer.slice(0, newline).trim()
      stdoutBuffer = stdoutBuffer.slice(newline + 1)
      if (line) {
        try {
          handleEvent(JSON.parse(line))
        } catch (error) {
          appendLog(`bad stdout JSON: ${line.slice(0, 200)} (${error.message})`)
        }
      }
      newline = stdoutBuffer.indexOf("\n")
    }
  }

  const findLogPath = () => {
    if (!repoRoot) repoRoot = findRepoRoot()
    if (!repoRoot) return null
    dataDir = process.env.YUNXI_BOT_HOME || path.join(repoRoot, "data")
    return path.join(dataDir, "logs", "dsh-yunxi-bridge.log")
  }

  const startChat = () => {
    if (started) return true
    if (!repoRoot) repoRoot = findRepoRoot()
    if (!repoRoot) {
      state.status = "离线"
      state.connected = false
      notice("找不到 YunXi-Bot 项目目录。请设置 YUNXI_REPO_ROOT 或确认 YunXi 仓库位置。")
      return false
    }
    const bin = path.join(repoRoot, "target", "release", "yunxi-bot")
    if (!fs.existsSync(bin)) {
      state.status = "离线"
      state.connected = false
      notice(`找不到聊天后端：${bin}。请先 cargo build --release。`)
      return false
    }
    dataDir = process.env.YUNXI_BOT_HOME || path.join(repoRoot, "data")
    logPath = path.join(dataDir, "logs", "dsh-yunxi-bridge.log")

    stdoutBuffer = ""
    stderrBuffer = ""
    streamingId = null
    state.messages = []
    state.route = null
    state.busy = false
    state.streaming = false
    state.connected = false
    state.status = "正在唤醒云熙…"
    exited = false

    let c
    try {
      c = spawn(bin, ["chat-server", "--resume", "--chat-only"], {
        cwd: repoRoot,
        env: { ...process.env, YUNXI_BOT_HOME: dataDir },
        stdio: ["pipe", "pipe", "pipe"],
      })
    } catch (error) {
      state.status = "离线"
      notice(`启动聊天后端失败：${error.message}`)
      return false
    }
    child = c
    started = true
    appendLog(`[bridge] spawn chat-server pid=${c.pid ?? "?"}`)

    c.stdout.setEncoding("utf8")
    c.stdout.on("data", (chunk) => {
      if (child !== c) return
      stdoutBuffer += chunk
      flushStdout()
    })

    c.stderr.setEncoding("utf8")
    c.stderr.on("data", (chunk) => {
      if (child !== c) return
      stderrBuffer += chunk
      let newline = stderrBuffer.indexOf("\n")
      while (newline !== -1) {
        const line = stderrBuffer.slice(0, newline).trimEnd()
        stderrBuffer = stderrBuffer.slice(newline + 1)
        if (line) appendLog(`[chat-server] ${line}`)
        newline = stderrBuffer.indexOf("\n")
      }
    })

    c.on("error", (error) => {
      appendLog(`[bridge] child error: ${error.message}`)
      if (child !== c) return
      child = null
      started = false
      state.connected = false
      state.busy = false
      state.streaming = false
      state.status = "离线"
      notice(`聊天后端出错：${error.message}`)
    })

    c.on("exit", (code, signal) => {
      appendLog(`[bridge] child exit code=${code} signal=${signal}`)
      if (child !== c) return
      const wasConnected = state.connected
      child = null
      started = false
      state.connected = false
      state.busy = false
      state.streaming = false
      streamingId = null
      state.status = "连接中断"
      if (wasConnected) notice("连接中断了。点「重试」重新连接云熙。")
    })

    return true
  }

  const stopChat = () => {
    const c = child
    child = null
    started = false
    if (c) {
      try {
        c.stdin?.end()
      } catch {
        // ignore
      }
      try {
        c.kill("SIGTERM")
      } catch {
        // ignore
      }
    }
  }

  const restartChat = () => {
    stopChat()
    state.status = "正在唤醒云熙…"
    state.connected = false
    state.busy = false
    state.streaming = false
    state.messages = []
    state.route = null
    streamingId = null
    exited = false
    return startChat()
  }

  const workerRunning = () => Boolean(state.worker && state.worker.status === "running")

  const WORK_CUES = [
    // 以“帮我/帮忙”开头的常见活儿
    "帮我查", "帮我搜", "帮我找", "帮我看", "帮我打开", "帮我操作", "帮我写", "帮我改",
    "帮我整理", "帮我处理", "帮我发", "帮我下载", "帮我安装", "帮我运行", "帮我执行",
    "帮我截图", "帮我点", "帮我输入", "帮我登录", "帮我订", "帮我预约", "帮我把", "帮我弄", "帮我搞", "帮我做",
    // 明显的桌面/工具动作
    "查一下", "查查", "搜一下", "搜搜", "搜索一下", "查看一下", "看一下",
    "打开浏览器", "打开应用", "打开文件", "操作电脑", "操作一下",
    "运行命令", "执行命令", "终端里", "终端", "修改文件", "改一下代码", "写个脚本", "写一个脚本",
    "截个图", "截屏", "截图给我", "提醒我", "发个邮件", "发邮件",
    "看一下我的日历", "日历里", "浏览器里",
    // 明确在说电脑上的东西
    "电脑上", "屏幕上", "桌面上", "应用里", "文件里", "文件夹", "设置里", "音量", "亮度",
  ]

  // 首版 Router：/task /work 显式工作；/chat 强制本地聊天；保守工作意图词路由 DSH。
  // 这只是第一版启发式；后面应换成 Router 的本地分类（Qwen4/Laya），而不是永远靠关键字。
  const routeFor = (raw) => {
    const text = String(raw ?? "").trim()
    const taskMatch = /^\/(?:task|work)\b\s*/i.exec(text)
    if (taskMatch) return { mode: "work", text: text.slice(taskMatch[0].length).trim() }
    const chatMatch = /^\/chat\b\s*/i.exec(text)
    if (chatMatch) return { mode: "chat", text: text.slice(chatMatch[0].length).trim() }
    if (WORK_CUES.some((cue) => text.includes(cue))) return { mode: "work", text }
    return { mode: "chat", text }
  }

  const runWorker = async (task) => {
    const token = ++workerSeq
    let activation = null
    let abort = null
    let timer = null
    let timedOut = false
    try {
      if (!repoRoot) repoRoot = findRepoRoot()
      const workspaceCandidate = repoRoot ? path.resolve(repoRoot, "../../..") : process.cwd()
      const workspace = repoRoot && fs.existsSync(workspaceCandidate) ? workspaceCandidate : process.cwd()

      // 使用 DSH 自己的 subagent 运行时（spawn provider + standard preset）。
      // Worker 是当前主会话的子代理：带 DSH 原生 cua_run_code（电脑操控）与 DSH 工具；
      // 与裸 ctx.agents.create 不同，这里由 DSH 管理父子线、模型继承与结果投递。
      const parentId = process.env.DSH_SESSION_ID
      const parent = (parentId && ctx.agents.get(parentId)) || ctx.agents.list()[0]
      if (!parent) throw new Error("找不到当前 DSH 主会话，无法派工给 DSH Worker。")

      abort = new AbortController()
      activation = await ctx.subagents.startActivation({
        provider: "spawn",
        parent,
        agentPreset: "standard",
        label: "云熙 · DSH Worker",
        cwd: workspace,
        prompt: [
          {
            type: "text",
            text: [
              "你是运行在 DSH（DeepSeek Harness）里的后台 Worker，为一个名叫云熙的陪伴主对话执行任务。",
              "请使用你可用的 DSH 工具完成它；其中包含 DSH 原生电脑操控（cua_run_code）。",
              "不要向用户提问；如确实无法完成，直接说明原因。",
              "最后用中文给出简洁、可直接展示给用户的结果；不要输出思维链、工具调用流水或操作细节。",
              "",
              `任务：${task}`,
            ].join("\n"),
          },
        ],
        delivery: "caller",
        signal: abort.signal,
      })
      workerActivation = activation
      appendLog(`[worker] started child=${activation.childId} parent=${parent.id}`)

      const timeout = new Promise((_, reject) => {
        timer = setTimeout(() => {
          timedOut = true
          reject(new Error("DSH Worker 超时（4 分钟）"))
        }, 240000)
      })
      const result = await Promise.race([activation.result, timeout])

      const output = result && Array.isArray(result.output) ? result.output : []
      const text = output
        .filter((block) => block && block.type === "text" && typeof block.text === "string")
        .map((block) => block.text)
        .join("\n")
        .trim()

      if (!text) {
        const diagnostic = result && typeof result.diagnostic === "string" ? result.diagnostic.trim() : ""
        const stopReason = result && result.stopReason !== undefined ? JSON.stringify(result.stopReason) : "unknown"
        throw new Error(diagnostic || `DSH Worker 没有返回文本结果（stopReason: ${stopReason}）`)
      }

      if (token === workerSeq) {
        state.messages.push({ id: nextId("worker"), role: "worker", text })
        state.worker = { status: "done", task }
      }
      appendLog(`[worker] done child=${activation.childId} (result ${text.length} chars)`)
    } catch (error) {
      appendLog(`[worker] failed: ${error.stack || error.message}`)
      if (timedOut && abort) {
        try {
          abort.abort(new Error("worker timeout"))
        } catch {
          // ignore
        }
      }
      if (token === workerSeq) {
        state.messages.push({
          id: nextId("worker"),
          role: "worker",
          failed: true,
          text: String(error.message || "DSH Worker 失败"),
        })
        state.worker = { status: "failed", task, error: String(error.message || error) }
      }
    } finally {
      if (timer) clearTimeout(timer)
      if (workerActivation === activation) workerActivation = null
      if (activation) {
        try {
          await activation.dispose()
        } catch (error) {
          appendLog(`[worker] dispose failed: ${error.message}`)
        }
      }
    }
  }

  const send = (raw) => {
    const routed = routeFor(raw)
    const text = routed.text
    if (!text) return snapshot()
    if (!started) startChat()
    if (!state.connected) {
      if (!state.messages.some((m) => m.role === "notice" && m.text.includes("还没"))) {
        notice("云熙还没连上。稍等一下，或点「重试」。")
      }
      return snapshot()
    }
    if (state.busy || workerRunning()) return snapshot()

    state.messages.push({ id: nextId("user"), role: "user", text })
    state.route = null

    if (routed.mode === "work") {
      // 工作 / 工具调用：交给带 DSH 原生电脑操控的 standard Worker。
      state.worker = { status: "running", task: text }
      void runWorker(text)
      return snapshot()
    }

    state.worker = null
    state.busy = true
    state.streaming = false
    streamingId = null
    writeChat({ type: "chat", text })
    return snapshot()
  }

  const handleRequest = async (req, res) => {
    try {
      const url = new URL(req.url ?? "/", "http://127.0.0.1")
      const sub = url.pathname.startsWith(BRIDGE) ? url.pathname.slice(BRIDGE.length) || "/" : "/"

      if (req.method === "GET" && sub === "/state") {
        statePollCount += 1
        if (String(req.headers["user-agent"] ?? "").includes("Mozilla")) clientPollCount += 1
        if (!bootAttempted) {
          bootAttempted = true
          startChat()
        }
        if (!firstStatePollLogged) {
          firstStatePollLogged = true
          appendLog(`[bridge] first /state poll from client (ua=${String(req.headers["user-agent"] ?? "").slice(0, 60)})`)
        }
        writeJson(res, 200, snapshot())
        return
      }

      if (req.method === "GET" && sub === "/debug") {
        writeJson(res, 200, {
          statePollCount,
          clientPollCount,
          firstStatePollLogged,
          bootAttempted,
          worker: state.worker,
          parentId: process.env.DSH_SESSION_ID ?? null,
        })
        return
      }

      if (req.method === "POST" && sub === "/send") {
        const body = await readJson(req)
        if (!started) startChat()
        writeJson(res, 200, send(body.text))
        return
      }

      if (req.method === "POST" && sub === "/effort") {
        const body = await readJson(req)
        const value = String(body.value ?? "auto")
        if (value === "auto" || value === "on" || value === "off") {
          state.effort = value
          writeChat({ type: "effort", value })
        }
        writeJson(res, 200, snapshot())
        return
      }

      if (req.method === "POST" && sub === "/restart") {
        restartChat()
        writeJson(res, 200, snapshot())
        return
      }

      writeJson(res, 404, { error: "not found" })
    } catch (error) {
      appendLog(`[bridge] request error: ${error.stack || error.message}`)
      try {
        if (!res.headersSent) writeJson(res, 500, { error: error.message })
        else res.end()
      } catch {
        // ignore
      }
    }
  }

  ctx.effect(() => {
    const disposeRoute = ctx.webServer.register({
      kind: "prefix",
      path: BRIDGE,
      auth: "anonymous",
      handler: handleRequest,
    })
    return () => {
      try {
        disposeRoute()
      } catch {
        // ignore
      }
      stopChat()
      const a = workerActivation
      workerActivation = null
      if (a) {
        void a.dispose().catch(() => {})
      }
    }
  })
}
