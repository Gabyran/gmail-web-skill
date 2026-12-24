# Gmail 页面状态判断指南

> 通过 `opencli browser <session> state --tab <targetId>`（或 `cua-driver` 窗口标题/截图）判断当前 Gmail 所处状态，决定下一步操作。

## 状态列表

### 状态 1: 未登录 / 登录页

**特征**:
- URL 跳转到 `https://accounts.google.com/...`
- 页面出现 `"登录"` / `"Sign in"` 及邮箱/密码输入框

**处理**:
Gmail 登录有反自动化校验，提示用户在浏览器中手动登录后重试。

---

### 状态 2: 收件箱（主界面）

**特征**:
- URL: `https://mail.google.com/mail/u/0/#inbox`（且不含 `view=cm` / `tf=cm`）
- `state` 中包含 `"写邮件"` / `"Compose"` 和 `"收件箱"` / `"Inbox"`

**可执行操作**:
- 写邮件（推荐直接打开 Compose URL，或点击「写邮件」）
- 搜索邮件 / 打开邮件 / 归档

---

### 状态 3: 全屏写信页（Compose URL 打开）或浮层写信窗口

**特征**:
- URL 包含 `view=cm` 或 `tf=cm`（全屏写信页），窗口标题为 `写邮件 - <email> - Gmail` / `Compose - <email> - Gmail`
- 或 `state` 中包含 `"发送至收件人"` / `"To recipients"` / `"新邮件"` / `"New message"`

**注意**:
- 全屏写信页的 URL 同样以 `https://mail.google.com/mail/u/0/` 开头，**不要仅凭该 URL 前缀判断邮件已发送**。

**可执行操作**:
- 核对收件人芯片、主题与正文（建议截图确认）
- 点击蓝色「发送 / Send」按钮

---

### 状态 4: 已发送确认态

**特征**:
- 页面出现 `"邮件已发送"` / `"Message sent"` 提示条，或全屏写信页跳转/关闭、浮层写信表单消失并回到收件箱。

---

### 状态 5: 邮件详情页

**特征**:
- URL 包含 `#inbox/<msgId>` 或 `#all/<msgId>`
- `state` 中包含 `"回复"` / `"Reply"`

---

### 状态 6: 搜索结果页

**特征**:
- URL 包含 `#search/`

---

## 状态判断示例（OpenCLI）

```bash
STATE=$(opencli browser gmail state --tab "$TAB_ID" 2>/dev/null || true)

if echo "$STATE" | grep -qiE "(邮件已发送|Message sent)"; then
  echo "State: SENT"
elif echo "$STATE" | grep -qiE "(发送至收件人|To recipients|新邮件|New message|view=cm|tf=cm)"; then
  echo "State: COMPOSE"
elif echo "$STATE" | grep -qiE "(回复|Reply)"; then
  echo "State: MAIL_DETAIL"
elif echo "$STATE" | grep -qiE "(收件箱|Inbox)"; then
  echo "State: INBOX"
else
  echo "State: UNKNOWN"
fi
```
