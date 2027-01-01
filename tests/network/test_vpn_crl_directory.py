"""Exact selected local directory identity, no contents or enumeration."""
import os,sys,tempfile
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/network"))
import vpn_crl_directory as crl
def refused(path):
    try:crl.inspect(path)
    except (OSError,ValueError):return
    raise AssertionError("invalid CRL path admitted")
with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp);chosen=root/"revocations";chosen.mkdir();(chosen/"123").write_bytes(b"")
    with patch("os.listdir",side_effect=AssertionError("enumerated")),patch("os.scandir",side_effect=AssertionError("enumerated")),patch("os.read",side_effect=AssertionError("read contents")):
        receipt=crl.inspect(str(chosen))
        assert crl.revalidate(receipt)
        (chosen/"456").write_bytes(b"")
        assert crl.revalidate(receipt) # dynamic serial entries deliberately not frozen
    link=root/"symlink";link.symlink_to(chosen,target_is_directory=True)
    refused(str(link));refused(str(chosen/"123"));refused(str(root/".." /root.name/"revocations"));refused("/")
    chosen.rename(root/"old");chosen.mkdir()
    assert not crl.revalidate(receipt)
    parent=root/"alias";parent.symlink_to(root,target_is_directory=True)
    refused(str(parent/"revocations"))
    assert crl.inspect(str(chosen))!=receipt
print("VPN_CRL_DIRECTORY_PASS exact live identity, mutable entries, no content access, substitution/symlink refusal")
