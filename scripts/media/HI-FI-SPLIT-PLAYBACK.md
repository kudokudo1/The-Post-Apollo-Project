# Hi-Fi split playback trial

The trial is off by default. In an approved test session, configure
`POST_APOLLO_HIFI_SPLIT_PLAYERS=1` before starting that test QuickShell instance.
This switch is for qualification, not an additional button in the deck.

## Interaction

- Library and Radio use different socket owners and software gain. Radio
  does not accept local files, playlist editing, or generic stream URLs.
- The first explicit Search can bring up that source's idle service with the
  existing verified output and Library folder. Browsing modes does not start
  audio, and Search/Select/Load do not play. Play still requires an exact target.
- Switching between Library and Radio targets that source's transport and volume
  without stopping the other. Weather and Empress are separate paths.
- The managed services live in the user's systemd session, outside QuickShell.
  After a QuickShell restart, the deck probes their exact process/socket
  identity and reattaches rather than running another player.
- An old owner already using the Library socket is never silently stopped or
  adopted. A legacy player may require an intentional one-time migration after
  it is idle; Radio's new socket does not depend on retiring that owner.
- The trial preserves the Library's folder/output setup. Queue is a Library
  view in this trial, not an editor for live radio streams.

Tests use mock systemd responses and isolated radio/library fixtures; they do
not start the operators' players. Host activation, migration, physical audio
and recovery from upstream station timeouts are separate validation steps.
