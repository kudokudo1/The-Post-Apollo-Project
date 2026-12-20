"""Source-level checks exercise the actual owner gates without starting services."""
import ast
from pathlib import Path
import re
from types import SimpleNamespace
import unittest
from unittest.mock import Mock

ROOT = Path(__file__).resolve().parents[2] / "scripts" / "media"


def method(file, cls, name, values):
    tree = ast.parse((ROOT / file).read_text())
    items = next(x.body for x in tree.body if isinstance(x, ast.ClassDef) and x.name == cls) if cls else tree.body
    fn = next(x for x in items if isinstance(x, ast.FunctionDef) and x.name == name)
    env = dict(values)
    exec(compile(ast.Module(body=[fn], type_ignores=[]), file, "exec"), env)
    return env[name]


class Contract(unittest.TestCase):
    def test_route_needs_exact_ticket_and_rad_pair(self):
        release, attach, renew = Mock(), Mock(), Mock()
        route = SimpleNamespace(attach=attach, release=release, renew=renew,
                                status=lambda: {"state": "waiting"})
        exchange = method("hifi_radio_patch.py", "RadioPatch", "exchange", {"re": re})
        seat = {"action":"attach", "ticket":"a"*32, "socket":"receiver:in-1",
                "send":"receiver:send-2", "strip":"px6:rad-in"}
        for change in ({"strip":"px6:lib-in"}, {"send":"receiver:send-1"},
                       {"ticket":"wrong"}, {"autoplay":True}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                exchange(route, {**seat, **change})
        attach.assert_not_called()
        self.assertEqual(exchange(route, seat), {"state":"waiting"})
        attach.assert_called_once_with("receiver:in-1", "a"*32)
        exchange(route, {"action":"release", "ticket":"a"*32})
        release.assert_called_once_with("a"*32)

    def test_fresh_opt_in_is_separate_from_normal_output(self):
        import time
        command = Mock(return_value=SimpleNamespace(returncode=0))
        def get(state):
            return method("hifi_persistent_player.py",None,"ensure",{
                "inspect": Mock(side_effect=state), "subprocess":SimpleNamespace(run=command),
                "process_command":lambda _: ["--px6-deck-out"],
                "PROFILES":{"radio":("fixture-unit","fixture.sock","dedicated_deck_radio_owner.py","radio")},
                "MEDIA":Path("/fixture"), "runtime":lambda:Path("/fixture/runtime"), "time":time,
            })
        with self.assertRaisesRegex(RuntimeError, "Existing Radio left untouched"):
            get([{"state":"ready","peer":"42:900"}])("radio",None,None,radio_patch=True)
        command.assert_not_called()
        self.assertEqual(get([{"state":"idle"},{"state":"ready","peer":"42:900"}])(
                         "radio",None,None,radio_patch=True)["state"],"ready")
        argv=command.call_args.args[0]
        self.assertIn("--px6-deck-out", argv)
        self.assertNotIn("--sink-node", argv)
        self.assertNotIn("--sink-serial", argv)


if __name__ == "__main__":
    unittest.main()
