#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pinpill-core-tests-build.XXXXXX")"
trap 'rm -rf "${TEST_BUILD_DIR}"' EXIT

cp "${ROOT_DIR}/tests/CoreTests.swift" "${TEST_BUILD_DIR}/main.swift"
swiftc \
  "${ROOT_DIR}/src/PinPillCore.swift" \
  "${ROOT_DIR}/src/AppStores.swift" \
  "${ROOT_DIR}/src/PinPillTheme.swift" \
  "${ROOT_DIR}/src/PinPillCursor.swift" \
  "${ROOT_DIR}/src/PinPillNotificationStyle.swift" \
  "${TEST_BUILD_DIR}/main.swift" \
  -o "${TEST_BUILD_DIR}/pinpill-core-tests" \
  -framework AppKit \
  -framework CoreGraphics \
  -framework ImageIO \
  -framework UniformTypeIdentifiers \
  -framework Vision

"${TEST_BUILD_DIR}/pinpill-core-tests"
