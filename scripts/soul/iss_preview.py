#!/usr/bin/env python3
"""Optional ISS (NORAD 25544) sky-guide estimate. No observer data leaves this process.

GP source and policy: https://celestrak.org/NORAD/documentation/gp-data-formats.php
https://celestrak.org/usage-policy.php (CSV, one query per >=2 hours, stop on error).
SGP4: https://github.com/brandon-rhodes/python-sgp4 (MIT, WGS72).
TEME-to-PEF: Vallado et al., AIAA 2006-6753 Rev2, appendix C.
Projection matches AstroTerm 1.0.6 96x48 stereographic north chart.
"""
import csv
import datetime as dt
import fcntl
import gzip
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import signal
import ssl
import sys
import tempfile
import urllib.error
import urllib.request

SOURCE="https://celestrak.org/NORAD/elements/gp.php?CATNR=25544&FORMAT=CSV"
NORAD=25544
MAX_BYTES=16384
MIN_FETCH=dt.timedelta(hours=2)
MAX_EPOCH_AGE=dt.timedelta(hours=48)
UTC=dt.timezone.utc
FIELDS={"OBJECT_NAME","OBJECT_ID","EPOCH","MEAN_MOTION","ECCENTRICITY","INCLINATION","RA_OF_ASC_NODE","ARG_OF_PERICENTER","MEAN_ANOMALY","EPHEMERIS_TYPE","CLASSIFICATION_TYPE","NORAD_CAT_ID","ELEMENT_SET_NO","REV_AT_EPOCH","BSTAR","MEAN_MOTION_DOT","MEAN_MOTION_DDOT"}
REFERENCE={"CENTER_NAME":"EARTH","REF_FRAME":"TEME","TIME_SYSTEM":"UTC","MEAN_ELEMENT_THEORY":"SGP4"}

class Refused(ValueError):pass

def parse_utc(value):
    if not isinstance(value,str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z?",value):raise Refused("INVALID_UTC")
    try:return dt.datetime.fromisoformat(value.removesuffix("Z")).replace(tzinfo=UTC)
    except ValueError:raise Refused("INVALID_UTC") from None

def iso(value):return value.astimezone(UTC).isoformat(timespec="seconds").replace("+00:00","Z")
def now_utc():return dt.datetime.now(UTC)

def validate_row(row):
    if not isinstance(row,dict) or not FIELDS<=set(row)<=FIELDS|set(REFERENCE) or any(not isinstance(v,str) or len(v)>128 for v in row.values()):raise Refused("INVALID_ISS_GP_FIELDS")
    if any(k in row and row[k]!=v for k,v in REFERENCE.items()):raise Refused("UNSUPPORTED_ISS_REFERENCE_FRAME")
    if row["NORAD_CAT_ID"]!="25544" or row["OBJECT_ID"]!="1998-067A" or row["EPHEMERIS_TYPE"]!="0" or row["CLASSIFICATION_TYPE"]!="U":raise Refused("WRONG_ISS_GP_IDENTITY")
    parse_utc(row["EPOCH"])
    ranges={"MEAN_MOTION":(14,17),"ECCENTRICITY":(0,.1),"INCLINATION":(45,60),"RA_OF_ASC_NODE":(0,360),"ARG_OF_PERICENTER":(0,360),"MEAN_ANOMALY":(0,360),"BSTAR":(-.1,.1),"MEAN_MOTION_DOT":(-1,1),"MEAN_MOTION_DDOT":(-1,1)}
    try:
        for key,(lo,hi) in ranges.items():
            val=float(row[key])
            if not math.isfinite(val) or not lo<=val<=hi:raise Refused("INVALID_ISS_GP_VALUE")
        for key in ("ELEMENT_SET_NO","REV_AT_EPOCH"):
            if not re.fullmatch(r"[0-9]{1,9}",row[key]):raise Refused("INVALID_ISS_GP_VALUE")
    except (ValueError,OverflowError) as exc:
        if isinstance(exc,Refused):raise
        raise Refused("INVALID_ISS_GP_VALUE") from None
    out={k:row[k] for k in sorted(FIELDS)}
    out["EPOCH"]=parse_utc(row["EPOCH"]).replace(tzinfo=None).isoformat(timespec="microseconds")
    return out

def parse_csv(data):
    if not isinstance(data,bytes) or len(data)>MAX_BYTES:raise Refused("ISS_GP_SIZE_LIMIT")
    try:
        reader=csv.DictReader(io.StringIO(data.decode("utf-8-sig",errors="strict"),newline=""))
        if not reader.fieldnames or len(set(reader.fieldnames))!=len(reader.fieldnames):raise Refused("INVALID_ISS_GP_FIELDS")
        rows=list(reader)
        if len(rows)!=1:raise Refused("EXPECTED_ONE_ISS_GP_RECORD")
        return validate_row(rows[0])
    except (UnicodeError,csv.Error):raise Refused("INVALID_ISS_GP_CSV") from None

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):return None

