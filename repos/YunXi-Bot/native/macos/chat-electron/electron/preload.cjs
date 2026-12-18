// 云熙 macOS 客户端 · preload
// 只暴露「单入口主对话」需要的最小 surface：没有会话列表/切换会话，没有任意 IPC 通道。

const { contextBridge, ipcRenderer } = require("electron")

contextBridge.exposeInMainWorld("yunxi", {
  start: () => ipcRenderer.invoke("chat:start"),
  send: (text) => ipcRenderer.send("chat:send", text),
  setEffort: (value) => ipcRenderer.send("chat:effort", value),
  openDataDir: () => ipcRenderer.invoke("app:openDataDir"),
  getInfo: () => ipcRenderer.invoke("app:getInfo"),
  onEvent: (callback) => {
    const listener = (_event, payload) => callback(payload)
    ipcRenderer.on("chat:event", listener)
    return () => ipcRenderer.removeListener("chat:event", listener)
  },
})
