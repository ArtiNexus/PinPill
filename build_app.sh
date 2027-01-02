#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="${ROOT_DIR}/PinPill.app"
MACOS_DIR="${APP_DIR}/Contents/MacOS"
RES_DIR="${APP_DIR}/Contents/Resources"
APP_VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
APP_BUILD="${PINPILL_BUILD_NUMBER:-$(git -C "${ROOT_DIR}" rev-list --count HEAD 2>/dev/null || echo 1)}"

rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RES_DIR}"

LOGO_SRC="${ROOT_DIR}/resources/macsky_logo.png"
if [ -f "${LOGO_SRC}" ]; then
  cp "${LOGO_SRC}" "${RES_DIR}/macsky_logo.png"
  echo "Bundled macsky_logo.png"
fi

LOGO_ORANGE_SRC="${ROOT_DIR}/resources/macsky_logo_orange.png"
if [ -f "${LOGO_ORANGE_SRC}" ]; then
  cp "${LOGO_ORANGE_SRC}" "${RES_DIR}/macsky_logo_orange.png"
  echo "Bundled macsky_logo_orange.png"
fi

ICON_SRC="${ROOT_DIR}/resources/AppIcon.icns"
if [ -f "${ICON_SRC}" ]; then
  cp "${ICON_SRC}" "${RES_DIR}/AppIcon.icns"
  echo "Bundled AppIcon.icns"
fi

LUCIDE_ICON_SRC="${ROOT_DIR}/resources/icons/lucide"
if [ -d "${LUCIDE_ICON_SRC}" ]; then
  cp -R "${LUCIDE_ICON_SRC}" "${RES_DIR}/LucideIcons"
  echo "Bundled Lucide Icons (ISC + Feather MIT)"
fi

cat > "${APP_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>PinPill</string>
  <key>CFBundleIdentifier</key>
  <string>com.pinpill.app</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>PinPill</string>
  <key>CFBundleDisplayName</key>
  <string>PinPill</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleShortVersionString</key>
  <string>${APP_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${APP_BUILD}</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.productivity</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSScreenCaptureUsageDescription</key>
  <string>PinPill 需要录屏权限以在按下 ⌘⇧2 时定格当前页面并识别你划选的区域。</string>
  <key>NSHumanReadableCopyright</key>
  <string>Copyright © 2026 ArtiNexus. MIT License.</string>
</dict>
</plist>
EOF

CLI_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-cli.XXXXXX")"
APP_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-app.XXXXXX")"
trap 'rm -rf "${CLI_BUILD_DIR}" "${APP_BUILD_DIR}"' EXIT
HOST_ARCH="$(uname -m)"
if [ "${PINPILL_UNIVERSAL:-0}" = "1" ]; then
  if [ "${HOST_ARCH}" = "arm64" ]; then ARCHS=("arm64" "x86_64"); else ARCHS=("x86_64" "arm64"); fi
else
  ARCHS=("${HOST_ARCH}")
fi

echo "Compiling pinpill-core CLI (${ARCHS[*]})..."
mkdir -p "${ROOT_DIR}/bin"
cp "${ROOT_DIR}/src/pinpill-core.swift" "${CLI_BUILD_DIR}/main.swift"
CLI_BINARIES=()
for arch in "${ARCHS[@]}"; do
  output="${CLI_BUILD_DIR}/pinpill-core-${arch}"
  swiftc -O -target "${arch}-apple-macos14.0" \
    "${ROOT_DIR}/src/PinPillCore.swift" \
    "${ROOT_DIR}/src/FrontmostContext.swift" \
    "${CLI_BUILD_DIR}/main.swift" \
    -o "${output}"
  CLI_BINARIES+=("${output}")
done
if [ "${#CLI_BINARIES[@]}" -gt 1 ]; then
  lipo -create "${CLI_BINARIES[@]}" -output "${ROOT_DIR}/bin/pinpill-core"
else
  cp "${CLI_BINARIES[0]}" "${ROOT_DIR}/bin/pinpill-core"
fi

echo "Compiling PinPill.app (${ARCHS[*]})..."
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
APP_BINARIES=()
for arch in "${ARCHS[@]}"; do
  output="${APP_BUILD_DIR}/PinPill-${arch}"
  swiftc -O -target "${arch}-apple-macos14.0" \
    -parse-as-library \
    "${APP_SOURCES[@]}" \
    -o "${output}" \
    -framework Cocoa \
    -framework Carbon \
    -framework CoreGraphics \
    -framework ImageIO \
    -framework ScreenCaptureKit \
    -framework UniformTypeIdentifiers \
    -framework Vision
  APP_BINARIES+=("${output}")
done
if [ "${#APP_BINARIES[@]}" -gt 1 ]; then
  lipo -create "${APP_BINARIES[@]}" -output "${MACOS_DIR}/PinPill"
else
  cp "${APP_BINARIES[0]}" "${MACOS_DIR}/PinPill"
fi

SIGN_IDENTITY="${PINPILL_CODESIGN_IDENTITY:-}"
SIGN_KEYCHAIN="${PINPILL_CODESIGN_KEYCHAIN:-}"
LOCAL_KEYCHAIN="${HOME}/Library/Keychains/pinpill-dev.keychain-db"
LOCAL_KEYCHAIN_PASSWORD_FILE="${HOME}/.config/pinpill/dev-keychain-password"
if [ -z "${SIGN_IDENTITY}" ] \
  && [ -f "${LOCAL_KEYCHAIN}" ] \
  && [ -f "${LOCAL_KEYCHAIN_PASSWORD_FILE}" ]; then
  LOCAL_KEYCHAIN_PASSWORD="$(cat "${LOCAL_KEYCHAIN_PASSWORD_FILE}")"
  if security unlock-keychain -p "${LOCAL_KEYCHAIN_PASSWORD}" "${LOCAL_KEYCHAIN}" >/dev/null 2>&1 \
    && security find-identity -p codesigning "${LOCAL_KEYCHAIN}" 2>/dev/null | grep -q '"PinPill Local Dev"'; then
    SIGN_IDENTITY="PinPill Local Dev"
    SIGN_KEYCHAIN="${LOCAL_KEYCHAIN}"
  fi
fi
if [ -z "${SIGN_IDENTITY}" ] && command -v security >/dev/null 2>&1; then
  if security find-identity -v -p codesigning 2>/dev/null | grep -q '"PinPill Dev"'; then
    SIGN_IDENTITY="PinPill Dev"
  fi
fi

if [ -n "${SIGN_IDENTITY}" ]; then
  echo "Signing PinPill.app with stable identity: ${SIGN_IDENTITY}"
  if [ -n "${SIGN_KEYCHAIN}" ]; then
    codesign --force --deep --sign "${SIGN_IDENTITY}" --keychain "${SIGN_KEYCHAIN}" "${APP_DIR}"
  else
    codesign --force --deep --sign "${SIGN_IDENTITY}" "${APP_DIR}"
  fi
else
  echo "No stable signing identity configured; falling back to ad-hoc signing."
  echo "Tip: export PINPILL_CODESIGN_IDENTITY='PinPill Dev' after installing a local code-signing certificate."
  codesign --force --deep --sign - "${APP_DIR}"
fi

echo "=== BUILD OK ==="
ls -lh "${MACOS_DIR}/PinPill" "${ROOT_DIR}/bin/pinpill-core"
