#!/bin/bash
#
# gmail-open-mail.sh — 打开收件箱中的邮件 (OpenCLI 版)
#
# 用法:
#   bash gmail-open-mail.sh [tab_id] [index]
#   bash gmail-open-mail.sh                # 打开第一封
#   bash gmail-open-mail.sh 96D5E7...      # 打开第一封
#   bash gmail-open-mail.sh 96D5E7... 3    # 打开第3封

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

TAB_ID=""
INDEX=1

if [[ $# -ge 2 ]] && is_tab_id "$1"; then
  TAB_ID="$1"
  INDEX="${2:-1}"
elif [[ $# -ge 1 ]] && is_tab_id "$1"; then
  TAB_ID="$1"
elif [[ $# -ge 1 ]]; then
  INDEX="$1"
fi

TAB_ID=$(gmail_tab "$TAB_ID")

echo "=== Gmail Open Mail #$INDEX ==="
echo "Tab ID: $TAB_ID"

MAIL_REFS=$(oc_browser find --css "table tbody tr" --tab "$TAB_ID" 2>/dev/null | jq -r '.entries[].ref // empty')
TARGET_REF=$(echo "$MAIL_REFS" | sed -n "${INDEX}p")

if [[ -z "$TARGET_REF" ]]; then
  echo "Error: Mail #$INDEX not found" >&2
  exit 1
fi

oc_browser click "$TARGET_REF" --tab "$TAB_ID" >/dev/null 2>&1
sleep 1
echo "✅ Opened mail #$INDEX (ref: $TARGET_REF)"
echo "TAB_ID: $TAB_ID"
