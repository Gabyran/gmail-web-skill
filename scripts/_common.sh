#!/bin/bash
#
# _common.sh — Gmail Web Skill 公共辅助函数 (OpenCLI + macOS Dia/cua-driver 降级)
#

# 优先使用本机已安装的 opencli，缺失时再回退到 npx
opencli_cmd() {
  if [[ -n "${OPENCLI_BIN:-}" ]]; then
    echo "$OPENCLI_BIN"
  elif command -v opencli >/dev/null 2>&1; then
    command -v opencli
  else
    echo "npx -y @jackwener/opencli"
  fi
}

# 默认 browser session 名称（位置参数，非 profile）
OC_SESSION="${OPENCLI_SESSION:-gmail}"
OC_PROFILE="${OPENCLI_PROFILE:-}"

# 统一调用: opencli [--profile <name>] browser <session> <subcommand> ...
oc_browser() {
  local bin
  bin=$(opencli_cmd)
  local cmd=()
  # shellcheck disable=SC2206
  cmd=($bin)
  if [[ -n "$OC_PROFILE" ]]; then
    cmd+=(--profile "$OC_PROFILE")
  fi
  cmd+=(browser "$OC_SESSION" "$@")
  "${cmd[@]}"
}

# 检测参数是否为 32 位 hex targetId
is_tab_id() {
  [[ "${1:-}" =~ ^[0-9A-Fa-f]{32}$ ]]
}

# 获取或创建 Gmail tab（若传入有效 tab_id 则复用）
gmail_tab() {
  local tid="${1:-}"
  local url="${2:-https://mail.google.com}"
  if [[ -n "$tid" ]] && is_tab_id "$tid"; then
    echo "$tid"
    return 0
  fi
  local out
  if ! out=$(oc_browser open "$url" 2>&1); then
    echo "$out" >&2
    return 1
  fi
  echo "$out" | jq -r '.page // .targetId // empty'
}

# 判断错误是否属于 Dia / ArcCore 的 tabGroup 兼容问题
is_tabgroup_error() {
  grep -qi "No group with specified id" <<<"${1:-}"
}

# 生成标准 Gmail Compose 预填 URL（支持多行正文、cc、bcc，无需逐个定位 DOM）
build_gmail_compose_url() {
  local to="$1"
  local subject="$2"
  local body="${3:-}"
  local cc="${4:-}"
  local bcc="${5:-}"
  python3 - "$to" "$subject" "$body" "$cc" "$bcc" <<'PY'
import sys, urllib.parse
to, su, body, cc, bcc = sys.argv[1:6]
params = [("view", "cm"), ("fs", "1"), ("to", to), ("su", su)]
if cc:
    params.append(("cc", cc))
if bcc:
    params.append(("bcc", bcc))
if body:
    params.append(("body", body))
print("https://mail.google.com/mail/?" + urllib.parse.urlencode(params))
PY
}

# 检查 macOS 是否处于锁屏状态：锁屏返回 0，未锁屏或非 macOS 返回 1
is_macos_screen_locked() {
  [[ "$(uname -s)" == "Darwin" ]] || return 1
  python3 - <<'PY' >/dev/null 2>&1
import sys
try:
    import Quartz
    d = Quartz.CGSessionCopyCurrentDictionary() or {}
    sys.exit(0 if d.get("CGSSessionScreenIsLocked") else 1)
except Exception:
    sys.exit(1)
PY
}

# 探测本机默认 / 运行中的 macOS 浏览器（优先 Dia，其次 Google Chrome）
detect_macos_browser() {
  if [[ -n "${GMAIL_BROWSER_APP:-}" ]]; then
    echo "$GMAIL_BROWSER_APP"
    return 0
  fi
  if pgrep -x "Dia" >/dev/null 2>&1; then
    echo "Dia"
  elif pgrep -x "Google Chrome" >/dev/null 2>&1; then
    echo "Google Chrome"
  elif [[ -d "/Applications/Dia.app" ]]; then
    echo "Dia"
  else
    echo "Google Chrome"
  fi
}

# 清理 Dia 中顺手打开的空白辅助标签（不动任何用户标签）
cleanup_dia_temp_tabs() {
  [[ "$(uname -s)" == "Darwin" ]] || return 0
  pgrep -x "Dia" >/dev/null 2>&1 || return 0
  osascript <<'APPLESCRIPT' >/dev/null 2>&1 || true
tell application "Dia"
  if (count of windows) is 0 then return
  set tabsToClose to {}
  repeat with t in tabs of window 1
    set u to URL of t
    if u is "https://mail.google.com/mail/u/0/?fs=1&tf=cm" then
      set end of tabsToClose to t
    end if
  end repeat
  repeat with t in tabsToClose
    close t
  end repeat
end tell
APPLESCRIPT
}

# 中英文尝试 click（先中后英）
oc_click_i18n() {
  local tab="$1"
  local role="$2"
  local name_zh="$3"
  local name_en="$4"
  if oc_browser click --role "$role" --name "$name_zh" --tab "$tab" >/dev/null 2>&1; then
    return 0
  fi
  oc_browser click --role "$role" --name "$name_en" --tab "$tab" >/dev/null 2>&1
}

# 中英文尝试 fill（先中后英）
oc_fill_i18n() {
  local tab="$1"
  local role="$2"
  local name_zh="$3"
  local name_en="$4"
  local value="$5"
  if oc_browser fill --role "$role" --name "$name_zh" "$value" --tab "$tab" >/dev/null 2>&1; then
    return 0
  fi
  oc_browser fill --role "$role" --name "$name_en" "$value" --tab "$tab" >/dev/null 2>&1
}
