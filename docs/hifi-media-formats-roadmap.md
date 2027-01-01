# Hi-Fi // Media format inventory and roadmap

Working inventory, December 24, 2026. Baseline: main `c15a2de05` (#5398 recording profiles and #5399 optical geometry); the format-guide change adds education, not transport or file authority. Use this list to finish each medium independently and update the corresponding guide when a user-visible path is qualified.

For source, channel, mix and output responsibilities rather than format support, see [audio routing and ownership](hifi-audio-routing-ownership.md).

## Instrument responsibilities

PX-7 specializes in **real-time audio capture and recording**, including the exact media profiles below. PX-9 is the **optical media reader and writer** by intended design: it owns reading/playback and should eventually write, copy, convert and engrave compatible discs. PX-9 is not merely a player. The current verified typed optical admission and playback do not yet qualify every intended PX-9 writing operation; implement and verify the writer separately. Physical optical burning is a distinct capability from writing a Post Apollo virtual disc or its backing file.

## Existing instruments and media

| Medium / artwork | Current implemented scope |
| --- | --- |
| WAV miniature take disc | PX-7 records PCM WAV from an authorized input, including the memo path. |
| Full Data CD-R / Mini CD-R blanks | Distinct 120 mm and 80 mm stock, each recording private 48 kHz stereo PCM WAV. Not physical optical burning. |
| Ogg/Vorbis disc | PX-7 conditional encoded recording from an exact seated blank; typed playback. |
| FLAC disc | PX-7 conditional lossless 16-bit/48 kHz PCM recording; not SACD or native DSD. |
| Gold MP3 CD-R | PX-7 conditional 320 kbps MP3 recording. |
| Voice-O-Graph / Opus record | PX-7 conditional capture from seated blank, subject to clearance and encoder availability. |
| ATRAC1 MiniDisc | Conditional lower-port recording with available local ATRAC1 encoder; verified local AEA playback. |
| DataPlay / AAC | Orange/cyan/magenta artwork; verified local AAC playback and conditional AAC-LC recording into M4A (256 kbps target, 48 kHz stereo). An empty blank has no recorded audio. |
| MP3, FLAC, WAV, Ogg optical discs | PX-9 typed indexed optical audio admission. The separate Shelf media path now issues exact selected local MP3, FLAC, PCM WAV and Vorbis Ogg/OGA discs through the private Optical owner. WAV uses the existing miniature disc; others use full CD geometry. Mounted Shelf issuance and separate private MPD stopped cue / explicit Play passed with synthetic silence. Live user-library acceptance remains pending. |
| MP4 DVD / Blu-ray-style artwork | Existing video and artwork paths; the picture alone does not prove a particular video container is playable. |
| Folder cassette | Existing exact folder and saved-take reference mechanism; not microphone recording or M3U/PLS import. |

These are virtual media backed by files and exact owner receipts, not claims about writing physical hardware. A conditional profile still needs the correct blank, available encoder, permitted input, and valid output route. The installed encoder, native fixture, and live daily-session acceptance are separate observations. Do not claim access to media just because it is listed or illustrated.

## Ten audio-media candidates without final dedicated carrier artwork

The proposed homes below are design starting points, not settled art or capability. Complete one row through real use before declaring it supported.

| Format | Proposed form / why | Read and record next steps |
| --- | --- | --- |
| AIFF / AIF / AIFC | Studio audio disc; commonly uncompressed PCM for editing and mastering. | AIFF provisional PX-7 stock: real 16-bit/48 kHz stereo big-endian PCM and exact private playback lease; final art, AIFF-C variants and other instrument admission remain unqualified. |
| WMA | Legacy audio file disc; older Windows collections. | WMA2 provisional PX-7 stock: actual WMAv2/ASF 192 kbps, 48 kHz stereo and exact private lease. Other WMA variants, final art and other instrument admission remain unqualified. |
| ALAC | Lossless audio disc; preserves samples, often inside M4A. | ALAC provisional PX-7 stock: 16-bit/48 kHz stereo bit-exact PCM round-trip through distinct private .alac.m4a and exact lease. AAC/DataPlay rejects it; final art and other instrument admission remain unqualified. |
| DSD / DSF / DFF | SACD-inspired carrier; high-rate one-bit audio. | Playback candidate only: verify format and qualify decoded PCM playback separately from native DSD output. Native DSD capture would require a different acquisition path; do not label PCM conversion as DSD recording. |
| APE | Lossless audio disc; Monkey's Audio collections. | Verify decoder and playback; evaluate writing separately without assuming an encoder. |
| 3GA | Mobile recording media; older phone audio. | Inspect 3GPP container and actual AMR/AAC or other codec. Qualify a supported decoder before proposing any recording profile. |
| VQF | Legacy compatibility media; TwinVQ lossy compression. | Inspect and test real supported decoder; writing is not required for compatibility reading. |
| ASF | Multimedia file carrier; Microsoft container. | Inspect actual audio/video streams and protection. WMA and ASF are not synonyms. Route by verified media type; no generic ASF recording promise. |
| AC3 | PX-9 / Apollo Mixer multichannel audio carrier; Dolby Digital surround. | Qualify decoding, channel layout, and actual mixer route. Encoding and passthrough are separate follow-ons. |
| RA | Legacy RealAudio media; archival/streaming collections. | Identify codec/container and qualify local read. Separate from AC3; no automatic URL fetch or recording promise. |

M4A is a container, not a separate audio codec or an eleventh fixed audio-disc type. Unverified M4A uses neutral file presentation; only an exact AAC proof can identify existing DataPlay compatibility. ALAC within M4A has its own provisional PX-7 stock and exact recorder receipt, not a generic M4A transport grant. Existing Library catalog indexing of AIFF, WMA, ALAC, APE, AAC and M4A does not prove native playback.

## Other media belong in different instruments

| Format | Proposed home | What to verify |
| --- | --- | --- |
| MID / MIDI | PX-1/PX-2 score or data cartridge, future sequencer/synthesizer. | Parse event data, select a real synthesizer, route rendered audio, and separately qualify event capture/export. Existing preview keys are not a MIDI file engine. |
| MUS | Score or game-data carrier depending on actual format. | Inspect the actual file and choose a compatible reader; do not treat the suffix as one standard. |
| XML / MusicXML / MXL | Shelf score/document and future sequencer. | Verify MusicXML document/archive structure; generic XML need not contain music. Import/render/export only after appropriate qualification. |
| PDF | Shelf document; proposed sheet-music reader. | Document viewing is separate from identifying notation or extracting playable events. No score import or inferred playback. |
| M3U / M3U8 | Cassette or ordered reference collection. | Local manifest import/export and exact authorized references. M3U8 may instead be a streaming manifest; no implicit network grant. |
| PLS | Cassette or indexed reference collection. | Local manifest import/export, explicit reference resolution, and permitted routes. Radio URL recognition is not local playlist import. |

## Per-format completion checklist

- [ ] **Art and identity:** decide physical form and print/label; fit and custody use shared components, not filename guesses. Preserve source identity and unknown states.
- [ ] **Read:** verify actual container/codec/type with bounded local inspection, then qualify the relevant decoder, parser, or document reader. Test mislabeled/corrupt input and unavailable dependencies.
- [ ] **Write / record:** for a compatible virtual audio disc, distinguish PX-7 real-time capture from PX-9 writing/copying/conversion/engraving. For event data and editable references, distinguish the owning instrument’s export from recording sound. Physical optical burning is separate from digital backing-file writes. Preserve original and existing saved-take custody; explicitly mark unsupported or deliberately not applicable.
- [ ] **Route:** demonstrate actual owned playback/output or instrument interaction, with compatible fit/seat, permission, eject/stop behavior, and no cross-device authority by implication.
- [ ] **Scan / help:** explain type, actual verification versus suffix, read/write availability, why to use, and instrument compatibility. Reuse the same reference in PX-7 FORMATS, Soul/Atlas and Shelf Details; no hidden file reads or automatic remote requests.
- [ ] **Verify:** synthetic/authorized local fixtures, actual mounted interaction, failure/negative paths, and separate live acceptance. Update inventory only for verified scope.

## Implementation references

- `components/MediaFormatReference.js` – shared educational reference; does not authorize playback, record or inspect files.
- `components/Px7FormatExamples.js` – actual illustrated PX-7 guide/stock tiers.
- `components/MediaFormatArtwork.js` – existing artwork conventions, separate from decoder admission.
- `scripts/media/hifi_minidisc_source.py` – typed local AAC/ATRAC source verification and playback lease.
- `scripts/media/owned_library_catalog.py` and `scripts/media/media_controller.py` – indexed library route and narrower typed optical admission.
- `scripts/media/credenza_media_source.py` – exact Shelf selected local MP3, FLAC, PCM WAV and Vorbis Ogg/OGA source verification.
- `services/prism/PrismAtlas.js`, `widgets/MediaDeckW.qml`, and `widgets/CredenzaExplorerLayout.qml` – guide entry and selected-file education; neither guide nor artwork is a transport credential.

AIFF, ALAC and WMA2 now have independent provisional 120 mm PX-7 stock using one neutral silhouette and explicit type labels. Final artwork is still undecided. An isolated mounted fixture selected and issued each blank, fed it through the real lower port, clicked Record/Stop against the real encoder with private synthetic silent PCM, ejected the exact filled receipt, and checked its private replay lease. No actual live input or speaker output was used. Existing CD-R/Mini CD-R WAV, FLAC, MP3 and DataPlay AAC identities remain separate. No automatic fallback to generic WAV.

Suggested order: choose final AIFF/ALAC/WMA2 artwork; build the PX-9 virtual writer/copy/conversion/engraving path in parallel with PX-7 capture profiles; WMA compatibility next; DSD read qualification and the remaining legacy readers independently. Handle playlists and score/event documents as their own reference and instrument lanes, not as fake sampled-audio discs.

### PX-9 virtual Data CD-R writer (explicit selected PCM WAV)

`scripts/media/optical_disc_write.py` proves an exact, explicitly selected local 48 kHz stereo PCM16 WAV copy into one compatible virtual Data CD-R. It requires a caller-owned private destination, a unique current blank instance and a current-blank witness serialized by that owner. It stages and verifies bytes, refuses duplicate writes, commits without replacing anything, and returns a distinct PX-9 backing receipt. `reopen_written` checks that receipt and returns a read-only descriptor. It does not burn a hardware disc, acquire a microphone, convert audio, grant a file browser or start playback.

With an ordinary full Data CD-R seated on the open PX-9, select a compatible WAV in Shelf's media view. The existing SET OUT CD cap becomes WRITE CD-R; no extra control row and no new meaning for the currently unassigned PX-9 switch. Shelf verifies the exact selected row; PX-9 reserves its blank instance and serializes the write with its private Optical owner. The source must remain exact until dispatch; once dispatched the immutable captured selection is the deliberate transaction, not whatever is later highlighted. The mechanical seat cannot be ejected during writing. The owner creates a private sibling `hi-fi-optical-discs` directory, not the PX-7 take inventory or an MPD alias. An exact filled receipt replaces the blank; no playback occurs. Eject and reseat the filled disc; the private Optical lease verifies the actual stored bytes and cues stopped. Press PX-9 Play explicitly. A full disc retains its original diameter, and the recorded backing does not overwrite or change the source.

Wrong/stale source or blank, duplicate write and incompatible format are refused. A missing/ambiguous completion asks the current owner for its result once, never retries the write; unresolved completion locks the carrier rather than claiming it's unwritten. The proof covers one session's mounted/loose custody, not permanent archive recovery across shell restarts. Discarding the only written physical receipt by ordinary stock right-click is disabled until an archive/export path is qualified. No physical burning, source modification, conversion, microphones or hardware access.

The native witness uses generated silence, a private MPD FIFO, exact private controller IPC and real mounted Shelf WRITE/PX-9 Play pointer with existing physical drop/eject handlers. User daily-session verification is separate.

### PX-9 durable written Data CD-R placement and cue snapshot

After writing the compatible WAV, eject/reseat on PX-9 and explicitly play.
Middle-click a CUE key at the desired observed position. Eject the filled
disc, hover the loose disc and press its existing **SAVE TO DESKTOP** key.
The same Hi-Fi Desktop media owner now persists the original written receipt
(blank instance, private backing URI/fingerprint, SHA-256 and bytes), label,
full carrier diameter, exact output/pose and three cue positions. It neither
copies the media again nor starts a player. Existing version-1 take and
cassette records keep their unchanged schema; an older reader encountering
the new type refuses the state rather than rewriting or dropping records.

On shell restart the saved disc appears at its verified desktop placement.
The startup projection performs a bounded no-follow private file identity,
size and PCM boundary check against its previously verified stored receipt,
rather than hashing all large discs merely to draw them. Drag it into an
open Hi-Fi workspace; the existing exact forget/resume transaction fully
verifies the written SHA and restores the cue snapshot to the same loose
carrier only after confirmation. Reseat on PX-9, which re-verifies the
backing through its own private lease, and the marker appears while stopped.
Press Play explicitly before seeking. A missing, replaced or changed
backing is unavailable; an interrupted/unpublished write is never discovered
or minted into a new disc.

This is explicit **saved-placement durability**. After resume the original
saved placement is consumed, as with existing takes/cassettes; re-save the
actual loose disc (or allow the existing previously-saved auto-park on close)
to commit updated cues. Ordinary unsaved/actively seated state remains
session-only across restart. Do not claim cue/placement recovery for generic
catalog queue rows, unsaved media, or any writer result without its original
verified receipt.

Exact Shelf MP3/FLAC/WAV/Vorbis and DVD already expose verified direct
file URI/fingerprint; a later analogous typed placement may persist those
references without copying source files, revalidate the actual local decoder
or MP4 descriptor on resume and use the existing owner to cue stopped.
Indexed catalog rows expose only the live route/epoch/queue reference, not
a durable backing fingerprint, and are not eligible here. No Shelf/Gravity
or general media-metadata authority is added by this slice.