def fetch_public_gp():
    # Only static NORAD URL and generic headers are sent. No observer, date,
    # canvas ID, credentials or cookies are passed into this function.
    req=urllib.request.Request(SOURCE,headers={"Accept":"text/csv","Accept-Encoding":"gzip","User-Agent":"Post-Apollo-Soul-ISS/1"})
    opener=urllib.request.build_opener(NoRedirect(),urllib.request.HTTPSHandler(context=ssl.create_default_context()))
    try:
        with opener.open(req,timeout=8) as response:
            if response.status!=200:raise Refused("ISS_SOURCE_HTTP_"+str(response.status))
            data=response.read(MAX_BYTES+1)
            if len(data)>MAX_BYTES:raise Refused("ISS_GP_SIZE_LIMIT")
            encoding=response.headers.get("Content-Encoding","").lower()
            if encoding=="gzip":
                with gzip.GzipFile(fileobj=io.BytesIO(data)) as g:data=g.read(MAX_BYTES+1)
            elif encoding not in ("","identity"):raise Refused("ISS_GP_ENCODING_UNSUPPORTED")
            return parse_csv(data)
    except urllib.error.HTTPError as exc:raise Refused("ISS_SOURCE_HTTP_"+str(exc.code)) from None
    except (urllib.error.URLError,OSError,TimeoutError,EOFError):raise Refused("ISS_SOURCE_OFFLINE") from None

def cache_directory():
    base=os.environ.get("XDG_CACHE_HOME","")
    if not base or not os.path.isabs(base):base=str(Path.home()/".cache")
    return Path(base)/"post-apollo"/"soul"/"iss"

def read_cache(path):
    try:
        fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
        with os.fdopen(fd,"rb") as file:raw=file.read(MAX_BYTES+1)
        if len(raw)>MAX_BYTES:raise Refused("ISS_CACHE_INVALID")
        value=json.loads(raw)
        if not isinstance(value,dict) or not set(value)<= {"attempted","fetched","row","blocked"}:raise Refused("ISS_CACHE_INVALID")
        for key in ("attempted","fetched"):
            if key in value:parse_utc(value[key])
        if "row" in value:
            if "fetched" not in value:raise Refused("ISS_CACHE_INVALID")
            value["row"]=validate_row(value["row"])
        if "blocked" in value and (not isinstance(value["blocked"],str) or not re.fullmatch(r"[A-Z0-9_]{1,80}",value["blocked"])):raise Refused("ISS_CACHE_INVALID")
        return value
    except FileNotFoundError:return {}
    except (OSError,ValueError,TypeError,UnicodeError):raise Refused("ISS_CACHE_INVALID") from None

