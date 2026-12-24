---
name: gmail-web-skill
description: |
  控制 Gmail 网页版（mail.google.com）进行邮件操作。支持写信、发送、搜索、归档、打开邮件等常见操作。优先通过 Gmail Compose URL 一步预填 + OpenCLI browser 协议复用用户的 Gmail 登录态；在 Dia 等不支持 Chrome tabGroup 的 macOS 浏览器下自动降级到 `open -a <App>` + `cua-driver`。

  ⚠️ 注意：这是 **Gmail 网页版**（Web UI）操作，不是 Gmail API，不需要 API Key 或 OAuth token。

  使用时机：用户需要用浏览器里的 Gmail 登录态写邮件、发邮件、搜索邮件、管理收件箱或查看邮件时使用。
---

# Gmail Web Skill

通过浏览器控制 Gmail 网页版，复用用户现有的登录态完成邮件操作。

## 依赖

- **主路径（Chrome / Edge / 支持 tabGroup 的 Chromium）**：
  - 本机已安装 `opencli`（`opencli doctor` 验证 daemon 与扩展连接）
  - 浏览器中已登录 Gmail
  - `jq`、`python3`
- **macOS 降级路径（Dia / ArcCore 等不支持 tabGroup 的浏览器）**：
  - `open -a Dia "<compose_url>"` 打开预填好的写信页
  - `cua-driver` 截图核对并点击蓝色「发送 / Send」按钮（需 Mac 未锁屏）

## 核心原则

1. **写信优先走 Compose URL 一步预填**：直接打开 `https://mail.google.com/mail/?view=cm&fs=1&to=...&su=...&body=...`（URL 编码），收件人自动成块、多行正文原样填入、不依赖中英文界面和 `contenteditable` 填充。
2. **正确的 OpenCLI 语法**：`opencli browser <session> <command>`（`<session>` 是位置参数，如 `gmail`，不要写成 `--session <profile>`；切换 profile 用全局参数 `opencli --profile <name> browser <session> ...`）。
3. **Dia 兼容与自动降级**：若 `opencli browser gmail open` 报 `No group with specified id`（Dia/ArcCore 不支持 Chrome `tabGroups` API），脚本自动回退到 macOS `open -a Dia "<compose_url>"`，再用 `cua-driver` 截图确认和点击发送。
4. **锁屏预检**：走 `cua-driver` 点击发送前先检查 `CGSSessionScreenIsLocked`。锁屏时截图可用但点击必然返回 `screen_locked`，应直接停在预填好的写信页并提示用户解锁，避免白试。
5. **发送后真实校验**：不要用 `mail.google.com/mail/u/` 判发送成功（写信页 URL 本身就带这个前缀）。必须确认出现「邮件已发送 / Message sent」或写信表单消失且回到收件箱。

## 工具调用方式

所有 OpenCLI 操作都带 `<session>` 位置参数（默认 `gmail`，可通过 `OPENCLI_SESSION` 覆盖）：

```bash
# 推荐：直接打开预填好的 Compose URL（一步到位）
COMPOSE_URL="https://mail.google.com/mail/?view=cm&fs=1&to=recipient%40example.com&su=Hello&body=Line1%0ALine2"
TAB_ID=$(opencli browser gmail open "$COMPOSE_URL" | jq -r '.page')

# 截图核对（用 Read 工具看 PNG 验证收件人/主题/正文）
opencli browser gmail screenshot /tmp/gmail-compose-preview.png --tab "$TAB_ID"

# 点击发送（中文界面；英文回退 --name "Send"）
opencli browser gmail click --role button --name "发送" --tab "$TAB_ID"

# 验证页面状态
opencli browser gmail state --tab "$TAB_ID"
```

## 标准工作流程

### 路径 A：OpenCLI 主链路（Chrome / Edge）

```
1. bash scripts/gmail-compose.sh "<to>" "<subject>" "<body>"   # Compose URL 一步预填 + 截图
2. 人工或视觉检查 /tmp/gmail-compose-preview.png
3. bash scripts/gmail-send.sh "$TAB_ID"                        # 点击发送 + 确认发出
```

### 路径 B：Dia / macOS 降级链路（OpenCLI 报 `No group with specified id` 时）

