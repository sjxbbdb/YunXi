# Third-party notices · 云熙 Electron 客户端

这个客户端的前端不是从零手写所有控件：聊天消息、对话滚动、输入框等直接来自开源项目 **coss ui（原 Origin UI，MIT）**。

## coss ui

- 站点：<https://coss.com/ui>
- 仓库：<https://github.com/cosscom/ui>
- 使用方式：通过 shadcn registry（`@coss/chat`、`@coss/composer` 等）把源码复制进了
  `src/components/chat/`、`src/components/ui/`、`src/hooks/`、`src/lib/`。
- 我们在此源码之上改了主题 token、气泡/正文/菜单样式与业务接线；没有改动它的许可声明。

```text
MIT License

Copyright (c) 2025 coss.com and Origin UI

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## 主要运行时依赖

- [Electron](https://www.electronjs.org/) — MIT
- [React](https://react.dev/) / [React DOM](https://react.dev/) — MIT
- [Base UI](https://base-ui.com/) — MIT
- [Motion](https://motion.dev/) — MIT
- [Lucide](https://lucide.dev/) — ISC
- [Tailwind CSS](https://tailwindcss.com/) — MIT
- [shadcn CLI](https://ui.shadcn.com/) — MIT（开发期用于从 registry 安装源码）

## 视觉素材

- `src/assets/water-texture.jpg` — 来自 21st.dev 上 [Suraj Gaud 的 Liquid Glass 组件](https://21st.dev/@suraj-xd/components/liquid-glass)的水纹素材；在这个项目里只作为低透明度、模糊的环境底纹使用。
- 其余界面卡片、印章、图标、文字由本项目实现。
