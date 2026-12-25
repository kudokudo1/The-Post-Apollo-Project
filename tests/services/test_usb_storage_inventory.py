#!/usr/bin/env python3
import importlib.util
from pathlib import Path
import shutil
import tempfile

source = Path(__file__).resolve().parents[2] / 'services/media/UsbStorageInventory.py'
spec = importlib.util.spec_from_file_location('usb_inventory', source)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

with tempfile.TemporaryDirectory() as d:
    root = Path(d)
    sysblock = root/'block'; sysblock.mkdir()
    usbsub = root/'bus'/'usb'; usbsub.mkdir(parents=True)
    mount = root/'mountinfo'
    mount.write_text('1 2 99:0 / / rw - tmpfs tmpfs rw\n')
    def attachment(name, num):
        node = root/'devices'/name; node.mkdir(parents=True)
        (node/'subsystem').symlink_to(usbsub, target_is_directory=True)
        for f,v in [('idVendor','abcd'),('idProduct','1234'),('busnum','1'),('devnum',str(num)),('serial','PRIVATE-DONT-READ')]:
            (node/f).write_text(v)
        return node
    def disk(parent, name, dev, seq, size=1024):
        p = parent/'block'/name; p.mkdir(parents=True)
        for f,v in [('dev',dev),('uevent','DEVTYPE=disk'),('diskseq',str(seq)),('size',str(size))]:
            (p/f).write_text(v)
        (p/'holders').mkdir(); (sysblock/name).symlink_to(p, target_is_directory=True)
        return p
    def snap():
        result=mod.inventory(sysblock,mount)
        assert result['ok']
        assert 'PRIVATE' not in str(result) and str(root) not in str(result)
        return result['devices']
    internal = root/'devices'/'pci'; internal.mkdir(parents=True)
    disk(internal,'sda','8:0',1)
    assert snap()==[]
    a=attachment('usb-1',2); p=disk(a,'sdb','8:16',2)
    (p/'sdb1').mkdir(); (p/'sdb1'/'partition').write_text('1'); (p/'sdb1'/'dev').write_text('8:17'); (p/'sdb1'/'holders').mkdir()
    [first]=snap(); assert first['mountState']=='unmounted'
    (p/'diskseq').unlink(); assert not mod.inventory(sysblock,mount)['ok']
    (p/'diskseq').write_text('2'); assert snap()==[first]
    disk(a,'sdc','8:32',3); assert snap()==[first]  # same physical multi-LUN unit
    mouse=attachment('mouse',3); disk(mouse,'empty','8:48',4,0); assert snap()==[first]
    mount.write_text('1 2 8:17 / / rw - vfat fixture rw\n'); assert snap()==[dict(first,mountState='mounted')]
    mount.write_text('1 2 99:0 / / rw - tmpfs tmpfs rw\n')
    (p/'holders'/'dm-0').mkdir(); assert snap()==[dict(first,mountState='unknown')]
    mount.unlink(); assert snap()==[dict(first,mountState='unknown')]
    mount.write_text('1 2 99:0 / / rw - tmpfs tmpfs rw\n')
    b=attachment('usb-2',5); disk(b,'sdd','8:64',5); assert len(snap())==2
    shutil.rmtree(a); assert len(snap())==1 and snap()[0]['id']!=first['id']
    new=attachment('usb-1',6); disk(new,'sde','8:80',6); assert len(snap())==2 and first['id'] not in [x['id'] for x in snap()]
    shutil.rmtree(b); shutil.rmtree(new); assert snap()==[]
    assert not mod.inventory(root/'missing',mount)['ok']
print('USB_STORAGE_INVENTORY_PASS synthetic USB attach, multi-LUN, mount/unknown, unplug and new identity')

# No second census or per-media poll for a replay. An unchanged snapshot
# arrives every three existing intervals, a mount change arrives immediately.
packet = {'version':1,'ok':True,'devices':[{'id':'a'*64,'mountState':'mounted'}]}
owner = [42]
reads = []; slept = []
def census():
    reads.append(1)
    return packet
watch = mod.watch_packets(census, lambda: owner[0], slept.append)
first = next(watch); assert len(reads)==1 and len(slept)==0
assert next(watch)==first and len(reads)==4 and slept==[3.0]*3
packet = {**packet,'devices':[{'id':'a'*64,'mountState':'unmounted'}]}
assert next(watch)!=first and len(reads)==5
owner[0]=1
try: next(watch)
except StopIteration: pass
else: raise AssertionError('orphan watcher continued')
assert len(reads)==5
# An owner loss during the one metadata census must not send a stale packet.
def orphan_during_census():
    owner[0]=1
    return packet
owner[0]=42
assert list(mod.watch_packets(orphan_during_census,lambda:owner[0],lambda _:None))==[]
print('USB_STORAGE_WATCH_REPLAY_PASS unchanged replay, immediate changes, owner exit and no extra scans')
