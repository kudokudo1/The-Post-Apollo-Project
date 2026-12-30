"""Host-private Personal iPhone default-route observation, NOT enrollment.

The owning protected service must authenticate these observations and bind
the enrolled handset, provider release, consent and revocation. In
particular, an owner-only configuration file and bus unique name do not
establish protected custody. No contact, message, phone number or send IO.
"""
from dataclasses import dataclass, field
from collections.abc import Mapping

from BlueFerryHostReadPort import UniqueOwnerBlueFerrySource, _owner_valid, _status_ok
from PhoneDeviceObservation import _saved_binding, _dbus_flag, MAC, PROFILE

DEFAULT_ROUTE = "iphone-default-messaging-v1"


@dataclass(frozen=True, slots=True, repr=False)
class PrivateDefaultRouteCandidate:
    profile: str
    provider_owner: str = field(repr=False)
    bluez_owner: str = field(repr=False)
    device_path: str = field(repr=False)
    address: str = field(repr=False)


def _candidate_device(mac, *, bus=None, dbus_api=None):
    if dbus_api is None:
        import dbus as dbus_api
    bus = bus if bus is not None else dbus_api.SystemBus(private=True)
    if not bus.name_has_owner("org.bluez"):
        return None
    owner = str(bus.get_name_owner("org.bluez"))
    if not _owner_valid(owner):
        return None
    proxy = bus.get_object(owner, "/", introspect=False)
    objects = dbus_api.Interface(proxy, "org.freedesktop.DBus.ObjectManager").GetManagedObjects(timeout=3)
    if not isinstance(objects, Mapping) or len(objects) > 2048:
        return None
    matches = []
    for path, interfaces in objects.items():
        props = interfaces.get("org.bluez.Device1") if isinstance(interfaces, Mapping) else None
        if isinstance(props, Mapping) and str(props.get("Address", "")).upper() == mac:
            matches.append((str(path), props))
    if len(matches) != 1:
        return None
    path, props = matches[0]
    # Bonded matters separately from currently paired/connected. The same
    # address on multiple adapters is ambiguous, never choose the first.
    if (not path.startswith("/org/bluez/")
            or not all(_dbus_flag(props.get(k)) is True
                       for k in ("Paired", "Bonded", "Connected"))
            or str(bus.get_name_owner("org.bluez")) != owner):
        return None
    return owner, path


def observe_default_route(profile, *, source=None, binding=_saved_binding,
                          device=_candidate_device):
    """Recheck the exact currently observable route, not carrier identity."""
    try:
        if type(profile) is not str or PROFILE.fullmatch(profile) is None:
            return None
        source = source if source is not None else UniqueOwnerBlueFerrySource()
        owner = source.owner()
        saved = binding()
        if (not _owner_valid(owner) or type(saved) is not tuple or len(saved) != 2
                or saved[0] != profile or type(saved[1]) is not str
                or MAC.fullmatch(saved[1]) is None
                or not _status_ok(source.status(owner), profile, "messages.read")):
            return None
        observed = device(saved[1])
        if (type(observed) is not tuple or len(observed) != 2
                or not _owner_valid(observed[0])
                or type(observed[1]) is not str or not observed[1].startswith("/org/bluez/")
                or source.owner() != owner or binding() != saved
                or not _status_ok(source.status(owner), profile, "messages.read")
                or device(saved[1]) != observed or source.owner() != owner):
            return None
        return PrivateDefaultRouteCandidate(profile, owner, observed[0], observed[1], saved[1])
    except Exception:
        return None
