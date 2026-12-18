// 云熙 macOS 客户端 · Electron 主进程
// 负责：窗口、菜单、spawn 现有 Rust 聊天后端（yunxi-bot chat-server），把 stdio JSON 行桥接给 renderer。

const { app, BrowserWindow, ipcMain, Menu, shell } = require("electron")
const { spawn } = require("node:child_process")
const fs = require("node:fs")
const path = require("node:path")

app.setName("云熙")
app.commandLine.appendSwitch("disable-features", "HardwareMediaKeyHandling")
if (process.env.YUNXI_DEBUG_PORT) {
  // 仅开发/自动化验收用：让 Electron 暴露 CDP，方便检查页面与控制台。
  app.commandLine.appendSwitch("remote-debugging-port", process.env.YUNXI_DEBUG_PORT)
}

let mainWindow = null
let chatChild = null
let chatStarted = false
let repoRoot = null
let dataDir = null
let stdoutBuffer = ""
let stderrBuffer = ""
let logPath = null

function candidateRepoRoots() {
  const out = []
  const push = (value) => {
    if (!value) return
    const resolved = path.resolve(value)
    if (!out.includes(resolved)) out.push(resolved)
  }

  push(process.env.YUNXI_REPO_ROOT)
  push(process.cwd())

  for (const base of [__dirname, app.getAppPath(), process.execPath]) {
    let cur = base
    for (let i = 0; i < 12; i += 1) {
      push(cur)
      const parent = path.dirname(cur)
      if (parent === cur) break
      cur = parent
    }
  }
  return out
}

function findRepoRoot() {
  for (const candidate of candidateRepoRoots()) {
    try {
      if (fs.existsSync(path.join(candidate, "target", "release", "yunxi-bot"))) {
        return candidate
      }
    } catch {
      // ignore unreadable candidates
    }
  }
  return null
}

function sendEvent(event) {
  if (!mainWindow || mainWindow.isDestroyed()) return
  const contents = mainWindow.webContents
  if (!contents || contents.isDestroyed()) return
  try {
    contents.send("chat:event", event)
  } catch (error) {
    // 重新载入或关窗过程中 webContents 可能刚好被销毁，事件丢掉即可。
    appendLog(`[bridge] sendEvent skipped: ${error.message}\n`)
  }
}

function appendLog(text) {
  if (!logPath) return
  try {
    fs.mkdirSync(path.dirname(logPath), { recursive: true })
    fs.appendFileSync(logPath, text)
  } catch {
    // logging must never break chat
  }
}

function flushStdoutLines() {
  let newline = stdoutBuffer.indexOf("\n")
  while (newline !== -1) {
    const line = stdoutBuffer.slice(0, newline).trim()
    stdoutBuffer = stdoutBuffer.slice(newline + 1)
    if (line) {
      try {
        sendEvent(JSON.parse(line))
      } catch (error) {
        appendLog(`[bridge] bad stdout JSON: ${line.slice(0, 300)} (${error.message})\n`)
      }
    }
    newline = stdoutBuffer.indexOf("\n")
  }
}

function writeChat(object) {
  if (!chatChild || !chatChild.stdin || chatChild.stdin.destroyed) {
    sendEvent({
      type: "__error",
      message: "聊天后端还没连上。请确认「启动云熙聊天」已经拉起了本机模型。",
    })
    return false
  }
  try {
    chatChild.stdin.write(`${JSON.stringify(object)}\n`)
    return true
  } catch (error) {
    sendEvent({ type: "__error", message: `无法写入聊天后端：${error.message}` })
    return false
  }
}

function startChat() {
  if (chatStarted) return true
  if (!repoRoot) repoRoot = findRepoRoot()
  if (!repoRoot) {
    sendEvent({
      type: "__error",
      message: "找不到 YunXi-Bot 项目目录。请用「启动云熙聊天」脚本启动，或设置 YUNXI_REPO_ROOT。",
    })
    return false
  }

  const bin = path.join(repoRoot, "target", "release", "yunxi-bot")
  if (!fs.existsSync(bin)) {
    sendEvent({ type: "__error", message: `找不到聊天后端：${bin}。请先 cargo build --release。` })
    return false
  }
  dataDir = process.env.YUNXI_BOT_HOME || path.join(repoRoot, "data")
  logPath = path.join(dataDir, "logs", "electron-chat-server.log")

  stdoutBuffer = ""
  stderrBuffer = ""

  let child
  try {
    child = spawn(bin, ["chat-server", "--resume", "--chat-only"], {
      cwd: repoRoot,
      env: { ...process.env, YUNXI_BOT_HOME: dataDir },
      stdio: ["pipe", "pipe", "pipe"],
    })
  } catch (error) {
    chatChild = null
    chatStarted = false
    sendEvent({ type: "__error", message: `启动聊天后端失败：${error.message}` })
    return false
  }
  chatChild = child
  chatStarted = true

  // 回调里都要确认自己还是“当前子进程”：重新载入会重启 chat-server，
  // 旧子进程迟到的 stdout / exit 不能污染新会话。
  child.stdout.setEncoding("utf8")
  child.stdout.on("data", (chunk) => {
    if (chatChild !== child) return
    stdoutBuffer += chunk
    flushStdoutLines()
  })

  child.stderr.setEncoding("utf8")
  child.stderr.on("data", (chunk) => {
    if (chatChild !== child) return
    stderrBuffer += chunk
    appendLog(chunk)
    let newline = stderrBuffer.indexOf("\n")
    while (newline !== -1) {
      const line = stderrBuffer.slice(0, newline).trimEnd()
      stderrBuffer = stderrBuffer.slice(newline + 1)
      if (line) console.error(`[chat-server] ${line}`)
      newline = stderrBuffer.indexOf("\n")
    }
  })

  child.on("error", (error) => {
    appendLog(`[bridge] child error: ${error.stack || error.message}\n`)
    if (chatChild !== child) return
    chatChild = null
    chatStarted = false
    sendEvent({ type: "__error", message: `聊天后端出错：${error.message}` })
  })

  child.on("exit", (code, signal) => {
    appendLog(`[bridge] child exited code=${code} signal=${signal}\n`)
    if (chatChild !== child) return
    chatStarted = false
    chatChild = null
    sendEvent({ type: "__exit", code, signal })
  })

  sendEvent({ type: "__starting" })
  return true
}

