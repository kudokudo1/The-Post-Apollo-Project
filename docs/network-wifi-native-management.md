# Gravity // local Wi-Fi management, first native bearer adapter

The Network module continues to own the single Quickshell Networking observation
and its existing passive link notifications. `NetworkWifiActions` is the scoped
physical Wi-Fi action adapter. It has no Universal Connections trust or Universal
Sign-In identity grants, no remote route authority, and no endpoint discovery.

## What this slice actually does

- Explicit bounded 12-second native scanner lease on the exact observed
  interface; preserves a scanner already active when requested and retires only
  its own lease on departure.
- Explicit software radio on/off, hardware-block refusal, actual property
  readback; no toggle on opening, closing, or selecting a mode.
- Exact current observed network object connect/disconnect; unsaved open/OWE and
  admitted WPA/WPA2/WPA3 personal. Saved profiles use native connect first. The
  masked password prompt is created only for the native `NoSecrets` callback
  on a supported personal security type, clears on submit/cancel/stale target,
  and directly calls the existing native `connectWithPsk`.
- NetworkManager may save the password in its existing profile. Post Apollo
  creates no password property, credential file, command argument, log or
  clipboard copy, and never retrieves existing secrets. Advanced unsupported
  security/profile types retain the existing explicit editor handoff.
- Existing physical bearer and notification observations stay authoritative;
  no fabricated "connected" status or retry when outcome is unknown.

## Still needed for complete ordinary NetworkManager editor replacement

Saved profiles independent of current visibility/scan, supported edits and
exact removal confirmation, autoconnect/priority, IPv4/IPv6/DNS/DHCP/static
configuration, hidden network creation, and explicit error/recovery. Corporate
802.1X, VPN, advanced routes and Bluetooth authenticated pairing are distinct
owner paths, not implied by the personal Wi-Fi workflow.

The installed Quickshell 0.3.2 QML type metadata exposes WifiNetwork
`connectWithPsk`, `security`, `connectionFailed`, network `connect`,
`disconnect`, and WifiDevice `scannerEnabled`. It does not expose a complete
writable NMSettings profile schema. A subsequent profile editor should use the
native NetworkManager settings owner, not invent settings or retrieve secrets.

Reference contracts:
- https://quickshell.org/docs/v0.3.2/types/Quickshell.Networking/WifiNetwork/
- https://quickshell.org/docs/v0.3.2/types/Quickshell.Networking/Network/
- https://quickshell.org/docs/v0.3.0/types/Quickshell.Networking/WifiDevice/
- https://networkmanager.dev/docs/api/1.56/nm-settings-nmcli.html

Qualification: actual isolated native Network window and injected synthetic
owner callbacks, with the system bus absent. No real network changes.
