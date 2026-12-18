export type Effort = "auto" | "on" | "off"

export type ChatSession = {
  id: string
  preview: string
  turns: number
  updatedAt: number
  hasHistory: boolean
}

export type ChatEvent = {
  type: string
  [key: string]: unknown
}

export type YunxiBridge = {
  start: () => Promise<{ ok: boolean; repoRoot: string | null }>
  send: (text: string) => void
  newChat: () => void
  openSession: (id: string) => void
  listSessions: () => void
  setEffort: (value: Effort) => void
  respondApproval: (id: number, allow: boolean) => void
  openDataDir: () => Promise<string>
  getInfo: () => Promise<{ repoRoot: string | null; dataDir: string | null; platform: string; version: string }>
  onEvent: (callback: (event: ChatEvent) => void) => () => void
}

declare global {
  interface Window {
    yunxi?: YunxiBridge
  }
}

export function getBridge(): YunxiBridge | null {
  return typeof window !== "undefined" ? (window.yunxi ?? null) : null
}

export function normalizeSessions(raw: unknown): ChatSession[] {
  if (!Array.isArray(raw)) return []
  return raw
    .filter((item): item is Record<string, unknown> => Boolean(item) && typeof item === "object")
    .map((item) => ({
      id: String(item.id ?? ""),
      preview: String(item.preview ?? ""),
      turns: Number(item.turns ?? 0),
      updatedAt: Number(item.updated_at ?? 0),
      hasHistory: Boolean(item.has_history),
    }))
    .filter((item) => item.id.length > 0)
}

export function sessionMeta(session: ChatSession): string {
  const turn = `${session.turns} 轮`
  if (!session.updatedAt) return turn
  const date = new Date(session.updatedAt)
  const now = new Date()
  const sameDay =
    date.getFullYear() === now.getFullYear() &&
    date.getMonth() === now.getMonth() &&
    date.getDate() === now.getDate()
  const time = date.toLocaleTimeString("zh-CN", { hour: "2-digit", minute: "2-digit", hour12: false })
  const day = `${date.getMonth() + 1}月${date.getDate()}日`
  return `${turn} · ${sameDay ? time : day}`
}

export function sessionTitle(session: ChatSession): string {
  if (!session.hasHistory) return "旧对话"
  return session.preview || "（无预览）"
}
