import math, os, pathlib, select, socket, struct, subprocess, sys, time, wave
from headless_mpd import MpdBackend, MediaBackendError
from optical_take_lease import OpticalTakeLease
from dedicated_hifi_owner import OwnedLocalController
from hifi_record_take import take_identity

root=pathlib.Path(sys.argv[1]); catalog=root/'catalog'; catalog.mkdir()
takes=root/'hi-fi-takes'; takes.mkdir(mode=0o700)
run=root/'run'; run.mkdir(mode=0o700)
song=takes/'Hi-Fi Take 2026-12-21 010203 abcdef12.wav'
other=catalog/'Bystander.wav'
for i, path in enumerate((song,other)):
    with wave.open(str(path),'wb') as out:
        out.setparams((2,2,48000,0,'NONE','not compressed'))
        out.writeframes(b''.join(struct.pack('<hh',int((2000+i*16000)*math.sin(n*.07)),int(500*math.cos(n*.09))) for n in range(14000)))
    os.chmod(path,0o600)
sock=root/'mpd.sock'; fifo=root/'optical-pcm'
os.mkfifo(fifo)
reader=os.open(fifo,os.O_RDONLY|os.O_NONBLOCK)
conf=root/'mpd.conf'
conf.write_text(f'music_directory "{catalog}"\ndb_file "{root}/db"\nbind_to_address "{sock}"\naudio_output {{\n type "fifo"\n name "Private Optical Stereo Sink"\n path "{fifo}"\n format "48000:16:2"\n}}\n')
class PrivateMpd(MpdBackend):
    def connect(self):
        s=socket.socket(socket.AF_UNIX); s.connect(str(sock)); return s

