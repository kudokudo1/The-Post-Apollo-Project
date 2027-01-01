#!/usr/bin/python3
"""CI-only retained Btrfs metadata pressure and independent strict witness.

No chunk allocation knob, balance, resize, deletion, or live-device action.
The already-pinned disposable VM fixture receives ordinary new empty files
with deterministic user xattrs. Commit each bounded batch, observe actual
kernel allocation counters, and stop immediately on any failure.
"""
import hashlib
import json
import os
import pathlib
import re
import runpy
import stat
import subprocess
import sys

MIB = 1048576
ROOT = "/var/lib/postapollo-storage-ci-assets"
MARKER = "/etc/postapollo-storage-ci-only"
PROFILE = "/etc/postapollo-storage-ci-profile"
HELPER = "/usr/libexec/post-apollo-btrfs-reclaim"
DEVICE = "/dev/disk/by-id/virtio-PASTORCI-META-v1"
CORPUS = "metadata-pressure"
MANIFEST = ROOT + "/high-metadata-manifest.json"
MAX_ATTRIBUTES = 40000
XATTR_SIZE = 12288
TARGET_PERCENT = 93  # prior proven fill/delete released ~5.3 MiB metadata
REQUIRED_PERCENT = 90


def require(ok, label):
    if not ok:
        raise ValueError(label)


def run(*args):
    return subprocess.run(args, check=True, timeout=30, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          env={"PATH":"/usr/sbin:/usr/bin","LC_ALL":"C"}).stdout.strip()


def root_marker(path, value):
    info = os.lstat(path)
    return (stat.S_ISREG(info.st_mode) and info.st_uid == 0
            and stat.S_IMODE(info.st_mode) == 0o600
            and pathlib.Path(path).read_text(encoding="ascii").strip() == value)


def admit(mount, fsid, mid):
    # The guest runner checks the complete disposable identity too. Refuse
    # standalone execution on any ordinary host or differently named disk.
    require(os.geteuid() == 0 and root_marker(MARKER,"DISPOSABLE_POSTAPOLLO_STORAGE_V1")
            and root_marker(PROFILE,"high-metadata"), "DISPOSABLE_MARKER")
    require(run("systemd-detect-virt") in ("kvm","qemu"), "DISPOSABLE_VM")
    require(not any(x.name != "lo" for x in pathlib.Path("/sys/class/net").iterdir()),
            "NETWORK_ISOLATION")
    require(mount in ("/mnt/postapollo-storage-ci-volume","/var/mnt/postapollo-storage-ci-volume")
            and os.path.realpath(mount) == mount and mid > 0
            and re.fullmatch(r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}",fsid),
            "FIXTURE_TARGET")
    require(os.path.realpath(DEVICE)=="/dev/vdc" and stat.S_ISBLK(os.stat(DEVICE).st_mode)
            and run("lsblk","-dn","-o","SERIAL","/dev/vdc")=="PASTORCI-META-v1"
            and run("blockdev","--getsize64","/dev/vdc")==str(8*1024*MIB)
            and os.path.realpath(run("findmnt","-n","-o","SOURCE","--target",mount))=="/dev/vdc",
            "FIXTURE_DEVICE")
    scope=runpy.run_path(HELPER,run_name="postapollo_metadata_readonly")
    require(scope["installed"]() and scope["mounted"](mount,mid),"FIXTURE_HELPER")
    return scope


def parse_usage(output):
    # Existing VM's exact btrfs-progs --raw-byte report, not rounded percent.
    def one(pattern):
        rows=re.findall(pattern,output,re.M)
        require(len(rows)==1,"INDEPENDENT_USAGE_ROW")
        return rows[0]
    unallocated=int(one(r"^\s*Device unallocated:\s*(\d+)\s*$"))
    size=int(one(r"^\s*Device size:\s*(\d+)\s*$"))
    total,used=map(int,one(r"^\s*Metadata,DUP:\s*Size:\s*(\d+),\s*Used:\s*(\d+)(?:\s+\([^\n]*\))?\s*$"))
    return dict(physicalUnallocated=unallocated,deviceSize=size,metadataTotal=total,metadataUsed=used)


def percent_at_least(used,total,percent):
    return type(used) is int and type(total) is int and 0<=used<=total and total>0 and 100*used>=percent*total


def strict_witness(counters):
    return (0<=counters["physicalUnallocated"]<=MIB
            and counters["dataUsed"]>0 and counters["dataTotal"]-counters["dataUsed"]>=1024*MIB
            and percent_at_least(counters["metadataUsed"],counters["metadataTotal"],REQUIRED_PERCENT))


