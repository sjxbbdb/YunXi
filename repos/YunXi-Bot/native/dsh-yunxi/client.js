// 云熙主模式 · Client half
//
// 通过 DSH 的 Client module loader 注入：注册 main 页 (key = yunxi) 和侧栏入口。
// React 来自宿主模块表，不另带 React/不碰 app root；页面样式用 .yx-* 前缀隔离。
// Host bridge: 同源 /yunxi-bridge/state|send|effort|restart（见 index.js）。

window.__ModuleLoader__.load({
  id: "@local/dsh-yunxi",
  factory(require) {
    const React = require("react")
    const { useCallback, useEffect, useRef, useState } = React
    const h = React.createElement

    // 主模式：启动后自动进入 yunxi 主面板，并收起 DSH 左侧栏（DSH 默认面板是 conversation，且不持久化）。
    const AUTO_ENTER = true

    const CSS = `
.yx-root {
  --yx-ink: #1f2a25;
  --yx-muted: #66756e;
  --yx-faint: #8b9690;
  --yx-spruce: #305c55;
  --yx-spruce-deep: #264b45;
  --yx-line: rgba(33, 48, 41, 0.10);
  position: relative;
  isolation: isolate;
  display: flex;
  flex-direction: column;
  width: 100%;
  height: 100vh;
  overflow: hidden;
  color: var(--yx-ink);
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "SF Pro Display", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", sans-serif;
  font-size: 14px;
  line-height: 1.5;
  -webkit-font-smoothing: antialiased;
  background:
    radial-gradient(54% 44% at -2% 2%, rgba(139, 172, 158, 0.36), transparent 68%),
    radial-gradient(74% 64% at 94% -4%, rgba(139, 176, 162, 0.48), transparent 65%),
    radial-gradient(62% 58% at 1% 104%, rgba(228, 201, 172, 0.46), transparent 68%),
    linear-gradient(148deg, #f5f3ee 0%, #efede6 54%, #e8ede7 100%);
}
.yx-root *, .yx-root *::before, .yx-root *::after { box-sizing: border-box; }
.yx-root::after {
  content: "";
  position: absolute;
  inset: 0;
  z-index: -1;
  pointer-events: none;
  background: radial-gradient(88% 82% at 50% 48%, rgba(251, 249, 244, 0.34), transparent 74%);
}
.yx-root button, .yx-root textarea, .yx-root select { font: inherit; }
.yx-root button:focus-visible, .yx-root textarea:focus-visible, .yx-root select:focus-visible {
  outline: 2px solid rgba(66, 112, 101, 0.68);
  outline-offset: 2px;
}
.yx-topbar {
  position: relative;
  z-index: 5;
  display: grid;
  flex: none;
  grid-template-columns: 1fr auto 1fr;
  align-items: center;
  height: 64px;
  padding: 6px 18px 0;
  user-select: none;
}
.yx-topbar-left { display: flex; align-items: center; }
.yx-pill {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 4px 15px 4px 5px;
  border: 1px solid rgba(255, 255, 255, 0.72);
  border-radius: 999px;
  background: linear-gradient(180deg, rgba(255, 254, 250, 0.6), rgba(251, 249, 244, 0.4));
  box-shadow: 0 10px 26px -20px rgba(20, 37, 30, 0.5), 0 1px 2px rgba(20, 37, 30, 0.035), inset 0 1px 0 rgba(255, 255, 255, 0.9);
  backdrop-filter: blur(24px) saturate(130%);
  -webkit-backdrop-filter: blur(24px) saturate(130%);
}
.yx-brand-mark {
  display: inline-grid;
  flex: none;
  place-items: center;
  border-radius: 11px;
  background: linear-gradient(145deg, #dfb991 0%, #bd8c61 100%);
  color: #271a10;
  font-weight: 650;
  letter-spacing: -0.02em;
  line-height: 1;
  text-shadow: 0 1px 0 rgba(255, 255, 255, 0.28);
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.6), 0 2px 6px rgba(103, 68, 39, 0.2);
}
.yx-copy { display: flex; flex-direction: column; align-items: flex-start; gap: 1px; }
.yx-name { color: var(--yx-ink); font-size: 13.5px; font-weight: 600; letter-spacing: 0.07em; line-height: 1.25; }
.yx-status { display: inline-flex; align-items: center; gap: 4px; color: #7b8882; font-size: 9.6px; letter-spacing: 0.02em; line-height: 1.25; white-space: nowrap; }
.yx-dot { display: inline-block; flex: none; width: 5px; height: 5px; border-radius: 50%; background: #5c8b73; box-shadow: 0 0 0 2.5px rgba(92, 139, 115, 0.13); }
.yx-dot.is-off { background: #b7a48b; box-shadow: 0 0 0 2.5px rgba(183, 164, 139, 0.14); }
.yx-tools { display: flex; justify-self: end; align-items: center; gap: 6px; }
.yx-tool {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  height: 28px;
  padding: 0 10px;
  border: 1px solid rgba(255, 255, 255, 0.62);
  border-radius: 9px;
  background: rgba(255, 255, 255, 0.34);
  color: #4f6059;
  font-size: 10.5px;
  letter-spacing: 0.03em;
  cursor: pointer;
  transition: background 140ms ease, color 140ms ease;
}
.yx-tool:hover { background: rgba(255, 255, 255, 0.62); color: #24332d; }
.yx-tool:disabled { opacity: 0.45; cursor: default; }
.yx-scroll { flex: 1; min-height: 0; overflow-y: auto; padding: 8px 26px 20px; scrollbar-width: thin; scrollbar-color: rgba(45, 65, 56, 0.18) transparent; }
.yx-scroll::-webkit-scrollbar { width: 7px; }
.yx-scroll::-webkit-scrollbar-thumb { background: rgba(45, 65, 56, 0.16); border-radius: 8px; }
.yx-thread { display: flex; flex-direction: column; gap: 14px; width: 100%; max-width: 760px; margin: 0 auto; padding-top: 8px; padding-bottom: 6px; }
.yx-empty { display: flex; flex-direction: column; align-items: center; gap: 8px; padding: clamp(58px, 15vh, 140px) 24px 24px; text-align: center; user-select: none; }
.yx-empty h1 { margin: 10px 0 0; font-size: 25px; font-weight: 600; letter-spacing: 0.01em; line-height: 1.3; }
.yx-empty p { margin: 0; color: var(--yx-muted); font-size: 12.5px; letter-spacing: 0.01em; }
.yx-msg { display: flex; min-width: 0; }
.yx-msg-assistant { align-items: flex-start; gap: 8px; }
.yx-avatar {
  display: inline-grid;
  flex: none;
  place-items: center;
  width: 26px;
  height: 26px;
  margin-top: 17px;
  border-radius: 9px;
  background: linear-gradient(145deg, #e0bc94 0%, #bd8c61 100%);
  color: #2a1b10;
  font-size: 11px;
  font-weight: 650;
  line-height: 1;
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.5), 0 1px 3px rgba(100, 67, 38, 0.18);
}
.yx-msg-body { display: flex; flex-direction: column; gap: 2px; min-width: 0; max-width: 100%; }
.yx-author { padding-left: 2px; color: #77837c; font-size: 11.3px; font-weight: 600; letter-spacing: 0.035em; }
.yx-letter { color: #202c26; font-size: 15px; font-weight: 400; letter-spacing: 0.004em; line-height: 1.74; overflow-wrap: anywhere; white-space: pre-wrap; text-wrap: pretty; }
.yx-msg-user { justify-content: flex-end; }
.yx-bubble {
  max-width: 83%;
  padding: 9px 13px;
  border-radius: 16px 16px 6px 16px;
  background: linear-gradient(180deg, #37645d 0%, #2d554e 100%);
  color: #f8f5ed;
  font-size: 14.5px;
  letter-spacing: 0.006em;
  line-height: 1.58;
  overflow-wrap: anywhere;
  white-space: pre-wrap;
  box-shadow: 0 1px 1px rgba(22, 39, 33, 0.16), 0 10px 22px -16px rgba(20, 39, 33, 0.5), inset 0 1px 0 rgba(255, 255, 255, 0.12);
}
.yx-notice-row { display: flex; justify-content: center; }
.yx-notice { max-width: min(92%, 560px); padding: 5px 11px; border: 1px solid rgba(255, 255, 255, 0.54); border-radius: 12px; background: rgba(255, 255, 255, 0.42); color: #6b7770; font-size: 11.3px; line-height: 1.55; text-align: center; }
.yx-typing { display: flex; align-items: center; gap: 9px; padding-left: 34px; color: var(--yx-faint); font-size: 10.8px; letter-spacing: 0.015em; }
.yx-dots { display: inline-flex; align-items: center; gap: 4px; padding: 9px 11px; border-radius: 14px; background: rgba(33, 48, 41, 0.06); }
.yx-dots i { display: block; width: 5px; height: 5px; border-radius: 50%; background: #7d8a84; animation: yx-pulse 1.3s infinite ease-in-out; }
.yx-dots i:nth-child(2) { animation-delay: 0.16s; }
.yx-dots i:nth-child(3) { animation-delay: 0.32s; }
@keyframes yx-pulse { 0%, 70%, 100% { transform: translateY(0); opacity: 0.38; } 25% { transform: translateY(-2px); opacity: 0.9; } }
.yx-dock { flex: none; padding: 6px 24px 13px; }
.yx-composer { width: 100%; max-width: 760px; margin: 0 auto; }
.yx-box {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 8px 8px 8px 14px;
  border: 1px solid rgba(255, 255, 255, 0.84);
  border-radius: 22px;
  background: linear-gradient(180deg, rgba(255, 254, 250, 0.78), rgba(251, 249, 244, 0.6));
  box-shadow: 0 20px 48px -28px rgba(20, 38, 31, 0.5), 0 2px 7px rgba(20, 38, 31, 0.045), inset 0 1px 0 rgba(255, 255, 255, 0.94);
  backdrop-filter: blur(30px) saturate(135%);
  -webkit-backdrop-filter: blur(30px) saturate(135%);
  transition: border-color 180ms ease, box-shadow 180ms ease;
}
.yx-box:focus-within { border-color: rgba(255, 255, 255, 0.96); box-shadow: 0 22px 52px -27px rgba(20, 38, 31, 0.55), 0 0 0 3px rgba(47, 89, 82, 0.085), inset 0 1px 0 rgba(255, 255, 255, 0.96); }
.yx-input-row { display: flex; align-items: flex-end; gap: 8px; }
.yx-input {
  flex: 1;
  min-width: 0;
  min-height: 31px;
  max-height: 164px;
  padding: 7px 6px 4px;
  overflow-y: auto;
  border: 0;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--yx-ink);
  font-size: 15px;
  line-height: 1.62;
  letter-spacing: 0.005em;
  field-sizing: content;
}
.yx-input::placeholder { color: #8e9791; opacity: 1; }
.yx-send {
  display: inline-flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: 34px;
  height: 34px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  background: linear-gradient(180deg, #3a6860 0%, #2c534d 100%);
  color: #f8f5ed;
  cursor: pointer;
  box-shadow: 0 2px 4px rgba(18, 38, 31, 0.28), inset 0 1px 0 rgba(255, 255, 255, 0.16);
  transition: filter 140ms ease, transform 120ms ease, background 140ms ease;
}
.yx-send:hover:not(:disabled) { filter: brightness(1.055); }
.yx-send:active:not(:disabled) { transform: translateY(1px) scale(0.97); }
.yx-send:disabled { background: rgba(34, 50, 42, 0.085); color: rgba(55, 70, 63, 0.35); cursor: default; box-shadow: none; }
.yx-hint { display: flex; align-items: center; justify-content: center; gap: 4px; margin-top: 7px; color: #8e9791; font-size: 9.8px; letter-spacing: 0.025em; user-select: none; }
.yx-kbd { display: inline-block; padding: 0 4px; border: 1px solid rgba(33, 48, 41, 0.12); border-radius: 4px; background: rgba(255, 255, 255, 0.38); color: #758179; font-size: 9px; line-height: 1.55; }
.yx-result {
  display: flex;
  flex-direction: column;
  gap: 7px;
  padding: 10px 12px 11px;
  border: 1px solid rgba(47, 89, 82, 0.14);
  border-radius: 14px;
  background: linear-gradient(180deg, rgba(255, 253, 248, 0.72), rgba(249, 247, 241, 0.56));
  box-shadow: 0 10px 28px -22px rgba(20, 37, 30, 0.45), inset 0 1px 0 rgba(255, 255, 255, 0.8);
  backdrop-filter: blur(18px) saturate(125%);
  -webkit-backdrop-filter: blur(18px) saturate(125%);
}
.yx-result-head { display: flex; align-items: center; gap: 7px; color: #5e6d66; font-size: 10.5px; font-weight: 600; letter-spacing: 0.04em; }
.yx-result-badge { display: inline-grid; place-items: center; min-width: 26px; height: 18px; padding: 0 5px; border-radius: 5px; background: #2f5a53; color: #f6f2e8; font-size: 8.5px; font-weight: 700; letter-spacing: 0.03em; line-height: 1; }
.yx-result-text { color: #23302a; font-size: 14.2px; line-height: 1.68; letter-spacing: 0.004em; overflow-wrap: anywhere; white-space: pre-wrap; text-wrap: pretty; }
.yx-result.is-running { border-style: dashed; border-color: rgba(47, 89, 82, 0.22); }
.yx-result.is-failed { border-color: rgba(166, 77, 68, 0.24); background: linear-gradient(180deg, rgba(253, 247, 243, 0.78), rgba(249, 242, 238, 0.6)); }
.yx-result.is-failed .yx-result-text { color: #743d36; }
.yx-result.is-failed .yx-result-badge { background: #8d4b42; }
.yx-worker-task { color: #7c8781; font-size: 11.5px; line-height: 1.55; overflow-wrap: anywhere; }
.yx-result-running-row { display: flex; align-items: center; gap: 8px; color: #5e6d66; font-size: 11px; }
.yx-result-running-row .yx-dots { padding: 6px 8px; border-radius: 10px; }
.yx-panel-icon {
  display: inline-grid;
  place-items: center;
  border-radius: 5px;
  background: linear-gradient(145deg, #dfb991 0%, #bd8c61 100%);
  color: #271a10;
  font-weight: 650;
  line-height: 1;
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.5);
}
@media (max-width: 720px) {
  .yx-scroll { padding-left: 16px; padding-right: 16px; }
  .yx-dock { padding-left: 14px; padding-right: 14px; }
  .yx-topbar { padding-left: 10px; padding-right: 10px; }
  .yx-name { font-size: 12.5px; }
}
@media (prefers-reduced-motion: reduce) {
  .yx-root *, .yx-root *::before, .yx-root *::after { animation-duration: 0.001ms !important; transition-duration: 0.001ms !important; }
}
`

    function BrandMark({ size = 34 }) {
      return h(
        "span",
        {
          className: "yx-brand-mark",
          "aria-hidden": "true",
          style: { width: size, height: size, fontSize: Math.round(size * 0.49) },
        },
        "熙",
      )
    }

    function YunXiIcon({ size = 18 }) {
      return h(
        "span",
        {
          className: "yx-panel-icon",
          "aria-hidden": "true",
          style: { width: size, height: size, fontSize: Math.max(9, Math.round(size * 0.56)) },
        },
        "熙",
      )
    }

    class YunXiBoundary extends React.Component {
      constructor(props) {
        super(props)
        this.state = { error: null }
      }

      static getDerivedStateFromError(error) {
        return { error }
      }

      componentDidCatch(error) {
        try {
          console.error("[dsh-yunxi] page render error", error)
        } catch {
          // ignore
        }
      }

      render() {
        if (!this.state.error) return this.props.children
        const layout = this.props.layout
        const paper = {
          minHeight: "100vh",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          padding: "32px",
          boxSizing: "border-box",
          color: "#1f2a25",
          fontFamily: '-apple-system, BlinkMacSystemFont, "SF Pro Text", "PingFang SC", sans-serif',
          background: "linear-gradient(148deg, #f5f3ee 0%, #efede6 54%, #e8ede7 100%)",
        }
        const card = {
          maxWidth: "460px",
          padding: "22px 24px",
          borderRadius: "18px",
          border: "1px solid rgba(47, 89, 82, 0.16)",
          background: "rgba(255, 253, 248, 0.82)",
          boxShadow: "0 20px 48px -30px rgba(20, 38, 31, 0.5)",
          lineHeight: 1.7,
          fontSize: "14px",
        }
        const button = {
          height: "32px",
          padding: "0 13px",
          border: "1px solid rgba(47, 89, 82, 0.2)",
          borderRadius: "9px",
          background: "#305c55",
          color: "#f8f5ed",
          font: "inherit",
          fontSize: "12px",
          cursor: "pointer",
        }
        const ghost = { ...button, background: "rgba(255,255,255,0.45)", color: "#3f554c", borderColor: "rgba(47, 89, 82, 0.16)" }
        return h(
          "div",
          { style: paper, role: "alert" },
          h(
            "div",
            { style: card },
            h("div", { style: { fontSize: "16px", fontWeight: 600, marginBottom: "8px" } }, "云熙页面出了点问题"),
            h("p", { style: { margin: "0 0 6px", color: "#66756e", fontSize: "12.5px" } }, "这不是你的操作；错误已被拦住，DSH 和其他对话没有受影响。"),
            h("p", { style: { margin: "0 0 14px", color: "#8b9690", fontSize: "11px", wordBreak: "break-word" } }, String(this.state.error && this.state.error.message ? this.state.error.message : this.state.error || "")),
            h(
              "div",
              { style: { display: "flex", gap: "8px", flexWrap: "wrap" } },
              h(
                "button",
                { type: "button", style: button, onClick: () => { try { window.location.reload() } catch { /* ignore */ } } },
                "重载页面",
              ),
              h(
                "button",
                {
                  type: "button",
                  style: ghost,
                  onClick: () => {
                    try {
                      layout.selectPanel(null)
                    } catch {
                      // ignore
                    }
                  },
                },
                "回到 DSH 对话",
              ),
            ),
          ),
        )
      }
    }

    function makePanel(ctx) {
      return function YunXiPanel() {
        const [state, setState] = useState(null)
        const [draft, setDraft] = useState("")
        const [bridgeError, setBridgeError] = useState(false)
        const [sending, setSending] = useState(false)
        const scrollRef = useRef(null)
        const inputRef = useRef(null)
        const atBottomRef = useRef(true)

        // 轮询 Host state；首版不做 SSE，避免 DSH 认证/重连复杂度。
        useEffect(() => {
          let stopped = false
          let timer = 0
          const load = async () => {
            try {
              const response = await fetch("/yunxi-bridge/state", { cache: "no-store" })
              if (response.ok) {
                const next = await response.json()
                if (!stopped) {
                  setState(next)
                  setBridgeError(false)
                }
              } else if (!stopped) {
                setBridgeError(true)
              }
            } catch {
              if (!stopped) setBridgeError(true)
            }
            if (!stopped) timer = window.setTimeout(load, 260)
          }
          void load()
          return () => {
            stopped = true
            window.clearTimeout(timer)
          }
        }, [])

        const messages = state && Array.isArray(state.messages) ? state.messages : []
        const last = messages.length ? messages[messages.length - 1] : null
        // 必须先于所有 hook 依赖声明（否则依赖数组会触发 TDZ ReferenceError，整页黑屏）。
        const worker = state && state.worker ? state.worker : null
        const workerRunning = Boolean(worker && worker.status === "running")

        // 新消息 / 流式增长时跟随到底部；用户滚上去就不强行拉回。
        useEffect(() => {
          const el = scrollRef.current
          if (!el || !atBottomRef.current) return
          el.scrollTop = el.scrollHeight
        }, [messages.length, last ? last.text.length : 0, state ? state.busy : false, workerRunning])

        const onScroll = useCallback(() => {
          const el = scrollRef.current
          if (!el) return
          atBottomRef.current = el.scrollHeight - el.scrollTop - el.clientHeight < 70
        }, [])

        useEffect(() => {
          if (state && state.connected) {
            const timer = window.setTimeout(() => {
              if (inputRef.current) inputRef.current.focus()
            }, 360)
            return () => window.clearTimeout(timer)
          }
        }, [state ? state.connected : false])

        const send = useCallback(async () => {
          const text = draft.trim()
          if (!text || !state || !state.connected || state.busy || workerRunning || sending) return
          setDraft("")
          setSending(true)
          atBottomRef.current = true
          try {
            const response = await fetch("/yunxi-bridge/send", {
              method: "POST",
              headers: { "content-type": "application/json" },
              body: JSON.stringify({ text }),
            })
            if (response.ok) setState(await response.json())
          } catch {
            // 轮询会显示离线/断线状态。
          } finally {
            setSending(false)
          }
        }, [draft, state, sending, workerRunning])

        const retry = useCallback(async () => {
          try {
            const response = await fetch("/yunxi-bridge/restart", {
              method: "POST",
              headers: { "content-type": "application/json" },
              body: "{}",
            })
            if (response.ok) setState(await response.json())
          } catch {
            // ignore; polling reflects state
          }
        }, [])

        const setEffort = useCallback(async (value) => {
          try {
            const response = await fetch("/yunxi-bridge/effort", {
              method: "POST",
              headers: { "content-type": "application/json" },
              body: JSON.stringify({ value }),
            })
            if (response.ok) setState(await response.json())
          } catch {
            // ignore
          }
        }, [])

        const onKeyDown = useCallback(
          (event) => {
            if (event.key === "Enter" && !event.shiftKey && !event.nativeEvent.isComposing) {
              event.preventDefault()
              void send()
            }
          },
          [send],
        )

        const connected = Boolean(state && state.connected)
        const statusText = bridgeError
          ? "连不上云熙桥"
          : connected
            ? "主对话 · 在线 · 本机"
            : (state && state.status) || "正在唤醒云熙…"
        const title = connected ? "云熙在。" : bridgeError ? "连不上云熙桥" : (state && state.status) || "正在唤醒云熙…"
        const subtitle = connected ? "今天想聊点什么？" : "稍等一下，或点右上角重试。"
        const busy = Boolean(state && state.busy)
        const streaming = Boolean(state && state.streaming)
        const effort = (state && state.effort) || "auto"
        const working = busy || workerRunning

        const renderMessage = (message) => {
          if (message.role === "notice") {
            return h(
              "div",
              { key: message.id, className: "yx-notice-row", role: "status" },
              h("span", { className: "yx-notice" }, message.text),
            )
          }
          if (message.role === "worker") {
            return h(
              "div",
              { key: message.id, className: message.failed ? "yx-result is-failed" : "yx-result" },
              h(
                "div",
                { className: "yx-result-head" },
                h("span", { className: "yx-result-badge" }, "DSH"),
                h("span", null, message.failed ? "DSH 工作失败" : "DSH 工作结果"),
              ),
              h("div", { className: "yx-result-text" }, message.text),
            )
          }
          if (message.role === "assistant") {
            return h(
              "div",
              { key: message.id, className: "yx-msg yx-msg-assistant" },
              h("span", { className: "yx-avatar", "aria-hidden": "true" }, "熙"),
              h(
                "div",
                { className: "yx-msg-body" },
                h("div", { className: "yx-author" }, "云熙"),
                h("div", { className: "yx-letter" }, message.text),
              ),
            )
          }
          return h(
            "div",
            { key: message.id, className: "yx-msg yx-msg-user" },
            h("div", { className: "yx-bubble" }, message.text),
          )
        }

        return h(
          "div",
          { className: "yx-root", "data-yunxi-mode": "main" },
          h("style", null, CSS),
          h(
            "header",
            { className: "yx-topbar" },
            h("div", { className: "yx-topbar-left" }),
            h(
              "div",
              { className: "yx-pill" },
              h(BrandMark, { size: 28 }),
              h(
                "div",
                { className: "yx-copy" },
                h("span", { className: "yx-name" }, "云熙"),
                h(
                  "span",
                  { className: "yx-status" },
                  h("span", { className: connected ? "yx-dot" : "yx-dot is-off", "aria-hidden": "true" }),
                  statusText,
                ),
              ),
            ),
            h(
              "div",
              { className: "yx-tools" },
              h(
                "select",
                {
                  className: "yx-tool",
                  value: effort,
                  title: "回答方式",
                  "aria-label": "回答方式",
                  disabled: !connected || workerRunning,
                  onChange: (event) => void setEffort(event.target.value),
                },
                h("option", { value: "auto" }, "自动"),
                h("option", { value: "on" }, "思考"),
                h("option", { value: "off" }, "不思考"),
              ),
              !connected
                ? h(
                    "button",
                    { type: "button", className: "yx-tool", onClick: () => void retry(), title: "重新连接云熙" },
                    "重试",
                  )
                : null,
              h(
                "button",
                {
                  type: "button",
                  className: "yx-tool",
                  title: "显示/收起 DSH 原生导航",
                  onClick: () => {
                    try {
                      ctx.layout.toggleSidebar()
                    } catch {
                      // ignore
                    }
                  },
                },
                "DSH",
              ),
            ),
          ),
          h(
            "div",
            {
              className: "yx-scroll",
              ref: scrollRef,
              onScroll,
              role: "log",
              "aria-label": "与云熙的对话",
            },
            h(
              "div",
              { className: "yx-thread" },
              messages.length === 0
                ? h(
                    "div",
                    { className: "yx-empty" },
                    h(BrandMark, { size: 44 }),
                    h("h1", null, title),
                    h("p", null, subtitle),
                  )
                : null,
              messages.map(renderMessage),
              busy && !streaming
                ? h(
                    "div",
                    { className: "yx-typing", role: "status" },
                    h("span", { className: "yx-dots", "aria-hidden": "true" }, h("i"), h("i"), h("i")),
                    "云熙正在写…",
                  )
                : null,
              workerRunning && worker
                ? h(
                    "div",
                    { className: "yx-result is-running", role: "status" },
                    h(
                      "div",
                      { className: "yx-result-head" },
                      h("span", { className: "yx-result-badge" }, "DSH"),
                      h("span", null, "DSH 正在处理…"),
                    ),
                    h(
                      "div",
                      { className: "yx-result-running-row" },
                      h("span", { className: "yx-dots", "aria-hidden": "true" }, h("i"), h("i"), h("i")),
                      h("span", { className: "yx-worker-task" }, worker.task),
                    ),
                  )
                : null,
            ),
          ),
          h(
            "div",
            { className: "yx-dock" },
            h(
              "div",
              { className: "yx-composer" },
              h(
                "div",
                { className: "yx-box" },
                h(
                  "div",
                  { className: "yx-input-row" },
                  h("textarea", {
                    ref: inputRef,
                    className: "yx-input",
                    rows: 1,
                    value: draft,
                    placeholder: "和云熙说点什么，或交代一件要办的事…",
                    spellCheck: false,
                    "aria-label": "消息",
                    onChange: (event) => setDraft(event.target.value),
                    onKeyDown,
                  }),
                  h(
                    "button",
                    {
                      type: "button",
                      className: "yx-send",
                      "aria-label": "发送",
                      title: "发送",
                      disabled: !connected || working || !draft.trim(),
                      onClick: () => void send(),
                    },
                    h(
                      "svg",
                      { width: 17, height: 17, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", strokeWidth: 2.3, strokeLinecap: "round", strokeLinejoin: "round", "aria-hidden": "true" },
                      h("path", { d: "M12 19V5" }),
                      h("path", { d: "m5 12 7-7 7 7" }),
                    ),
                  ),
                ),
              ),
              h(
                "div",
                { className: "yx-hint", "aria-hidden": "true" },
                h("span", { className: "yx-kbd" }, "Enter"),
                " 发送",
                h("span", { style: { margin: "0 2px", color: "#a5ada8" } }, "·"),
                h("span", { className: "yx-kbd" }, "Shift"),
                " + ",
                h("span", { className: "yx-kbd" }, "Enter"),
                " 换行",
              ),
            ),
          ),
        )
      }
    }

    function apply(ctx) {
      // 主页面 + 侧栏入口。
      const Panel = makePanel(ctx)
      function YunXiPage(props) {
        return h(YunXiBoundary, { layout: ctx.layout }, h(Panel, props))
      }

      ctx.slots.inject("main", () =>
        ctx.slots.register(
          {
            name: "main",
            key: "yunxi",
          },
          YunXiPage,
        ),
      )

      ctx.slots.inject("sidebar.panellist", () =>
        ctx.slots.register(
          {
            name: "sidebar.panellist",
            id: "yunxi",
            order: -10,
            label: "云熙",
          },
          YunXiIcon,
        ),
      )

      if (!AUTO_ENTER) return

      // 主模式：每次启动把主面板切到 yunxi，并收起左侧栏。
      // DSH 的 activePanelId / sidebar 收起状态都不持久化（默认 null / 展开），
      // 所以必须在插件每次 load 时接管，而不是只做一次设置。
      let entered = false
      let tries = 0
      const enter = () => {
        if (entered || tries > 80) return
        tries += 1
        try {
          ctx.layout.selectPanel("yunxi")
          entered = true
          try {
            ctx.layout.toggleSidebar()
          } catch {
            // sidebar 可能已被用户收起；不影响主面板。
          }
        } catch {
          window.setTimeout(enter, 80)
        }
      }
      window.setTimeout(enter, 0)
    }

    return {
      inject: ["slots", "layout"],
      apply,
    }
  },
})
