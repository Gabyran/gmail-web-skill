# Gmail Web Skill

> 通过浏览器控制 Gmail 网页版，复用用户已有的登录态完成邮件操作。
>
> ⚠️ **这是 Gmail 网页版（Web UI）自动化，不是 Gmail API。** 不需要 API Key，直接使用浏览器中的登录状态。

## 特性

- **Compose URL 一步预填**：写信默认通过 `mail.google.com/mail/?view=cm&fs=1&...` 预填收件人、抄送、主题和多行正文，不挑中英文界面，避开 `contenteditable` 输入兼容性问题
- **OpenCLI 主链路 + macOS Dia / `cua-driver` 自动降级**：Chrome/Edge 直接走 OpenCLI；Dia 遇到 `No group with specified id` 自动切到原生打开 + `cua-driver` 截图确认与点击发送
- **锁屏预检与发送核验**：`cua-driver` 发送前先检测 macOS 锁屏状态；发送后验证横幅或写信表单关闭，避免假阳性
- 覆盖写信、发送、搜索、打开邮件、归档、截图常用操作

## 快速开始

### 前置条件

1. 安装 [OpenCLI](https://opencli.info)（含浏览器扩展 + daemon）
2. 浏览器中已登录 Gmail
3. 已安装 `jq`、`python3`（若在 macOS 使用 Dia + `cua-driver` 降级，还需 `cua-driver` 和 Python `Pillow`）

```bash
# 验证 OpenCLI 状态
opencli doctor

# 如果 daemon 异常，重启之
opencli daemon restart
```

### 安装本 Skill

```bash
git clone https://github.com/Gabyran/gmail-web-skill.git
cd gmail-web-skill

# 可选：链接到本机 Agent skills 目录
ln -s "$(pwd)" ~/.agents/skills/gmail-web-skill
```

### 使用示例

```bash
# 推荐：一步预填（OpenCLI 正常走浏览器扩展，Dia 遇 tabGroup 限制自动降级）
bash scripts/gmail-compose.sh "friend@example.com" "Hello" "How are you?"

# 多行正文用 --body-file，支持 --cc / --bcc
bash scripts/gmail-compose.sh --cc "team@example.com" --body-file /tmp/mail.txt "friend@example.com" "Hello"

# 发送（OpenCLI 模式，传入上一步返回的 TAB_ID）
bash scripts/gmail-send.sh "$TAB_ID"

# 发送（macOS Dia + cua-driver 降级模式）
bash scripts/gmail-send.sh --mode cua --app Dia --cleanup-tabs

# 搜索邮件
bash scripts/gmail-search.sh "$TAB_ID" "from:boss@company.com"

# 截图当前页面
bash scripts/screenshot.sh "$TAB_ID" -o ~/Desktop/gmail.png
```

## 项目结构

```
gmail-web-skill/
├── SKILL.md                    # AI Agent 使用手册（工作流 + 命令参考）
├── README.md                   # 本项目介绍
├── LICENSE                     # MIT License
├── CONTRIBUTING.md             # 贡献指南
├── scripts/
│   ├── _common.sh              # OpenCLI 调用、Compose URL 生成、锁屏检测与 Dia 辅助函数
│   ├── gmail-compose.sh        # 写信（Compose URL 预填 + OpenCLI UI 模式 + macOS 降级）
│   ├── gmail-send.sh           # 发送（OpenCLI + macOS cua-driver 降级 + 真实发送校验）
│   ├── gmail-search.sh         # 搜索
│   ├── gmail-archive.sh        # 归档
│   ├── gmail-open-mail.sh      # 打开邮件
│   └── screenshot.sh           # 截图
├── references/
│   ├── gmail-patterns.md       # 元素识别模式（中英文）
│   ├── page-states.md          # 页面状态判断指南
│   └── troubleshooting.md      # 故障排查（含 Dia、锁屏与 OpenCLI 语法问题）
└── examples/
    └── compose-and-send.md     # 完整写信与发送示例
```

## 核心设计原则

1. **Compose URL 优先** — 能用标准 URL 参数一次性预填的内容，不靠多步 DOM 点击和 `contenteditable` 模拟输入。
2. **语义定位兜底** — 需要交互点击或搜索时，使用 `opencli browser <session>` 的 `--role` + `--name` 语义定位。
3. **不靠 URL 前缀瞎猜成功** — 发送后必须确认横幅出现或写信窗口消失，避免 `mail.google.com/mail/u/` 造成的误判。
4. **明确降级边界** — Dia tabGroup 报错或 macOS 锁屏时给出清晰原因与下一步，不反复盲试。

## 支持的 Gmail 界面语言

- Compose URL 预填模式：语言无关（任意界面语言均可）
- OpenCLI 语义操作模式：中文（简体）与 English（其他语言可扩展 `scripts/_common.sh` 中的匹配词）

## 限制

- 仅支持 Gmail 网页版（`mail.google.com`）
- 无法处理 CAPTCHA 或二次验证（需用户手动介入）
- macOS 锁屏状态下 `cua-driver` 只能截图、不能投递点击，需解锁后发送
- 大型附件上传建议直接手动在已预填的写信页拖入

## 同类项目对比

| 项目 | 方式 | 需要 API Key | 复用登录态 | 适用场景 |
|------|------|:-----------:|:---------:|---------|
| **Gmail Web Skill** | 浏览器自动化 | ❌ | ✅ | 个人日常邮件操作 |
| Gmail API | REST API | ✅ | ❌ | 程序化批量处理 |
| browser-use | Playwright | ❌ | ✅ | 通用浏览器自动化 |
| Stagehand | AI+Playwright | ❌ | ✅ | 复杂网页任务 |

## 贡献

欢迎提交 Issue 和 PR！详见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## License

MIT License — 详见 [LICENSE](LICENSE)。
