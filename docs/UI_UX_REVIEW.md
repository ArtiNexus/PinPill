# PinPill Native UI/UX Review

Review date: 2026-01-01

## 1. Audit scope

This combined UX, accessibility, and visual audit covers the native AppKit
surfaces on the Intel build:

- first-run guide
- main panel
- settings and permission actions
- settings → inbox/favorites → back navigation
- recent list and slim scrollbar
- inbox and favorites grids
- corrupt-state recovery views
- processing, success, warning, and error toasts
- frozen selection overlay behavior in source and geometry tests

Evidence used:

- Native AppKit renders:
  - `previews/00-onboarding.png`
  - `previews/01-main.png`
  - `previews/02-settings.png`
  - `previews/03-all-recent.png`
  - `previews/04-inbox.png`
  - `previews/05-inbox-all.png`
  - `previews/06-favorites.png`
  - `previews/toast-processing.png`
  - `previews/toast-success.png`
  - `previews/toast-warning.png`
  - `previews/toast-error.png`
  - `previews/recovery-main.png`
  - `previews/recovery-all-recent.png`
  - `previews/recovery-inbox.png`
  - `previews/recovery-all-inbox.png`
- The rebuilt Intel app was launched and inspected through its real macOS
  accessibility tree. The main panel, settings, settings → inbox → back, focus
  behavior, and VoiceOver labels were checked.
- Live captures containing real user history were used only for this review and
  were not committed.

## 2. User goal and accessibility target

The user should be able to:

1. understand the one primary action without reading a manual;
2. distinguish the temporary cache, current-task collection, and permanent
   saved slices;
3. reach settings, permissions, and recovery actions without mistaking status
   for a toggle;
4. operate the panel and selection flow with keyboard or VoiceOver;
5. retain the established graphite + bright-orange + pearl-icon identity.

## 3. Numbered flow review

1. **First launch — healthy.** The three storage concepts are explained on one
   screen. `开始划选` is the only primary action; `稍后` is clearly secondary.
2. **Main panel — healthy.** The primary capture action, inbox badge, recent
   rows, route icons, minute-level timestamps, and copy actions read in a clear
   left-to-right order.
3. **Settings and permissions — healthy.** Screen Recording and Accessibility
   use explicit `已授权 / 去授权` actions. The Auto Send switch remains visually
   distinct because it really is a toggle.
4. **Settings → inbox → back — healthy.** The real accessibility-tree test
   returned to Settings, not the main panel.
5. **Recent/inbox list — healthy.** The 3pt visible scrollbar has a 10pt hit
   area and proportional drag math covered by unit tests.
6. **Recovery states — healthy after fix.** Corrupt cache/inbox views preserve
   the original bytes and show the explanation above `打开目录 / 查看日志`.
7. **Processing and result toasts — healthy.** The processing capsule replaces
   the stale result, and final toasts use the approved adaptive width and
   regular black text.
8. **Frozen selection overlay — code-tested, live capture limited.** Keyboard
   selection geometry, shortcut legend, destination cycling, and Reduce Motion
   branches are implemented and unit tested. A fresh live crop could not be
   captured because the rebuilt workspace app did not have Screen Recording
   permission during this audit.

## 4. Strengths

- The interface has one dominant action and a restrained visual hierarchy.
- Terminology is reinforced by icons, subtitles, and spatial separation.
- Bright orange is reserved for primary/enabled intent; destructive actions use
  a separate red role.
- Numeric badge placement, icon relief, row rhythm, and corner radii are
  consistent with the approved design direction.
- Permission and error states now describe what will happen before presenting
  an action.

## 5. Issues found in this review and fixed

### High impact

- **System-blue focus ring clashed with the visual system.** The capture card
  now uses a warm-white inset focus ring, and custom permission controls draw
  the same focus language.
- **Mouse-opened panels showed a focus outline before any keyboard use.**
  Custom controls now reveal the focus ring for keyboard/assistive focus and
  suppress it for pointer-initiated opening.
- **Inbox recovery actions were vertically inverted.** The flipped grid
  coordinate was corrected; explanation now appears above recovery buttons.
- **Keychain was queried before unlock in the build script.** Local development
  fell back to ad-hoc signing, causing avoidable TCC resets. The script now
  unlocks the local keychain first and reuses `PinPill Local Dev`.

### Medium impact

- **Recent-list accessibility was visually dependent.** Source, direction,
  destination, thumbnail, and copy controls now have contextual accessibility
  labels such as `来源 Google Chrome`, `发往`, and `复制 …`.
- **The status-bar extra had no accessible name.** It is now labelled `PinPill`.
- **Decorative settings images polluted the reading order.** They are excluded
  from accessibility while meaningful controls keep their labels.

### Visual/accessibility tradeoff

- The user explicitly requested white text on `#FF8528`. That default remains,
  although its contrast is 2.43:1. When macOS Increase Contrast is enabled,
  primary labels now switch to dark ink (`7.08:1`) without changing the normal
  appearance.

## 6. Remaining opportunity areas

- Run one manual VoiceOver rotor session on the signed app to inspect spoken
  pacing and grouping; the accessibility tree itself is now labelled.
- Capture one live frozen-selection run after granting the rebuilt app Screen
  Recording permission.
- Add string tables if an English localization becomes a release requirement;
  the current product UI is intentionally Chinese-first.
- Consider larger invisible hit areas for the 30pt selection-overlay Dock orbs;
  keyboard shortcuts already provide a non-pointer alternative.

## 7. Evidence limits and verification gaps

- Screenshots prove visual layout and contrast, not the full VoiceOver
  experience.
- The real app flow was verified with macOS accessibility tools, but the live
  crop overlay was not captured because macOS had not granted Screen Recording
  permission to the rebuilt test instance.
- Drag and keyboard geometry are covered by deterministic math tests; a human
  pointer drag remains a final manual smoke check on the release machine.

## 8. Recommendations

- Treat the current layout as the visual baseline; avoid adding more chrome.
- Keep permission actions, recovery states, and processing feedback covered by
  the screenshot renderer.
- Before a public release, run the checklist in `docs/UX_ACCEPTANCE.md` once on
  a clean Mac with stable signing so TCC prompts are realistic.
