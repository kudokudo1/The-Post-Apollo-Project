# Network native VPN editor: first provider-backed form slice

The existing NetworkManager service and installed provider editor are still the
authority. The Network form is a finite typed presentation of admitted exact
provider data/secret keys. A field actually selected in the form must survive
the provider's own normalization; an installation that discards it refuses
review rather than silently saving a partial profile. Review holds the exact
validated candidate and explicitly chosen OpenVPN material in a private worker.
Save is an explicit commit, inactive; no activation, GetSecrets or auto retry.

Provider inventory currently admits ten categories, not arbitrary plugins:

| Family | Categories | Source of matching input/key names | Native gaps |
| --- | --- | --- | --- |
| OpenConnect | AnyConnect, Network Connect, GlobalProtect, Pulse, F5, Fortinet, Array | [Editor source](https://github.com/NetworkManager/NetworkManager-openconnect/blob/main/properties/nm-openconnect-editor.c), inspected blob 1074e688807bd5fe9910fedd6eb708ce9a9fb463; UI c10d90714423150e18e05cf9435a6b088f3c8b27; service keys dc88a4f56644bac0d420fe030bfe4fe84cc59a15 | Certificate chooser details/PKCS#11, exact conditional protocol controls, token provisioning, CSD executable wrappers deliberately refused. |
| OpenVPN | OpenVPN | [Provider source](https://github.com/NetworkManager/NetworkManager-openvpn), editor 0f86b7c7706d9e4fda4a46196000a15a70d92511, UI 3136669bc56d951c06c364b2f4711574afd1a498, key header 777645b237a0922a07ce73cdc3ada1553421f208 | Exact conditional auth, certificate picker/key types, complete dynamic cipher/TLS/compression options, CRL directory, advanced flags and proxy credential modes remain to qualify. |
| SSH | SSH | [Provider source](https://github.com/danfruehauf/NetworkManager-ssh), editor 5097b83fb10582246f92becf7771333bfbbc536a, UI bcd0d10344c37427abf54be41d1f25fd23855b1a, key header 7e2896ca11883de83cce8c2af44b7f6cdade9d57 | Actual agent/key picker, dependency rules for forwarding and IPv6, installed provider normalization. |
| VPNC | Cisco-compatible | [Provider source](https://github.com/NetworkManager/NetworkManager-vpnc), editor b7d3ca3d3fe125350a2d32eabc6e75df18a3d23d, UI c30ffcfff6995eb1949fee4ab91fdef5bf496776, key header b4fedcf98594ed1c8c1a9d27c41e84e4595c71e7 | Password-storage modes, encryption and DPD options, interface conditionals; weak algorithms require explicit review. |

The installed plugin token-mode combo supplies actual supported entries, not
guessed token values. L2TP/PPTP/SSTP/strongSwan are not among this repository's
current admitted installed provider mappings; no plugins are installed or
inferred.

This is NOT native field parity yet. The native form offers the initial
provider-shaped schema, and a clearly marked installed provider fallback
remains until exact controls and provider compatibility are qualified. Existing
stored secrets and material replacement are not admitted by the current owner;
they are preserved, not loaded. A future scoped custody transaction is needed
for replacement, not a second writer. No arbitrary script execution.

Proof: pure finite field policy and actual isolated Qt pointer/typing/masked
field/explicit review→commit test. Hosted private Fedora tests exercise actual
installed provider normalization for all ten categories, exact inactive save,
and mounted Network Add/Gear. Local cloud lacks libnm and the provider runtimes;
their actual parity and installed-provider execution remain unverified until
those tests pass.
