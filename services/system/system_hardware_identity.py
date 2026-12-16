"""Read hardware identities locally. The catalog never reads a serial field."""
import hashlib
from itertools import islice
import json
import re
import sys
from pathlib import Path

SYS = Path("/sys")
PROC = Path("/proc")
PCI_IDS = (Path("/usr/share/hwdata/pci.ids"), Path("/usr/share/misc/pci.ids"))
KEY = re.compile(r"system:(cpu|memory|gpu:CARD[0-9]+|disk:[a-zA-Z0-9_.:+-]{1,40}|net:[a-zA-Z0-9_.:+-]{1,40})\Z")

def read(path):
    try:
        with path.open(encoding="utf-8", errors="strict") as stream:
            value = stream.read(4096).strip()
        return " ".join(value.split())[:160]
    except (OSError, UnicodeError):
        return ""

def brief(path):
    try:
        return path.resolve(strict=True).name
    except OSError:
        return ""

def hexcode(value):
    return value[2:].lower() if re.fullmatch(r"0[xX][a-fA-F0-9]{4}", value or "") else ""

def pci_names():
    for path in PCI_IDS:
        names = {}
        vendor = device = ""
        try:
            with path.open(encoding="utf-8", errors="replace") as stream:
                for line in stream:
                    if line.startswith("C "):
                        break
                    m = re.match(r"^([0-9a-f]{4})  (.+)", line)
                    if m:
                        vendor, name = m.groups()
                        names[(vendor,)] = name.strip()[:160]
                        device = ""
                    m = re.match(r"^\t([0-9a-f]{4})  (.+)", line)
                    if m and vendor:
                        device, name = m.groups()
                        names[(vendor, device)] = name.strip()[:160]
                    m = re.match(r"^\t\t([0-9a-f]{4}) ([0-9a-f]{4})  (.+)", line)
                    if m and vendor and device:
                        board_vendor, board, name = m.groups()
                        names[(vendor, device, board_vendor, board)] = name.strip()[:160]
            return names
        except OSError:
            pass
    return {}

def sys_identity(path):
    try:
        resolved = path.resolve(strict=True)
        if not resolved.is_relative_to(SYS / "devices") or "/virtual/" in str(resolved):
            return None
        stat = resolved.stat()
        return resolved, "%s:%d:%d" % (resolved, stat.st_dev, stat.st_ino)
    except OSError:
        return None

def cpu_record():
    try:
        with (PROC / "cpuinfo").open(encoding="utf-8", errors="strict") as stream:
            first = stream.read(16384).partition("\n\n")[0]
    except (OSError, UnicodeError):
        return None
    values = {}
    for line in first.splitlines():
        key, mark, value = line.partition(":")
        if mark and key.strip() in ("vendor_id", "model name", "CPU implementer", "CPU part", "microcode"):
            values[key.strip()] = " ".join(value.split())[:160]
    if not values:
        return None
    return {"handle":"CPU", "maker":values.get("vendor_id", values.get("CPU implementer","")),
            "model":values.get("model name",""), "chipset":values.get("CPU part",""),
            "driver":read(SYS / "devices/system/cpu/cpu0/cpufreq/scaling_driver"),
            "firmware":values.get("microcode",""), "source":"procfs cpuinfo + sysfs CPU driver",
            "fingerprint":"", "serialCapable":False}

def memory_record():
    # Do not read rank rows, dimm_label, serials, raw SMBIOS or SPD.
    base = SYS / "devices/system/edac/mc"
    entries = []
    def children(path):
        try:
            return sorted(islice(path.iterdir(), 128))
        except OSError:
            return []
    for ctl in children(base):
        if not re.fullmatch(r"mc[0-9]{1,4}", ctl.name):
            continue
        for dimm in children(ctl):
            if not re.fullmatch(r"dimm[0-9]{1,4}", dimm.name):
                continue
            size = read(dimm / "size")
            if not re.fullmatch(r"[0-9]{1,8}", size) or not 0 < int(size) <= 1048576:
                continue
            entries.append({"handle": ctl.name + "/" + dimm.name,
                            "capacityMiB": int(size),
                            "location": read(dimm / "dimm_location"),
                            "memoryType": read(dimm / "dimm_mem_type")})
            if len(entries) == 32:
                break
        if len(entries) == 32:
            break
    return {"handle": "RAM", "serialCapable": False, "memoryModules": entries,
            "source": "Linux EDAC module inventory" if entries else ""}


