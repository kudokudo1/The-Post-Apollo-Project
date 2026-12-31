"""Allowlisted VPN type discovery; never loads a VPN plugin, connects or reads secrets."""
import configparser
import os
from pathlib import Path
import re
import stat
import subprocess

PREFIX="org.freedesktop.NetworkManager."
MODES={
    "vpn-anyconnect":("openconnect","anyconnect"),
    "vpn-nc":("openconnect","nc"),
    "vpn-gp":("openconnect","gp"),
    "vpn-pulse":("openconnect","pulse"),
    "vpn-f5":("openconnect","f5"),
    "vpn-fortinet":("openconnect","fortinet"),
    "vpn-array":("openconnect","array"),
    "vpn-openvpn":("openvpn",""),
    "vpn-ssh":("ssh",""),
    "vpn-vpnc":("vpnc",""),
}
PROTOCOLS={proto for plugin,proto in MODES.values() if plugin=="openconnect"}
PLUGINS={plugin for plugin,_ in MODES.values()}
MAX_METADATA=32768
def trusted_file(path,executable=False):
    """Fixed system path only; do not trust arbitrary user plugin .name files."""
    try:
        path=Path(path)
        root_owner=Path("/usr").stat().st_uid
        for parent in path.parents:
            if parent==Path("/"):break
            s=parent.lstat()
            if not stat.S_ISDIR(s.st_mode) or s.st_uid!=root_owner or s.st_mode&0o022:return False
        s=path.lstat()
        return stat.S_ISREG(s.st_mode) and s.st_uid==root_owner and not s.st_mode&0o022 and (not executable or bool(s.st_mode&0o111))
    except OSError:return False
def metadata(plugin):
    if plugin not in PLUGINS:return None
    name=Path("/usr/lib/NetworkManager/VPN")/("nm-"+plugin+"-service.name")
    daemon=Path("/usr/libexec")/("nm-"+plugin+"-service")
    if not trusted_file(name) or not trusted_file(daemon,True):return None
    try:
        fd=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
        with os.fdopen(fd,"rb") as stream:
            raw=stream.read(MAX_METADATA+1)
        if len(raw)>MAX_METADATA:return None
        cfg=configparser.ConfigParser(interpolation=None,strict=True)
        cfg.read_string(raw.decode("utf-8"))
        row=cfg["VPN Connection"]
        if row.get("name")!=plugin or row.get("service")!=PREFIX+plugin or row.get("program")!=str(daemon):return None
        # Merely check the expected libnm editor plugin file. No dlopen.
        want="libnm-vpn-plugin-"+plugin+".so"
        editor=cfg.get("libnm","plugin",fallback="")==want and any(trusted_file(Path(d)/want) for d in ("/usr/lib64/NetworkManager","/usr/lib/NetworkManager"))
        return {"service":PREFIX+plugin,"editorPresent":editor}
    except (OSError,UnicodeError,configparser.Error,KeyError):return None
def parse_protocol_support(output):
    for line in output.splitlines():
        if line.startswith("Supported protocols:"):
            fields=line.split(":",1)[1].split(",")
            return {m.group(1) for field in fields if (m:=re.fullmatch(r"\s*([a-z0-9]+)(?:\s+\(default\))?\s*",field)) and m.group(1) in PROTOCOLS}
    return set()
def supported_protocols():
    binary="/usr/bin/openconnect"
    if not trusted_file(binary,True):return set()
    try:
        # Fixed package-owned binary and fixed non-network version command.
        proc=subprocess.run([binary,"--version"],capture_output=True,text=True,timeout=2,check=False,env={"LANG":"C","LC_ALL":"C","PATH":"/usr/bin"})
        return parse_protocol_support(proc.stdout[:MAX_METADATA]) if proc.returncode==0 else set()
    except (OSError,subprocess.TimeoutExpired,UnicodeError):return set()
def capabilities(mode,metadata_probe=metadata,protocol_probe=supported_protocols):
    plugin,proto=MODES[mode]
    declared=metadata_probe(plugin)
    protocol_available=not proto or bool(declared and proto in protocol_probe())
    return {"plugin":plugin,"service":PREFIX+plugin,"protocol":proto,"installed":bool(declared),
            "protocolAvailable":bool(declared and protocol_available),"editorPresent":bool(declared and declared.get("editorPresent"))}
def mode_for(service,data):
    if service==PREFIX+"openconnect":
        # NM OpenConnect plugin's protocol key, absent means AnyConnect default.
        # Unknown/empty malformed values are not silently classified.
        proto=data.get("protocol","anyconnect") if isinstance(data,dict) else None
        if isinstance(proto,str) and proto in PROTOCOLS:return "vpn-"+proto
        return None
    for mode,(plugin,proto) in MODES.items():
        if not proto and service==PREFIX+plugin:return mode
    return None
