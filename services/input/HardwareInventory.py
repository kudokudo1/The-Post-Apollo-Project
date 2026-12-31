#!/usr/bin/env python3
"""Read-only input hardware inventory. No event capture or device mutation."""
import json
import struct
from pathlib import Path

def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""

def properties(path):
    result = {}
    for line in read(path).splitlines():
        if line.startswith("E:") and "=" in line:
            key, value = line[2:].split("=", 1)
            result[key] = value
    return result

def ancestor(path, predicate):
    return next((p for p in (path, *path.parents) if predicate(p)), None)

def bitmap_codes(value):
    """Kernel sysfs prints native unsigned-long words, high word first."""
    try:
        words = value.split()
        bits = struct.calcsize("L") * 8
        mask = sum(int(word, 16) << (index * bits)
                   for index, word in enumerate(reversed(words)))
        return {i for i in range(min(mask.bit_length(), 1024)) if mask & (1 << i)}
    except (TypeError, ValueError):
        return set()

def tablet_controls(endpoint):
    caps = set(endpoint["capabilities"])
    if not caps & {"tablet", "tablet_pad"}:
        return []
    masks = endpoint["kernel_capabilities"]
    keys, absolute, relative = (bitmap_codes(masks[k]) for k in ("key", "abs", "rel"))
    controls = []
    # These are capability IDs, not claimed physical positions or observed presses.
    if "tablet" in caps:
        for code, name in [(0x14b, "BTN_STYLUS"), (0x14c, "BTN_STYLUS2"), (0x149, "BTN_STYLUS3")]:
            if code in keys:
                controls.append({"kind":"pen-button", "code":code, "label":name})
    if "tablet_pad" in caps:
        for code in range(0x100, 0x10a):
            if code in keys:
                controls.append({"kind":"pad-button", "code":code, "label":"BTN_"+str(code-0x100)})
        for code in range(0x2c0, 0x2e8):
            if code in keys:
                controls.append({"kind":"pad-button", "code":code, "label":"BTN_TRIGGER_HAPPY"+str(code-0x2c0+1)})
        for code, name in [(0x03,"ABS_RX"),(0x04,"ABS_RY"),(0x06,"ABS_THROTTLE"),(0x08,"ABS_WHEEL")]:
            if code in absolute:
                controls.append({"kind":"pad-axis","code":code,"label":name})
        for code, name in [(0x06,"REL_HWHEEL"),(0x08,"REL_WHEEL"),(0x0b,"REL_WHEEL_HI_RES"),(0x0c,"REL_HWHEEL_HI_RES")]:
            if code in relative:
                controls.append({"kind":"pad-axis","code":code,"label":name})
    return controls

def inventory(root=Path("/sys/class/input"), udev=Path("/run/udev/data")):
    groups = {}
    errors = []
    for entry in sorted(root.glob("event*")):
        try:
            endpoint = entry.resolve(strict=True)
            node = endpoint.parent
            dev = read(entry / "dev")
            if not dev or not read(node / "name"):
                raise ValueError("endpoint disappeared or incomplete")
            props = properties(udev / ("c" + dev))
            usb = ancestor(endpoint, lambda p: (p / "idVendor").is_file()
                           and (p / "idProduct").is_file())
            interface = ancestor(endpoint, lambda p: (p / "bInterfaceNumber").is_file())
            pci = ancestor(endpoint, lambda p: (p / "vendor").is_file()
                           and (p / "device").is_file() and (p / "class").is_file())
            virtual = "/devices/virtual/" in str(endpoint)
            parent = usb or pci or node
            transport = "usb" if usb else "pci" if pci else "virtual" if virtual else "other"
            key = str(parent)
            name = read(node / "name")
            capabilities = sorted(k.removeprefix("ID_INPUT_").lower()
                                  for k, v in props.items()
                                  if k.startswith("ID_INPUT_") and v == "1")
            group = groups.setdefault(key, {
                "id": key, "transport": transport,
                "name": read(parent / "product") if usb else "",
                "vendor": read(parent / "idVendor") if usb else read(parent / "vendor"),
                "product": read(parent / "idProduct") if usb else read(parent / "device"),
                "endpoints": [], "categories": [],
            })
            group["endpoints"].append({
                "event": entry.name, "name": name, "path": str(endpoint),
                "interface": read(interface / "bInterfaceNumber") if interface else None,
                "capabilities": capabilities,
                "udev_available": bool(props),
                "kernel_capabilities": {k: read(node / "capabilities" / k)
                                        for k in ("ev", "key", "rel", "abs", "sw")},
            })
        except (OSError, ValueError) as exc:
            errors.append({"event": entry.name, "error": str(exc)})
    for group in groups.values():
        endpoints = group["endpoints"]
        if not group["name"]:
            group["name"] = endpoints[0]["name"]
        caps = {c for e in endpoints for c in e["capabilities"]}
        for endpoint in endpoints:
            endpoint["tablet_controls"] = tablet_controls(endpoint)
        names = " ".join([group["name"]] + [e["name"] for e in endpoints]).lower()
        categories = set()
        if group["transport"] == "virtual":
            categories.add("virtual")
        else:
            if caps & {"mouse", "touchpad", "trackball", "pointingstick"}:
                categories.add("pointer-capable")
            if "keyboard" in caps:
                categories.add("keyboard-capable")
            if caps & {"tablet", "tablet_pad"}:
                categories.add("tablet-capable")
            if any(t in names for t in ("microphone", "headphone", "headset", "hd-audio", "hda ", "pc speaker", "nari essential")):
                categories.add("audio-candidate")
            if group["transport"] == "usb":
                categories.add("peripherals")
            if any(t in names for t in ("power button", "wmi hotkeys")):
                categories.add("system-input")
        group["categories"] = sorted(categories or {"unclassified"})
    return {"version": 1, "status": "partial" if errors else "ok",
            "groups": list(groups.values()), "errors": errors,
            "identity_scope": "current attachment topology; not permanent profile identity"}

if __name__ == "__main__":
    print(json.dumps(inventory(), ensure_ascii=True))
