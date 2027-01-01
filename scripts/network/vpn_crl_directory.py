#!/usr/bin/python3
"""Explicit live OpenVPN CRL directory, no enumeration or content reads.

OpenVPN --crl-verify ... dir tests decimal serial filenames on EACH connect;
copying a snapshot would freeze subsequently updated revocations. The user
selects the actual external directory. Validate path/identity through review
and commit, retaining the live reference. See upstream OpenVPN
doc/man-sections/tls-options.rst blob d2eef26e and ssl_verify.c blob 67f384c9.
"""
import json,os,stat,sys
from pathlib import Path
from contextlib import ExitStack

def inspect(path):
    if (type(path) is not str or not path.startswith("/") or path.startswith("//")
        or path=="/" or path!=os.path.normpath(path) or any(ord(c)<32 or ord(c)==127 for c in path)):
        raise ValueError("INVALID_CRL_DIRECTORY")
    if path.startswith("/home/"):
        sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"hologram"))
        from creation_archive import canonical_system_home_alias
        path=canonical_system_home_alias(path)
    # Current provider check has a bounded 256-byte path + decimal serial
    # buffer; leave room for the separator and a 160-bit certificate serial.
    if len(os.fsencode(path))>200:raise ValueError("INVALID_CRL_DIRECTORY")
    with ExitStack() as stack:
        flags=os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC
        fd=os.open("/",flags);stack.callback(os.close,fd)
        for name in Path(path).parts[1:]:
            fd=os.open(name,flags,dir_fd=fd);stack.callback(os.close,fd)
        st=os.fstat(fd)
        if not stat.S_ISDIR(st.st_mode) or not os.access(path,os.R_OK|os.X_OK,follow_symlinks=False):
            raise ValueError("INVALID_CRL_DIRECTORY")
        return {"path":path,"device":st.st_dev,"inode":st.st_ino}

def revalidate(receipt):
    try:return inspect(receipt["path"])==receipt
    except (OSError,ValueError,KeyError,TypeError,UnicodeError):return False

def main():
    if sys.argv[1:]==["--inspect-stdin"]:
        try:
            sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"media"))
            from credenza_picker_uri import selected_path_from_stdin
            receipt=inspect(selected_path_from_stdin())
            print(json.dumps({"ok":True,"path":receipt["path"]}),flush=True);return 0
        except (OSError,ValueError,UnicodeError):
            print(json.dumps({"ok":False,"code":"INVALID_CRL_DIRECTORY"}));return 65
    if sys.argv[1:]!=["--choose"]:return 65
    sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"media"))
    from hifi_choose_directory import choose,prefer_native_wayland
    prefer_native_wayland()
    try:
        import gi
        gi.require_version("Gtk","3.0")
        from gi.repository import Gtk
        if not Gtk.init_check([])[0]:raise RuntimeError()
        code,folder=choose(Gtk,None,"Choose live OpenVPN revocation directory","post-apollo-network-vpn-crl-directory")
        if code!=0:
            print(json.dumps({"ok":False,"code":"CANCELLED" if code==1 else "INVALID_CRL_DIRECTORY"}));return code
        receipt=inspect(folder)
        print(json.dumps({"ok":True,"path":receipt["path"]}),flush=True)
        return 0
    except (ImportError,RuntimeError,OSError,ValueError,UnicodeError):
        print(json.dumps({"ok":False,"code":"INVALID_CRL_DIRECTORY"}));return 65
if __name__=="__main__":raise SystemExit(main())
