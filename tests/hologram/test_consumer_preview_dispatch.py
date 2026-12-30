"""Actual archive route; read-only current receipt, seven target families."""
import hashlib
from pathlib import Path
import sys
import tempfile
from unittest.mock import patch
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_archive as archive
import profile_store_candidate as owner
import consumer_preview_dispatch as dispatch


class ConsumerRoute(unittest.TestCase):
    def test_all_targets_use_exact_owner_without_creation(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/"not-created"
            sources=owner.factory_catalog.entries(owner)
            with patch.object(archive,"root_path",return_value=path):
                catalog=archive.run({"operation":"read"})["snapshot"]
                self.assertEqual([row["id"] for row in catalog["consumerTargets"]],list(dispatch.TARGETS))
                self.assertTrue(all(row["canApply"] is False for row in catalog["consumerTargets"]))
                self.assertFalse(path.exists())
                for entry in sources:
                    ref=entry["ref"]
                    for target in dispatch.TARGETS:
                        request={"operation":"preview-consumer","ref":ref,"targetFamily":target}
                        result=archive.run(request)
                        r=result["preview"]
                        self.assertTrue(result["ok"])
                        self.assertEqual(r["sourceRef"],ref)
                        self.assertEqual(r["targetFamily"],target)
                        self.assertTrue(r["reviewRequired"])
                        self.assertFalse(r["canApply"])
                        self.assertFalse(r["activeEligible"])
                        for a in r["artifacts"]:
                            self.assertEqual(a["sha256"],hashlib.sha256(a["text"].encode()).hexdigest())
                        self.assertTrue(r["omissions"])
                        self.assertFalse(path.exists())
                ref=sources[0]["ref"]
                bad=dict(ref,sha256="0"*64)
                for request in (
                    {"operation":"preview-consumer","ref":bad,"targetFamily":"lunar-landing"},
                    {"operation":"preview-consumer","ref":ref,"targetFamily":"unavailable-app"},
                    {"operation":"preview-consumer","ref":ref,"targetFamily":"btop","apply":True},
                ):
                    with self.assertRaises(owner.Rejected):
                        archive.run(request)
                    self.assertFalse(path.exists())

if __name__=="__main__":unittest.main()
