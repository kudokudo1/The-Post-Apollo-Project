# Apollo Engine: sparse Soul selection policy

`widgets/SoulSparseRegionPolicy.js` is a pure Qt-compatible selection engine.
All coordinates are **absolute logical raster pixels**, not viewport or
screen coordinates. No source or canvas ownership, image writes, network,
compositor dependencies, or full-board pixel allocation.

- `lasso(width,height,points,options?)`: pixel-center even-odd polygon scan
  limited to its own row extent, producing canonical nonoverlapping,
  nonadjacent sorted `{x,y,w}` runs.
- `validRuns(width,height,runs,options?)`: strict nonempty canonical mask;
  `contains(runs,x,y)`: logarithmic spatial membership.
- `combine(width,height,existing,incoming,operation,options?)`: per-row
  interval sweep for replace/add/subtract/intersect; an empty result is
  explicitly successful with `bounds:null`, not a whole-board selection.
- `beginWand(width,height,x,y,tolerance,contiguous,options?)`: a local
  mutable ephemeral job with state `sampling|complete|refused|cancelled`.
  Call `nextTile(job)` once to reserve an exact rectangle
  `{x,y,width,height}`; null means pending or terminal. Render only that
  logical artwork tile, at 1:1, without guide/paper; pass straight RGBA
  bytes with `acceptTile(job,rect,rgba)`. The seed's sampled color is
  premultiplied internally, as in the previous selection policy. Alpha-zero
  hidden RGB is immaterial. `acceptTile` returns `{ok,state,reason}`.
  Contiguous mode uses a four-connected frontier including cross-tile
  re-entry; global mode checks every logical tile. Use `result(job)` only
  on complete; all other states refuse without partial runs. `cancel(job)`
  releases a pending job; `progress(job)` exposes counts, not content.

Default tile 256; 128/256/512 permitted. Bounds: 1,000,000 logical units per
side, 16,777,216 sampled and selected pixels, 512 tiles, 32,768 canonical
runs, 131,072 intermediate fragments, 32,768 scanned rows and 256 polygon
vertices. Optional limits can only tighten these caps, not enlarge them.
A4 (2480×3508) is within the pixel and row caps. Global operations preflight
the total required sample budget. Any limit, malformed bytes, stale
rectangle or incomplete sampling explicitly refuses the whole result.
No source RGBA is retained; contiguous mode retains one byte per sampled
tile pixel for membership/re-entry, released on completion/refusal/cancel.
Global mode only accumulates bounded sparse matching intervals.

The caller is responsible for asynchronous tile transport, job identity,
artwork/layer/geometry signature, stale owner/camera changes, actual sample
admission and selection commit. The mask describes the selected logical
region; durable bucket/gradient mark admission, archive limits and rendering
remain with the existing owner. Never treat a pending/refused result as a
successful whole-board mask.

Tests include actual Qt Canvas RGBA tile readback across seams and global
islands, legacy semantics and A4 complete masks, far-away sparse polygons,
interval operations and bounded failures. Native hardware and live desktop
are not touched.
