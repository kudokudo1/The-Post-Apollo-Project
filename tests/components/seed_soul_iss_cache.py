"""Private native fixture: preseed one verified public GP row, no HTTP."""
import sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import iss_preview as I
row=I.parse_csv((ROOT/"tests/fixtures/soul_iss_gp_20261230.csv").read_bytes())
path=I.cache_directory();path.mkdir(parents=True,exist_ok=True,mode=0o700)
now=I.iso(I.now_utc())
I.write_cache(path/"gp.json",{"attempted":now,"fetched":now,"row":row})
