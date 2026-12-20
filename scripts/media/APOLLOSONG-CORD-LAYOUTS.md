# ApolloSong cord layouts

**Mixer → Cord Layouts** saves the current common-cord inventory and previews
Factory, My Default or saved presets. The inventory reads actual claims and
parked poses. It flags a stock loose end with no observed pose as unplaced.
**Apply Preview** can restore seats and parked poses (and ST/MONO) on the same
spawned cord inventory. It can also recreate saved loose wires or remove loose
extra wires, including Factory's original roster. Changing a roster and moving
retained cords are separate transactions. An exact unchanged stock/audio seat
stays untouched; a changed one, missing display, active drag or conflict
prevents the entire transaction. Applying never starts audio.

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

On startup only explicitly saved **My Default** is considered. The controller
waits for actual output and stock ownership evidence. It can recreate a loose
spawned roster, never attach a saved cable, claim an absent display, take over
an existing gear session, or move a stock contact. If evidence does not arrive
before the readiness deadline, the startup layout is kept and the Mixer
reports why it did not restore. With no saved My Default, no startup write or
restore is attempted. A saved selection and its named presets are never
rewritten by a load or fallback.

Portable store/preview verification:

    python3 -B tests/media/test_apollosong_cord_layouts.py

    node --test tests/media/test_apollosong_cord_apply.js
