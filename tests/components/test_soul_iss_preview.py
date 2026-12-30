#!/usr/bin/env python3
"""No network. Public 25544 GP witness captured 2026-12-30 from CelesTrak CSV."""
import datetime as dt
import json
import math
from pathlib import Path
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import iss_preview as I
ROW=I.parse_csv((ROOT/"tests/fixtures/soul_iss_gp_20261230.csv").read_bytes())
WHEN=I.parse_utc("2026-12-30T19:00:00")
class Iss(unittest.TestCase):
    def test_actual_public_gp_position(self):
        r=I.estimate(ROW,WHEN,-18,8)
        self.assertEqual(r["norad"],25544)
        self.assertAlmostEqual(r["altitude"],81.955978,places=4)
        self.assertAlmostEqual(r["azimuth"],228.066451,places=4)
        self.assertEqual(r["point"],[.52604,.53125])
        self.assertTrue(r["aboveHorizon"])
        self.assertIsNone(I.estimate(ROW,WHEN,35,-75)["point"])
        with self.assertRaisesRegex(I.Refused,"ISS_GP_STALE"):
            I.estimate(ROW,WHEN+dt.timedelta(days=4),0,0)
    def test_south_north_east_west_projection(self):
        self.assertEqual(I.project(0,0),[.50521,.01042])
        self.assertEqual(I.project(90,0)[0],.00521);self.assertIn(I.project(90,0)[1],(.48958,.51042))
        self.assertEqual(I.project(180,0)[1],.98958);self.assertIn(I.project(180,0)[0],(.49479,.50521))
        self.assertEqual(I.project(270,0),[.99479,.51042])
        self.assertEqual(I.project(0,90),[.50521,.51042])
        self.assertIsNone(I.project(0,-.1))
        az,alt,dist=I.topocentric((6778.137,0,0),0,0,0)
        self.assertAlmostEqual(alt,90);self.assertAlmostEqual(dist,400)
    def test_invalid_source_and_data(self):
        for bad in (dict(ROW,NORAD_CAT_ID="25545"),dict(ROW,BSTAR="nan"),dict(ROW,MEAN_MOTION="1.0"),dict(ROW,EPOCH="2026-99-99T00:00:00")):
            with self.assertRaises(I.Refused):I.validate_row(bad)
        with self.assertRaises(I.Refused):I.parse_csv(b"garbage")
        with self.assertRaises(I.Refused):I.parse_csv(b"x"*16385)
    def test_cache_rate_stop_and_explicit_retry(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d);calls=[]
            def fetch():calls.append("ok");return ROW
            def fail():calls.append("403");raise I.Refused("ISS_SOURCE_HTTP_403")
            req={"lat":-18,"lon":8,"utc":"2026-12-30T19:00:00","refresh":False}
            r=I.request(req,p,WHEN,fetch);self.assertEqual(r["cacheStatus"],"fresh")
            r=I.request(req,p,WHEN+dt.timedelta(minutes=1),fetch);self.assertEqual(r["cacheStatus"],"cached");self.assertEqual(calls,["ok"])
            r=I.request(req,p,WHEN+dt.timedelta(hours=2,minutes=1),fail);self.assertEqual(r["cacheStatus"],"cached-offline")
            r=I.request(req,p,WHEN+dt.timedelta(hours=4,minutes=2),fetch);self.assertEqual(r["warning"],"ISS_SOURCE_HTTP_403");self.assertEqual(calls,["ok","403"])
            r=I.request(dict(req,refresh=True),p,WHEN+dt.timedelta(hours=4,minutes=2),fetch);self.assertEqual(r["cacheStatus"],"fresh");self.assertEqual(calls,["ok","403","ok"])
            state=json.loads((p/"gp.json").read_text());self.assertNotIn("lat",state);self.assertNotIn("lon",state);self.assertNotIn("utc",state)
            # Older fixed artistic sky can use the same matching epoch without another fetch.
            r=I.request(req,p,WHEN+dt.timedelta(days=5),fetch);self.assertEqual(r["cacheStatus"],"cached-fixed")
    def test_no_historical_query_or_early_error_retry(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d);calls=[]
            def fail():calls.append("403");raise I.Refused("ISS_SOURCE_HTTP_403")
            req={"lat":0,"lon":0,"utc":"2026-12-30T19:00:00","refresh":False}
            with self.assertRaisesRegex(I.Refused,"ISS_HISTORICAL_ELEMENTS_UNAVAILABLE"):
                I.request(req,p,WHEN+dt.timedelta(days=5),fail)
            self.assertEqual(calls,[])
            with self.assertRaisesRegex(I.Refused,"ISS_SOURCE_HTTP_403"):I.request(req,p,WHEN,fail)
            with self.assertRaisesRegex(I.Refused,"ISS_SOURCE_HTTP_403"):I.request(dict(req,refresh=True),p,WHEN+dt.timedelta(minutes=1),fail)
            with self.assertRaisesRegex(I.Refused,"ISS_SOURCE_HTTP_403"):I.request(req,p,WHEN+dt.timedelta(hours=3),fail)
            self.assertEqual(calls,["403"])
if __name__=="__main__":unittest.main()
