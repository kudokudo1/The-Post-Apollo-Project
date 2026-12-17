# MP3 cassette artwork family

Operator-selected designs, December 17, 2026. This is reusable media presentation, not a new playback or file-operation owner.

| Form | Apollo | Retro Apollo |
|---|---|---|
| Mini (32px square, SVG scalable) | `../icons/mp3-apollo-mini.svg` | `../icons/mp3-retro-apollo-mini.svg` |
| Physical / drag representation | `mp3-apollo-cassette.svg` | `mp3-retro-apollo-cassette.svg` |
| Live / editable label | `MediaCassetteArtwork.qml`, using the selected physical asset plus `mp3-cassette-label-hardware.svg` and `mp3-cassette-reel.svg` | Same component, alternate palette |

The two physical and two mini SVGs are the original approved/exported files. No changes to their geometry or colors. Apollo is magenta/orange/yellow/cyan; Retro Apollo is red/yellow/green/cyan. The shared label/hub SVGs are cut directly from the approved master for independent composition. The static physical artwork implies depth; it is not a 3D mesh.

## Component usage

Import `qs.components` (or the existing relative components import). `MediaCassetteIcon` uses `cassettePalette: "apollo"` (default) or `"retro-apollo"`; `detailed: true` displays the full physical asset, otherwise it is a mini icon. The drag owner may transform the detailed view and carry a file reference, without moving the file.

`MediaCassetteArtwork` is the live face. Supply `mediaIdentity` (a stable current-media key), `coverArt` (owner-resolved local image/thumbnail URL), `trackTitle`, `artist`, `album`, `positionSeconds`, `durationSeconds`, `playing`, and optionally `playbackRate`. Missing or invalid artwork falls back to the selected physical cassette, and missing or invalid duration/position uses equal tape radii without invented progress. Valid progress transfers wound-tape area from left to right, and reel angular speeds vary inversely with their radii. The visual winding uses schematic units, not measured magnetic tape lengths. Playback state is injected, never queried or mutated by the component. The animation stops when paused or hidden, and no cover image is held by the hidden component. No decoder, browser integration, audio routing, drag/drop handler or live media identity lookup is added here.

Shelf/Hi-Fi integration is an owner-controlled next step. These new components do not replace Forest voice cassette artwork, existing deck cassette bay, or file icons automatically. Source tests cover geometry math, palettes, and lifecycle; native fixture covers QML rendering/interaction state. Operator desktop acceptance remains separate.
