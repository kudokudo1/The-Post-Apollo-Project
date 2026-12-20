# ApolloSong cord layouts

**Mixer → Cord Layouts** saves the current common-cord inventory and previews
Factory, My Default or saved presets. The inventory reads actual claims and
parked poses. It flags a stock loose end with no observed pose as unplaced.
**Apply Preview** can restore seats and parked poses (and ST/MONO) on the same
existing spawned cord inventory. The entire operation is refused for a moving
cord, a changed stock/audio cord, a different inventory or output, or a
conflicting/unknown changed seat. An exact unchanged stock/audio seat stays
untouched. No playback, capture, or audio route is started by applying.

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

## Apply and startup boundary

The shared owner re-reads actual cord/port identities immediately before Apply.
It rolls back the full visual change if any exact typed reservation fails.
The operation does not dispatch the plug release signal or call route owners.

Automatic My Default startup restore is deliberately not enabled here. Startup
must safely recreate the selected saved gear roster, identify the exact output
and validate actual socket availability and ownership without waiting forever
for a panel that may stay closed. Factory and named previews already work
independently. Changing the number/types of owned cords, or re-patching stock
audio sockets, remains a separate operation rather than silently replacing an
existing route or writing over My Default.

Portable store/preview verification:

    python3 -B tests/media/test_apollosong_cord_layouts.py

    node --test tests/media/test_apollosong_cord_apply.js
