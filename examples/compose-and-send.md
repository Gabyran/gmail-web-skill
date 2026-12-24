# 示例：写邮件并发送

## 场景 A：使用脚本一步预填并发送（推荐）

### 1. 准备多行正文文件（可选）

```bash
cat <<'EOF' > /tmp/mail-body.txt
Hi,

Thanks for including me in the December 2026 Open Source Contributor Rewards (#5009)!

Best,
Gabi
EOF
```

### 2. 打开并预填 Gmail 写信页

```bash
# Chrome / Edge 自动走 OpenCLI Compose URL；
# Dia 若遇 `No group with specified id`，自动降级为 `open -a Dia "<compose_url>"`
bash scripts/gmail-compose.sh \
  --body-file /tmp/mail-body.txt \
  "recipient@example.com" \
  "Hello from Gmail Web Skill"
```

### 3. 核对并发送

**OpenCLI 模式（Chrome / Edge）：**
```bash
# 核对 /tmp/gmail-compose-preview.png 无误后发送
bash scripts/gmail-send.sh "$TAB_ID"
```

**macOS Dia + `cua-driver` 降级模式：**
```bash
# 自动执行锁屏预检 → 截图定位蓝色「发送」按钮 → 点击 → 再次截图核验
bash scripts/gmail-send.sh --mode cua --app Dia --cleanup-tabs
```

---

## 场景 B：手动调用 OpenCLI 命令

```bash
# 1. 检查 OpenCLI 连接状态
opencli doctor

# 2. 用 Compose URL 打开预填好的写信页（注意 browser 后必须带 <session> 名）
COMPOSE_URL="https://mail.google.com/mail/?view=cm&fs=1&to=friend%40example.com&su=Hello&body=How%20are%20you%3F"
TAB_ID=$(opencli browser gmail open "$COMPOSE_URL" | jq -r '.page')

# 3. 等待加载并截图确认
sleep 2
opencli browser gmail screenshot /tmp/gmail-preview.png --tab "$TAB_ID"

# 4. 点击发送（中文界面；英文回退 --name "Send"）
opencli browser gmail click --role button --name "发送" --tab "$TAB_ID"

# 5. 验证发送结果（确认横幅出现或写信表单消失）
sleep 3
opencli browser gmail state --tab "$TAB_ID" | grep -iE "邮件已发送|Message sent|收件箱|Inbox"
```
