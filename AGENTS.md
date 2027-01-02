# PinPill UI guardrails

These are user-approved visual decisions. Do not change them unless the user
explicitly asks for a new direction.

## Capture Dock

- Use Scheme A: refined graphite beads.
- The rail is 38 pt high with a 19 pt capsule radius.
- Each target has a 32 pt hit area with a 26 pt visual bead and 3 pt gaps.
- The bead gradient is `#343A44 → #2B303A → #242933`, with a restrained 1 px
  light rim, a small top highlight, and a tight bottom shadow.
- Do not restore the liquid-glass crescent highlight, bright grey buttons, or
  macOS Dock-style neighbour magnification.
- Hover only scales the current bead, about 6.5%. Other beads stay still.
- Orange is reserved for the single selected/current target ring, primary
  actions, and result semantics. Do not put orange behind inbox, bookmark, or
  clipboard beads.
- Installed app artwork is scaled and clipped by the bead itself. Never shrink
  a rounded-square app icon into a second rounded-square frame inside the bead.
- PinPill-owned inbox, saved-items, clipboard, and folder icons use the bundled
  Lucide transparent SVGs (ISC / Feather MIT). Do not replace them with
  hand-drawn equivalents without explicit approval.
- AI tools keep recognizable installed-app icons rather than a separate
  third-party AI logo catalog.

## Dark backgrounds

- Keep the rail dark enough to separate from light content, while using a
  restrained cold-white outer hairline plus a subtler inner rim so it also
  separates from dark content. Do not solve this with a thick or orange border.

## Settings icons

- Settings rows use one outline style at matching optical size. Do not mix
  filled SF Symbols with the shared outline family in the same list.

## Adaptive panel height

- The main panel shows at most three recent rows. Its height follows the
  displayed row count: 0 rows use a compact empty state, 1 or 2 rows take only
  their own height, and 3 rows use the full 212 pt panel.
- “All recent” shows up to six rows before scrolling; fewer rows shrink the
  panel instead of preserving an empty viewport.
- The menu-bar brand mark is intentionally 16 pt so its filled silhouette
  matches neighbouring system status icons.
- Settings row icons are alpha-normalized to a 12 pt maximum visible dimension.
  Custom Dock manager and capture-overlay system glyphs use 18 pt canvases.
- The main panel settings, favorites, and inbox icons are all alpha-normalized
  to the same 12 pt maximum visible dimension.
- Dock manager plus/minus circles are 17 pt. Added-item minus buttons are green;
  available-item plus buttons stay orange.
