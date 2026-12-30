# Hologram consumer preview — terminal and TUI

This palette-only adapter is read-only. It reads an exact admitted Loadout revision
through the existing Creation Archive owner, verifies its canonical reference and
palette, and produces a deterministic review envelope and candidate fragment in
memory. No target file is opened for writing. It cannot select a theme, enroll an
include, reload an app, or publish an active appearance.

Targets and their reviewed base sources:

- Pretty Kitty: Post-Apollo-Pretty-Kitty 2b7da0140b2b68889619b01d06f8740967abbde5,
  kitty.conf and theme.conf. The base has an explicit background after the theme
  include; a future owner must handle precedence. The fragment covers text, background,
  cursor/selection, active border and normal eight ANSI colors. Bright/extended
  ANSI colors, fonts, opacity, shaders, launcher, scrollback and scroll settings
  remain unchanged. See [Kitty config](https://sw.kovidgoyal.net/kitty/conf/).
- Zellij: Post-Apollo-Zellij 90a38854a744fa66a944f25b48fff5f1ed54ac22,
  config.kdl and custom plugin main.rs. The native legacy interface palette is
  generated but not selected. The custom Rust plugin has hard-coded truecolor
  output and is not recolored. The terminal ANSI palette is not this interface
  palette. See [Zellij legacy themes](https://zellij.dev/documentation/legacy-themes.html).
- btop: upstream v1.4.7 d43a485ef69eca4da321dcec4f4806a38460ef78,
  themes/dusklight.theme (matching reviewed installed theme bytes). Generated
  palette uses Post Apollo resource roles and supported theme keys, not upstream
  theme colors. The base inherits terminal background, and has single-color
  graph ramps; these remain empty entries. Existing truecolor=false and
  theme_background=false settings are not rewritten; actual display may quantize.
  See [btop v1.4.7](https://github.com/aristocratos/btop/tree/v1.4.7).

The common envelope is version 1, kind hologram-consumer-preview, with exact
sourceRef, targetFamily, semanticMappings, SHA-256-checked in-memory artifacts,
baseSources provenance, and explicit omissions. reviewRequired is true,
canApply and activeEligible are false. Geometry, textures, FX, glow, typography
and audio effects are not translated; nonopaque palettes are refused rather than
silently interpreted. Low contrast is reported, not silently corrected.
Other consumers may use this envelope without inheriting terminal syntax.

Developer review:
`python3 -B scripts/hologram/terminal_consumer_preview.py --store PATH --ref JSON --target pretty-kitty`
Use the existing owner-provided store and reference; output is JSON on stdout.
The document/ref is not an authorization to apply an artifact. Future Apply
requires target-owner exact preimage, permission, explicit confirmation,
readback and rollback; no competing shared config writer.

Tests cover actual factory and saved synthetic owner revisions, exact stale
reference refusal, deterministic artifact grammar and provenance, no-write
behavior, and contrast review. Actual installed consumers were not run in the
isolated cloud test environment.
