#!/bin/bash
#
# screenshot.sh — 截取 Gmail 页面截图 (OpenCLI 版)
#
# 用法:
#   bash screenshot.sh [tab_id]
#   bash screenshot.sh 96D5E7... -o ~/Desktop/gmail.png
#   bash screenshot.sh 96D5E7... -o ~/Desktop/gmail.png -f

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

OUTPUT_PATH=""
TAB_ID=""
FULL_PAGE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -o) OUTPUT_PATH="$2"; shift 2 ;;
    -f) FULL_PAGE=true; shift ;;
    -h|--help) echo "Usage: $(basename "$0") <tab_id> [-o path] [-f]"; exit 0 ;;
    *)
      if [[ -z "$TAB_ID" ]] && is_tab_id "$1"; then
        TAB_ID="$1"
      fi
      shift
      ;;
  esac
done

if [[ -z "$OUTPUT_PATH" ]]; then
  mkdir -p /tmp/gmail-web-skill/screenshots
  TIMESTAMP=$(date +%Y%m%d_%H%M%S)
  OUTPUT_PATH="/tmp/gmail-web-skill/screenshots/${TIMESTAMP}.png"
fi

if [[ -z "$TAB_ID" ]]; then
  echo "Error: No tab_id provided. Open Gmail first or pass a tab_id." >&2
  exit 1
fi

OPTS=()
[[ "$FULL_PAGE" == true ]] && OPTS+=(--full-page)

oc_browser screenshot "$OUTPUT_PATH" "${OPTS[@]}" --tab "$TAB_ID" >/dev/null 2>&1
echo "$OUTPUT_PATH"
