"""Actual Optical controller with private MPD FIFO and exact synthetic WAVs."""
import json,os,pathlib,socket,subprocess,sys,time,wave
from headless_mpd import MpdBackend
from dedicated_hifi_owner import OwnedLocalController
from optical_take_lease import OpticalTakeLease
from media_controller_server import HiFiServer,default_socket,prepare_directory
from hifi_owner_identity import birth_ticks
from hifi_record_take import take_identity
root=pathlib.Path(sys.argv[1])
catalog=root/"catalog";catalog.mkdir()
takes=root/"hi-fi-takes";takes.mkdir(mode=0o700)
runtime=root/"mpd-private";runtime.mkdir(mode=0o700)
rows=[]
for suffix in ("abcdef12","aabbccdd"):
    source=takes/f"Hi-Fi Take 2026-12-21 010203 {suffix}.wav"
    with wave.open(str(source),"wb") as out:
        out.setparams((2,2,48000,0,"NONE","not compressed"))
        out.writeframes(bytes(30*48000*4))
    source.chmod(0o600)
    rows.append({"ref":source.as_uri(),"identity":take_identity(source.stat())})
(root/"rows").write_text(json.dumps(rows))
sock=root/"mpd.sock";fifo=root/"pcm";os.mkfifo(fifo)
reader=os.open(fifo,os.O_RDONLY|os.O_NONBLOCK)
conf=root/"mpd.conf"
conf.write_text(f'music_directory "{catalog}"\ndb_file "{root}/db"\nbind_to_address "{sock}"\naudio_output {{\n type "fifo"\n name "Private Optical"\n path "{fifo}"\n format "48000:16:2"\n}}\n')
class PrivateMpd(MpdBackend):
    def connect(self):
        s=socket.socket(socket.AF_UNIX);s.connect(str(sock));return s
p=subprocess.Popen(["/usr/bin/mpd","--no-daemon",str(conf)])
try:
    for _ in range(100):
        if sock.is_socket():break
        time.sleep(.03)
    else:raise RuntimeError("private MPD unavailable")
    backend=PrivateMpd()
    lease=OpticalTakeLease(backend,takes,runtime)
    controller=OwnedLocalController(backend=backend,dedicated_gain=None,optical_take=lease)
    dest=default_socket().with_name("owned-optical.sock");prepare_directory(dest)
    with HiFiServer(str(dest),controller) as service:
        os.chmod(dest,0o600);service.timeout=.08
        (root/"peer").write_text(f"{os.getpid()}:{birth_ticks(os.getpid())}")
        while not (root/"stop").exists():
            service.handle_request();controller.tick_optical_take()
            try:os.read(reader,65536)
            except BlockingIOError:pass
        assert lease.ticket[1]==rows[0]["ref"] and backend.observe()["state"]=="pause"
        assert len(backend.queue())==1
        print("PX9_TAKE_CUE_OWNER_NATIVE_PASS",flush=True)
finally:
    p.terminate();p.wait(timeout=5);os.close(reader)
