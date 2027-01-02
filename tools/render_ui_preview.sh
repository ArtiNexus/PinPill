#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREVIEW_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-preview.XXXXXX")"
trap 'rm -rf "${PREVIEW_BUILD_DIR}"' EXIT

BASE_APP="${ROOT_DIR}/PinPill.app"
if [ ! -d "${BASE_APP}" ]; then
  echo "PinPill.app is missing; run build_app.sh first."
  exit 1
fi

PREVIEW_APP="${PREVIEW_BUILD_DIR}/PinPill.app"
cp -R "${BASE_APP}" "${PREVIEW_APP}"
cp "${ROOT_DIR}/tools/render_ui_preview.swift" "${PREVIEW_BUILD_DIR}/main.swift"

APP_SOURCES=(
  "${ROOT_DIR}/src/PinPillCore.swift"
  "${ROOT_DIR}/src/FrontmostContext.swift"
  "${ROOT_DIR}/src/AppRegistry.swift"
  "${ROOT_DIR}/src/AppStores.swift"
  "${ROOT_DIR}/src/CapturePipeline.swift"
  "${ROOT_DIR}/src/AutoSend.swift"
  "${ROOT_DIR}/src/CaptureOverlay.swift"
  "${ROOT_DIR}/src/PinPillCursor.swift"
  "${ROOT_DIR}/src/PinPillNotificationStyle.swift"
  "${ROOT_DIR}/src/ToastHUD.swift"
  "${ROOT_DIR}/src/PinPillTheme.swift"
  "${ROOT_DIR}/src/MenuPopoverController.swift"
  "${ROOT_DIR}/src/PinPillApp.swift"
)

swiftc -D PINPILL_PREVIEW_RENDERER \
  "${APP_SOURCES[@]}" \
  "${PREVIEW_BUILD_DIR}/main.swift" \
  -o "${PREVIEW_APP}/Contents/MacOS/PinPill" \
  -framework Cocoa \
  -framework Carbon \
  -framework CoreGraphics \
  -framework ImageIO \
  -framework ScreenCaptureKit \
  -framework UniformTypeIdentifiers \
  -framework Vision

codesign --force --deep --sign - "${PREVIEW_APP}"
mkdir -p "${ROOT_DIR}/previews"
"${PREVIEW_APP}/Contents/MacOS/PinPill" "${ROOT_DIR}/previews"
