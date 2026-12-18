import {
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
  type KeyboardEvent as ReactKeyboardEvent,
  type ReactElement,
} from "react"
import {
  ArrowUp,
  Check,
  Ellipsis,
  FolderOpen,
  PanelLeft,
  RefreshCw,
  Search,
  SquarePen,
  X,
} from "lucide-react"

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
import {
  getBridge,
  normalizeSessions,
  sessionMeta,
  sessionTitle,
  type ChatEvent,
  type ChatSession,
  type Effort,
} from "@/lib/bridge"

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

export default function App(): ReactElement {
  const bridge = getBridge()

  const [messages, setMessages] = useState<UiMessage[]>([])
  const [sessions, setSessions] = useState<ChatSession[]>([])
  const [activeSession, setActiveSession] = useState("")
  const [connected, setConnected] = useState(false)
  const [status, setStatus] = useState(() => (bridge ? "正在唤醒云熙…" : "请在 macOS 客户端中打开"))
  const [effort, setEffort] = useState<Effort>("auto")
  const [busy, setBusy] = useState(false)
  const [opening, setOpening] = useState(false)
  const [streaming, setStreaming] = useState(false)
  const [draft, setDraft] = useState<ComposerValue>([])
  const [search, setSearch] = useState("")
  const [sidebarOpen, setSidebarOpen] = useState(true)
  const [menuOpen, setMenuOpen] = useState(false)
  const [openTick, setOpenTick] = useState(0)

  const streamingIdRef = useRef<string | null>(null)
  const menuRef = useRef<HTMLDivElement | null>(null)
  const searchRef = useRef<HTMLInputElement | null>(null)

  const lastMessage = messages.length > 0 ? messages[messages.length - 1] : null
  const scroll = useChatScroll({
    itemCount: messages.length + (busy && !streaming ? 1 : 0),
    layoutKey: lastMessage ? `${lastMessage.text.length}:${lastMessage.role}` : "empty",
  })

  const notice = useCallback((text: string): void => {
    setMessages((prev) => [...prev, { id: nextId("notice"), role: "notice", text }])
  }, [])

  // ---- 与 Electron 主进程 / chat-server 的桥 ----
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
          setOpening(false)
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
          setOpening(false)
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
          setOpening(false)
          setStreaming(false)
          streamingIdRef.current = null
          setStatus("在线")
          if (typeof event.session === "string") setActiveSession(event.session)
          setOpenTick((n) => n + 1)
          bridge.listSessions()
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
        case "sessions":
          setSessions(normalizeSessions(event.items))
          break
        case "session": {
          const id = String(event.session ?? "")
          if (id) setActiveSession(id)
          setMessages([])
          setBusy(false)
          setOpening(false)
          setStreaming(false)
          streamingIdRef.current = null
          setStatus("在线")
          break
        }
        case "opened": {
          if (typeof event.session === "string") setActiveSession(event.session)
          setBusy(false)
          setOpening(false)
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
          if (typeof event.session === "string") setActiveSession(event.session)
          setMessages((prev) => {
            if (id) return prev.map((m) => (m.id === id ? { ...m, text } : m))
            if (!text) return prev
            return [...prev, { id: nextId("assistant"), role: "assistant", text }]
          })
          break
        }
        case "error": {
          setBusy(false)
          setOpening(false)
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

  // 打开/新建会话后，滚到最新。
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

  // 连接成功后把焦点交给输入框，上来就能说话。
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
      if (!text || !connected || busy || opening || !bridge) return
      const id = nextId("user")
      setMessages((prev) => [...prev, { id, role: "user", text }])
      setDraft([])
      setBusy(true)
      setStreaming(false)
      streamingIdRef.current = null
      bridge.send(text)
    },
    [bridge, busy, connected, opening],
  )

  const submitDraft = useCallback(
    (value: ComposerValue): void => {
      sendText(getComposerText(value))
    },
    [sendText],
  )

  const openSession = useCallback(
    (session: ChatSession): void => {
      if (!bridge || busy || opening || session.id === activeSession) return
      setMenuOpen(false)
      setSearch("")
      setMessages([])
      setStreaming(false)
      streamingIdRef.current = null
      setOpening(true)
      setActiveSession(session.id)
      bridge.openSession(session.id)
    },
    [activeSession, bridge, busy, opening],
  )

  const newChat = useCallback((): void => {
    if (!bridge || busy || opening) return
    setMenuOpen(false)
    setSearch("")
    bridge.newChat()
  }, [bridge, busy, opening])

  const chooseEffort = useCallback(
    (value: Effort): void => {
      setEffort(value)
      setMenuOpen(false)
      bridge?.setEffort(value)
    },
    [bridge],
  )

  const refreshSessions = useCallback((): void => {
    setMenuOpen(false)
    bridge?.listSessions()
  }, [bridge])

  const openDataDir = useCallback((): void => {
    setMenuOpen(false)
    void bridge?.openDataDir()
  }, [bridge])

  const onSearchKeyDown = (event: ReactKeyboardEvent<HTMLInputElement>): void => {
    if (event.key === "Escape") {
      setSearch("")
      searchRef.current?.blur()
    }
  }

  const visibleSessions = useMemo(() => {
    const q = search.trim().toLowerCase()
    if (!q) return sessions
    return sessions.filter((s) => s.preview.toLowerCase().includes(q))
  }, [search, sessions])

  const statusLabel = connected ? "在线 · 本机" : status
  const emptyState = messages.length === 0 && !busy && !opening
  const showTyping = busy && !streaming
  const title = connected ? "云熙在。" : status
  const subtitle = connected ? "今天想聊点什么？" : "本机模型就绪后就可以开始。"

  return (
    <div className="app-shell">
      <div className="app-ambient" aria-hidden="true" />

      {sidebarOpen ? (
        <aside className="sidebar" aria-label="会话">
          <div className="brand-row">
            <BrandMark size={34} />
            <div className="brand-copy">
              <span className="brand-name">云熙</span>
              <span className="brand-status">
                <StatusDot online={connected} />
                {statusLabel}
              </span>
            </div>
            <button
              className="icon-button brand-collapse"
              type="button"
              aria-label="收起侧栏"
              title="收起侧栏"
              onClick={() => setSidebarOpen(false)}
            >
              <PanelLeft size={16} strokeWidth={1.8} />
            </button>
          </div>

          <div className="search-box">
            <Search size={14} strokeWidth={1.8} aria-hidden="true" />
            <input
              ref={searchRef}
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              onKeyDown={onSearchKeyDown}
              placeholder="搜索对话"
              aria-label="搜索对话"
              spellCheck={false}
            />
            {search && (
              <button
                type="button"
                className="search-clear"
                aria-label="清空搜索"
                onClick={() => {
                  setSearch("")
                  searchRef.current?.focus()
                }}
              >
                <X size={12} strokeWidth={2} />
              </button>
            )}
          </div>

          <div className="section-head">
            <span>最近对话</span>
            <button
              type="button"
              className="icon-button"
              aria-label="新对话"
              title="新对话"
              onClick={newChat}
              disabled={!connected || busy || opening}
            >
              <SquarePen size={15} strokeWidth={1.8} />
            </button>
          </div>

          <div className="session-scroll" role="list">
            {visibleSessions.length === 0 ? (
              <p className="session-empty">{search ? "没有匹配的对话" : "还没有对话"}</p>
            ) : (
              visibleSessions.map((session) => {
                const active = session.id === activeSession
                return (
                  <button
                    key={session.id}
                    type="button"
                    role="listitem"
                    className={active ? "session-item is-active" : "session-item"}
                    aria-current={active ? "true" : undefined}
                    title={sessionTitle(session)}
                    onClick={() => openSession(session)}
                  >
                    <span className="session-dot" aria-hidden="true" />
                    <span className="session-copy">
                      <span className="session-title">{sessionTitle(session)}</span>
                      <span className="session-meta">{sessionMeta(session)}</span>
                    </span>
                  </button>
                )
              })
            )}
          </div>

          <div className="sidebar-footer">
            <span className="footer-status">
              <StatusDot online={connected} />
              {connected ? "本机 · 在线" : status}
            </span>
          </div>
        </aside>
      ) : (
        <aside className="sidebar is-collapsed" aria-label="会话">
          <div className="rail">
            <div className="rail-brand">
              <BrandMark size={34} />
            </div>
            <button
              className="icon-button rail-button"
              type="button"
              aria-label="新对话"
              title="新对话"
              onClick={newChat}
              disabled={!connected || busy || opening}
            >
              <SquarePen size={17} strokeWidth={1.8} />
            </button>
            <span className="rail-spacer" />
            <span className="rail-status" title={statusLabel}>
              <StatusDot online={connected} />
            </span>
            <button
              className="icon-button rail-button"
              type="button"
              aria-label="展开侧栏"
              title="展开侧栏"
              onClick={() => setSidebarOpen(true)}
            >
              <PanelLeft size={17} strokeWidth={1.8} />
            </button>
          </div>
        </aside>
      )}

      <main className="chat-pane">
        <header className="topbar">
          <div className="topbar-left">
            <button
              type="button"
              className="icon-button"
              aria-label="切换侧栏"
              title="切换侧栏"
              onClick={() => setSidebarOpen((v) => !v)}
            >
              <PanelLeft size={17} strokeWidth={1.8} />
            </button>
          </div>
          <div className="topbar-center">
            <span className="topbar-name">云熙</span>
            <span className="topbar-status">
              <StatusDot online={connected} />
              {connected ? "在线" : status}
            </span>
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
                <button type="button" role="menuitem" className="menu-item" onClick={refreshSessions}>
                  <RefreshCw size={14} strokeWidth={1.8} />
                  <span>刷新对话列表</span>
                </button>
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

              {opening && messages.length === 0 && (
                <div className="opening-note" role="status">
                  正在打开对话…
                </div>
              )}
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
              submitDisabled={!connected || busy || opening}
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
