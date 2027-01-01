# PinPill UI/UX Acceptance Checklist

This checklist covers the native AppKit surfaces. A green automated build does
not replace visual inspection or an actual VoiceOver pass.

## 1. Main flow clarity

- First launch explains the three storage concepts before the main panel:
  - 最近截图：临时记录，自动滚动替换
  - 暂存箱：本次任务的多条素材，打包发给 AI
  - 收藏夹：值得长期保留的切片
- The onboarding primary action starts capture immediately; the secondary
  action enters the main panel. The guide is not repeated after dismissal.
- `划选区域` remains the single primary action and keeps the `⌘ ⇧ 2` shortcut.
- Screen Recording and Accessibility show explicit `已授权` / `去授权` actions.
  They never pretend to toggle a macOS permission.
- Committing a crop shows `正在识别划选内容…` before Vision OCR finishes.
  The final result replaces the processing capsule.
- Corrupt or unreadable cache/inbox states preserve the original file, explain
  what happened, and provide `打开目录` and `查看日志` recovery actions.

Evidence:

- `previews/00-onboarding.png`
- `previews/toast-processing.png`
- `previews/recovery-main.png`
- `previews/recovery-all-recent.png`
- `previews/recovery-inbox.png`
- `previews/recovery-all-inbox.png`

## 2. Interaction consistency

- Main panel:
  - row rhythm is consistent
  - timestamps remain right-aligned on the title line with minute precision
  - copy action is aligned at the right edge
- Long recent/inbox lists:
  - the visible scrollbar is 3pt
  - the transparent hit area is 10pt
  - dragging the thumb scrolls proportionally and clamps at both ends
- Frozen selection overlay:
  - mouse drag creates a selection
  - Tab or an arrow key starts keyboard selection
  - arrows move, Shift + arrows resize, Return locks the selection
  - arrows switch the focused destination after locking
  - `T / H / S / G / C` are visible in the shortcut legend
- Temporary vs permanent terminology remains consistent:
  - 最近截图 is the rolling temporary cache
  - 暂存箱 is the current task collection
  - 收藏夹 is permanent saved content

## 3. Accessibility and visual consistency

- Controls expose accessibility labels and help text.
- Borderless custom actions provide keyboard activation and an exterior focus
  ring mask.
- Keyboard focus enters each screen at a meaningful control:
  - onboarding → `开始划选`
  - main → `划选区域`
  - settings → first permission action
  - secondary screens → back action
- Reduce Motion disables panel, toast, shutter, and morph animations.
- Interface colors use sRGB through shared theme tokens.
- Text contrast checks remain in `tests/CoreTests.swift`.
- VoiceOver labels can be inspected through the macOS accessibility tree, but
  spoken output and rotor navigation still require a manual VoiceOver pass.

## 4. Visual regression and release

Run the full non-UI gate:

```bash
env CLANG_MODULE_CACHE_PATH=/tmp/pinpill-clang-cache \
    SWIFT_MODULECACHE_PATH=/tmp/pinpill-swift-cache \
    ./scripts/check.sh
```

Render the native panel set with a synthetic fixture:

```bash
fixture=$(cat /private/tmp/pinpill-safe-fixture-path)
env CLANG_MODULE_CACHE_PATH=/tmp/pinpill-clang-cache \
    SWIFT_MODULECACHE_PATH=/tmp/pinpill-swift-cache \
    PINPILL_CACHE_DIR="$fixture/cache" \
    PINPILL_DATA_DIR="$fixture/data" \
    ./tools/render_ui_preview.sh
rm previews/07-dock-manager.png
```

`07-dock-manager.png` is intentionally excluded because it renders locally
installed third-party application icons and must not be published.

Render corrupt-state recovery screens in an isolated temporary fixture:

```bash
fixture=$(cat /private/tmp/pinpill-safe-fixture-path)
bad_fixture=$(mktemp -d /private/tmp/pinpill-recovery-fixture.XXXXXX)
cp -R "$fixture/cache" "$bad_fixture/cache"
cp -R "$fixture/data" "$bad_fixture/data"
cp README.md "$bad_fixture/cache/index.json"
cp README.md "$bad_fixture/data/Inbox/inbox.json"
env CLANG_MODULE_CACHE_PATH=/tmp/pinpill-clang-cache \
    SWIFT_MODULECACHE_PATH=/tmp/pinpill-swift-cache \
    PINPILL_CACHE_DIR="$bad_fixture/cache" \
    PINPILL_DATA_DIR="$bad_fixture/data" \
    PINPILL_PREVIEW_RECOVERY=1 \
    ./tools/render_ui_preview.sh
```

Before release:

- confirm `file PinPill.app/Contents/MacOS/PinPill` contains `x86_64`
- run `scripts/check.sh`
- inspect the current preview set
- inspect the real menu-bar panel on the Intel build
- record any remaining VoiceOver or localization gaps in the release notes
