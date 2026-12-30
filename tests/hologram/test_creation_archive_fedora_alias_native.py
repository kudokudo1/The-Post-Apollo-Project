#!/usr/bin/env python3
"""Real system-home alias shape in a disposable Linux chroot.

Only the Fedora CI container root runs this test. It never changes the
container's actual /home, /var/home or any real user's store. Each child
drops UID/GID before invoking the same backend as Quickshell.
"""
import os
from pathlib import Path
import shutil
import sys
import tempfile
import traceback

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_archive as archive
import profile_store_candidate as owner
import theme_catalog_candidate as theme_catalog

if os.getuid()!=0:
    print("SKIP actual root-owned home alias chroot (requires isolated CI root)")
    sys.exit(0)

uid=gid=65534
with tempfile.TemporaryDirectory(prefix="creation-fedora-alias-root-") as temp:
    fixture=Path(temp)
    fixture.chmod(0o755)
    home=fixture/"var/home/testuser"
    home.mkdir(parents=True,mode=0o700)
    os.chown(home,uid,gid)
    (fixture/"home").symlink_to("var/home")
    target=fixture/"services/hologram"
    target.parent.mkdir()
    shutil.copytree(ROOT/"services/hologram",target)

    def child(mode):
        pid=os.fork()
        if pid==0:
            try:
                os.chroot(fixture);os.chdir("/")
                os.setgroups([]);os.setgid(gid);os.setuid(uid)
                os.environ["HOME"]="/home/testuser"
                os.environ["XDG_DATA_HOME"]="/home/testuser/.local/share"
                owner.SEEDS=Path("/services/hologram")
                owner.look_contract.SEED=Path("/services/hologram/OriginalWidgetLook.json")
                owner.factory_catalog.CATALOG=Path("/services/hologram/loadouts")
                theme_catalog.CATALOG=Path("/services/hologram/catalog")
                root=archive.root_path()
                assert root=="/var/home/testuser/.local/share/post-apollo/hologram",root
                before=archive.run({"operation":"read"})["snapshot"]
                assert before["factoryStatus"]=="ready" and before["factoryLoadouts"]==owner.factory_catalog.entries(owner)
                assert next(r for r in before["factoryLoadouts"] if r["id"]=="original-post-apollo-loadout")["ref"]==owner.loadout_contract.factory_ref(owner)
                if mode=="save":
                    assert before["userStatus"]=="empty" and not Path(root).exists()
                    # Operator's exact interrupted prefix: owner.lock only.
                    archive.inspect_path(root,create=True)
                    lock=Path(root)/"owner.lock";fd=os.open(lock,os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600);os.close(fd)
                    recovery=archive.run({"operation":"read"})["snapshot"]
                    assert recovery["userStatus"]=="empty" and recovery["archiveReason"]=="BOOTSTRAP_PENDING"
                    assert list(Path(root).iterdir())==[lock]
                    print("FEDORA_HOME_ALIAS_BOOTSTRAP_PENDING_PASS",flush=True)
                    draft=owner.seed_palette(2);draft["id"]="creation-station-draft"
                    result=archive.run({"operation":"save","displayName":"Original Post Apollo",
                        "draft":draft,"sourceKind":"original","sourceRef":None,"extraCount":0,"expected":None})
                    assert result["displayName"]=="Original Post Apollo"
                else:
                    assert before["userStatus"]=="ready" and len(before["user"])==1
                    entry=before["user"][0]
                    assert entry["name"]=="Original Post Apollo"
                    assert entry["document"]["palette"]==owner.seed_palette(2)["palette"]
                    # Lower links remain refused even with trusted home alias.
                    link=Path("/var/home/testuser/link")
                    link.symlink_to("/var/home/testuser/.local/share")
                    os.environ["XDG_DATA_HOME"]="/home/testuser/link"
                    refused=archive.run({"operation":"read"})["snapshot"]
                    assert refused["archiveReason"]=="UNSAFE_PATH_COMPONENT"
                    assert owner.run(root,{"operation":"state"})["state"]["activeAppearance"]==owner.reference("appearance",owner.original_appearance())
                print("FEDORA_HOME_ALIAS_"+mode.upper()+"_PASS",flush=True)
            except BaseException:
                traceback.print_exc()
                os._exit(1)
            os._exit(0)
        _,status=os.waitpid(pid,0)
        assert os.WIFEXITED(status) and os.WEXITSTATUS(status)==0,mode
    child("save")
    child("reopen")
