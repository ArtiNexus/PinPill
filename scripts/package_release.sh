#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
DIST_DIR="${ROOT_DIR}/dist"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-release.XXXXXX")"
trap 'rm -rf "${STAGING_DIR}"' EXIT

HOST_ARCH="$(uname -m)"
if [ "${PINPILL_UNIVERSAL:-0}" = "1" ]; then
  RELEASE_LABEL="universal"
else
  RELEASE_LABEL="${HOST_ARCH}"
fi

mkdir -p "${DIST_DIR}"
rm -f "${DIST_DIR}/PinPill-${VERSION}-${RELEASE_LABEL}.dmg" \
      "${DIST_DIR}/PinPill-${VERSION}-${RELEASE_LABEL}.zip" \
      "${DIST_DIR}/SHA256SUMS.txt"

cd "${ROOT_DIR}"
RELEASE_SIGN_IDENTITY="${PINPILL_RELEASE_SIGN_IDENTITY:--}"
PINPILL_UNIVERSAL="${PINPILL_UNIVERSAL:-0}" \
PINPILL_CODESIGN_IDENTITY="${RELEASE_SIGN_IDENTITY}" \
  ./build_app.sh

codesign --verify --deep --strict --verbose=2 "${ROOT_DIR}/PinPill.app"
if [ "${RELEASE_LABEL}" = "universal" ]; then
  lipo -info "${ROOT_DIR}/PinPill.app/Contents/MacOS/PinPill" | grep -q 'x86_64 arm64'
else
  lipo -info "${ROOT_DIR}/PinPill.app/Contents/MacOS/PinPill" | grep -q "${HOST_ARCH}"
fi

ditto -c -k --sequesterRsrc --keepParent \
  "${ROOT_DIR}/PinPill.app" \
  "${DIST_DIR}/PinPill-${VERSION}-${RELEASE_LABEL}.zip"

cp -R "${ROOT_DIR}/PinPill.app" "${STAGING_DIR}/PinPill.app"
ln -s /Applications "${STAGING_DIR}/Applications"
hdiutil create \
  -volname "PinPill ${VERSION}" \
  -srcfolder "${STAGING_DIR}" \
  -ov -format UDZO \
  "${DIST_DIR}/PinPill-${VERSION}-${RELEASE_LABEL}.dmg" >/dev/null

(
  cd "${DIST_DIR}"
  shasum -a 256 \
    "PinPill-${VERSION}-${RELEASE_LABEL}.dmg" \
    "PinPill-${VERSION}-${RELEASE_LABEL}.zip" > SHA256SUMS.txt
)

echo "Release artifacts:"
ls -lh "${DIST_DIR}"/*"${VERSION}"* "${DIST_DIR}/SHA256SUMS.txt"
