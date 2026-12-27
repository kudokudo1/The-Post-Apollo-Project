"""The explicit PX6 speaker session owns FX and track audio controls.

No UI lifetime lease: closing a screen does not retire sound; owner/route loss,
explicit bypass, or a zero-send/zero-return state does. Never writes defaults.
"""
import json
import math
import os
from pathlib import Path
import socket
import struct
import sys
import subprocess
import time
from uuid import uuid4
from px6_fx1_reverb import OwnedFx1Reverb, ROOMS
from px6_speaker_mix import STRIPS
from px6_insert_rack import DEFAULTS as INSERT_DEFAULTS, MODES as INSERT_MODES, normalize as normalize_insert, normalize_track

DEFAULT_RETURN = .5
DEFAULT_PRESET = "MEDIUM"


def normalized(value):
    if type(value) not in (int,float) or not math.isfinite(value) or not 0<=value<=1:
        raise ValueError("invalid FX1 normalized value")
    return float(value)


class Fx1Control:
    """Bounded same-user request socket, driven by the existing session tick."""
    def __init__(self,mix):
        self.mix=mix;self.path=Path(mix.session.directory)/"fx1.sock"
        self.listener=None;self.client=None;self.identity=None;self.deadline=0
        self.state_path=self.path.with_name("fx1-state.json");self.state_identity=None
        self.effect=None;self.enabled=False;self.preset=DEFAULT_PRESET;self.return_level=DEFAULT_RETURN
        self.sends={strip:0.0 for strip in STRIPS}
        self.applied={};self.applied_return=0.0;self.error=""
        self.rack=getattr(mix,"insert_rack",None)
        self.insert_available=False
        if self.rack is not None:
            try:self.insert_available=self.rack.ready() or self.rack.recover_dry()
            except (ValueError,RuntimeError,OSError,KeyError,subprocess.SubprocessError):self.mix.insert_rack_failed=True
        self.insert_state={"target":"main","mode":"filter","enabled":False,"active":False,
                           "settings":dict(INSERT_DEFAULTS),"error":""}
        self.track_error=""

    def __enter__(self):
        self.listener=socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET)
        try:
            self.listener.bind(str(self.path))
        except BaseException:
            self.listener.close();self.listener=None;raise
        try:
            entry=self.path.lstat();self.identity=(entry.st_dev,entry.st_ino)
            self.path.chmod(0o600);self.listener.listen(1);self.listener.setblocking(False)
            self.publish()
        except BaseException:
            self.__exit__();raise
        return self

    def release_effect(self):
        if self.effect is not None:self.effect.__exit__();self.effect=None
        self.applied={};self.applied_return=0.0

    def close_client(self):
        if self.client is not None:self.client.close();self.client=None

    def __exit__(self,*_):
        self.release_effect();self.close_client()
        if self.listener is not None:self.listener.close();self.listener=None
        try:
            entry=self.path.lstat()
            if (entry.st_dev,entry.st_ino)==self.identity:self.path.unlink()
        except FileNotFoundError:pass
        try:
            entry=self.state_path.lstat()
            if (entry.st_dev,entry.st_ino)==self.state_identity:self.state_path.unlink()
        except FileNotFoundError:pass

    def publish(self):
        temporary=self.state_path.with_name(".fx1-state-"+uuid4().hex)
        fd=os.open(temporary,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
        try:
            with os.fdopen(fd,"w",encoding="utf-8") as stream:
                json.dump(self.status(),stream,separators=(',',':'))
            os.replace(temporary,self.state_path)
            entry=self.state_path.lstat();self.state_identity=(entry.st_dev,entry.st_ino)
        finally:temporary.unlink(missing_ok=True)

    def status(self,ok=True):
        return {"ok":ok,"epoch":self.mix.epoch,"enabled":self.enabled,"active":self.effect is not None,
                "preset":self.preset,"return":self.return_level,"sends":dict(self.sends),"error":self.error,
                "insert":dict(self.insert_state,available=self.insert_available,
                              targets=list(self.rack.targets) if self.insert_available else [],
                              modes=list(INSERT_MODES) if self.insert_available else []),
                "tracks":{"available":self.insert_available and bool(self.rack.track_settings),
                          "targets":list(self.rack.track_settings) if self.insert_available else [],
                          "settings":{key:dict(value) for key,value in self.rack.track_settings.items()} if self.insert_available else {},
                          "error":self.track_error}}

    def verify_effect(self,snapshot=None):
        if self.effect is None:return False
        try:
            _,observed=self.effect.readback(snapshot)
            expected={}
            for side in ("L","R"):
                for index in range(1,9):
                    expected[f"mix{side}:Gain {index}"]=self.applied.get(STRIPS[index-1],0.0) if index<=len(STRIPS) else 0.0
                    expected[f"return{side}:Gain {index}"]=self.applied_return if index==1 else 0.0
            return set(observed)==set(expected) and all(type(observed[key]) in (int,float)
                and math.isfinite(observed[key]) and abs(observed[key]-value)<1e-5 for key,value in expected.items())
        except (ValueError,RuntimeError,OSError,subprocess.SubprocessError):return False

    def reconcile(self):
        if not self.enabled or not self.return_level or not any(self.sends.values()):
            self.release_effect();return
        try:
            if self.effect is not None and self.effect.preset!=self.preset:self.release_effect()
            if self.effect is None:
                self.effect=OwnedFx1Reverb(self.mix,STRIPS,preset=self.preset).__enter__()
                self.applied={strip:0.0 for strip in STRIPS};self.applied_return=0.0
            # The return opens only after every changed send has verified.
            for strip,value in self.sends.items():
                if self.applied[strip]!=value:
                    self.effect.set_send(strip,value);self.applied[strip]=value
            if self.applied_return!=self.return_level:
                self.effect.set_return(self.return_level);self.applied_return=self.return_level
            if not self.verify_effect():raise ValueError("FX1 gain readback changed")
        except (ValueError,RuntimeError,OSError,subprocess.SubprocessError) as exc:
            print("PX-6 FX1:",str(exc),file=sys.stderr,flush=True)
            self.release_effect();self.enabled=False;self.error="FX1 route unavailable";raise ValueError(self.error)

    def retire_insert(self):
        self.insert_state.update(enabled=False,active=False,error="FX II control or route lost")
        self.track_error="Track processor control or route lost"
        if self.rack is None:return
        try:
            self.rack.recover_dry()
            self.insert_available=True
            self.insert_state.update(settings=dict(INSERT_DEFAULTS))
        except (ValueError,RuntimeError,OSError,KeyError,subprocess.SubprocessError):
            self.insert_available=False;self.mix.insert_rack_failed=True
        try:self.publish()
        except OSError:pass

    def request_insert(self,request):
        if not self.insert_available or type(request) is not dict or set(request)!={"target","mode","settings","enabled"}:
            raise ValueError("FX II owner unavailable or invalid request")
        target,mode=request["target"],request["mode"]
        if target not in self.rack.targets or mode not in INSERT_MODES or type(request["enabled"]) is not bool:
            raise ValueError("FX II target or mode unavailable")
        settings=normalize_insert(request["settings"])
        try:
            result=self.rack.apply(target,mode,settings,request["enabled"])
            self.insert_state=dict(result,error="")
            self.publish()
        except (ValueError,RuntimeError,OSError,KeyError,subprocess.SubprocessError):
            self.retire_insert();raise ValueError("FX II route unavailable")
        return self.status()

    def request_track(self,target,settings):
        if not self.insert_available or target not in self.rack.track_settings:
            raise ValueError("TRACK PROCESSING UNAVAILABLE")
        settings=normalize_track(settings)
        try:
            self.rack.apply_track(target,settings)
            self.track_error=""
            self.publish()
        except (ValueError,RuntimeError,OSError,KeyError,subprocess.SubprocessError):
            self.retire_insert();raise ValueError("Track processor unavailable")
        return self.status()

    def request(self,raw):
        data=json.loads(raw)
        if type(data) is not dict or data.get("epoch")!=self.mix.epoch:
            raise ValueError("FX1 owner changed")
        op=data.get("op");base={"epoch","op"}
        if op=="status" and set(data)==base:return self.status()
        if op=="insert" and set(data)==base|{"value"}:return self.request_insert(data["value"])
        if op=="track" and set(data)==base|{"value","track"}:return self.request_track(data["track"],data["value"])
        if op=="enabled" and set(data)==base|{"value"} and type(data["value"]) is bool:self.enabled=data["value"]
        elif op=="preset" and set(data)==base|{"value"} and isinstance(data["value"],str) and data["value"] in ROOMS:self.preset=data["value"]
        elif op=="send" and set(data)==base|{"track","value"} and isinstance(data["track"],str) and data["track"] in self.sends:self.sends[data["track"]]=normalized(data["value"])
        elif op=="return" and set(data)==base|{"value"}:self.return_level=normalized(data["value"])
        else:raise ValueError("invalid FX1 request")
        self.error=""
        try:self.reconcile();self.publish()
        except (ValueError,OSError):
            self.release_effect();self.enabled=False;self.error="FX1 route unavailable"
            try:self.publish()
            except OSError:pass
            raise ValueError(self.error)
        return self.status()

    def tick(self,snapshot=None):
        if self.insert_available and not self.rack.ready(snapshot):self.retire_insert()
        if self.effect is not None and not self.verify_effect(snapshot):
            self.release_effect();self.enabled=False;self.error="FX1 route lost"
            try:self.publish()
            except OSError:pass
        try:
            if self.client is None:
                try:client,_=self.listener.accept()
                except BlockingIOError:return
                _,uid,_=struct.unpack("3i",client.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,struct.calcsize("3i")))
                if uid!=os.getuid():client.close();return
                self.client=client;client.setblocking(False);self.deadline=time.monotonic()+1
            try:packet=self.client.recv(2049)
            except BlockingIOError:
                if time.monotonic()>self.deadline:self.close_client()
                return
            if not packet:self.close_client();return
            try:
                if len(packet)>2048:raise ValueError("oversized FX1 request")
                reply=self.request(packet)
            except (ValueError,TypeError,KeyError,OverflowError):reply=self.status(False)
            self.client.send(json.dumps(reply,separators=(',',':')).encode())
            self.close_client()
        except (OSError,ValueError,TypeError):self.close_client()
