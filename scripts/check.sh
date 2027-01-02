#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SMOKE_CACHE="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-smoke-cache.XXXXXX")"
trap 'rm -rf "${SMOKE_CACHE}"' EXIT

echo "[1/5] Shared core tests"
"${ROOT_DIR}/tests/run_tests.sh"

echo "[2/5] MCP validation and protocol tests"
python3 -m unittest discover -s "${ROOT_DIR}/tests" -p "test_*.py"

echo "[3/5] Build app and CLI"
"${ROOT_DIR}/build_app.sh"
plutil -lint "${ROOT_DIR}/PinPill.app/Contents/Info.plist" >/dev/null
test -f "${ROOT_DIR}/PinPill.app/Contents/Resources/AppIcon.icns"
test -f "${ROOT_DIR}/PinPill.app/Contents/Resources/LucideIcons/inbox.svg"
test -f "${ROOT_DIR}/PinPill.app/Contents/Resources/LucideIcons/bookmark.svg"
test -f "${ROOT_DIR}/PinPill.app/Contents/Resources/LucideIcons/clipboard.svg"
test -f "${ROOT_DIR}/PinPill.app/Contents/Resources/LucideIcons/LICENSE"
test "$(plutil -extract CFBundleShortVersionString raw "${ROOT_DIR}/PinPill.app/Contents/Info.plist")" = "$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"

echo "[4/5] Verify app signature"
codesign --verify --deep --strict --verbose=2 "${ROOT_DIR}/PinPill.app"

echo "[5/5] Isolated CLI smoke test"
export PINPILL_CACHE_DIR="${SMOKE_CACHE}"
CAPTURE_JSON="$("${ROOT_DIR}/bin/pinpill-core" capture \
  --file "${ROOT_DIR}/previews/01-main.png" \
  --mode text \
  --no-clipboard)"
printf '%s' "${CAPTURE_JSON}" | jq -e '
  .id | startswith("cap_")
' >/dev/null
printf '%s' "${CAPTURE_JSON}" | jq -e '
  .extraction.mode == "text_only"
  and .copiedToClipboard == false
' >/dev/null
"${ROOT_DIR}/bin/pinpill-core" list 1 | jq -e 'length == 1' >/dev/null
"${ROOT_DIR}/bin/pinpill-core" clear | jq -e '.status == "cleared"' >/dev/null
if [ -f "${SMOKE_CACHE}/index.json" ]; then
  echo "Cache index was not cleared."
  exit 1
fi

echo "All checks passed."
