# Hologram // picture-derived colors (bounded candidate)

**Status:** data-only local image source rehearsal. Depends on H2b's
editor-independent color draft validation and profile owner. Does not install
a wallpaper, select a live theme, launch an app, render a widget, or set
production paths. No Matugen or Pywal source, templates or theme setters are
included. This is one local algorithm, not a decision to standardize on one
generator or to require Material You semantics.

## One picture, three separate records

1. **Picture source preview.** An explicitly provided local image is decoded
   by Pillow; a versioned extractor derives a bounded set of candidate
   swatches and neutral/accent suggestions. The preview records SHA-256 of
   exact image bytes, decoded format/dimensions, sample dimensions, generator
   ID/version, and decoder/version. Its canonical preview hash is the review
   witness.
2. **Wallpaper reference.** The preview contains a separate
   `{"kind":"picture-content-sha256","sha256":"…"}` content reference, not
   a file copy, filesystem locator, wallpaper selection, or promise that H2b
   can reopen an image. A future wallpaper adapter resolves authorized
   source custody separately. No path, EXIF data, pixels or image file is
   exported in the color-source receipt.
3. **Color draft.** Explicit user-selected role→swatch assignments use the
   canonical H2b normalizer; unmapped role values, role set, version, ID
   and revision are preserved. No swatch index or hue implicitly becomes a
   Post Apollo role. The optional derivation receipt carries exact preview,
   original image, base draft and resulting draft hashes plus mapping and
   reference. It is data, not another owner or a grant. H2b packages do not
   have a provenance or wallpaper section yet, so this receipt is not
   silently persisted inside the color draft.

Example (synthetic or explicitly authorized file, no write):

```python
import picture_palette_candidate as picture
import profile_store_candidate as owner

source = picture.preview_file("/absolute/path/to/chosen.png")
reviewed_hash = source["previewSha256"]
# The caller shows source["swatches"], then receives actual user choices.
# This example assumes s01 is the reviewed chosen swatch, not a default.
mapping = {"red": "s01"}
result = picture.derive_color_draft(
    source, reviewed_hash, owner.seed_palette(2), mapping)
draft = result["draft"]        # normal H2b colors draft
receipt = result["derivation"] # separate reproducibility record
```

A caller can use `preview_image(raw_bytes)` for explicitly supplied bytes,
or `preview_file(absolute_path)` for the selected local file. H2b `preview`,
`publish`, appearance publication with exact color reference, `select` and
`rollback` remain distinct explicit owner operations. This source adapter
does not call them. A generated palette may not be legible or aesthetically
coherent until the artist reviews and assigns roles; contrast/accessibility
rules and future color algorithms remain independent work.

## Algorithm and bounds

- Allowed decoders: PNG, JPEG, static WebP only. Reject unknown/malformed
  images, animation, no visible sampled pixels, raw bytes over 16 MiB,
  dimensions over 8192 on either axis or over 16 million pixels. Verify
  before reopening and fully decoding. No shell, external fetch, SVG,
  URL, arbitrary template, decoder fallback or host configuration.
- Linux descriptor-relative path walk refuses symlinks and relative or
  noncanonical paths. O_PATH first inspects the final inode, refusing
  FIFO/device/directory/hardlink; reading the same pinned regular inode
  via the kernel fd detects byte-length/timestamp/identity changes. The
  image is only read, not modified or copied. No automatic scan or
  processing on wallpaper changes.
- At most 96×96 evenly spaced nearest pixel samples; alpha below 128 is
  excluded. Fixed 5-bit RGB bins use average of actual observed samples,
  integer rounding and deterministic ordering by population then RGB.
  Up to eight dominant bins plus dark/light neutral and up to two strong
  accent reserve bins, total ≤12; no invented neutral/accent if absent.
  Neutral threshold RGB range ≤24, accent range ≥48, representative bin
  minimum max(1, visible sample count / 200, rounded down). No EXIF/ICC
  transforms, perceptual Material You optimization or full-image color
  clustering are claimed; decoder-version provenance is included because
  different decoder versions may differ for compressed formats.
- This candidate uses Pillow 13.0.0, pinned in disposable hosted CI; no
  production dependency installation or license decision about integrating
  other generators. Future generator IDs/versions can emit their own
  versioned source previews and still map to the same canonical H2b color
  draft. GPL code is not incorporated.

## Verification

```sh
python3 -B tests/hologram/test_picture_palette_candidate.py
```

Seven tests exercise deterministic distinct palettes, alpha/neutral behavior,
sampling limits, PNG/JPEG/WebP, malformed/animated pictures, unsafe path/refusal,
v1/v2 role-preserving explicit mapping and stale preview rejection. A real
H2b disposable profile-store subprocess sequence previews without mutation,
publishes two mapped color and appearance packages without changing the
active reference, then explicitly selects both, rolls back and restores
original. Nothing is applied to the desktop.

Next: operator review of source/derivation receipt custody, wallpaper
adapter, preview interaction and optional additional generators. No global
theme change, automatic wallpaper detection or live installation is
authorized by this candidate.

## Creation Station Palette picture rail

The right rail imports exactly one user-selected local image using the separate
GTK process pattern already used by Hi-Fi. It returns the bounded generator's
receipt and a maximum 112×80 PNG thumbnail decoded from the same verified bytes;
no path, source copy, external requests or wallpaper change is returned.
IMPORT prepares a preview only; GENERATE starts an unsaved, unmapped picture
source draft. The bottom rail contains source colors, never implicit semantic
role assignments. An occupied draft blocks generation. Invalid input, cancel,
missing Pillow, or missing picker do not alter the existing draft. The source
digest and generator identity remain attached to the in-memory draft.

RESET beside HSV restores only the selected color's opening source or initial
custom color; it does not change the selection, shape, other colors, or
semantic role mapping. A newly generated source remains unsaved after resets.

Native witness (disposable Sway; separate actual GTK chooser automatically
selects synthetic fixtures in a test-only helper copy):
`PA_CREATION_PICTURE_TEST=CI_DISPOSABLE_ONLY bash tests/components/run_creation_picture_palette_native.sh`.

BACK / FORWARD beside RESET traverse up to 32 session-local draft edit actions.
A wheel pointer gesture is one action; shared horizontal step sliders already
commit once on release. The record stores exact HSV intention, selected swatch
ID, colors, and custom creation baselines. Undo/redo restores only draft state,
does not rewind the document revision, and recalculates dirtiness against the
current source. A new edit invalidates redo; switching a source or accepting
a save clears history. Adding/removing a custom swatch and resetting a color
are reversible. Nothing in this history is persisted, applied or sent.

Each Hue, Saturation and Brightness bar also offers its own RESET / BACK /
FORWARD controls. The channel controls act only on that channel of the
currently selected swatch; each has a bounded 32-action history by swatch ID.
An SV gesture records one action on each changed channel; a hue gesture
records only hue. A new channel edit invalidates only that channel's redo.
The global toolbar still traverses complete draft actions, including channel
history changes, so global undo/redo restores the matching channel stacks.
Exact continuous HSV intention, including latent hue when black or grey,
survives swatch selection within the session. Archive remains the exact
existing RGB authoring document; channel histories and latent unquantized
values are session-local and are not persisted or applied.