```
1. bash scripts/gmail-compose.sh --app Dia --body-file /tmp/mail.txt "<to>" "<subject>"
   # 自动用 open -a Dia 打开预填 Compose URL，并检测是否锁屏
2. 若未锁屏：bash scripts/gmail-send.sh --mode cua --app Dia
   # cua-driver 截图定位蓝色「发送」按钮 → 点击 → 再次截图核验 → end_session
3. 若已锁屏：保持写信页打开在 Dia 最前，告知用户解锁后点发送（或解锁后重跑 gmail-send.sh）
```

## 脚本封装（推荐）

所有脚本共享 `scripts/_common.sh`，默认优先调用本机 `opencli`（缺失时回退 `npx -y @jackwener/opencli`），支持环境变量 `OPENCLI_SESSION`（默认 `gmail`）、`OPENCLI_PROFILE`、`GMAIL_BROWSER_APP`。

```bash
# 写信（默认 auto：先试 OpenCLI Compose URL，遇 Dia tabGroup 报错自动回退 open -a Dia）
bash scripts/gmail-compose.sh "recipient@example.com" "主题" "正文"

# 多行正文 + 抄送（推荐 --body-file）
bash scripts/gmail-compose.sh --cc "cc@example.com" --body-file /tmp/body.txt "recipient@example.com" "主题"

# 强制走旧的界面逐项填充模式（仅在需要复用收件箱 tab 时用）
bash scripts/gmail-compose.sh --mode opencli-ui "$TAB_ID" "recipient@example.com" "主题" "正文"

# 发送（OpenCLI 模式）
bash scripts/gmail-send.sh "$TAB_ID"

# 发送（macOS cua-driver 模式，内置锁屏预检与可选空白标签清理）
bash scripts/gmail-send.sh --mode cua --app Dia --cleanup-tabs

# 搜索 / 打开 / 归档 / 截图
bash scripts/gmail-search.sh "$TAB_ID" "from:boss@company.com"
bash scripts/gmail-open-mail.sh "$TAB_ID" 1
bash scripts/gmail-archive.sh "$TAB_ID"
bash scripts/screenshot.sh "$TAB_ID" -o ~/Desktop/gmail.png
```

## 页面状态判断

| 状态 | 判断方法 |
|------|---------|
| **收件箱** | `browser gmail state` 包含 `"收件箱"` 或 `"Inbox"`，且不含 `view=cm` / `tf=cm` |
| **写信窗口** | 包含 `"发送至收件人"` / `"To recipients"` / `"新邮件"` / `"New message"`，或 URL 含 `tf=cm` |
| **邮件详情页** | 包含 `"回复"` 或 `"Reply"` |
| **搜索页** | URL 包含 `#search/` |

## 故障排查速查

| 症状 | 原因 | 解决方法 |
|------|------|---------|
| `No group with specified id` | Dia / ArcCore 不兼容 OpenCLI 的 tabGroup | 用 `gmail-compose.sh --mode app-url --app Dia` + `gmail-send.sh --mode cua --app Dia` |
| `opencli browser gmail bind` 一直绑在旧标签 | Dia 侧边栏多标签/窗口焦点与 `chrome.tabs.query` 不同步 | 不依赖 `bind`，走 Compose URL + `cua-driver` |
| `cua-driver` 报 `screen_locked` | Mac 锁屏或息屏 | 保持 Dia 预填页打开，解锁后重跑 `gmail-send.sh --mode cua` 或手动点发送 |
| AppleScript `execute javascript` 报 `-10006` | Dia 默认未启用 `--enable-applescript-javascript` | AppleScript 仅用于列/切/关标签，发信操作走 `cua-driver` |
| OpenCLI 提示缺少 `<session>` | 旧命令漏写了位置参数 | 统一使用 `opencli browser <session> <cmd>` |

## 相关文档

- `references/gmail-patterns.md` — 元素识别模式（中英文）
- `references/page-states.md` — 页面状态判断指南
- `references/troubleshooting.md` — 深度故障排查（含 Dia、锁屏、OpenCLI 问题）
- `examples/compose-and-send.md` — 端到端写信与发送示例