def write_cache(path,state):
    data=json.dumps(state,separators=(",",":"),sort_keys=True).encode()
    if len(data)>MAX_BYTES:raise Refused("ISS_CACHE_INVALID")
    temp=None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent,prefix="iss-",delete=False) as file:
            temp=Path(file.name);file.write(data);file.flush();os.fsync(file.fileno())
        os.replace(temp,path);temp=None
    finally:
        if temp is not None:temp.unlink(missing_ok=True)

def select_gp(path,requested,now,refresh=False,fetch=fetch_public_gp):
    # Cross-reader/process lease. Persist attempt before HTTPS, so closing
    # the view mid-request cannot bypass the provider's rate limit.
    path.mkdir(parents=True,exist_ok=True,mode=0o700)
    fd=os.open(path/"lease",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
    try:
        fcntl.flock(fd,fcntl.LOCK_EX)
        cache=path/"gp.json";state=read_cache(cache)
        def suitable(row):return row is not None and abs(requested-parse_utc(row["EPOCH"]))<=MAX_EPOCH_AGE
        recent=state.get("attempted") and now-parse_utc(state["attempted"])<MIN_FETCH
        historical=abs(requested-now)>MAX_EPOCH_AGE
        row=state.get("row")
        # A fixed historic epoch outside the public current GP window never
        # causes a speculative fetch. A cached matching record is usable.
        if historical:
            if suitable(row):return row,state["fetched"],"cached-fixed",state.get("blocked","")
            raise Refused("ISS_HISTORICAL_ELEMENTS_UNAVAILABLE")
        if state.get("blocked") and not refresh:
            if suitable(row):return row,state["fetched"],"cached-offline",state["blocked"]
            raise Refused(state["blocked"])
        if recent:
            if suitable(row):return row,state["fetched"],"cached",state.get("blocked","")
            raise Refused(state.get("blocked") or "ISS_GP_STALE_OR_FETCH_COOLDOWN")
        state["attempted"]=iso(now);state.pop("blocked",None);write_cache(cache,state)
        try:
            # A hard wall deadline for DNS/connect and trickling bodies, in
            # addition to socket timeout. This helper is a short-lived process.
            def timeout(_sig,_frame):raise Refused("ISS_SOURCE_TIMEOUT")
            prior=signal.signal(signal.SIGALRM,timeout);signal.alarm(12)
            try:row=validate_row(fetch())
            finally:signal.alarm(0);signal.signal(signal.SIGALRM,prior)
            state.update(row=row,fetched=iso(now));write_cache(cache,state)
        except (OSError,Refused) as exc:
            state["blocked"]=str(exc) if isinstance(exc,Refused) else "ISS_SOURCE_OFFLINE"
            write_cache(cache,state)
            if suitable(state.get("row")):return state["row"],state["fetched"],"cached-offline",state["blocked"]
            raise Refused(state["blocked"]) from None
        if not suitable(row):raise Refused("ISS_GP_STALE")
        return row,state["fetched"],"fresh",""
    finally:
        os.close(fd)

def dependency():
    try:
        from sgp4.api import Satrec,jday
        from sgp4 import omm
        from sgp4.propagation import gstime
    except ImportError:raise Refused("SGP4_NOT_INSTALLED") from None
    return Satrec,jday,omm,gstime

def topocentric(position,gmst,lat,lon):
    # TEME -> pseudo-Earth-fixed, UTC approximates UT1; polar motion and
    # atmospheric refraction omitted. WGS84 geodetic, sea-level observer.
    x,y,z=position;c,s=math.cos(gmst),math.sin(gmst)
    rx=c*x+s*y;ry=-s*x+c*y;rz=z
    phi,lam=math.radians(lat),math.radians(lon)
    sp,cp=math.sin(phi),math.cos(phi);sl,cl=math.sin(lam),math.cos(lam)
    a=6378.137;f=1/298.257223563;e2=f*(2-f);n=a/math.sqrt(1-e2*sp*sp)
    dx=rx-n*cp*cl;dy=ry-n*cp*sl;dz=rz-n*(1-e2)*sp
    east=-sl*dx+cl*dy;north=-sp*cl*dx-sp*sl*dy+cp*dz;up=cp*cl*dx+cp*sl*dy+sp*dz
    distance=math.sqrt(east*east+north*north+up*up)
    if not math.isfinite(distance) or distance<=0:raise Refused("ISS_PROPAGATION_INVALID")
    return math.degrees(math.atan2(east,north))%360,math.degrees(math.atan2(up,math.hypot(east,north))),distance

def project(azimuth,altitude):
    if altitude<0:return None
    # AstroTerm v1.0.6: radius tan(zenith distance/2), theta=pi/2+azimuth;
    # full 96x48 at -r 2, North top, East left. Use exact cell centres.
    r=math.tan(math.radians(90-altitude)/2);theta=math.radians(90+azimuth)
    col=math.floor((1+r*math.cos(theta))*95/2+.5)
    row=math.floor((1-r*math.sin(theta))*47/2+.5)
    if not 0<=col<96 or not 0<=row<48:return None
    return [round((col+.5)/96,5),round((row+.5)/48,5)]

def estimate(row,requested,lat,lon,lib=None):
    row=validate_row(row)
    if abs(requested-parse_utc(row["EPOCH"]))>MAX_EPOCH_AGE:raise Refused("ISS_GP_STALE")
    Satrec,jday,omm,gstime=lib or dependency()
    sat=Satrec()
    try:
        omm.initialize(sat,row)
        jd,frac=jday(requested.year,requested.month,requested.day,requested.hour,requested.minute,requested.second+requested.microsecond/1e6)
        error,position,_velocity=sat.sgp4(jd,frac)
        if error or sat.satnum!=NORAD:raise Refused("ISS_PROPAGATION_ERROR")
        az,alt,distance=topocentric(position,gstime(jd+frac),lat,lon)
    except (ValueError,TypeError,OverflowError,ZeroDivisionError) as exc:
        if isinstance(exc,Refused):raise
        raise Refused("ISS_PROPAGATION_ERROR") from None
    return {"kind":"iss","norad":NORAD,"source":SOURCE,"model":"SGP4 WGS72 / TEME-GMST / WGS84 sea level","epoch":row["EPOCH"],"utc":iso(requested),"elementsSha256":hashlib.sha256(json.dumps(row,sort_keys=True,separators=(",",":")).encode()).hexdigest(),"azimuth":round(az,6)%360,"altitude":round(alt,6),"aboveHorizon":alt>=0,"rangeKm":round(distance,3),"point":project(az,alt)}

def request(req,cache=None,now=None,fetch=fetch_public_gp):
    if not isinstance(req,dict) or set(req)!={"lat","lon","utc","refresh"} or type(req["refresh"]) is not bool:raise Refused("INVALID_ISS_REQUEST")
    lat,lon=req["lat"],req["lon"]
    if type(lat) not in (int,float) or type(lon) not in (int,float) or not math.isfinite(lat) or not math.isfinite(lon) or not -90<=lat<=90 or not -180<=lon<=180:raise Refused("INVALID_OBSERVER")
    requested=parse_utc(req["utc"]);lib=dependency() # no network if SGP4 absent
    row,fetched,status,warning=select_gp(cache or cache_directory(),requested,now or now_utc(),req["refresh"],fetch)
    receipt=estimate(row,requested,lat,lon,lib)
    return dict(receipt,ok=True,fetchedUtc=fetched,cacheStatus=status,warning=warning)

def main():
    try:
        line=sys.stdin.buffer.readline(1025)
        if len(line)>1024:raise Refused("INVALID_ISS_REQUEST")
        out=request(json.loads(line))
    except Refused as exc:out={"ok":False,"reason":str(exc)}
    except (ValueError,OSError,TypeError,KeyError,OverflowError):out={"ok":False,"reason":"ISS_UNAVAILABLE"}
    print(json.dumps(out,separators=(",",":")))

if __name__=="__main__":main()
