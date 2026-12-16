from __future__ import annotations
import json
import pathlib
import subprocess
import unittest
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[2]

class SystemContributorIdentity(unittest.TestCase):
    def setUp(self):
        source = (ROOT / "services/system/SystemTelemetry.qml").read_text()
        line = next(line for line in source.splitlines() if 'return "import glob\\nimport json\\nimport math' in line)
        collector = json.loads(line.strip()[len("return "):-1])
        self.scope = {}
        exec(collector.split("# All resource summaries remain live", 1)[0], self.scope)

    def test_proc_stat_comm_and_birth(self):
        fields = "S " + " ".join(["0"] * 18) + " 12345"
        self.scope["read_text"] = lambda _: "123 (name ) with space) " + fields
        self.assertEqual(self.scope["proc_identity"](123), (12345, "name ) with space"))
        self.assertIsNone(self.scope["proc_identity"](124))
        self.scope["read_text"] = lambda _: "123 (gone) " + fields.replace("S ", "Z ", 1)
        self.assertIsNone(self.scope["proc_identity"](123))

    def test_only_matching_ps_bracket_is_actionable(self):
        self.scope["contributor_identity_baseline"] = lambda: {
            400000: (11, "ok"), 400001: (12, "old"), 400002: (13, "old"),
        }
        self.scope["proc_identity"] = {400000: (11, "ok"), 400001: (15, "old"),
                                       400002: (13, "new"), 400003: (16, "only after")}.get
        with patch("subprocess.run", return_value=subprocess.CompletedProcess([], 0, stdout=
                "400000 1.0 1.0 4096 ok arg\n400001 1.0 1.0 4096 old\n"
                "400002 1.0 1.0 4096 old\n400003 1.0 1.0 4096 newer\n")), patch("os.kill") as check_permission:
            rows = self.scope["ps_rows"](attest=True)
        self.assertTrue(all(call.args[1] == 0 for call in check_permission.call_args_list))
        props = [self.scope["contributor"](row, 1, "X") for row in rows]
        self.assertEqual([(r["killable"], r["startTicks"], r["comm"]) for r in props],
                         [(True, 11, "ok"), (False, 0, ""), (False, 0, ""), (False, 0, "")])

if __name__ == "__main__":
    unittest.main()
