# Gravity // saved native Wi-Fi and Ethernet profiles

Saved Profiles shows NetworkManager-visible Wi-Fi or Ethernet profiles, including
networks not currently within scan range. It is opened explicitly, with no
background profile polling. Select one exact profile, edit autoconnect/priority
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
typed verification, with no real system bus or network mutation. Hidden SSID
creation and enterprise/VPN settings are separate next steps.
