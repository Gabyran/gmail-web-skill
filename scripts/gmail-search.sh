#!/bin/bash
#
# gmail-search.sh — 在 Gmail 中搜索邮件 (OpenCLI 版)
#
# 用法:
#   bash gmail-search.sh [tab_id] <query>
#   bash gmail-search.sh "from:boss@company.com"
#   bash gmail-search.sh "96D5E7..." "from:boss@company.com"

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

TAB_ID=""
QUERY=""

if [[ $# -ge 2 ]] && is_tab_id "$1"; then
  TAB_ID="$1"
  QUERY="$2"
elif [[ $# -ge 1 ]]; then
  QUERY="$1"
else
  echo "Usage: $(basename "$0") [tab_id] <query>" >&2
  exit 1
fi

if [[ -z "$QUERY" ]]; then
  echo "Usage: $(basename "$0") [tab_id] <query>" >&2
  exit 1
fi

TAB_ID=$(gmail_tab "$TAB_ID")

echo "=== Gmail Search ==="
echo "Query: $QUERY"
echo "Tab ID: $TAB_ID"

echo "Filling search box..."
oc_fill_i18n "$TAB_ID" "textbox" "搜索邮件" "Search mail" "$QUERY"

echo "Pressing Enter..."
oc_browser keys Enter --tab "$TAB_ID" >/dev/null 2>&1

sleep 2
echo "✅ Search executed. Check browser for results."
echo "TAB_ID: $TAB_ID"
