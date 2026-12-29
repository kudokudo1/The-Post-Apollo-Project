# Music Creation Station wand

V26 is the operator-approved line art. `wand-v26.svg` is the unchanged source; the blue variant exchanges only `#FF981F` and `#00D7EB`, not geometry or white/magenta. The open variant applies the original V26 magenta to every ink; closing restores the current Hi-Fi owner-derived palette. The Noto Music U+1D11E outline is the existing project glyph (Copyright 2018 Google Inc.; SIL Open Font License 1.1, https://openfontlicense.org/). Its attribution is retained.

The generated glow SVGs paint separate, original-color soft outline bands for Qt's software renderer. The native renderer uses the shared optional RGB-preserving blur of the crisp source, which has true negative space and never acquires a solid background. Generate or verify derivatives with:

```sh
python3 scripts/creation/compile-wand-glow.py assets/creation/music/wand-v26.svg assets/creation/music
```