def device_record(key, names):
    if not isinstance(key, str) or not KEY.fullmatch(key):
        return None, None
    if key == "system:cpu":
        return cpu_record(), None
    if key == "system:memory":
        return memory_record(), None
    _, kind, handle = key.split(":", 2)
    base = {"gpu":SYS/"class/drm", "disk":SYS/"block", "net":SYS/"class/net"}[kind]
    node = base / (handle.lower() if kind == "gpu" else handle)
    target = node / "device"
    physical = sys_identity(node)
    if not physical or not sys_identity(target):
        return None, None
    physical_node, signature = physical
    real = target.resolve(strict=True)
    bus = brief(target / "subsystem")
    ven = hexcode(read(target / "vendor")) if bus == "pci" else ""
    dev = hexcode(read(target / "device")) if bus == "pci" else ""
    bven = hexcode(read(target / "subsystem_vendor")) if ven else ""
    bdev = hexcode(read(target / "subsystem_device")) if ven else ""
    chipset = names.get((ven, dev), "")
    maker = names.get((ven,), ven and "PCI " + ven)
    model = chipset
    board = names.get((ven, dev, bven, bdev), "")
    driver = brief(target / "driver")
    firmware = read(target / "firmware_rev") or read(target / "fwrev")
    source = str(target)
    if ven and names.get((ven, dev)):
        source += " + local pci.ids"
    if kind == "disk":
        vendor = read(target / "vendor")
        maker = vendor if vendor and vendor not in ("ATA", "NVMe") else ""
        model = read(target / "model")
        firmware = firmware or read(target / "rev")
        if real.name.startswith("nvme") and real.parent.name.startswith("nvme"):
            model = model or read(real.parent / "model")
            firmware = firmware or read(real.parent / "firmware_rev")
    elif bus == "usb" or brief(real.parent / "subsystem") == "usb":
        usb = real if (real/"idVendor").is_file() else real.parent
        maker = read(usb/"manufacturer")
        model = read(usb/"product")
    fingerprint = hashlib.sha256((signature + "\n" + str(real) + "\n"
                                  + ven + dev + bven + bdev + model).encode()).hexdigest()
    serial_paths = [target/"serial"]
    if kind == "disk" and real.name.startswith("nvme") and real.parent.name.startswith("nvme"):
        serial_paths.append(real.parent/"serial")
    if kind == "net" and brief(real.parent/"subsystem") == "usb":
        serial_paths.append(real.parent/"serial")
    # Catalog intentionally doesn't read or even test existence of serial paths.
    return {"handle":handle, "maker":maker, "model":model,
            "chipset":chipset or (ven + ":" + dev if ven and dev else ""),
            "boardMaker":names.get((bven,), bven and "PCI " + bven),
            "board":board or (bven + ":" + bdev if bven and bdev else ""),
            "driver":driver, "firmware":firmware, "source":source,
            "fingerprint":fingerprint, "serialCapable":True}, serial_paths

def catalog(keys):
    names = pci_names()
    records = {}
    for key in keys[:128]:
        try:
            record, _ = device_record(key, names)
        except (OSError, RuntimeError):
            continue
        if record:
            records[key] = record
    return records

def serial(key, fingerprint):
    names = pci_names()
    record, paths = device_record(key, names)
    if not (record and paths and re.fullmatch("[a-f0-9]{64}", fingerprint)
            and record["fingerprint"] == fingerprint):
        return {"status":"changed"}
    value = next((value for path in paths if (value := read(path))
                  and value.lower() not in ("none","unknown","n/a","not specified","0")), "")
    verified, _ = device_record(key, names)
    if not verified or verified["fingerprint"] != fingerprint:
        return {"status":"changed"}
    return {"status":"reported", "value":value} if value else {"status":"missing"}

def main(args):
    if len(args) == 2 and args[0] == "catalog":
        keys = json.loads(args[1])
        return catalog(keys) if isinstance(keys, list) else {}
    if len(args) == 3 and args[0] == "serial":
        return serial(args[1], args[2])
    return {}

if __name__ == "__main__":
    try:
        print(json.dumps(main(sys.argv[1:])))
    except (OSError, RuntimeError, ValueError):
        # No exception paths or device strings in diagnostic output.
        print("{}")
