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

## Profile gear sections (bounded backend)

The same explicit list/edit owner exposes General, link-type, Security, DCB,
Proxy and IPv4/IPv6 fields. It reads saved Bluetooth network **profiles** (PAN
or DUN), not all paired Bluetooth devices. Bluetooth pairing/activation remains
outside this settings adapter. Existing Wi-Fi activation is unchanged.
An inventory is one explicit request; no additional polling. The typed
nonsecret inventory projection does not return credentials or PAC script text.

- General: existing name, autoconnect and priority; current-user-only/all-user
  visibility, metered enum, auto-connect retries, firewall zone, and automatic
  saved VPN UUID. Multi-user ACLs and multiple secondary VPNs are read-only
  here; unrelated values remain unchanged. Explicit draft confirmation is
  required before widening a current-user ACL, changing firewall zone, or
  enabling a different automatic VPN. The OS remains the permission authority.
  Firewall zones are read from the installed firewalld runtime owner without
  auto-start, plus the UI's Default (empty value) and current stored value.
  When unavailable, do not invent installed zones. VPN entries are exact saved
  VPN UUIDs, not display-name guesses; their secrets are never read.
- Link: Wi-Fi hidden and MTU; Ethernet MTU/autonegotiation/speed/duplex; exact
  current Wi-Fi band/channel/mode, MAC and BSSID, and Bluetooth address/type
  remain read-only in this slice. Editing radio identity, changing connection
  type and Bluetooth pairing are separate operations.
- Security: the existing explicitly masked personal password-replacement owner
  is reused; 802.1X configured status is visible but enterprise credentials
  remain with the advanced editor. No secret retrieval.
- Proxy: no proxy or automatic PAC, browser-only and credential-free HTTP(S)
  PAC URL. Existing unsupported/credential-bearing URLs remain opaque and
  untouched when not explicitly edited. PAC script text is read only on
  an explicit exact-version profile request, not ordinary inventory.
  The native UTF-8 1 MiB boundary is verified by installed libnm;
  oversized sources are never truncated. Editing only another property
  preserves the exact prior script and URL; clearing requires explicit empty
  source values. No PAC fetch or execution by Post Apollo; the existing native
  manager may consume the saved configuration. The full other settings
  dictionary remains preserved.
- DCB: Ethernet-only exact app flags/priorities, FCoE mode, 8-element priority
  arrays/flags; validates the complete connection via installed libnm before
  save. This is saved profile configuration and not a claim about NIC support.
- IP: existing IPv4/IPv6 address settings plus explicit route-metric, never
  default, may-fail and ignore-auto-routes. Advanced routes remain intact.

Nested patch fields are sent only when edited; existing basic request schema
continues to work. Every submission uses the same owner/UUID/path/version
witness, NO_REAPPLY and versioned Update2, then fresh exact readback of the
edited projection. The native manager controls whether particular settings
also affect an active connection (e.g. metered); the adapter does not actively
reapply or reconnect. Reference:
<https://networkmanager.dev/docs/api/latest/nm-settings-dbus.html>.

### DCB master and five independently configured rows

For Ethernet, the master `dcb.enabled` reports actual presence of the native
DCB setting. `{dcb:{enabled:true}}` creates the native default setting;
`{dcb:{enabled:false}}` removes that setting only, preserving all other
connection settings. The existing `configured` alias remains compatible.

Five rows use native flag masks 0 (off), 1 (Enable), 3 (+Advertise), 5
(+Willing), or 7 (all). Installed libnm refuses Advertise/Willing without
Enable. FCoE/iSCSI/FIP priorities are -1 default or 0–7; FCoE controller mode
is fabric or vn2vn. PFC has eight 0/1 priority values. Priority Groups has
eight group IDs (0–7 or unrestricted 15), group bandwidth percentages totaling
100, per-priority shares totaling 100 per assigned normal group, eight strict
0/1 values, and eight traffic classes 0–7. Unconfigured array defaults are
eight zeros; enabling PG requires a real bandwidth configuration.

An explicit row-off clears only the dependent app priority or priority
arrays that libnm requires to be default when disabled. Contradictory edits
are refused. Other rows and unknown properties stay untouched; changing the
master off is the explicit exception that removes the full DCB setting.
Exact complete known DCB readback witnesses reset and untouched fields.
This modifies the saved NM profile only, not the active NIC/DCB hardware.
Reference: <https://networkmanager.dev/docs/api/latest/settings-dcb.html>.

### Explicit PAC script source

`read-proxy` requires the same exact bus owner, profile UUID/path and observed
VersionId as Edit. Only that local explicit result contains the stored script,
with `pacScriptEditable` and configured flags; ordinary list and Edit receipts
never return script text. Unsupported/oversized source returns null (never
a truncated editable copy). `proxy.pacScript` is an optional exact UTF-8
string patch; absent preserves source bytes, an explicit empty value clears it.
The installed libnm permits up to 1,048,576 UTF-8 bytes and requires the
FindProxyForURL marker; PA verifies it using libnm without executing JS.
The separate extended JSON input bound applies only to explicit PAC edit
requests; all unrelated request fields remain within the original 64 KiB
bound. Newlines, quotes and Unicode are preserved without normalization.
Source is passed through private process stdin and only exact local readback
through stdout, not command arguments, logs or another persistent store.
Reference: <https://networkmanager.dev/docs/api/latest/settings-proxy.html>.
