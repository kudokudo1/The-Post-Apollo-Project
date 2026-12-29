# Hologram H10a // Familiar theme data catalog and reviewed draft adapter

**Status:** offline data-only candidate, dependent on H2b #5485
(`6ff5522b1909070af1166cf56cd2952651b511a8`).
No UI, import of executable/configuration files, network access at runtime,
external application changes, production owner admission or automatic
selection. This runs in the catalog lane independently of H3 native preview
and future wallpaper/detail/material editors.

## Pinned upstream sources

The checked-in catalog contains the exact extracted named RGB hex swatches,
not an adopted theme implementation, Rofi layout, logo, CSS, or downloaded
program. Source-case hex spelling and source keys are preserved in
`services/hologram/catalog/catalog-v1.json`; each entry has the complete
file SHA-256 of the upstream source, repository path, exact Git commit,
author and variant. Complete unchanged MIT copyright/permission/disclaimer
notices are in `services/hologram/catalog/licenses/` and returned with
inspect/derive. This is a curated local snapshot; no updater or network
fetcher is installed. Source and notice digests are evidence of exact
acquisition, not a third-party security/authentication grant.

| Catalog entry | Pinned upstream source | Scope / license |
| --- | --- | --- |
| Dracula OSS | [Dracula README palette](https://github.com/dracula/dracula-theme/blob/f7dd2bb6a8a35637a398e8a8a3a0bab5174aa18d/README.md) · [MIT](https://github.com/dracula/dracula-theme/blob/f7dd2bb6a8a35637a398e8a8a3a0bab5174aa18d/LICENSE) | 12 named swatches, dark OSS only; no commercial Dracula Pro |
| Catppuccin Latte, Frappé, Macchiato, Mocha | [Palette v1.8.0](https://github.com/catppuccin/palette/blob/07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd/palette.json) · [MIT](https://github.com/catppuccin/palette/blob/07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd/LICENSE) | 26 exact named color hex values per flavor from each `colors` table; ANSI and derived color-space tables not imported |
| Rosé Pine (Base16) | [Tinted spec-0.11](https://github.com/tinted-theming/schemes/blob/6f92e2d42f1ecff784a7a7b2e1dc9da00a97b8b6/base16/rose-pine.yaml) · [MIT](https://github.com/tinted-theming/schemes/blob/6f92e2d42f1ecff784a7a7b2e1dc9da00a97b8b6/LICENSE) | 16 exact numbered Base16 colors; independently cross-checked against Emilia Dunfelt's [original Base16 scheme](https://github.com/edunfelt/base16-rose-pine-scheme/blob/9fc04dce8b5c264f6fdc95dd65a2dc738f0c0547/rose-pine.yaml) and retained its [MIT notice](https://github.com/edunfelt/base16-rose-pine-scheme/blob/9fc04dce8b5c264f6fdc95dd65a2dc738f0c0547/LICENSE) |

Rosé Pine is intentionally the representative Base16 sample: its conversion
has its own explicit MIT license rather than relying only on the aggregate
catalog notice. No large scheme collection is admitted wholesale.

For reproducibility: extract Dracula lines under the README's OSS
`### Dracula` table (name and first hex), Catppuccin flavor
`colors[key].hex`, and Tinted `palette.base00` to `base0F` rows.
Each source-file digest can be verified against the exact pinned Git file.
For Rosé Pine the original Base16 source names and values match the Tinted
rows exactly after adding the hex prefix. No upstream parser or code ran.

## Source swatches are not semantic role assignments

The catalog is independently browsable and preserves its upstream names.
Derived user drafts are Post Apollo palettes, not claims that the source
theme itself has been ported or endorsed. Physical swatches (including a
source's text/background colors) are distinct from Post Apollo's semantic
named colors. Import must not convert Base16 syntax-token colors into
destructive action states, or assume a light theme's background should
replace every existing dark object. Some Post Apollo named colors carry
multiple identity/subject/state uses; their meaning remains owner-controlled.

Examples of **inspectable candidates**, not default or applied mappings:

| Source | Potential hue matches (choose explicitly) | Separate surface candidates |
| --- | --- | --- |
| Dracula | cyan → Cyan, purple → Purple, orange → Orange, magenta/rose → Pink | Foreground, Background, Current Line |
| Catppuccin | cyan → sky or teal, blue → blue or sapphire, purple → mauve or lavender, orange → peach | text, base, mantle/crust/surface0 |
| Rosé Pine Base16 | cyan → base0C, purple → base0D, orange → base09, rose → base08 or base0A | base05, base00, base01/base02 |

Red, yellow, green and omnitrix deliberately have **no default suggestions**
here. A user must decide their artistic/semantic treatment. White/black/dark
are likewise not automatically mapped from surface/foreground candidates.
In all cases the editor supplies the actual role→existing named-swatches
mapping explicitly; every omitted role remains exactly Original v2. Every
result includes a per-role review of original color, source swatch, value and
inherited status, including explicitly chosen safety-sensitive roles.

## Editor-independent API

`scripts/hologram/theme_catalog_candidate.py` is read-only bounded JSON
stdin/stdout, with no path, process-action, URL fetch, or writer parameters.

- `{"operation":"browse"}`: catalog SHA and six entry descriptors with exact
  per-entry SHA.
- `{"operation":"inspect","id":"catppuccin-mocha"}`: upstream names, hex,
  variant, release, source links/hashes, complete notices and optional
  candidate hints.
- `derive`: requires entry ID, explicit user-owned target ID, explicit
  mapping, exact reviewed catalog and entry SHA. Returns an H2b-compatible
  v2 color draft, per-role review and separate derivation receipt.
  For example, after inspect:
  `{"operation":"derive","id":"catppuccin-mocha","targetId":"my-mocha","mapping":{"cyan":"sky","purple":"mauve"},"expectedCatalogSha256":"<inspected SHA>","expectedEntrySha256":"<inspected SHA>"}`.

A caller may preview the draft with H2b's `preview` operation, then explicitly
publish through the existing H2b color owner with its generation, state SHA
and profile-revision guards; a separate appearance package can pin the
resulting color revision. Selection is yet another explicit owner operation.
There is no writing in the catalog adapter and no auto-application. This API
works with a grid, canvas, list, assisted editor or other presentation.

The H2b color record's exact schema does not admit source metadata. The
adapter therefore returns provenance separately, including source names,
source/notice SHA, exact mapping, author, draft SHA and all complete notices.
The catalog and generated derivation receipt are the attribution record,
not the color-only record. Future durable receipt custody and export must
carry that record/notices with the exported derived profile; this candidate
does not claim the existing H2b color store persists that metadata or
implements an export/distribution pipeline. Keep the receipt when publishing
a derived profile for later attribution.

## Validation and evidence

Catalog and request bytes are bounded, parsed using H2b duplicate-key and
UTF-8 validation. Exact schemas, safe IDs, source/notice path tokens, hex
syntax, source membership, candidate membership, explicit mapping and
review digests are enforced; malformed/extra/executable fields, path
traversal, unknown swatches and unsupported operations refuse. Catalog
notice files have fixed names and exact digest verification. No source
metadata determines a runtime file to read. The official repository source
links are display metadata, not network capabilities.

```sh
python3 -B tests/hologram/test_theme_catalog_candidate.py
python3 -B tests/hologram/test_profile_store_candidate.py
node --test tests/components/test_hologram_palette.cjs
```

Five catalog tests check exact source pins, selected reference values, notice
digests, every flavor, explicit/inherited role mapping, malformed raw
request/catalog refusal and two actual H2b source-derived drafts both
previewed, published, selected, rolled back and restored to the original
in a disposable local owner. No visible application or installed configuration
changed. Rofi theme/layout parsing, downloadable catalogs, light-theme
semantic safety, richer appearance sections and persistent derivation receipts
remain separate future work.