function stopChat() {
  const child = chatChild
  chatChild = null
  chatStarted = false
  if (child) {
    try {
      child.stdin?.end()
    } catch {
      // ignore
    }
    try {
      child.kill("SIGTERM")
    } catch {
      // ignore
    }
  }
}

function buildMenu() {
  const template = [
    {
      label: "云熙",
      submenu: [
        { role: "about", label: "关于云熙" },
        { type: "separator" },
        { role: "hide", label: "隐藏云熙" },
        { role: "hideOthers", label: "隐藏其他" },
        { role: "unhide", label: "全部显示" },
        { type: "separator" },
        { role: "quit", label: "退出云熙" },
      ],
    },
    {
      label: "编辑",
      submenu: [
        { role: "undo", label: "撤销" },
        { role: "redo", label: "重做" },
        { type: "separator" },
        { role: "cut", label: "剪切" },
        { role: "copy", label: "复制" },
        { role: "paste", label: "粘贴" },
        { role: "selectAll", label: "全选" },
      ],
    },
    {
      label: "显示",
      submenu: [
        { role: "reload", label: "重新载入" },
        { role: "toggleDevTools", label: "开发者工具" },
        { type: "separator" },
        { role: "resetZoom", label: "实际大小" },
        { role: "zoomIn", label: "放大" },
        { role: "zoomOut", label: "缩小" },
        { type: "separator" },
        { role: "togglefullscreen", label: "全屏" },
      ],
    },
    {
      label: "窗口",
      submenu: [
        { role: "minimize", label: "最小化" },
        { role: "zoom", label: "缩放" },
        { type: "separator" },
        { role: "front", label: "前置全部窗口" },
      ],
    },
  ]
  Menu.setApplicationMenu(Menu.buildFromTemplate(template))
}

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1180,
    height: 780,
    minWidth: 900,
    minHeight: 620,
    title: "云熙",
    titleBarStyle: "hiddenInset",
    trafficLightPosition: { x: 18, y: 18 },
    backgroundColor: "#F2F1EC",
    show: false,
    webPreferences: {
      preload: path.join(__dirname, "preload.cjs"),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false,
      spellcheck: false,
    },
  })

  mainWindow.once("ready-to-show", () => mainWindow?.show())

  mainWindow.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https?:\/\//i.test(url)) shell.openExternal(url)
    return { action: "deny" }
  })

  if (process.env.VITE_DEV_SERVER_URL) {
    mainWindow.loadURL(process.env.VITE_DEV_SERVER_URL)
  } else {
    mainWindow.loadFile(path.join(__dirname, "..", "dist", "index.html"))
  }

  mainWindow.on("closed", () => {
    mainWindow = null
  })
}

// ---- IPC ----

ipcMain.handle("chat:start", () => {
  // 首次启动 / renderer 重新载入都会走到这里：如果已有子进程，先换一条新的
  // `--resume` 进程，让新 renderer 能重新收到 history / ready / sessions 事件。
  if (chatStarted) stopChat()
  return { ok: startChat(), repoRoot }
})

ipcMain.on("chat:send", (_event, text) => {
  const value = typeof text === "string" ? text : ""
  if (value.trim()) writeChat({ type: "chat", text: value })
})
ipcMain.on("chat:new", () => writeChat({ type: "new" }))
ipcMain.on("chat:open", (_event, id) => {
  if (typeof id === "string" && id) writeChat({ type: "open", session: id })
})
ipcMain.on("chat:listSessions", () => writeChat({ type: "list_sessions" }))
ipcMain.on("chat:effort", (_event, value) => {
  if (typeof value === "string") writeChat({ type: "effort", value })
})
ipcMain.on("chat:approval", (_event, payload) => {
  const id = Number(payload?.id)
  if (Number.isFinite(id)) writeChat({ type: "approval", id, allow: Boolean(payload?.allow) })
})

ipcMain.handle("app:openDataDir", async () => {
  const dir = dataDir || (repoRoot ? path.join(repoRoot, "data") : null)
  if (!dir) return "找不到数据目录"
  return shell.openPath(dir)
})

ipcMain.handle("app:getInfo", () => ({
  repoRoot,
  dataDir,
  platform: process.platform,
  version: app.getVersion(),
}))

// ---- lifecycle ----

const gotLock = app.requestSingleInstanceLock()
if (!gotLock) {
  app.quit()
} else {
  app.on("second-instance", () => {
    if (mainWindow) {
      if (mainWindow.isMinimized()) mainWindow.restore()
      mainWindow.show()
      mainWindow.focus()
    }
  })

  app.whenReady().then(() => {
    repoRoot = findRepoRoot()
    dataDir = process.env.YUNXI_BOT_HOME || (repoRoot ? path.join(repoRoot, "data") : null)
    buildMenu()
    createWindow()

    app.on("activate", () => {
      if (BrowserWindow.getAllWindows().length === 0) createWindow()
    })
  })

  app.on("before-quit", stopChat)
  app.on("window-all-closed", () => app.quit())
}
