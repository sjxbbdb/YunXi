// 云熙 macOS 客户端 · preload
// renderer 只拿到一个最小、明确的 window.yunxi API；没有 Node、没有任意 IPC 通道。

const { contextBridge, ipcRenderer } = require("electron")

contextBridge.exposeInMainWorld("yunxi", {
  start: () => ipcRenderer.invoke("chat:start"),
  send: (text) => ipcRenderer.send("chat:send", text),
  newChat: () => ipcRenderer.send("chat:new"),
  openSession: (id) => ipcRenderer.send("chat:open", id),
  listSessions: () => ipcRenderer.send("chat:listSessions"),
  setEffort: (value) => ipcRenderer.send("chat:effort", value),
  respondApproval: (id, allow) => ipcRenderer.send("chat:approval", { id, allow }),
  openDataDir: () => ipcRenderer.invoke("app:openDataDir"),
  getInfo: () => ipcRenderer.invoke("app:getInfo"),
  onEvent: (callback) => {
    const listener = (_event, payload) => callback(payload)
    ipcRenderer.on("chat:event", listener)
    return () => ipcRenderer.removeListener("chat:event", listener)
  },
})