def counters(mount,fsid,mid,fd,scope):
    require(scope["fs_identity"](fd)==(fsid,1,1) and scope["mount_id"](fd)==mid
            and scope["mounted"](mount,mid),"FIXTURE_IDENTITY_CHANGED")
    fsbase="/sys/fs/btrfs/"+fsid+"/"
    nodesize=scope["integer"](fsbase+"nodesize")
    require(nodesize>=16384 and XATTR_SIZE+256<nodesize,"FIXTURE_NODE_SIZE")
    base=fsbase+"allocation/"
    classes={}
    for kind in ("data","metadata","system"):
        classes[kind]={k:scope["integer"](base+kind+"/"+k)
                       for k in ("bytes_used","total_bytes","disk_used","disk_total")}
        require(classes[kind]["bytes_used"]<=classes[kind]["total_bytes"]
                and classes[kind]["disk_used"]<=classes[kind]["disk_total"],"KERNEL_COUNTERS")
    independent=parse_usage(run("btrfs","filesystem","usage","-b",mount))
    unallocated=scope["unallocated"](fd,fsid,1,1)
    m,d=classes["metadata"],classes["data"]
    require(independent["metadataUsed"]==m["bytes_used"] and independent["metadataTotal"]==m["total_bytes"]
            and independent["physicalUnallocated"]==unallocated
            and sum(c["disk_total"] for c in classes.values())==independent["deviceSize"]-unallocated
            and m["disk_total"]==2*m["total_bytes"],"INDEPENDENT_COUNTER_MISMATCH")
    return {**independent,"nodeSize":nodesize,"dataUsed":d["bytes_used"],"dataTotal":d["total_bytes"],"classes":classes}


def attr_name(index):
    return "user.pa_pressure.%06d" % index


def value_for(index):
    return hashlib.sha256(("postapollo-disposable-metadata-%06d" % index).encode("ascii")).digest()*(XATTR_SIZE//32)


def update_digest(digest,batch,index,actual):
    digest.update(("%06d/%s\0" % (batch,attr_name(index))).encode("ascii"))
    digest.update(actual)


def checked_child(directory,name):
    fd=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=directory)
    info=os.fstat(fd)
    if not (stat.S_ISREG(info.st_mode) and info.st_uid==os.geteuid() and info.st_size==0
            and stat.S_IMODE(info.st_mode)==0o600):
        os.close(fd);raise ValueError("INVALID_CORPUS_FILE")
    return fd


def verify_corpus(directory,counts):
    require(type(counts) is list and 0<len(counts)<=MAX_ATTRIBUTES and
            all(type(n) is int and 0<n<=128 for n in counts) and sum(counts)<=MAX_ATTRIBUTES,
            "INVALID_MANIFEST")
    expect={"batch-%05d" % i for i in range(len(counts))}
    # Btrfs snapshots the last directory index at open; the writer fd was
    # opened before any batch existed. A dup (including listdir(fd)) shares
    # that stale open description. Open "." relative to the pinned directory
    # after commits for a fresh, independent enumeration of the same inode.
    scan=os.open(".",os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=directory)
    try:
        pinned,observed=os.fstat(directory),os.fstat(scan)
        require((pinned.st_dev,pinned.st_ino)==(observed.st_dev,observed.st_ino),"CORPUS_DIRECTORY_CHANGED")
        entries=os.listdir(scan)
    finally:os.close(scan)
    actual=set(entries)
    if actual!=expect or len(entries)!=len(actual):
        missing,extra=expect-actual,actual-expect
        generated=lambda names:sorted(n for n in names if re.fullmatch(r"batch-[0-9]{5}",n))[:8]
        print("STORAGE_VM_CORPUS_INVENTORY_MISMATCH // "+json.dumps({
            "expected":len(expect),"observed":len(entries),"missing":len(missing),
            "extra":len(extra),"duplicateEntries":len(entries)-len(actual),
            "missingGenerated":generated(missing),"extraGenerated":generated(extra),
            "unexpectedOther":sum(not re.fullmatch(r"batch-[0-9]{5}",n) for n in extra)
        },sort_keys=True),flush=True)
        raise ValueError("CORPUS_INVENTORY_CHANGED")
    digest=hashlib.sha256()
    index=0
    for batch,count in enumerate(counts):
        fd=checked_child(directory,"batch-%05d" % batch)
        try:
            names=[x for x in os.listxattr(fd) if x.startswith("user.pa_pressure.")]
            require(set(names)=={attr_name(i) for i in range(index,index+count)},"CORPUS_XATTRS_CHANGED")
            for i in range(index,index+count):
                actual=os.getxattr(fd,attr_name(i))
                require(actual==value_for(i),"CORPUS_XATTR_CHANGED")
                update_digest(digest,batch,i,actual)
        finally:os.close(fd)
        index+=count
    return digest.hexdigest()


