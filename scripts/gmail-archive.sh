#!/bin/bash
#
# gmail-archive.sh — 归档选中的邮件 (OpenCLI 版)
#
# 用法:
#   bash gmail-archive.sh [tab_id]
#   bash gmail-archive.sh 96D5E775...

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

TAB_ID="${1:-}"
TAB_ID=$(gmail_tab "$TAB_ID")

echo "=== Gmail Archive ==="
echo "Tab ID: $TAB_ID"

echo "Archiving..."
oc_browser eval "document.dispatchEvent(new KeyboardEvent('keydown',{key:'e',code:'KeyE',ctrlKey:false,metaKey:false,bubbles:true}))" --tab "$TAB_ID" >/dev/null 2>&1

sleep 1
echo "✅ Archive command sent."
echo "TAB_ID: $TAB_ID"
