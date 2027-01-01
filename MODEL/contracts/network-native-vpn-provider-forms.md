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
remains until exact controls and provider compatibility are qualified. Existing stored secrets are preserved, not loaded. Explicit managed material
replacement by the native form uses the version-bound transaction described
below; stored-secret replacement still needs its separate scoped custody path. No arbitrary script execution.

Proof: pure finite field policy and actual isolated Qt pointer/typing/masked
field/explicit review→commit test. Hosted private Fedora tests exercise actual
installed provider normalization for all ten categories, exact inactive save,
and mounted Network Add/Gear. Local cloud lacks libnm and the provider runtimes;
their actual parity and installed-provider execution remain unverified until
those tests pass.

## Follow-up: exact option controls and remaining itemized parity

The second candidate adds conditional auth/IPv6, password storage choices and
explicit masked reveal, existing local file picker plus direct input, OpenVPN
actual cipher listing (same fixed local executable and --show-ciphers as its
provider), exact upstream spinner bounds, one compression selector and one TLS
key mode, certificate name verification modes, VPNC interface/encryption mapping
and SSH tunnel-device/interface values. Existing stored secrets remain locked; explicit native OpenVPN material replacement
now uses a version-bound private generation (see below). Existing explicitly selected local non-OpenVPN
certificate/key path replacement follows the current owner already supporting
that configuration. No plaintext values from existing secret storage.

The following is a control-level checklist from the real source/provider
dialogs. "Mapped" is a source-backed control and exact backend check, not a
claim of hosted native PASS.

| Provider group | Mapped native fields/actions | Remaining |
| --- | --- | --- |
| OpenConnect protocol / connection | category-fixed protocol, gateway, proxy, user agent, reported OS, filesystem-ID passphrase derivation, reject invalid cert, disable UDP | Runtime host checker CSD and wrapper blocked by existing executable policy; visible explanation rather than executable input. |
| OpenConnect certificates | CA, user cert/key, protocol-dependent machine cert/key, local file picker | PKCS#11 URI/token-backed certificate selection requires separate admitted material mechanism; token mode combo is runtime filtered; provider's actual connection-time authentication forms stay with provider, not setup form. |
| OpenConnect token | installed token mode IDs, new token secret masked/reveal, conditional editable modes | Existing token and rotation require scoped credential replacement transaction, no GetSecrets; enrollment is not simulated. |
| OpenVPN authentication | all four actual auth modes, username, password/storage, CA/user certificate/key/passphrase, static key/direction/local/remote IP | PKCS#11 chooser remains blocked; exact existing selected local material can use the version-bound replacement described below. |
| OpenVPN General | port, renegotiation, compression direction and algorithm incl legacy, TCP, device name/type, MTU/fragment/MSS, remote random/FQDN/hostname, TUN IPv6, ping/exit/restart, changed peer address, maximum routes | Actual provider version may refuse variant; review checks exact survival. Ping exit/restart mutually exclusive. |
| OpenVPN Security | actual local cipher list, exact provider HMAC list, data ciphers and fallback, key size, NCP toggle, CRL file | Native live CRL directory now uses explicit local directory identity; imported config references remain held until explicit dependency selection. |
| OpenVPN TLS | name-verification mode with name/subject, server/client role, NS cert type, TLS auth/crypt/v2 mode with conditional key/direction, extra certs, cipher, min/max version, min-or-highest | Existing selected TLS material uses the version-bound replacement; dynamic provider-specific advanced controls not yet all qualified. |
| OpenVPN proxy / further | HTTP/SOCKS type and conditional host/port/retry/user/password/storage, MTU discovery, connect timeout, push peer info | Existing credential replacement requires canonical custody transaction; no new writer. |
| VPNC authentication | gateway/group/user, new user/group password and flags, hybrid mode and CA | Existing stored secret flags/secret replacements locked, provider live auth dialog preserved. |
| VPNC Advanced | domain, vendor, app version, interface name, secure/single DES/no encryption choices, NAT traversal, DH/PFS, local port, disable DPD | Actual old provider weak/no-encryption modes are explicitly named, never default; installed plugin validation still required. Interface property is connection.interface-name rather than invented VPN data. |
| SSH connection / authentication | gateway, remote/local IP and netmask, optional IPv6 triplet, SSH agent/password/key auth, actual Saved/Always Ask, password show/hide, local key file chooser | Agent socket is selected by actual provider at connect; never copied into profile by form. Existing secret replacement locked. |
| SSH Advanced | port, MTU, remote device number (0–255), TAP, remote username, sudo, no remote command, no tunnel-interface name, SOCKS/local/remote bind, password prompt | Provider's actual connect-time behavior remains authoritative; no test connection/tunnel. |

Exact OpenVPN compression mapping corroborated by upstream shared/utils.c
blob d688adcbc41dbcb935c26d0435a51f68e386a29d. SSH advanced source blob
b624945b7cde64f412cab67cc32e97dcc8aa31ad. Every submitted option is checked
against the installed editor output; unsupported values are a visible refusal.

Hosted provider and mounted tests remain required before default activation.

## Existing managed OpenVPN material replacement

The same exact inactive profile owner now admits explicitly selected material
field replacements only, without loading existing stored secret values.
Review captures only the chosen replacement bytes. Save creates a new private
profile/version-bound material generation, preserves all previous files and
unselected references, and uses the existing exact Update2 CAS/no-reapply
and inactive readback. The generation receipt records previous/resulting
profile versions. Cancellation or stale pre-dispatch refusal removes only the
new generation; any possibly dispatched unknown result retains it, avoiding
dangling references. Existing credential flags and passwords are unchanged.
Changing a private key can require a separate explicit password update later;
no connection is attempted. The external provider fallback still retains its
previous nonsecret-only replacement policy. PKCS#11 remains a custody boundary; CRL directory is an external live revocation reference, not copied material.

## Live OpenVPN CRL directory

Native OpenVPN revocation mode is mutually exclusive: not configured, regular
CRL file (existing private material copy), or explicitly chosen live local CRL
directory. The actual OpenVPN  documentation and verification path
(doc/man-sections/tls-options.rst blob d2eef26e, src/openvpn/ssl_verify.c blob
67f384c9) describe directory entries named by revoked decimal certificate
serials, checked on every connect; file contents are not read by verification.
A snapshot copy would silently freeze revocation updates.

Choose the directory with the existing local GTK folder picker mechanism or
explicitly enter its path. It is resolved without symlink traversal, verified
by directory identity at Review and revalidated before Save. No enumeration
or content reads by this owner; externally maintained changes inside the same
directory are retained by design. A replaced directory is refused before
Add/Update2; user reviews again. This is an external live directory reference,
not a private managed file or guarantee of future availability. Saved/imported
configurations that refer to directory material still require their own
explicit import dependency selection and are not automatically admitted.
