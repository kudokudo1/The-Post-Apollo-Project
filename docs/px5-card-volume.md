# PX-5 SD volume: storage ownership

The previous card was a temporary reader of four PX-5 preference files living under the shell's data root. The durable card mode instead mounts one exact, persistent card volume, backed by a directory on the same filesystem. The four existing readers/writers retain their schemas and operation custody. Insertion changes only their authorized storage directory; no content is copied. Ejection or closing the host revokes the path and loaded favorite projections. The card receipt is reconstructed from its immutable volume ID across shell restarts; other blank cards cannot duplicate or mount that volume.

Scope: radio favorites, library favorites (references, not audio bytes), docked layout and deck size. PX-7 takes, audio media, other widgets and cord layouts remain where their existing owners store them. Size/layout already applied to a visible instrument may remain physically in place when storage is removed; additional preference writes are unavailable without the card.

## Activation remains an explicit offline operation

No migration is initiated by insertion or by this patch. Without a manifest the prior internal storage behavior remains. To activate, first stop **every** shell instance or other owner that can access this exact data directory, verify its path, and obtain the operator's approval for the live migration. Then the offline helper accepts that exact directory and `--offline-confirmed`. It creates a durable journal and uses same-filesystem atomic renames, not copies, for each existing file. It writes the volume manifest only after all moves complete. Interrupted migration can resume with the same identity; ambiguous duplicate files or invalid metadata fail closed. Do not manually create a manifest or run the helper against a live owner. Once resumed, summon the assigned PX-5 SAVE card through Add Gear and insert it. The card mounts the same records, not a new empty database.

No migration is authorized merely by merging this branch. Card mode on subsequent shell launches comes exclusively from the completed volume manifest; an incomplete migration marker blocks access. Native tests use only disposable data and actual card insertion/ejection. The test runner verifies changed data is found only in the mounted volume.

## Loose desktop placement

The manifested PX-5 volume card has the same hover **SAVE** affordance as
the other portable media. Saving writes its exact volume receipt ID, output
and rigid position/orientation to the existing desktop-gear pose store, not
into the mounted volume. Moving or scrolling changes the live pose; saving
again updates that home pose. Right-click a loose card to return it to stock
and retire its saved pose using the store's exact compare-and-swap receipt.
Right-clicking a seated card or its occupied rail only ejects it.

On shell restart, the pose store can reissue that card once only when the
actual completed PX-5 manifest supplies the same volume receipt and the
recorded output exists. It appears loose, never inserted or mounted. The pose
has no storage path, database contents, label override, grant or connection.
The validated PX-5 owner still controls all admission and storage access.
Generic blank cards and legacy read-only pilot cards remain session-only;
there is no invented persistent volume/owner assignment. An absent, invalid,
incomplete, or replaced manifest leaves an old pose inert.
