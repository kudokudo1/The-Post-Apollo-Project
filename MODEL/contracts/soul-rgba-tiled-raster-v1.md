# Soul ordinary RGB(A) raster storage — first tiled slice

Production entry is P6 layer settings, New tiled raster layer in an RGB
document. The first real supported raster gesture establishes one immutable
logical RGBA raster receipt for that layer; later gestures replace that
receipt, not append a JSON stroke/run record. Existing nonempty legacy
raster, vector, coverage and print layers retain their existing owners and
formats. No implicit conversion or live migration.

- 256×256 edge-aware sRGB straight RGBA PNG source tiles, SHA-256 immutable
  manifests, changed pixel masks preserve all unchanged source bytes.
- Existing canvas archive owner, same guarded lock, separate typed
  assets/rgba-tiles-v1 subfolder; no competing writer.
- Real existing document-pixel before/after sampler, selection restriction
  and protect-alpha semantics. Exact prior/next source receipts in existing
  session undo history, current document revision survives cold reopen.
- Maximum page 16M pixels, 8192 per side, 32 tiled raster layers / 128M
  aggregate tiled source pixels, bounded global immutable asset store
  (32768 files and 512 MiB). Unchanged tiles deduplicate. No destructive GC.
- A single edit can stage up to 128 bounded 512×512 sampling regions,
  covering up to the existing 16M pixel page limit. Every changed region
  creates an immutable intermediate receipt under the same owner. Only the
  final complete receipt is published to the document and history. Cancel,
  stale source, or any refusal leaves the prior live source unchanged;
  unreferenced immutable assets are retained (no unauthorized GC). Tiled
  cut/transform, merge/transfer and linked move are not yet supported. Existing vector/legacy stroke caps are unchanged.
- Raw and displayed pixels are obtained through the canonical layer
  renderer, including positioned tile geometry; masked writes preserve
  untouched straight-source channels rather than writing another
  premultiplied renderer round-trip. A document retains only the latest
  saved journal snapshot; immutable assets are retained but no persistent
  full undo timeline is claimed.

Tests: actual owner A4 exact four-tile seam, partial alpha, stale/forged
receipt refusal, changed-mask preservation; actual native A4 two layers,
pointer, undo/redo and cold archive; 258 real pointer edits on a small
raster without accumulating marks. This is not general unlimited Raster
or vector storage, nor a completed professional print/comic pipeline.
