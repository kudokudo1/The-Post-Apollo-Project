# ApolloSong cord layouts

**Mixer → Cord Layouts** saves the current common-cord inventory and previews
Factory, My Default or saved presets. The inventory reads actual claims and
parked poses. It flags a stock loose end with no observed pose as unplaced.
Preview is not Apply: no startup restore, socket claimant, PipeWire/audio
route, microphone or playback owner is changed here.

- **Factory Layout** is an immutable stock snapshot exported by the shared
  ApolloSong owner. It is not a writable label, file or preset in this store.
  Factory export must read initial stock connections, not the live dragged
  state. Never infer an unopened socket from a shadow or launcher proxy.
- **My Default** is a separate explicit write. Read startup from that slot or,
  if it has never been saved, Factory. Opening a named preset never writes
  either slot; creating and replacing a named preset are distinct actions.
- **Saved Presets** are separately named snapshots, not audio recipes. The
  versioned document contains only cord/head/project socket IDs, type,
  ST/MONO mode, exact output token and output-local parked pose. No device
  handles, process IDs, stream nodes, credentials, sessions or live leases.

## Next integration

1. Runtime inventory registration and Mixer Save/Preview are implemented.
   The shell handles intents; Mixer never owns cables. There is deliberately
   no Load or Apply button until the current visual and audio owners can be
   checked and committed safely.
2. At confirmation revalidate every typed endpoint, current owner and
   stable output. A preview is not a lease, and missing/covered/conflicting
   positions must not evict a current claimant or get an invented substitute.
3. Apply only through a separate visual-settle path in the shared cord runtime.
   Never synthesize a mouse-up, route request, signal-ready flag or audio grant.
   A changed active audio owner must be treated as blocked until an explicit
   deliberate disconnect. Preserve sound and current live seats on failure.
   Remember the largest actual spawned serial to keep future IDs distinct.

Portable store/preview verification:

    python3 -B tests/media/test_apollosong_cord_layouts.py
