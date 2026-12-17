"""Filesystem reader tests: all identities and serials here are synthetic."""
import importlib.util
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("nameplates", ROOT/"services/system/system_hardware_identity.py")
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)

class HardwareIdentityTests(unittest.TestCase):
    def fixtures(self):
        hw = H.SYS/"devices/pci0000:00"
        gpu = H.SYS/"class/drm/card0/device"
        nic = H.SYS/"class/net/eth0/device"
        drive = H.SYS/"block/sda/device"
        values = {gpu/"vendor":"0x1002",gpu/"device":"0x1111",
                  gpu/"subsystem_vendor":"0x1234",gpu/"subsystem_device":"0x2222",
                  nic/"vendor":"0x8086",nic/"device":"0x3333",
                  drive/"vendor":"Example Storage",drive/"model":"Mock drive",drive/"rev":"R1",
                  drive/"serial":"SENSITIVE_TEST_SERIAL"}
        names = {("1002",):"Chip maker",("1002","1111"):"GPU chipset",
                 ("1234",):"Board maker",("1002","1111","1234","2222"):"Board product",
                 ("8086",):"Network maker",("8086","3333"):"Network chip"}
        bus = {gpu:"pci",nic:"pci",drive:"scsi"}
        driver = {gpu:"graphics-driver",nic:"net-driver",drive:"drive-driver"}
        state = {"inode":"1"}
        def observe(path):
            if "nonexistent" in str(path) or "loop0" in str(path):
                return None
            return hw/path.name, str(path)+":inode-"+state["inode"]
        return values,names,bus,driver,state,observe

    def test_catalog_ignores_aliases_and_private_serial_and_keeps_duplicate_targets(self):
        values,names,bus,driver,state,observe = self.fixtures()
        def brief(path):
            return (bus if path.name == "subsystem" else driver).get(path.parent, "")
        def read(path):
            self.assertNotEqual(path.name,"serial")
            return values.get(path,"")
        with patch.object(H,"pci_names",return_value=names),patch.object(H,"sys_identity",side_effect=observe), \
             patch.object(H,"brief",side_effect=brief),patch.object(H,"read",side_effect=read), \
             patch.object(Path,"resolve",lambda path,strict=True:path):
            records=H.catalog(["system:gpu:CARD0","system:gpu:CARD1","system:net:eth0",
                               "system:disk:sda","system:disk:loop0","system:rootfs",
                               "system:net:../invalid","system:disk:nonexistent"])
        self.assertEqual(set(records),{"system:gpu:CARD0","system:gpu:CARD1","system:net:eth0","system:disk:sda"})
        self.assertEqual(records["system:gpu:CARD0"]["model"],"GPU chipset")
        self.assertEqual(records["system:gpu:CARD0"]["boardMaker"],"Board maker")
        self.assertEqual(records["system:gpu:CARD0"]["board"],"Board product")
        self.assertEqual(records["system:gpu:CARD1"]["model"],"")
        self.assertNotEqual(records["system:gpu:CARD0"]["fingerprint"],records["system:gpu:CARD1"]["fingerprint"])
        self.assertEqual(records["system:net:eth0"]["driver"],"net-driver")
        self.assertEqual(records["system:disk:sda"]["firmware"],"R1")
        self.assertNotIn("SENSITIVE_TEST_SERIAL",repr(records))

    def test_serial_requires_current_exact_device_and_is_never_part_of_catalog(self):
        values,names,bus,driver,state,observe = self.fixtures()
        track=[]
        def read(path):
            if path.name == "serial":
                track.append(path)
            return values.get(path,"")
        with patch.object(H,"pci_names",return_value=names),patch.object(H,"sys_identity",side_effect=observe), \
             patch.object(H,"brief",return_value=""),patch.object(H,"read",side_effect=read), \
             patch.object(Path,"resolve",lambda path,strict=True:path):
            key = "system:disk:sda"
            stamp = H.catalog([key])[key]["fingerprint"]
            self.assertEqual(track,[])
            self.assertEqual(H.serial(key,"0"*64),{"status":"changed"})
            self.assertEqual(track,[])
            resp = H.serial(key,stamp)
            self.assertEqual(resp,{"status":"reported","value":"SENSITIVE_TEST_SERIAL"})
            vals=track[:]
            state["inode"]="2"
            self.assertEqual(H.serial(key,stamp),{"status":"changed"})
            self.assertEqual(track,vals)
            stamp = H.catalog([key])[key]["fingerprint"]
            del values[vals[0]]
            self.assertEqual(H.serial(key,stamp),{"status":"missing"})

    def test_cpu_uses_kernel_reported_name_not_board_serial(self):
        import io
        cpu = "vendor_id : TestVendor\nmodel name : Test silicon\nmicrocode : 0x12\nSerial : PRIVATE_BOARD_SERIAL\n\n"
        with patch.object(Path,"open",return_value=io.StringIO(cpu)),patch.object(H,"read",return_value="cpufreq"):
            record=H.cpu_record()
        self.assertEqual(record["maker"],"TestVendor")
        self.assertEqual(record["model"],"Test silicon")
        self.assertEqual(record["firmware"],"0x12")
        self.assertFalse(record["serialCapable"])
        self.assertNotIn("PRIVATE_BOARD_SERIAL",repr(record))

    def test_memory_uses_only_reported_edac_dimms(self):
        base = H.SYS / "devices/system/edac/mc"
        ctl = base / "mc0"
        dimm, empty, rank = (ctl / key for key in ("dimm0", "dimm1", "rank0"))
        dirs = {base: [ctl], ctl: [rank, empty, dimm]}
        data = {dimm / "size": "32768", dimm / "dimm_mem_type": "DDR5",
                dimm / "dimm_location": "channel 0 slot 0", empty / "size": "0"}
        def safe_read(path):
            self.assertIn(path.name, ("size", "dimm_location", "dimm_mem_type"))
            self.assertNotEqual(path.parent, rank)
            return data.get(path, "")
        with (patch.object(Path, "iterdir", lambda path: iter(dirs[path])),
              patch.object(H, "read", side_effect=safe_read),
              patch.object(H, "pci_names", return_value={})):
            record = H.catalog(["system:memory"])["system:memory"]
            self.assertEqual(record["memoryModules"], [{"handle": "mc0/dimm0",
                "capacityMiB": 32768, "location": "channel 0 slot 0", "memoryType": "DDR5"}])
            self.assertFalse(record["serialCapable"])
            self.assertEqual(H.serial("system:memory", "0" * 64), {"status": "changed"})

    def test_edac_unavailable_is_empty_not_guessed(self):
        with patch.object(Path, "iterdir", side_effect=PermissionError):
            self.assertEqual(H.memory_record()["memoryModules"], [])

    def test_mounts_use_shared_owner_and_serial_has_no_report_sink(self):
        files = {name:(ROOT/name).read_text() for name in (
            "shell.qml","widgets/AppControlW.qml","widgets/CpuPlusW.qml",
            "widgets/appcontrol/SystemHardwareNameplate.qml",
            "services/system/SystemHardwareNameplates.qml",
            "services/system/SystemHardwareSerial.qml")}
        shell,app,cpu,pane,cache,serial=files.values()
        mount = (ROOT/"widgets/AppControlShellMount.qml").read_text()
        self.assertEqual(shell.count("hardwareNameplates: sharedHardwareNameplates"),1)
        self.assertRegex(shell, r"(?s)id: cpuPlusWindow\b.*?hardwareNameplates: sharedHardwareNameplates")
        self.assertRegex(shell, r"(?s)AppControlColdHost\s*\{[^}]*sourceUrl: Qt\.resolvedUrl"
                                r'\("widgets/AppControlShellMount.qml"\)\s+shellBindings: appControlMountBindings')
        self.assertRegex(shell, r"(?s)id: appControlMountBindings\b.*?"
                                r"readonly property var nameplates: sharedHardwareNameplates")
        self.assertIn("hardwareNameplates: shellBindings.nameplates",mount)
        self.assertIn("demanded: (cpuPlusWindow.menuOpen",shell)
        self.assertIn("appControlHost.window.menuOpen",shell)
        self.assertIn("hardwareNameplates.titleFor(entry",app)
        self.assertIn("hardwareNameplates.titleFor(entry",cpu)
        self.assertIn("CpuPlusResourceDiagnosticsPane {",cpu)
        self.assertIn("onSubjectKeyChanged: revealing = false",pane)
        self.assertIn("onExposedChanged: if (!exposed) revealing = false",pane)
        self.assertIn("active: root.exposed && root.revealing",pane)
        self.assertIn("serialLoader.item.requestKey === root.subjectKey",pane)
        self.assertIn("serialLoader.item.requestFingerprint === root.fingerprint",pane)
        self.assertIn("memory$|gpu:", app)
        self.assertIn("hardwareIdentityComponent: Component {", cpu)
        self.assertIn('subjectKey: "system:memory"', cpu)
        self.assertIn("cpuPlusWindow.hardwareNameplates.recordFor(subjectKey)", cpu)
        memory = (ROOT / "widgets/cpuplus/CpuPlusMemoryActuatorPane.qml").read_text()
        self.assertIn("sourceComponent: root.hardwareIdentityComponent", memory)
        self.assertNotIn('../appcontrol', memory)
        self.assertIn("RAM MODULES // Not reported by Linux EDAC", pane)
        self.assertNotIn("row.serial,",cache)
        self.assertNotIn("console.",serial)
        self.assertNotIn("publishObservationRows",serial)

if __name__ == "__main__":
    unittest.main()
