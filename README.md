# NovaRTC-Platform

NovaRTC 实时 IM 平台工作区，包含多个嵌套的独立 Git 仓库：

| 子项目 | 技术栈 | 说明 |
|---|---|---|
| `NovaRTC/` | Java 21、Spring Boot、Netty、Protobuf | 后端 API + 实时 IM 服务 |
| `NovaRTCWeb/` | Vue 3、Vite、Pinia、Tauri 2 | IM Web/桌面前端（动森风格） |
| `NovaRTCAdmin/` | Vue 3、TypeScript、Element Plus | 管理后台控制台 |
| `NovaRTCClient/` | .NET 9、WPF、C# | 桌面 IM 客户端（Windows） |
| `NovartcMcp/` | Node.js、MCP SDK | AI 辅助调试服务器（stdio） |
| `scripts/` | Shell / Batch | 嵌套仓库同步与 Git 钩子脚本 |

## 开发状态说明

- **C# 端（`NovaRTCClient/`）开发已暂停**：除非明确要求，不再对其新增或修改代码。
- **术语约定**：本工作区中「前端」统一指 Web 前端项目 `NovaRTCWeb/`；管理后台请明确称呼 `NovaRTCAdmin/` 或「管理后台」。

## 相关文档

- `AGENTS.md`：仓库级开发约定（构建命令、代码风格、提交规范）
- `scripts/README.md`：嵌套仓库同步与 Git 钩子使用说明
