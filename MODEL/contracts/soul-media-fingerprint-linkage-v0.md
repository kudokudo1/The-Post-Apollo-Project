# SOUL // Local media recognition and preservation

> STATE // Design note · 2026-12-24 · No implementation or media acquisition authorized

## Purpose

Soul remembers the relationship between an authored chapter and a particular recording, even when a source URL disappears. The chapter should be readable offline without depending on a network or a bundled soundtrack. When the operator already has an authorized local recording, Post Apollo should be able to recognize it automatically, even if its filename, album, creator tag, encoding or storage path differs.

Acoustic fingerprints are compact descriptions of recordings based on their audio characteristics. They are not playable audio, a replacement for the recording, or proof of redistribution permission. An exact file hash and a recording fingerprint solve different problems: identical bytes versus sufficiently similar recorded audio. Treat fingerprint outputs as fallible, versioned observations, not unique cryptographic identities.

## Physical grammar

- Proposed Soul SD card: a removable, user-controlled carrier for chapter/media associations, trusted fingerprint references, provenance, saved bindings, and optionally media the user is authorized to place there. The card is not a permanent global grant of filesystem access.
- Shelf owns storage and its user-selected library locations. Hi-Fi owns the media index, recording recognition and playback. Soul owns the chapter, reference, commentary and selection of accompaniment. Apollo Mixer owns the separate narration/music signal levels and routing.
- Preserve the existing curated Soul reader and media ownership. Do not introduce another player, downloader or parallel music library. A card can remain a logical record carrier even without bundled audio.

## Recognition and local binding

1. Store a stable chapter association: recording identity, artist/title display metadata, official source when known, provenance, duration where available, matching algorithm/version, and trusted reference fingerprint only from an authorized reference recording. Keep attribution independent of file metadata; do not replace authored credits with incidental tags.
2. Reuse an existing fingerprint engine if it meets the requirement (evaluate maintained acoustic fingerprint tools rather than inventing a matcher). Generate compact fingerprints only for files in explicitly authorized Hi-Fi/Shelf library locations. Index incrementally, reuse unchanged observations, and keep local processing and resource costs bounded.
3. Compare recording fingerprints and duration; metadata and file hashes are additional evidence. Only bind automatically when a trusted, validated match is unambiguous and the user has granted access to the local file. A different version, cover, remix, excerpt, ambiguous candidate, or missing reference remains unresolved. Do not silently treat all recordings of one composition as interchangeable.
4. Offer a clear one-time selection or manual association for unresolved cases; remember the selected recording and exact scope. Revalidate on move, replacement, permission removal or re-index. Preserve chapter identity when a file is absent. No automatic downloading, network recognition upload, media copying, permission expansion or playback simply from a match.
5. Play through the existing Hi-Fi source and mixer under the operator's playback settings. Narration and accompaniment may be independent. If no local recording exists, offer a supported official stream when available or a user-provided copy. Offline reading remains useful if neither is possible.

## Preservation and creator rights

Retain the authored commentary, credit, work identity and source history locally, including if a link stops working. Source availability checks should report unavailable or changed routes rather than remove historical evidence or silently substitute another work. Store a fingerprint only when the authorized reference audio and permitted fingerprint handling are established. A fingerprint is not authorization to distribute music. Bundle recordings only with an appropriate redistribution permission; keep user-local copies and distributable assets distinct. If the creator cannot be reached, maintain acknowledgment and unresolved association without bundling their recording. No special account or Internet connection is required to match authorized local recordings.

## Expected benefits beyond Soul

Reconnect media when files move, identify duplicate candidates across formats, preserve playlist and cartridge identities, and make restored recordings discoverable without manually correcting tags. Never delete a suspected duplicate or overwrite a user's selection automatically.

## Acceptance before implementation is declared complete

- Same authorized recording with different filename, tags and encoding can be recognized locally.
- Alternate recording or ambiguous candidate is not silently substituted.
- Moving the file or removing the SD card/update scope is handled without lost chapter content or lingering unauthorized access.
- Missing audio and dead URLs do not prevent offline reading; no protected music is acquired during tests.
- Independent music/narration routing uses existing owners; user can stop, mute and choose whether playback follows chapter navigation.
- Demonstrate load, index update, resource bounds and stale-reference behavior on disposable test material before operator acceptance.
