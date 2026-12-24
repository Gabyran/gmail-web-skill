#!/bin/bash
#
# gmail-compose.sh — 在 Gmail 网页版预填一封邮件（默认 Compose URL 一步预填，支持 OpenCLI + macOS 浏览器降级）
#
# 用法:
#   bash gmail-compose.sh [options] [tab_id] <to> <subject> [body]
#
# 示例:
#   bash gmail-compose.sh "xxx@gmail.com" "Hello" "This is a test email"
#   bash gmail-compose.sh --body-file /tmp/mail.txt "xxx@gmail.com" "Subject"
#   bash gmail-compose.sh --cc "cc@example.com" --app Dia "xxx@gmail.com" "Hello" "Body"
#   bash gmail-compose.sh --mode opencli-ui "96D5E7..." "xxx@gmail.com" "Hello" "Body"
#
# 选项:
#   --cc <addr>          抄送地址（逗号分隔）
#   --bcc <addr>         密送地址（逗号分隔）
#   --body-file <path>   从文件读取正文（传 - 从 stdin 读取，适合多行邮件）
#   --mode <mode>        auto（默认）| opencli-url | opencli-ui | app-url
#   --app <name>         macOS 浏览器应用名（如 Dia / "Google Chrome"），用于 app-url 或降级
#   --background         macOS open -g 后台打开（仅 app-url / 降级时生效）
#   -h, --help           显示帮助

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

usage() {
  sed -n '3,21p' "$0" | sed 's/^# \{0,1\}//'
}

MODE="auto"
APP_NAME=""
CC=""
BCC=""
BODY_FILE=""
OPEN_BG=false
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cc) CC="$2"; shift 2 ;;
    --bcc) BCC="$2"; shift 2 ;;
    --body-file) BODY_FILE="$2"; shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    --app) APP_NAME="$2"; shift 2 ;;
    --background) OPEN_BG=true; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; POSITIONAL+=("$@"); break ;;
    -*) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    *) POSITIONAL+=("$1"); shift ;;
  esac
done

TAB_ID=""
TO=""
SUBJECT=""
BODY=""

if [[ ${#POSITIONAL[@]} -ge 3 ]] && is_tab_id "${POSITIONAL[0]}"; then
  TAB_ID="${POSITIONAL[0]}"
  TO="${POSITIONAL[1]}"
  SUBJECT="${POSITIONAL[2]}"
  BODY="${POSITIONAL[3]:-}"
elif [[ ${#POSITIONAL[@]} -ge 2 ]]; then
  TO="${POSITIONAL[0]}"
  SUBJECT="${POSITIONAL[1]}"
  BODY="${POSITIONAL[2]:-}"
else
  usage >&2
  exit 1
fi

if [[ -n "$BODY_FILE" ]]; then
  if [[ "$BODY_FILE" == "-" ]]; then
    BODY="$(cat)"
  else
    BODY="$(cat "$BODY_FILE")"
  fi
fi

if [[ -z "$TO" || -z "$SUBJECT" ]]; then
  usage >&2
  exit 1
fi

oc_fill_body() {
  local tab="$1"
  local value="$2"
  local body_ref
  body_ref=$(oc_browser find --role textbox --name "邮件正文" --tab "$tab" 2>/dev/null | jq -r '.entries[] | select(.visible == true) | .ref' | head -n 1 || true)
  if [[ -z "$body_ref" ]]; then
    body_ref=$(oc_browser find --role textbox --name "Message body" --tab "$tab" 2>/dev/null | jq -r '.entries[] | select(.visible == true) | .ref' | head -n 1 || true)
  fi
  if [[ -z "$body_ref" ]]; then
    echo "Error: body field not found" >&2
    return 1
  fi
  oc_browser fill "$body_ref" "$value" --tab "$tab" >/dev/null
}

open_via_macos_app() {
  local url="$1"
  local app="${APP_NAME:-$(detect_macos_browser)}"
  local open_args=()
  [[ "$OPEN_BG" == true ]] && open_args+=(-g)
  open_args+=(-a "$app" "$url")
  open "${open_args[@]}"
  echo "Opened pre-filled Gmail compose page in macOS app: $app"
  if is_macos_screen_locked; then
    echo "⚠️  macOS screen is currently locked; cua-driver cannot click Send until unlocked."
    echo "    The compose tab is already filled and ready in $app."
  else
    echo "Next: review the compose tab or run: bash scripts/gmail-send.sh --mode cua --app \"$app\""
  fi
}

echo "=== Gmail Compose ==="
echo "To: $TO"
[[ -n "$CC" ]] && echo "Cc: $CC"
[[ -n "$BCC" ]] && echo "Bcc: $BCC"
echo "Subject: $SUBJECT"
echo "Mode: $MODE"
echo ""

COMPOSE_URL=$(build_gmail_compose_url "$TO" "$SUBJECT" "$BODY" "$CC" "$BCC")

case "$MODE" in
  app-url)
    open_via_macos_app "$COMPOSE_URL"
    exit 0
    ;;
  opencli-url|auto)
    OPEN_OUT=""
    if OPEN_OUT=$(oc_browser open "$COMPOSE_URL" 2>&1); then
      TAB_ID=$(echo "$OPEN_OUT" | jq -r '.page // .targetId // empty' 2>/dev/null || true)
      if [[ -n "$TAB_ID" ]]; then
        sleep 2
        oc_browser screenshot /tmp/gmail-compose-preview.png --tab "$TAB_ID" >/dev/null 2>&1 || true
        echo "✅ Compose URL opened and pre-filled via OpenCLI."
        echo "Preview: /tmp/gmail-compose-preview.png"
        echo "TAB_ID: $TAB_ID"
        exit 0
      fi
    fi

    if [[ "$MODE" == "auto" ]] && [[ "$(uname -s)" == "Darwin" ]] && is_tabgroup_error "$OPEN_OUT"; then
      echo "⚠️  OpenCLI hit browser tabGroup limitation ('No group with specified id', common in Dia)." >&2
      echo "    Falling back to macOS native open with pre-filled Compose URL..." >&2
      open_via_macos_app "$COMPOSE_URL"
      exit 0
    fi

    echo "Error: OpenCLI failed to open Compose URL:" >&2
    echo "$OPEN_OUT" >&2
    exit 1
    ;;
  opencli-ui)
    TAB_ID=$(gmail_tab "$TAB_ID")
    echo "Tab ID: $TAB_ID"

    echo "Clicking 'Compose'..."
    oc_click_i18n "$TAB_ID" "button" "写邮件" "Compose"
    sleep 1

    echo "Filling recipient..."
    oc_fill_i18n "$TAB_ID" "combobox" "收件人" "To" "$TO"

    echo "Filling subject..."
    oc_fill_i18n "$TAB_ID" "textbox" "主题" "Subject" "$SUBJECT"

    if [[ -n "$BODY" ]]; then
      echo "Filling body..."
      oc_fill_body "$TAB_ID" "$BODY"
    fi

    oc_browser screenshot /tmp/gmail-compose-preview.png --tab "$TAB_ID" >/dev/null 2>&1 || true
    echo "✅ Compose ready via OpenCLI UI fill."
    echo "Preview: /tmp/gmail-compose-preview.png"
    echo "TAB_ID: $TAB_ID"
    ;;
  *)
    echo "Error: unknown --mode '$MODE' (expected auto|opencli-url|opencli-ui|app-url)" >&2
    exit 1
    ;;
esac
