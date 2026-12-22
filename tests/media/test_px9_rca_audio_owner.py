"""Exercise production worker link ownership without touching host audio."""
from pathlib import Path
from types import SimpleNamespace
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
import px9_rca_owner as route


class OwnedStereo(unittest.TestCase):
    def test_separate_exact_channels_have_separate_lifetimes(self):
        graph = SimpleNamespace(cli=lambda commands: SimpleNamespace(command=commands[0], poll=lambda: None))
        monitor = SimpleNamespace(dest=(43, 442), ready=lambda:True)
        owner = route.RcAudio(graph, {"id":33}, None, monitor, 888, 22)
        owner.inspect = lambda: ({"left":101,"right":102}, {"left":201,"right":202},
                {row[2]:row[1] for row in owner.active.values()}, {n:n+800 for n in (101,102,201,202)})
        prefix, target = "app-control:empress-out:rca:", "optical:rca:"
        with patch.object(route,"stop") as stop:
            owner.attach("left","white",prefix+"left",target+"left")
            owner.attach("right","red",prefix+"right",target+"right")
            self.assertIn("22 101 33 201",owner.active["left"][-1].command)
            self.assertIn("22 102 33 202",owner.active["right"][-1].command)
            owner.detach("right","other-red")
            self.assertEqual(set(owner.active),{"left","right"})
            owner.detach("right","red")
            self.assertEqual(set(owner.active),{"left"})
            self.assertEqual(stop.call_count,1)
            with self.assertRaises(ValueError):
                owner.attach("right","white",prefix+"right",target+"right")
            with self.assertRaises(ValueError):
                owner.attach("right","red",prefix+"left",target+"right")
            owner.close()
            self.assertEqual(stop.call_count,2)


if __name__ == "__main__":
    unittest.main()
