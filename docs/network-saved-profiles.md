# Gravity // saved native Wi-Fi and Ethernet profiles

Saved Profiles shows NetworkManager-visible Wi-Fi or Ethernet profiles, including
networks not currently within scan range. It is opened explicitly, with no
background profile polling. Select one exact profile, edit profile name, autoconnect/priority
or supported IPv4/IPv6 automatic, static, disabled and IPv6 link-local settings;
addresses/prefixes, gateway and ordered DNS lists are typed and validated.
The advanced editor remains available for enterprise/VPN and complex settings.

The installed Quickshell API lists per-network NMSettings objects but does not
export a writable profile inventory/schema. This adapter uses NetworkManager's
native D-Bus Settings interface and installed libnm validation. The manager
remains the single settings owner and permission authority. The RPC owner is
pinned to the observed bus unique name; profile path, UUID and decimal version
must match fresh readback. Update2 uses the atomic version-id check and
NO_REAPPLY (changes are for the next connection). The entire nonsecret settings
variant is preserved except explicitly edited properties. No GetSecrets calls
or secret arguments. Upstream NetworkManager Update2 merges existing system and
agent secrets into an update that contains none.

Deletion targets exactly one saved profile, requires a second explicit click,
and refuses an observed active connection. NetworkManager does not offer
version-conditional Delete; identity/version/active state are checked immediately
before native Delete and absence verified afterward. No claim of atomic
compare-and-delete. Unknown results require explicit refresh, never auto-retry.

Native isolated tests use synthetic profile owner callbacks and actual libnm
typed verification, with no real system bus or network mutation. Hidden SSID creation supports Open, OWE, WPA2 Personal and WPA3 Personal.
A masked password travels once in bounded process stdin to the typed Settings
variant; no file, output, command argument or Post Apollo password store.
Save-only creates an inactive profile with autoconnect off. Save & Connect
uses the selected managed Wi-Fi adapter and native AddAndActivateConnection2.
Existing saved profiles can activate by exact profile and device. Active
adapter replacement has a second confirmation; activation acceptance is not
connection success, actual active connection State is observed. Advanced
enterprise/VPN and binary SSIDs still require the advanced editor.
A private synthetic D-Bus service verifies native typed GetSettings, versioned
Update2, Delete and AddAndActivateConnection2 wire signatures and secret-free
readback, independent of the host system bus.

Personal system-saved WPA2/WPA3 passwords can be replaced explicitly without
retrieving the previous secret, using the same versioned Update2. Profiles
with agent-owned/not-saved passwords or additional unsupported setting types
retain the advanced editor fallback; including a new secret changes the
backend's secret-merge policy, so this narrower admission is deliberate.
A successful Update2 is reported as accepted, not a secret readback. An
active Wi-Fi profile can be disconnected via a second explicit click. The
exact corresponding active connection object must be unique; the adapter
reports actual profile absence or continued activation, never auto-retries
or toggles the radio.
