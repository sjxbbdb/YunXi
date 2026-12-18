import { useCallback, useEffect, useRef, useState, type ReactElement } from "react"
import { ArrowUp, Check, Ellipsis, FolderOpen } from "lucide-react"

import {
  Composer,
  ComposerActionGroup,
  ComposerActions,
  ComposerInput,
  ComposerSubmit,
  getComposerText,
  type ComposerValue,
} from "@/components/ui/composer"
import { ChatConversation } from "@/components/chat/chat-conversation"
import { ChatMessage } from "@/components/chat/chat-message"
import { ChatTypingIndicator } from "@/components/chat/chat-typing-indicator"
import { useChatScroll } from "@/components/chat/hooks/use-chat-scroll"
import { getBridge, type ChatEvent, type Effort } from "@/lib/bridge"

type UiMessage = {
  id: string
  role: "user" | "assistant" | "notice"
  text: string
}

const EFFORTS: { value: Effort; label: string; detail: string }[] = [
  { value: "auto", label: "自动", detail: "由云熙决定" },
  { value: "on", label: "思考", detail: "先想清楚再说" },
  { value: "off", label: "不思考", detail: "直接回答" },
]

let idSeed = 0
function nextId(prefix = "m"): string {
  idSeed += 1
  return `${prefix}-${Date.now()}-${idSeed}`
}

function BrandMark({ size = 34 }: { size?: number }): ReactElement {
  return (
    <span
      className="brand-mark"
      aria-hidden="true"
      style={{ width: size, height: size, fontSize: Math.round(size * 0.49) }}
    >
      熙
    </span>
  )
}

function StatusDot({ online }: { online: boolean }): ReactElement {
  return <span className={online ? "status-dot" : "status-dot is-offline"} aria-hidden="true" />
}

function Kbd({ children }: { children: string }): ReactElement {
  return <kbd className="hint-kbd">{children}</kbd>
}

/**
 * 云熙 —— 单入口主对话。
 *
 * 按 DeepSeek Harness《Exploring Super-agent Design》的方向：用户始终只面对一个
 * 连续的主对话（Router 层），不再管理会话列表；session 是后端实现细节。
 * 真正要分派给 Worker 的事情，之后由 Router 路由，不在这里长成多个聊天气泡。
 */
