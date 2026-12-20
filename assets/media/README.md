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


## Optical / file format carriers

`MediaFormatIcon` uses file extension to choose an SVG; `detailed: true` loads the physical art, otherwise the compact icon. The MP3 cassette is a separate existing carrier and remains unchanged. The wheel uses the existing `MediaDeckOpticalSpindle` geometry: 120 mm full size, 80 mm WAV MiniCD, same 15 mm transparent spindle hole. Printed labels and substrate remain separate editable SVG groups. Spin is display-only, follows the exact observed Optical playback lease, and pauses in place.

| Format | Carrier | Optical audio seat |
| --- | --- | --- |
| MP3 | Gold CD-R | yes |
| FLAC | SACD-inspired CD | yes |
| WAV | 80 mm PX-7 MiniCD | yes |
| OGG / OGA | Data CD-R | yes |
| MP4 / M4V | DVD | art only |
| MKV / M2TS | Blu-ray-style fallback | art only (proposed file-icon mapping) |
| AAC / M4A | MiniDisc cartridge | separate slot required |
| OPUS | Voice record | separate record player required |

These are artistic mappings, not physical media encoding claims. Video decoding, Shelf's live filesystem/drop ownership, album-art masking and the cartridge/record loaders are not implemented by this change.
