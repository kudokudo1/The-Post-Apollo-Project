# Network saved profile Trash owner

Trash is reversible quarantine, not NM Delete. The exact inactive profile
UUID/path and current VersionId are reviewed. One NetworkManager Update2
with version CAS, disk persistence, block autoconnect and no reapply sets
autoconnect false, a unique nonexistent interface binding (checked against
observed NM interfaces), and an application-specific nonsecret Settings.User
marker. The original interface constraint (or absence) and original
autoconnect are retained. No GetSecrets, secret export, settings copy or
credential storage occurs. The NM profile remains the credential owner.

A private atomic local receipt journal stores only profile identity, bus
and daemon receipt, nonce, original nonsecret autoconnect/interface fields,
canonical nonsecret digests and operation phase. It is written before the
NM update and finalized only after versioned readback; a proved no-op
failure compensates the journal, ambiguous outcomes remain held. The
marker and interface binding keep quarantined profiles from ordinary
Network activation even if the helper process exits. Same-generation
version or settings changes refuse. After a daemon/bus restart, the exact
marker nonce, UUID and canonical nonsecret digest provide explicit
requalification against a fresh reviewed VersionId; changed/missing
records remain held. Restore reverses the marker, interface and original
autoconnect with CAS and readback; Burn requires a separate deliberate
confirmed action and NM deletion readback. Missing profiles are not
recreated from the journal.

The exact saved-profile owner and generic nearby Wi-Fi activation check
the source marker and receipt. A generic SSID match could select the
quarantined profile, so it refuses that ambiguous activation with a
specific notice. The operator can choose an exact nontrashed saved UUID
instead. No unrelated networks or device observations disappear.
Connection credentials are never sent to the admission helper; a second
fresh admission precedes native password dispatch.

Native installed libnm/private D-Bus qualification verifies source CAS,
marker and unique interface settings, cold helper process restore/burn,
no GetSecrets method or secret custody, ordinary/profile admission and
exact original state. No real network state touched.
