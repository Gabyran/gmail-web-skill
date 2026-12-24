# Gmail Web Skill 故障排查

## 快速诊断流程

```
1. opencli doctor
   ├── Daemon + Extension 都 OK，但 Connectivity 报 "No group with specified id"？
   │   └── 常见于 Dia / ArcCore 浏览器 → 切到 macOS 降级路径（见 Q7）
   └── Daemon 未运行或扩展未连接 → opencli daemon restart / 检查浏览器扩展

2. opencli browser gmail state --tab <targetId>
   └── 返回正常页面信息？
       ├── No → 检查 <session> 是否漏传、tab_id 是否有效
       └── Yes → 继续

3. 发送走 cua-driver 时先检查锁屏：
   └── CGSSessionScreenIsLocked == True → 见 Q8
```

## 常见问题

### Q1: "click/fill failed" 错误

**原因**:
- 页面未完全加载或被桌面通知弹窗遮挡
- Gmail 界面语言与脚本预期不同
- Gmail A/B 测试改动了写信窗 DOM

**解决**:
1. 写信优先用 `gmail-compose.sh` 默认的 **Compose URL 预填模式**，跳过点击「写邮件」和逐个 `fill`。
2. 如必须走 UI 交互：
```bash
# 关闭弹窗（中英文）
opencli browser gmail click --role button --name "不用了" --tab "$TAB_ID" 2>/dev/null || \
opencli browser gmail click --role button --name "No thanks" --tab "$TAB_ID" 2>/dev/null
```

### Q2: 发送邮件后被误判成功，或不确定到底发没发出去

**原因**:
- 旧版脚本用 `mail.google.com/mail/u/` 判断回到收件箱，但写信页 URL 本身就包含这段路径，哪怕没点中发送也会误报成功。
- 缺少收件人或主题时，点击发送不会真正发出。

**解决**:
- 新版 `gmail-send.sh` 会先检查「邮件已发送 / Message sent」横幅，再检查写信表单特征（`发送至收件人 / To recipients / 新邮件 / New message`）是否消失且 URL 不再含 `view=cm` / `tf=cm`。
- 若仍不确定，直接看截图或用 `gmail-search.sh` 查 `in:sent`。

### Q3: `fill` 后正文或收件人输入框内容为空

**原因**:
- Gmail 正文区是 `contenteditable` div，收件人是 `combobox`，部分版本下直接 `fill` 不触发内部状态更新。

**解决**:
- **首选**：直接用 `gmail-compose.sh` 的 Compose URL 模式（`?view=cm&fs=1&to=...&su=...&body=...`），Gmail 启动时自动把收件人转为 chip、保留多行正文换行。
- **备选**（`opencli-ui` 模式下）：先 `click` 聚焦再 `fill`。

### Q4: OpenCLI 报错 `<session> is a required positional argument`

**原因**:
- 新版 OpenCLI（v1.8+ / v2.x）把 session 改成 `browser` 后第一个位置参数，旧的 `opencli browser open ...` 或 `opencli browser --session xxx open ...` 都会报错。

**解决**:
```bash
# 正确写法
opencli browser gmail open "https://mail.google.com"

# 如需指定 profile，--profile 放在 browser 之前
opencli --profile default browser gmail open "https://mail.google.com"
```

### Q5: 多语言 Gmail 界面

- Compose URL 预填模式完全不依赖界面语言。
- 搜索、归档、点击发送等 UI 操作已在 `scripts/_common.sh` 内置简体中文和英文匹配；如需西班牙语等第三语言，扩展 `oc_click_i18n` / `oc_fill_i18n` 即可。

### Q6: OpenCLI daemon 无响应或扩展未连接

```bash
opencli doctor
opencli daemon restart
```

若使用独立桌面版 OpenCLIApp，可在菜单栏检查 **Check for Updates** 并确认浏览器扩展已启用且版本匹配。

### Q7: Dia 浏览器报 `No group with specified id` 或 `bind` 粘在旧标签

**现象**:
- `opencli doctor` 显示 `Daemon: running` 且 `Extension: connected`，但 `Connectivity` 失败并报 `No group with specified id`。
- `opencli browser gmail open ...` 直接报 `No group with specified id`。
- `opencli browser gmail bind` 即使在打开新标签后，仍一直返回某个旧标签。
- AppleScript 可以列出、聚焦和关闭 Dia 标签，但 `execute javascript` 会报 `(-10006) requires the --enable-applescript-javascript launch flag`。

**原因**:
- Dia（ArcCore）对 Chrome 的 `tabGroups` 扩展 API 和 `lastFocusedWindow` 活跃标签上报与标准 Chrome 不同。

**解决**:
直接走本 Skill 内置的 macOS 降级路径（`gmail-compose.sh` 在 `auto` 模式下检测到该错误会自动切换）：
```bash
# 1. 用 Dia 原生打开预填好的 Compose URL
bash scripts/gmail-compose.sh --app Dia --body-file /tmp/mail.txt "to@example.com" "Subject"

# 2. 用 cua-driver 截图确认并点击蓝色「发送」按钮
bash scripts/gmail-send.sh --mode cua --app Dia --cleanup-tabs
```

### Q8: macOS 锁屏时 `cua-driver` 报 `screen_locked`

**现象**:
- `cua-driver call get_window_state` 可以正常截图看到写信页，但 `cua-driver call click` 返回 `code: "screen_locked"`。

**原因**:
- macOS 在锁屏、屏保或显示器休眠期间会屏蔽所有应用的无障碍树和鼠标键盘输入，`cua-driver` 会主动拒绝点击。

**解决**:
- `gmail-compose.sh` 和 `gmail-send.sh --mode cua` 已内置 `CGSSessionScreenIsLocked` 预检。
- 锁屏时预填好的写信标签会保留在 Dia 最前面，解锁后直接点左下角蓝色「发送」，或重新执行一次 `bash scripts/gmail-send.sh --mode cua --app Dia` 即可。

## 报告 Bug

提交 Issue 时请附上：
1. `opencli doctor` 输出
2. `bash scripts/screenshot.sh "$TAB_ID" -o /tmp/gmail-debug.png`（或 `/tmp/gmail-cua-before-send.png`）
3. 浏览器类型（Chrome / Edge / Dia）及 Gmail 界面语言
