from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
from empress_stream_output import app_restore_key


class AppRestoreIdentity(unittest.TestCase):
    def test_application_precedence(self):
        self.assertEqual(app_restore_key({"application.id":"com.brave.Browser", "application.name":"Chromium"}),
                         ("application.id", "com.brave.Browser"))
        self.assertEqual(app_restore_key({"application.id":"org.mozilla.firefox"}),
                         ("application.id", "org.mozilla.firefox"))
        self.assertEqual(app_restore_key({"application.name":"Brave", "application.process.binary":"brave-browser"}),
                         ("application.name", "Brave"))
        self.assertEqual(app_restore_key({"application.name":"Spotify", "application.process.binary":"spotify"}),
                         ("application.name", "Spotify"))

    def test_broad_or_unverified_identity_is_not_safe(self):
        self.assertIsNone(app_restore_key({"media.role":"Notification", "application.id":"org.mozilla.firefox"}))
        self.assertIsNone(app_restore_key({"application.id":"org.chromium.Chromium", "application.name":"Brave",
                                          "application.process.binary":"brave"}))
        self.assertIsNone(app_restore_key({"application.name":"Chromium", "application.process.binary":"brave"}))
        self.assertIsNone(app_restore_key({"media.name":"Video title", "node.name":"brave"}))
        self.assertIsNone(app_restore_key({"application.name":"Audio Stream", "application.process.binary":"audio-stream"}))


if __name__ == "__main__":
    unittest.main()
