# Music Creation Station wand

V26 is the operator-approved line art. `wand-v26.svg` is the unchanged source; the blue variant exchanges only `#FF981F` and `#00D7EB`, not geometry or white/magenta. The open variant applies the original V26 magenta to every ink; closing restores the current Hi-Fi owner-derived palette. The Noto Music U+1D11E outline is the existing project glyph (Copyright 2018 Google Inc.; SIL Open Font License 1.1, https://openfontlicense.org/). Its attribution is retained.

The generated glow SVGs paint separate, original-color soft outline bands for Qt's software renderer. The native renderer uses the shared optional RGB-preserving blur of the crisp source, which has true negative space and never acquires a solid background. Generate or verify derivatives with:

```sh
python3 scripts/creation/compile-wand-glow.py assets/creation/music/wand-v26.svg assets/creation/music
```


## 48px dock optical rendition

The mounted module uses the separately generated `wand-v26-dock*.svg`. The original V26 and its original palette/halo variants remain intact. This square crop centers the actual ink (no cropped foreground); widen the tiny collar only, retain the shaft/tip/handle, enlarge the clef slightly about its own center and weight its thinnest stroke, differentiate large/medium/small star waists and micro-cross coverage, and widen true hollow rims. Software halo bands are narrower to avoid washing out adjacent micro-stars. The native shader branch still uses the established shared color-preserving blur. The SVG foreground remains crisp and has real negative-space holes in both rings, the clef, and between shaft and adjacent art. All three palettes and the same read-only Hi-Fi/open-state bindings remain.
