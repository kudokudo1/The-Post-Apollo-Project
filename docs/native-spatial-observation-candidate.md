# Tesseract / Stage Director — exact native observation candidate

Status: **receipt consumer rehearsal, not connected native observation**.
No changes to the live registry, geometry requests, owner dispatch, SwayPX
builds, fixed Weather/Company namespaces, or Projector controls. Atlas continues
to label local estimates as requested. An authenticated producer is absent.

## Exact producer boundary

The existing GET_OUTPUTS layer inventory is compositor-derived but identifies
rows only by namespace/layer and output-local extent. It must not be joined to
an Atlas widget by namespace, dimensions, order or title. GET_TREE likewise
does not identify layer-shell roles. The existing private Projector Qt 6.11.2
QPA witness borrows the actual Qt Wayland display and exact window wl_surface,
qualifies the private peer by SO_PEERCRED, and detects replacement. Its native
snapshot currently requires the separately qualified grouped-move binding.
Do not grant that movement capability simply to observe a surface.

Implement the next qualification inside the Stage Director owner, not by
creating an IPC writer or adopting Company/Weather namespaces. A same-client
request for an exact wl_surface obtains a compositor-issued opaque mount
generation. The server verifies resource class before calling
wlr_surface_from_resource, finds the exact layer role with
wlr_layer_surface_v1_try_from_wlr_surface, then checks role resource's client,
role->surface, layer->layer_surface, mapped state, live enabled output and
scene-node identity. No client-generated object ID is globally unique.
Bind the opaque token to client, root resource, role resource, mapped lifetime,
output, and compositor session. Reject duplicate enrollments unless explicitly
replacing the old grant. Unmap/destroy/output change retires the old grant;
even a remap with the same numeric resource ID needs a new generation.

The actual sample, inside the compositor while this registration is alive:

```c
/* Illustrative body for the separately owner-reviewed native sampling function.
 * Identity checks and revocation listener lifetime occur before this body. */
int lx, ly;
if (!layer->mapped || !role->surface->mapped ||
    !layer->output || !layer->output->wlr_output ||
    !layer->output->wlr_output->enabled ||
    role->output != layer->output->wlr_output ||
    layer->layer_surface != role ||
    layer->desc.relative != &layer->tree->node ||
    !wlr_scene_node_coords(&layer->tree->node, &lx, &ly))
    return false;
sample->configured_x = lx;
sample->configured_y = ly;
sample->configured_width = role->current.actual_width;
sample->configured_height = role->current.actual_height;
sample->committed_width = role->surface->current.width;
sample->committed_height = role->surface->current.height;
```

Confirm the declared coordinates against the current native scene coordinate
space and output origin with a nonzero-offset secondary output. Configuration,
committed client size and presentation are different facts; no pixel/presentation
claim follows from these fields. No set-position, set-size, focus, key, seat,
arrange or grouped-move operation belongs in this sampler. Register unmap and
role-destroy listeners before issuing the first receipt; remove both safely at
retirement and ensure old observations cannot dereference retired objects.

## Receipt consumer

`NativeSpatialObservationPolicy.js` is an isolated, tested validation policy.
It accepts receipts only from the supplied authenticated producer identity and
exact current registration, for that widget mount, compositor session,
compositor-issued mount generation and output. It validates range and shape,
uses increasing revisions, returns a defensive snapshot, separates configured
geometry from committed size, and permanently retires on an authenticated
revocation or owner close. The transport must provide these opaque identities;
JavaScript object identity does not authenticate a native client.

Do not instantiate the gate in ordinary Atlas until a qualified real producer
is available. In that integration preserve the existing requested rectangle as
a separate value even when configured information exists. Label unavailable and
stale explicitly, and treat disappearance/restart as revocation. Native
geometry has no effect on the existing router's authorization or execution.

## Qualification plan

1. Reuse the established private exact-window QPA witness against one
   disposable Quickshell PanelWindow, one sibling, and a second private client.
   Do not attach a movement lease, synthetic seat or pointer. Prove numeric
   same namespace / wrong client / sibling substitution fails.
2. In native SwayPX receive exact resource request over a same-client read-only
   channel, obtain the actual scene rectangle and committed client size, and
   check a secondary output's negative/nonzero global origin.
3. Hide/unmap then remap the exact window; validate the stale generation never
   returns geometry and a freshly issued generation succeeds. Destroy the
   owner and restart the compositor; stale receipts remain refused.
4. Connect the verified QPA transport to Atlas in a private fixture and confirm
   requested and configured values differ when reservations constrain placement.
   Verify ordinary production install still has no test-only selector or hook.
5. Only with separate owner approval integrate the non-privileged read-only
   transport and keep native movement/write authority unchanged.

Hosted SwayPX already contains the pinned Nix headless build pattern
`stage-director-real-mapped-watch-layer.yml` and actual Qt QPA test pattern
`stage-director-weather-qml-real-wayland-event-loop.yml`; they are useful
infrastructure, but the latter tests Weather and does not package the exact
Qt 6.11.2 Projector QPA private witness. On the inspected desktop, the previous
isolated SwayPX executable and prebuilt QPA witness survive; their extracted
wlroots-0.20 development headers no longer exist. No host dependency
installation or active compositor modification was attempted. No new native
sample was obtained. Current policy test is synthetic acceptance only.
