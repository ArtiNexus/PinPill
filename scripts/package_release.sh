#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
DIST_DIR="${ROOT_DIR}/dist"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-release.XXXXXX")"
trap 'rm -rf "${STAGING_DIR}"' EXIT

mkdir -p "${DIST_DIR}"
rm -f "${DIST_DIR}/PinPill-${VERSION}-universal.dmg" \
      "${DIST_DIR}/PinPill-${VERSION}-universal.zip" \
      "${DIST_DIR}/SHA256SUMS.txt"

cd "${ROOT_DIR}"
RELEASE_SIGN_IDENTITY="${PINPILL_RELEASE_SIGN_IDENTITY:--}"
PINPILL_UNIVERSAL=1 \
PINPILL_CODESIGN_IDENTITY="${RELEASE_SIGN_IDENTITY}" \
  ./build_app.sh

codesign --verify --deep --strict --verbose=2 "${ROOT_DIR}/PinPill.app"
lipo -info "${ROOT_DIR}/PinPill.app/Contents/MacOS/PinPill" | grep -q 'x86_64 arm64'

ditto -c -k --sequesterRsrc --keepParent \
  "${ROOT_DIR}/PinPill.app" \
  "${DIST_DIR}/PinPill-${VERSION}-universal.zip"

cp -R "${ROOT_DIR}/PinPill.app" "${STAGING_DIR}/PinPill.app"
ln -s /Applications "${STAGING_DIR}/Applications"
hdiutil create \
  -volname "PinPill ${VERSION}" \
  -srcfolder "${STAGING_DIR}" \
  -ov -format UDZO \
  "${DIST_DIR}/PinPill-${VERSION}-universal.dmg" >/dev/null

(
  cd "${DIST_DIR}"
  shasum -a 256 \
    "PinPill-${VERSION}-universal.dmg" \
    "PinPill-${VERSION}-universal.zip" > SHA256SUMS.txt
)

echo "Release artifacts:"
ls -lh "${DIST_DIR}"/*"${VERSION}"* "${DIST_DIR}/SHA256SUMS.txt"
