export type Effort = "auto" | "on" | "off"

export type ChatEvent = {
  type: string
  [key: string]: unknown
}

export type YunxiBridge = {
  start: () => Promise<{ ok: boolean; repoRoot: string | null }>
  send: (text: string) => void
  setEffort: (value: Effort) => void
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