p=subprocess.Popen(['/usr/bin/mpd','--no-daemon',str(conf)],stdout=subprocess.DEVNULL)
try:
    for _ in range(80):
        if sock.is_socket(): break
        time.sleep(.04)
    backend=PrivateMpd()
    lease=OpticalTakeLease(backend,takes,run)
    owner=OwnedLocalController(backend=backend,dedicated_gain=None,optical_take=lease)
    fresh=owner.dispatch("snapshot")
    assert fresh["session"]["state"]=="unloaded" and fresh["opticalTakeReady"] is True
    try: lease.seat(song.as_uri(),"0:0:0:0:0")
    except ValueError: pass
    else: raise AssertionError('stale identity admitted')
    assert backend.queue()==[]
    backend.command("update")
    for _ in range(100):
        if backend.command("find", "file", other.name):
            break
        time.sleep(.03)
    else:
        raise AssertionError("temporary catalog did not index")
    library_id=backend.add(other.name)
    assert owner.dispatch("snapshot")["opticalTakeReady"] is False
    try: lease.seat(song.as_uri(),take_identity(song.stat()))
    except ValueError: pass
    else: raise AssertionError("existing Optical queue was taken over")
    assert backend.queue()[0]["queueId"]==library_id
    backend.remove(library_id)
    ticket=lease.seat(song.as_uri(),take_identity(song.stat()))
    assert owner.dispatch("snapshot")["opticalTakeReady"] is False
    assert backend.observe()["state"]=="stop"
    try: assert os.read(reader,65536)==b''
    except BlockingIOError: pass
    lease.play(ticket)
    seen=b''
    deadline=time.monotonic()+5
    while time.monotonic()<deadline:
        select.select([reader],[],[],.04)
        try: seen+=os.read(reader,65536)
        except BlockingIOError: pass
        state=backend.observe()
        assert state['state']!='play' or str(state['current']['queueId'])==ticket[0]
        if state["state"] in ("stop","pause") and seen: break
    assert state["state"] in ("stop","pause") and len(seen)>200,(state,len(seen))
    assert not state["current"] or str(state["current"]["queueId"])==ticket[0]
    pcm=list(struct.iter_unpack('<hh',seen[:len(seen)//4*4]))
    left,right=(max(abs(p[n]) for p in pcm) for n in (0,1))
    assert 1900<=left<=2001 and 480<=right<=501,(left,right)
    lease.eject()
    assert owner.dispatch("snapshot")["opticalTakeReady"] is True
    assert backend.queue()==[]
    assert song.exists() and list(run.iterdir())==[]
    ticket=lease.seat(song.as_uri(),take_identity(song.stat()))
    song.rename(root/'replaced.wav')
    assert lease.expire_if_changed() and backend.queue()==[]
    # The PX-9 physical jog verbs travel through the exact private-disc
    # exchange. This white-noise-free silent take gives room for both jogs.
    jog=takes/'Hi-Fi Take 2026-12-21 010203 aabbccdd.wav'
    with wave.open(str(jog),'wb') as out:
        out.setparams((2,2,48000,0,'NONE','not compressed'))
        out.writeframes(bytes(16*48000*4))
    os.chmod(jog,0o600)
    ready=owner.exchange_optical_take({"action":"seat","uri":jog.as_uri(),"identity":take_identity(jog.stat())})
    jog_ticket=ready["ticket"]
    def command(action, exact=jog_ticket):
        return owner.exchange_optical_take({"action":action,"ticket":exact})
    def refused(action, exact=jog_ticket):
        try: command(action,exact)
        except MediaBackendError: pass
        else: raise AssertionError("wrong transport admitted: " + action)
    refused("forward5") # seated but stopped is not seekable
    command("play"); command("pause")
    assert backend.observe()["state"]=="pause"
    before=float(backend.observe()["elapsed"])
    refused("forward5",["wrong"])
    assert abs(float(backend.observe()["elapsed"])-before)<.2
    command("forward5")
    after=float(backend.observe()["elapsed"])
    assert abs(after-before-5)<.3,(before,after)
    command("rewind5")
    assert abs(float(backend.observe()["elapsed"])-before)<.3
    assert backend.observe()["state"]=="pause" and lease._is_current(backend.observe())
    command("stop"); refused("rewind5"); command("eject")
    assert backend.queue()==[] and jog.exists()
    print("PX9_PRIVATE_JOG_PASS",before,after,"paused exact disc, wrong and stopped receipts refused")
    from credenza_media_source import fingerprint
    source=root/'Selected.wav'
    with wave.open(str(source),'wb') as out:
        out.setparams((2,2,48000,0,'NONE','not compressed'))
        out.writeframes(bytes(2*48000*4))
    original=source.read_bytes();identity=fingerprint(source.stat())
    instance=owner.exchange_optical_take({"action":"reserve-cdr"})["instance"]
    write={"action":"write-cdr","instance":instance,"path":str(source),"folder":str(root),"identity":identity}
    for bad in (dict(write,instance="wrong"),dict(write,identity="0:0:0:0:0")):
        try: owner.exchange_optical_take(bad)
        except MediaBackendError: pass
        else: raise AssertionError("wrong blank or source admitted")
    written=owner.exchange_optical_take(write)["receipt"]
    assert backend.queue()==[] and source.read_bytes()==original
    try: owner.exchange_optical_take(write)
    except MediaBackendError: pass
    else: raise AssertionError("duplicate write allowed")
    assert owner.exchange_optical_take({"action":"written-cdr-status","instance":instance})["receipt"]==written
    assert written["kind"]=="px9-data-cdr-written" and written["file_identity"]!=identity
    ready=owner.exchange_optical_take({"action":"seat-written-cdr","receipt":written})
    assert ready["state"]=="stop" and len(backend.queue())==1
    command("eject",ready["ticket"])
    assert backend.queue()==[]
    ready=owner.exchange_optical_take({"action":"seat-written-cdr","receipt":written})
    assert ready["state"]=="stop"
    command("play",ready["ticket"])
    assert backend.observe()["state"]=="play"
    command("stop",ready["ticket"]);command("eject",ready["ticket"])
    assert backend.queue()==[] and source.read_bytes()==original
    print("PX9_DATA_CDR_WRITE_NATIVE_PASS",instance,"exact receipt, duplicate refusal, stopped cue, explicit play")

    # A parked indexed disc carries its real stopped cue. Reinsert is
    # read-only even when an unrelated bystander row is also present.
    library=OwnedLocalController(backend=backend,dedicated_gain=object(),music=catalog)
    bystander=backend.add(other.name)
    ref={"source":"local-mpd","kind":"track","id":other.name}
    expected=lambda: {"ownerEpoch":library.owner_epoch,"generation":library.generation}
    loaded=library.dispatch("load",{"opticalSeat":True,"ref":ref,"expectedController":expected()})["loaded"]
    before=backend.queue()
    target={"queueId":loaded["queueId"],"ref":ref}
    reseated=library.dispatch("load",{"opticalSeat":True,"ref":ref,
                                "expectedController":expected(),"expectedLoaded":target})
    assert reseated["reusedCue"] is True and reseated["loaded"]["queueId"]==target["queueId"]
    assert backend.queue()==before and backend.observe()["state"]=="stop"
    try:
        library.dispatch("load",{"opticalSeat":True,"ref":ref,"expectedController":expected(),
                                 "expectedLoaded":{"queueId":bystander,"ref":ref}})
    except MediaBackendError as exc:
        assert exc.code=="STALE_OPTICAL_CUE"
    else:
        raise AssertionError("unowned queue row was accepted as the parked disc")
    assert backend.queue()==before
    print('EXACT_OPTICAL_WAV_PASS',len(seen),left,right,'no autoplay/no advance/erase none/stale eject')
finally:
    p.terminate();p.wait()
    os.close(reader)
