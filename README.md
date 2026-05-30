# CCX + DeepSeek Codex 一键安装器

一键部署 CCX 代理网关 + DeepSeek 后端，让 Codex 通过 DeepSeek 模型运行。

## 快速使用

1. 下载 `CCX-Setup.exe`
2. 双击运行，填入你的 **DeepSeek API Key**
3. 安装完成后在终端运行 `toggle-codex ccx` 切换到 DeepSeek 模式
4. 重启 Codex 即可

## 切换模式

```bash
toggle-codex        # 查看当前模式
toggle-codex ccx    # 切到 CCX + DeepSeek
toggle-codex gpt    # 切到 GPT 直连
```

## 架构

```
Codex → CCX (localhost:3000) → DeepSeek API
```

- **CCX**：协议转换代理，把 Codex 的 Responses API 翻译成 DeepSeek 的 Chat Completions API
- **toggle-codex**：一键在 GPT / CCX 模式之间切换

## 编译

需要 [Inno Setup 6](https://jrsoftware.org/isinfo.php)：

```bash
ISCC.exe setup.iss
```

## 包含组件

- CCX 代理服务器
- Codex 双模式配置 (GPT 直连 / CCX+DeepSeek)
- 切换脚本 toggle-codex.ps1
- Git / Node.js 自动检测安装
- 计划任务 (开机自启 + 健康检查)

## 要求

- Windows 10/11 64-bit
- Codex 已安装
