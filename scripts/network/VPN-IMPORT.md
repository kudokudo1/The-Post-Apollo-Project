# Import saved VPN configuration

Use the bottom action of the Network mode rail: **Import Saved VPN Config**.
Choose an installed provider and one local regular configuration file, then
review the new profile name/provider and explicitly choose **Save**. Cancel
before Save creates nothing. The imported profile receives a new UUID,
current-user permissions, disabled autoconnect and the canonical owner's
`AddConnection2` disk + BLOCK_AUTOCONNECT flags. It does not activate or
connect. NetworkManager's nonsecret readback is compared to the exact new
profile. If the result is uncertain the action holds rather than automatically
retrying; inspect the saved profiles first.

This is the native libnm import API, not a converter or shell script executor.
Known installed OpenConnect, OpenVPN, SSH and VPNC providers are offered only
when their trusted local libnm importer declares IMPORT capability.
The parser uses a fresh isolated namespace with no host network, session or
system bus, home, /etc, or selected file's parent. The exact root-owned plugin
library is copied to that namespace (namespace UID 0, not host root; needed by
libnm's plugin owner check). The original file is read once through a pinned,
bounded regular-file descriptor. Only the parsed native connection crosses the
private process pipe. The onscreen review and QML status never expose imported
secret fields; no GetSecrets is called.

First scope supports standalone native profiles. Imported explicit certificate,
private key, external script/file references and any material extracted by the
plugin into temporary storage are refused, not saved as broken references.
In particular, ordinary OpenVPN profiles requiring CA/key files or extracted
inline material require the advanced editor and its separate durable material
custody. No external dependency is silently read from the selected file's
directory or copied to permanent storage. No new plugin is installed. If
namespace isolation is unavailable the import fails closed.

Local Fedora verification:
- `/usr/bin/python3 -B tests/network/test_vpn_import_native.py` uses actual
  supported installed OpenConnect/VPNC imports, malformed and external-file
  refusals, and a private D-Bus NetworkManager fixture validating the exact
  settings, secret forwarding (fictional only), no activation, and exact
  nonsecret readback.
- `tests/fixtures/NetworkVpnImportNative.qml` plus
  `tests/network/prepare_vpn_import_native.py` automate only GTK responses in
  an isolated candidate and use real Quickshell rail pointer, actual GTK
  chooser/review, cancel, and explicit Save with the private D-Bus fixture.
  A host with installed Quickshell, Gtk3/libnm, the VPNC/OpenConnect plugins,
  bubblewrap and an isolated headless compositor is required. No live profile
  or host credentials are used.
