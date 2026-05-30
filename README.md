# CCX + DeepSeek Codex 一键安装器

一键部署 CCX 代理网关 + DeepSeek 后端，让 Codex 通过 DeepSeek 模型运行。
安装器会自动处理所有配置，用户只需填入 DeepSeek API Key。

---

## 快速开始

### 前提条件

- Windows 10/11 64-bit
- 已安装 [Codex](https://codex.openai.com)（OpenAI 官方桌面版或 VS Code 插件版）

### 安装步骤

1. **下载** `CCX-Setup.exe`（[Releases](https://github.com/WinstonLWS/CCX-Deepseek-codex/releases) 页面）
2. **双击运行**，按向导操作：
   - 选择安装目录（默认 `C:\ccx`）
   - 填入你的 **DeepSeek API Key**（在 [DeepSeek 控制台](https://platform.deepseek.com/api_keys) 获取）
   - 勾选需要的组件（推荐全选）
3. **安装完成**，CCX 自动启动
4. **打开终端**（Git Bash 或 PowerShell），运行：
   ```bash
   toggle-codex ccx
   ```
5. **重启 Codex** 即可使用

---

## 模式切换

安装后，在终端中随时切换：

```bash
toggle-codex           # 查看当前模式
toggle-codex ccx       # 切到 CCX + DeepSeek（省钱）
toggle-codex gpt       # 切到 GPT 直连（官方）
```

> 切换后需要重启 Codex 生效。

---

## 架构说明

### 为什么需要 CCX？

Codex 和 DeepSeek 的 API **接口不兼容**，无法直接对接：

| | Codex (OpenAI) | DeepSeek |
|---|---|---|
| API 类型 | Responses API | Chat Completions API |
| 路径 | `/v1/responses` | `/v1/chat/completions` |
| 工具调用格式 | 私有格式 | 标准 OpenAI 格式 |

**CCX 就是中间的"翻译官"**——把 Codex 的请求转成 DeepSeek 能懂的格式，再把回复转回来。

### 数据流

```
Codex Desktop
    │
    │  HTTP (localhost:3000/v1)
    ▼
CCX 代理 (ccx-windows-amd64.exe)
    │  协议转换: Responses API → Chat Completions API
    │  模型映射: gpt-5.5 → deepseek-v4-pro
    ▼
DeepSeek API (api.deepseek.com)
```

### 为什么没有集成 CC-Switch？

你可能听说过 `CC-Switch`（一个图形化管理工具），但本安装器**没有捆绑它**。原因：

| 功能 | CC-Switch | 本安装器的 toggle-codex |
|------|-----------|------------------------|
| GPT ↔ CCX 切换 | ✅ 托盘图标点击 | ✅ 终端一条命令 |
| 管理多个后端 | ✅ 图形界面切换 | ❌ 手动编辑 config.json |
| 配置复杂度 | 需要额外安装 | ✅ 已集成在安装向导 |
| 学习成本 | 中等 | ✅ 零（填 Key 就行） |

**一句话**：如果你只需要 DeepSeek 一个后端，`toggle-codex` 完全够用。
如果以后需要频繁切换多个模型后端（Groq、Together AI 等），再单独安装 CC-Switch 也不迟。

---

## 组件清单

安装器包含以下内容：

| 组件 | 说明 | 安装位置 |
|------|------|---------|
| **CCX 代理** | 协议转换服务器 | `C:\ccx\` |
| **启动脚本** | 守护进程 + 静默启动 | `C:\ccx\start-ccx-*.bat/vbs` |
| **config.gpt.toml** | GPT 直连模式配置 | `%USERPROFILE%\.codex\` |
| **config.ccx.toml** | CCX+DeepSeek 模式配置 | `%USERPROFILE%\.codex\` |
| **toggle-codex.ps1** | 一键切换脚本 | `%USERPROFILE%\codex-scripts\` |
| **CCX-AutoStart** | 开机自启任务 | Windows 计划任务 |
| **CCX-HealthCheck** | 每 5 分钟健康检查 | Windows 计划任务 |
| **Git for Windows** | 自动检测/下载安装 | 系统级 |
| **Node.js LTS** | 自动检测/下载安装 | 系统级 |

---

## 常见问题

### Q: 怎么获取 DeepSeek API Key？

访问 [platform.deepseek.com/api_keys](https://platform.deepseek.com/api_keys)，注册账号后创建 Key。DeepSeek 按量计费，价格远低于 OpenAI。

### Q: 安装后 CCX 没有启动怎么办？

手动运行 `C:\ccx\启动CCX.bat`，浏览器会自动打开管理界面。如果仍然失败，检查端口 3000 是否被占用。

### Q: 怎么确认当前用的是哪个后端？

终端运行 `toggle-codex`（无参数），会显示当前模式。

### Q: 如何卸载？

开始菜单 → CCX Proxy Gateway → 卸载。会自动清理计划任务、环境变量和 bashrc 别名。

### Q: 支持其他模型吗？

CCX 的上游配置在 `C:\ccx\.config\config.json`。你可以添加多个上游（Groq、Together AI 等），或打开 `http://localhost:3000` 在网页管理界面中配置。

### Q: 安装器可以离线使用吗？

CCX 核心组件已打包在内，可以离线安装。但 Git/Node.js 需要联网下载（如果系统未安装），AI 调用也需要联网。

---

## 编译（开发者）

需要 [Inno Setup 6](https://jrsoftware.org/isinfo.php)：

```bash
git clone https://github.com/WinstonLWS/CCX-Deepseek-codex.git
cd CCX-Deepseek-codex
ISCC.exe setup.iss
```

编译产物为 `CCX-Setup.exe`。
