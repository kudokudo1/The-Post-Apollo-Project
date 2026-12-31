# Weather Station EARTH — first local map frame

EARTH MAP / EVENTS and the full MAP route retain their existing one
StationDiscovery owner. The pinned map never needs an EONET, GDACS, radar or
other live source response to paint Natural Earth cartography.

The old land canvas normalized the identical viewport and allocated projected
point objects for every vertex, then repeated the antimeridian unwrap for
each of three wrapped copies. The boundary canvas projected every wrapped
copy before rejecting it. The new static painter validates each path once,
normalizes the viewport once per paint, culls bounds before projecting
visible copies, and traces coordinates directly. Exact original projection
arithmetic, seam wrapping, interior holes, fill/stroke order, reference
boundaries, admin-1 visibility threshold, place labels and live overlays are
unchanged. No extra disk/scene cache, render worker, provider poll or preload.

Inactive NEWS controls and unselected event inspectors are now instantiated
only in their owning mode/selection. The existing provider and selection
state remain on the same StationDiscovery; News loaders explicitly reference
the original discovery provider rather than the Loader's URL source.
EARTH's local-map hint disappears on the actual basemap paint signal; the
renderer requests a paint again when the map becomes visible/available,
instead of requiring a network response or a perpetual timer.

## Measured private native proof

Fedora headless Wayland, software Qt Quick renderer, 1280×950 panel, actual
1240×270 pinned map, disposable home/cache and synthetic EONET/GDACS. Alternated
the original and optimized implementation with the same dimensions and fixture.

| Run | Original cold / reopen | Optimized cold / reopen |
| --- | --- | --- |
| 1 | 381 / 345 ms | 248 / 219 ms |
| 2 | 378 / 309 ms | 241 / 191 ms |

Median of these two alternating runs: cold first paint 379.5→244.5 ms (~36%),
reopen 327→205 ms (~37%). Full map PNG SHA-256 is identical for all four cold
frames: 35eb521f274fa2e6ac87970bfb434e3f2af41ed6fb4f361c411114f887cf88db.
The exact final revision (including the News provider-scope correction) was
repeated twice: 269/192 ms and 248/197 ms cold/reopen, a median of
258.5/194.5 ms (~32%/~41% below the baseline medians). Both final cold PNGs
retain the same SHA-256 above. These measurements are local isolated witnesses, not an observed live user
desktop latency guarantee. The native fixture exercises the actual map
renderer, GDACS pointer selection, wheel zoom, route continuity, close/reopen
and preserved News toolbar geometry; the pure test verifies 8,550 path/wrap
cases and exact coordinates of every visible vertex versus the old projection.
