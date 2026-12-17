# Projector entry boundary

The desktop still mounts exactly one in-shell ProjectorW. ProjectorEntryFacade
forwards the dock toggle, Dock menu state, and Tasks/Apollo Hub knowledge links
to that same owner. Reference parsing, local index state, Keep Open, startup
reopen policy, geometry registration, and persistence are not duplicated.

The alternative owner is a dormant injection seam for the eventual packaged
SwayPX actor. A future host must mount **only one** owner and explicitly attest
the actor transport's custody. If admission is absent, withdrawn, or mixed
with a local owner, commands are refused without creating a surface, starting
a process, or falling back to a second owner. The façade is not an actor
authentication mechanism and does not grant a geometry lease.

SwayPX #239's private open-epoch fixture tested lease retirement when an
actual Projector closed without unmapping. This change does not install its
test actor, authorize motion/input, or change the single geometry writer.
