#!/bin/bash
#
# gmail-send.sh — 发送当前写信窗口中的邮件（支持 OpenCLI 与 macOS cua-driver 降级）
#
# 用法:
#   bash gmail-send.sh [options] [tab_id]
#
# 示例:
#   bash gmail-send.sh 96D5E775...
#   bash gmail-send.sh --mode cua --app Dia
#
# 选项:
#   --mode <mode>    opencli（默认）| cua
#   --app <name>     cua 模式下的浏览器应用名（默认自动探测 Dia / Google Chrome）
#   --delivery <m>   cua 点击投递模式: background（默认）| foreground
#   --cleanup-tabs   发送前清理 Dia 中残留的空白写信标签
#   -h, --help       显示帮助

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

usage() {
  sed -n '3,18p' "$0" | sed 's/^# \{0,1\}//'
}

MODE="opencli"
APP_NAME=""
DELIVERY_MODE="background"
CLEANUP_TABS=false
TAB_ID=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode) MODE="$2"; shift 2 ;;
    --app) APP_NAME="$2"; shift 2 ;;
    --delivery) DELIVERY_MODE="$2"; shift 2 ;;
    --cleanup-tabs) CLEANUP_TABS=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    *) TAB_ID="$1"; shift ;;
  esac
done

send_via_cua() {
  if ! command -v cua-driver >/dev/null 2>&1; then
    echo "Error: cua-driver not found in PATH." >&2
    exit 1
  fi

  if is_macos_screen_locked; then
    echo "❌ macOS screen is locked (CGSSessionScreenIsLocked=True)." >&2
    echo "   cua-driver cannot send clicks while locked. Unlock the Mac and re-run, or click Send manually." >&2
    exit 2
  fi

  local app="${APP_NAME:-$(detect_macos_browser)}"
  if [[ "$CLEANUP_TABS" == true && "$app" == "Dia" ]]; then
    cleanup_dia_temp_tabs
  fi

  python3 - "$app" "$DELIVERY_MODE" <<'PY'
import base64, json, subprocess, sys, time
from PIL import Image

app_name, delivery = sys.argv[1], sys.argv[2]
session = "gmail-web-skill-send"

def cua(tool, args):
    p = subprocess.run(
        ["cua-driver", "call", tool, json.dumps(args)],
        capture_output=True, text=True
    )
    return p.returncode, p.stdout, p.stderr

try:
    rc, out, err = cua("list_apps", {})
    if rc != 0:
        raise RuntimeError(f"list_apps failed: {out or err}")
    apps = json.loads(out).get("apps", [])
    match = next(
        (a for a in apps if a.get("running", True) and (a.get("name") == app_name or a.get("app_name") == app_name)),
        None,
    )
    if not match:
        raise RuntimeError(f"App '{app_name}' not found running.")
    pid = match["pid"]

    rc, out, err = cua("list_windows", {"pid": pid})
    if rc != 0:
        raise RuntimeError(f"list_windows failed: {out or err}")
    wins = [
        w for w in json.loads(out).get("windows", [])
        if (w.get("bounds") or {}).get("width", 0) >= 200 and (w.get("bounds") or {}).get("height", 0) >= 200
    ]
    win = next(
        (w for w in wins if any(k in (w.get("title") or "") for k in ("写邮件", "Compose", "Gmail"))),
        wins[0] if wins else None,
    )
    if not win:
        raise RuntimeError(f"No visible window found for {app_name}.")
    wid = win["window_id"]

    rc, out, err = cua("get_window_state", {
        "session": session,
        "pid": pid,
        "window_id": wid,
        "include_accessibility_tree": False,
        "include_screenshot": True,
    })
    if rc != 0:
        raise RuntimeError(f"get_window_state failed: {out or err}")
    state = json.loads(out)
    img_path = "/tmp/gmail-cua-before-send.png"
    with open(img_path, "wb") as f:
        f.write(base64.b64decode(state["screenshot_png_b64"]))

    im = Image.open(img_path).convert("RGB")
    w, h = im.size
    px = im.load()
    xs, ys = [], []
    # Gmail 底部工具栏左侧蓝色 "发送 / Send" 胶囊按钮
    for y in range(int(h * 0.85), h):
        for x in range(int(w * 0.15), int(w * 0.45)):
            r, g, b = px[x, y]
            if b > 140 and (b - r) > 60:
                xs.append(x)
                ys.append(y)
    if not xs:
        raise RuntimeError(f"Could not locate blue Send button in {img_path}")

    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    # 按钮右侧约 25% 是定时发送下拉箭头，点击左侧 35% 的文字主区
    send_x = int(min_x + (max_x - min_x) * 0.35)
    send_y = int((min_y + max_y) / 2)

    print(f"Clicking Send in {app_name} (window {wid}) at ({send_x}, {send_y}) via {delivery}...")
    rc, out, err = cua("click", {
        "session": session,
        "pid": pid,
        "window_id": wid,
        "x": send_x,
        "y": send_y,
        "capture_id": state["capture_id"],
        "delivery_mode": delivery,
    })
    if rc != 0:
        raise RuntimeError(f"click failed: {out or err}")

    time.sleep(3)
    rc, out, err = cua("get_window_state", {
        "session": session,
        "pid": pid,
        "window_id": wid,
        "include_accessibility_tree": False,
        "include_screenshot": True,
    })
    if rc == 0:
        after = json.loads(out)
        with open("/tmp/gmail-cua-after-send.png", "wb") as f:
            f.write(base64.b64decode(after["screenshot_png_b64"]))
        title = after.get("window_title", "")
        print(f"After send window title: {title}")
        print("After screenshot saved to: /tmp/gmail-cua-after-send.png")
finally:
    cua("end_session", {"session": session})
PY
}

echo "=== Gmail Send ==="
echo "Mode: $MODE"

if [[ "$MODE" == "cua" ]]; then
  send_via_cua
  exit 0
fi

TAB_ID=$(gmail_tab "$TAB_ID")
echo "Tab ID: $TAB_ID"

echo "Clicking Send..."
oc_click_i18n "$TAB_ID" "button" "发送" "Send"

sleep 3

echo "Verifying..."
STATE=$(oc_browser state --tab "$TAB_ID" 2>/dev/null || true)

if echo "$STATE" | grep -qiE "(邮件已发送|Message sent)"; then
  echo "✅ Email sent (confirmation banner detected)."
elif echo "$STATE" | grep -qiE "(发送至收件人|To recipients|新邮件|New message)"; then
  echo "❌ Compose form is still open; email may NOT have been sent. Check browser." >&2
  exit 1
elif echo "$STATE" | grep -qiE "(收件箱|Inbox)" && ! echo "$STATE" | grep -qiE "(view=cm|tf=cm)"; then
  echo "✅ Email sent (returned to Inbox)."
else
  echo "⚠️  Could not confirm sent state automatically; please verify in Sent folder." >&2
  exit 1
fi

echo "TAB_ID: $TAB_ID"