export default function App(): ReactElement {
  const bridge = getBridge()

  const [messages, setMessages] = useState<UiMessage[]>([])
  const [connected, setConnected] = useState(false)
  const [status, setStatus] = useState(() =>
    bridge ? "正在唤醒云熙…" : "请在 macOS 客户端中打开",
  )
  const [effort, setEffort] = useState<Effort>("auto")
  const [busy, setBusy] = useState(false)
  const [streaming, setStreaming] = useState(false)
  const [draft, setDraft] = useState<ComposerValue>([])
  const [menuOpen, setMenuOpen] = useState(false)
  const [openTick, setOpenTick] = useState(0)

  const streamingIdRef = useRef<string | null>(null)
  const menuRef = useRef<HTMLDivElement | null>(null)

  const lastMessage = messages.length > 0 ? messages[messages.length - 1] : null
  const scroll = useChatScroll({
    itemCount: messages.length + (busy && !streaming ? 1 : 0),
    layoutKey: lastMessage ? `${lastMessage.text.length}:${lastMessage.role}` : "empty",
  })

  const notice = useCallback((text: string): void => {
    setMessages((prev) => [...prev, { id: nextId("notice"), role: "notice", text }])
  }, [])

  // ---- 与 Electron 主进程 / chat-server 的桥 （单主对话，不请求/不展示会话列表） ----
  useEffect(() => {
    if (!bridge) return

    let wasConnected = false
    let exited = false
    const unlisten = bridge.onEvent((event: ChatEvent) => {
      const type = String(event.type ?? "")
      switch (type) {
        case "__starting":
          setStatus("正在唤醒云熙…")
          break
        case "__error": {
          const message = String(event.message ?? "开启聊天后端失败")
          setConnected(false)
          setBusy(false)
          setStreaming(false)
          streamingIdRef.current = null
          setStatus("离线")
          notice(message)
          break
        }
        case "__exit": {
          if (exited) break
          exited = true
          setConnected(false)
          setBusy(false)
          setStreaming(false)
          streamingIdRef.current = null
          setStatus("连接中断")
          if (wasConnected) notice("连接中断了。重新打开云熙即可恢复。")
          break
        }
        case "ready": {
          wasConnected = true
          exited = false
          setConnected(true)
          setBusy(false)
          setStreaming(false)
          streamingIdRef.current = null
          setStatus("在线")
          setOpenTick((n) => n + 1)
          break
        }
        case "history": {
          const rows = Array.isArray(event.messages) ? event.messages : []
          const history: UiMessage[] = rows
            .filter((row): row is Record<string, unknown> => Boolean(row) && typeof row === "object")
            .map((row) => ({
              id: nextId(),
              role: row.role === "user" ? "user" : "assistant",
              text: String(row.text ?? ""),
            }))
          if (history.length > 0) setMessages((prev) => [...prev, ...history])
          break
        }
        case "session": {
          // 正常 UI 不再新建会话；若后端因其它原因切换了 session，就按新对话处理。
          setMessages([])
          setBusy(false)
          setStreaming(false)
          streamingIdRef.current = null
          setStatus("在线")
          setOpenTick((n) => n + 1)
          break
        }
        case "opened": {
          setBusy(false)
          setOpenTick((n) => n + 1)
          break
        }
        case "effort": {
          const value = String(event.value ?? "auto")
          if (value === "auto" || value === "on" || value === "off") setEffort(value)
          break
        }
        case "delta": {
          const chunk = String(event.text ?? "")
          if (!chunk) break
          let id = streamingIdRef.current
          if (!id) {
            id = nextId("assistant")
            streamingIdRef.current = id
            setMessages((prev) => [...prev, { id: id as string, role: "assistant", text: chunk }])
          } else {
            setMessages((prev) => prev.map((m) => (m.id === id ? { ...m, text: m.text + chunk } : m)))
          }
          setStreaming(true)
          setBusy(true)
          break
        }
        case "reply": {
          const text = String(event.text ?? "")
          const id = streamingIdRef.current
          streamingIdRef.current = null
          setStreaming(false)
          setBusy(false)
          setMessages((prev) => {
            if (id) return prev.map((m) => (m.id === id ? { ...m, text } : m))
            if (!text) return prev
            return [...prev, { id: nextId("assistant"), role: "assistant", text }]
          })
          break
        }
        case "error": {
          setBusy(false)
          setStreaming(false)
          streamingIdRef.current = null
          notice(String(event.message ?? "这一轮没有成功。"))
          break
        }
        default:
          break
      }
    })

    void bridge.start()
    return unlisten
  }, [bridge, notice])

  // 启动时回到当前主对话的最新一条。
  useEffect(() => {
    if (openTick === 0) return
    const timer = window.setTimeout(() => scroll.resetScroll(true), 60)
    return () => window.clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [openTick])

  // 菜单点击外部 / Esc 关闭。
  useEffect(() => {
    if (!menuOpen) return
    const onPointerDown = (event: PointerEvent): void => {
      if (menuRef.current && !menuRef.current.contains(event.target as Node)) setMenuOpen(false)
    }
    const onKeyDown = (event: globalThis.KeyboardEvent): void => {
      if (event.key === "Escape") setMenuOpen(false)
    }
    document.addEventListener("pointerdown", onPointerDown)
    document.addEventListener("keydown", onKeyDown)
    return () => {
      document.removeEventListener("pointerdown", onPointerDown)
      document.removeEventListener("keydown", onKeyDown)
    }
  }, [menuOpen])

  // 连接成功后把焦点交给输入框。
  useEffect(() => {
    if (!connected) return
    const timer = window.setTimeout(() => {
      const input = document.querySelector<HTMLTextAreaElement>('[data-slot="composer-input"]')
      input?.focus()
    }, 380)
    return () => window.clearTimeout(timer)
  }, [connected])

  // ---- 动作 ----

  const sendText = useCallback(
    (raw: string): void => {
      const text = raw.trim()
      if (!text || !connected || busy || !bridge) return
      const id = nextId("user")
      setMessages((prev) => [...prev, { id, role: "user", text }])
      setDraft([])
      setBusy(true)
      setStreaming(false)
      streamingIdRef.current = null
      bridge.send(text)
    },
    [bridge, busy, connected],
  )

  const submitDraft = useCallback(
    (value: ComposerValue): void => {
      sendText(getComposerText(value))
    },
    [sendText],
  )

  const chooseEffort = useCallback(
    (value: Effort): void => {
      setEffort(value)
      setMenuOpen(false)
      bridge?.setEffort(value)
    },
    [bridge],
  )

  const openDataDir = useCallback((): void => {
    setMenuOpen(false)
    void bridge?.openDataDir()
  }, [bridge])

  const emptyState = messages.length === 0 && !busy
  const showTyping = busy && !streaming
  const title = connected ? "云熙在。" : status
  const subtitle = connected ? "今天想聊点什么？" : "本机模型就绪后就可以开始。"

  return (
    <div className="app-shell">
      <div className="app-ambient" aria-hidden="true" />

      <main className="chat-pane">
        <header className="topbar">
          <div className="topbar-left" aria-hidden="true" />
          <div className="topbar-center topbar-identity">
            <BrandMark size={28} />
            <div className="topbar-copy">
              <span className="topbar-name">云熙</span>
              <span className="topbar-status">
                <StatusDot online={connected} />
                {connected ? "主对话 · 在线 · 本机" : status}
              </span>
            </div>
          </div>
          <div className="topbar-right" ref={menuRef}>
            <button
              type="button"
              className="icon-button"
              aria-label="更多"
              title="更多"
              aria-haspopup="menu"
              aria-expanded={menuOpen}
              onClick={() => setMenuOpen((v) => !v)}
            >
              <Ellipsis size={18} strokeWidth={1.8} />
            </button>
            {menuOpen && (
              <div className="more-menu" role="menu" aria-label="更多">
                <div className="menu-caption">回答方式</div>
                {EFFORTS.map((item) => (
                  <button
                    key={item.value}
                    type="button"
                    role="menuitemradio"
                    aria-checked={effort === item.value}
                    className="menu-item"
                    onClick={() => chooseEffort(item.value)}
                  >
                    <span className="menu-item-copy">
                      <span>{item.label}</span>
                      <small>{item.detail}</small>
                    </span>
                    {effort === item.value && <Check className="menu-check" size={14} strokeWidth={2.2} />}
                  </button>
                ))}
                <div className="menu-sep" role="separator" />
                <button type="button" role="menuitem" className="menu-item" onClick={openDataDir}>
                  <FolderOpen size={14} strokeWidth={1.8} />
                  <span>打开数据目录</span>
                </button>
              </div>
            )}
          </div>
        </header>

        <div className="thread-wrap">
          <ChatConversation
            scroll={scroll}
            label="与云熙的对话"
            jumpLabel="回到最新"
            className="thread-conversation"
            contentClassName="thread-content"
          >
            <div className="thread-stack">
              {emptyState && (
                <div className="empty-state">
                  <BrandMark size={44} />
                  <h1>{title}</h1>
                  <p>{subtitle}</p>
                </div>
              )}

              {messages.map((message, index) => {
                if (message.role === "notice") {
                  return (
                    <div key={message.id} className="notice-row" role="status">
                      <span className="thread-notice">{message.text}</span>
                    </div>
                  )
                }

                const previous = index > 0 ? messages[index - 1] : null
                const assistant = message.role === "assistant"
                const grouped = assistant && previous?.role === "assistant"

                if (assistant) {
                  return (
                    <ChatMessage
                      key={message.id}
                      side="incoming"
                      author="云熙"
                      avatar={<span className="assistant-avatar">熙</span>}
                      grouped={grouped}
                      bubble={false}
                      className="message-row"
                    >
                      <div className="assistant-letter">{message.text}</div>
                    </ChatMessage>
                  )
                }

                return (
                  <ChatMessage
                    key={message.id}
                    side="outgoing"
                    className="message-row"
                    animateEntrance
                    bubbleProps={{ className: "outgoing-bubble" }}
                  >
                    {message.text}
                  </ChatMessage>
                )
              })}

              {showTyping && <ChatTypingIndicator label="云熙正在写…" visible />}
            </div>
          </ChatConversation>
        </div>

        <div className="composer-dock">
          <div className="composer-width">
            <Composer
              className="composer-shell"
              layout="adaptive"
              submitOnEnter="desktop"
              value={draft}
              onValueChange={setDraft}
              onSubmit={submitDraft}
              disabled={!connected}
              submitDisabled={!connected || busy}
              aria-label="给云熙写消息"
            >
              <ComposerInput
                aria-label="消息"
                placeholder="和云熙说点什么…"
                render={<textarea rows={1} spellCheck={false} />}
                className="composer-input"
              />
              <ComposerActions>
                <ComposerActionGroup align="end">
                  <ComposerSubmit
                    render={
                      <button
                        type="button"
                        className="send-button"
                        aria-label="发送"
                        title="发送"
                      />
                    }
                  >
                    <ArrowUp size={17} strokeWidth={2.3} aria-hidden="true" />
                  </ComposerSubmit>
                </ComposerActionGroup>
              </ComposerActions>
            </Composer>
            <div className="composer-hint" aria-hidden="true">
              <Kbd>Enter</Kbd> 发送
              <span className="hint-dot">·</span>
              <Kbd>Shift</Kbd> + <Kbd>Enter</Kbd> 换行
            </div>
          </div>
        </div>
      </main>
    </div>
  )
}