def prepare(mount,fixture_fd,observe,commit):
    """Only normal retained metadata allocation, no retry on a failed batch."""
    current=observe()
    require(0<=current["physicalUnallocated"]<=MIB and current["dataUsed"]>0,"PRESSURE_PRECONDITION")
    os.mkdir(CORPUS,0o700,dir_fd=fixture_fd)
    directory=os.open(CORPUS,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fixture_fd)
    digest=hashlib.sha256()
    counts=[]
    index=0
    try:
        while index<MAX_ATTRIBUTES:
            # Small batches near the target reduce transaction reservation
            # demand without changing any kernel allocator or quota setting.
            used,total=current["metadataUsed"],current["metadataTotal"]
            batch_size=4 if percent_at_least(used,total,90) else 16 if percent_at_least(used,total,85) else 128
            count=min(batch_size,MAX_ATTRIBUTES-index)
            name="batch-%05d" % len(counts)
            fd=os.open(name,os.O_RDWR|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=directory)
            try:
                for i in range(index,index+count):
                    value=value_for(i)
                    os.setxattr(fd,attr_name(i),value,os.XATTR_CREATE)
                    update_digest(digest,len(counts),i,value)
                os.fsync(fd)
            finally:os.close(fd)
            os.fsync(directory)
            commit()
            counts.append(count);index+=count
            current=observe()
            require(0<=current["physicalUnallocated"]<=MIB,"PRESSURE_CHANGED_UNALLOCATED")
            if len(counts)%16==0 or percent_at_least(current["metadataUsed"],current["metadataTotal"],TARGET_PERCENT):
                print("STORAGE_VM_META_PRESSURE // "+json.dumps({"attributes":index,**current},sort_keys=True),flush=True)
            if percent_at_least(current["metadataUsed"],current["metadataTotal"],TARGET_PERCENT):
                require(verify_corpus(directory,counts)==digest.hexdigest(),"CORPUS_PRE_RECLAIM_CHANGED")
                return {"version":1,"counts":counts,"attributes":index,"sha256":digest.hexdigest()}
        raise ValueError("PRESSURE_BUDGET_EXHAUSTED")
    finally:
        os.close(directory)


def main(argv):
    require(len(argv)==4 and argv[0] in ("prepare","witness","verify-before","verify-after","verify-blocked"),"ARGUMENTS")
    mode,mount,fsid,raw=argv
    mid=int(raw)
    scope=admit(mount,fsid,mid)
    fd=os.open(mount,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC)
    try:
        observe=lambda:counters(mount,fsid,mid,fd,scope)
        if mode=="witness":
            receipt=observe()
            require(strict_witness(receipt),"STRICT_HIGH_METADATA_PRECONDITION")
            print("STORAGE_VM_HIGH_METADATA_WITNESS // "+json.dumps({**receipt,"fsid":fsid,"mountId":mid},sort_keys=True),flush=True)
        elif mode=="prepare":
            receipt=prepare(mount,fd,observe,lambda:run("btrfs","filesystem","sync",mount))
            receipt.update(fsid=fsid,mountId=mid)
            with os.fdopen(os.open(MANIFEST,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600),"w") as out:
                json.dump(receipt,out,sort_keys=True);out.flush();os.fsync(out.fileno())
            print("STORAGE_VM_HIGH_METADATA_CORPUS // "+json.dumps({"attributes":receipt["attributes"],"sha256":receipt["sha256"],"fsid":fsid,"mountId":mid},sort_keys=True),flush=True)
        else:
            receipt=observe()
            mf=os.open(MANIFEST,os.O_RDONLY|os.O_NOFOLLOW|os.O_CLOEXEC)
            with os.fdopen(mf,"r") as source:
                info=os.fstat(source.fileno())
                require(stat.S_ISREG(info.st_mode) and info.st_uid==0 and stat.S_IMODE(info.st_mode)==0o600 and info.st_size<=65536,
                        "INVALID_MANIFEST")
                expected=json.load(source)
            require(expected["version"]==1 and expected["fsid"]==fsid and expected["mountId"]==mid
                    and expected["attributes"]==sum(expected["counts"]),"MANIFEST_IDENTITY")
            directory=os.open(CORPUS,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
            try:actual=verify_corpus(directory,expected["counts"])
            finally:os.close(directory)
            require(actual==expected["sha256"],"CORPUS_DIGEST_CHANGED")
            print("STORAGE_VM_HIGH_METADATA_CORPUS_VERIFIED // "+json.dumps({"attributes":expected["attributes"],"sha256":actual,"stage":mode.removeprefix("verify-"),"fsid":fsid,"mountId":mid,**receipt},sort_keys=True),flush=True)
        return 0
    finally:os.close(fd)


if __name__=="__main__":
    try:sys.exit(main(sys.argv[1:]))
    except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as err:
        # No retries, no cleanup which allocates metadata, no helper call.
        print("STORAGE_VM_BLOCKED // HIGH_METADATA_WORKLOAD "+json.dumps({"type":type(err).__name__,"errno":getattr(err,"errno",None),"reason":str(err)[:180]}),flush=True)
        sys.exit(78)
