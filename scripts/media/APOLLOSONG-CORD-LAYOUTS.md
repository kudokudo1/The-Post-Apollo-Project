# ApolloSong cord layouts, phase 1

This module stores and checks visual layouts. No shell button, startup restore,
socket claimant, PipeWire/audio route, microphone or playback owner calls it yet.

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

1. Register stock and spawned ApolloSong instances with a shell-owned layout
   controller. Export Factory from initial sockets, and snapshots from stable
   exact seat/park state once no gesture is active. Use the hardware output
   identity available on the shell, and refuse unknown/ambiguous tokens.
   Carry every stock ID and verify membership before applying any plan.
2. Put **Cord Layouts** by **GEAR** in Apollo Mixer. Mixer presents and emits
   intent; the shell owns the snapshot. Preview each restore against current
   typed physical sockets and owners. Missing, covered, occupied, incompatible
   or off-output endpoints must remain unresolved, not get a replacement or
   evict another plug. Revalidate at confirmation; the preview is not a lease.
3. Apply only through a separate visual-settle path in the shared cord runtime.
   Never synthesize a mouse-up, route request, signal-ready flag or audio grant.
   A changed active audio owner must be treated as blocked until an explicit
   deliberate disconnect. Preserve sound and current live seats on failure.
   Remember the largest actual spawned serial to keep future IDs distinct.

Portable store/preview verification:

    python3 -B tests/media/test_apollosong_cord_layouts.py
