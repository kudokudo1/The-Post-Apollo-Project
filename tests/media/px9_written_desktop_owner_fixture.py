"""Actual private Optical writer/replay owner; two independent process lifetimes."""
import os,pathlib,socket,sys,subprocess,time
from headless_mpd import MpdBackend
from dedicated_hifi_owner import OwnedLocalController
from optical_take_lease import OpticalTakeLease
from media_controller_server import HiFiServer,default_socket,prepare_directory
from hifi_owner_identity import birth_ticks
root=pathlib.Path(sys.argv[1]);data=pathlib.Path(sys.argv[2]);stage=sys.argv[3]
assert data.is_relative_to(root/"data") and stage in ("save","resume")
takes=data/"hi-fi-takes";takes.mkdir(mode=0o700,exist_ok=True)
home=root/("mpd-"+stage);home.mkdir(mode=0o700)
catalog=home/"catalog";catalog.mkdir(mode=0o700)
runtime=home/"private";runtime.mkdir(mode=0o700)
sock=home/"mpd.sock";fifo=home/"pcm"
os.mkfifo(fifo);reader=os.open(fifo,os.O_RDONLY|os.O_NONBLOCK)
conf=home/"mpd.conf"
conf.write_text(f'music_directory "{catalog}"\ndb_file "{home}/db"\nbind_to_address "{sock}"\naudio_output {{\n type "fifo"\n name "Private Optical"\n path "{fifo}"\n format "48000:16:2"\n}}\n')
class PrivateMpd(MpdBackend):
    def connect(self):
        fd=socket.socket(socket.AF_UNIX);fd.connect(str(sock));return fd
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
    assert not dest.exists()
    with HiFiServer(str(dest),controller) as service:
        os.chmod(dest,0o600);service.timeout=.08
        assert not backend.queue() and backend.observe()["state"] in ("stop","unloaded")
        (root/"peer").write_text(f"{os.getpid()}:{birth_ticks(os.getpid())}")
        while not (root/("stop-"+stage)).exists():
            service.handle_request();controller.tick_optical_take()
            try:os.read(reader,65536)
            except BlockingIOError:pass
        written=list((data/"hi-fi-optical-discs").glob("*.data-cdr.wav"))
        source=root/"Music"/"Silent.wav"
        assert len(written)==1 and written[0].read_bytes()==source.read_bytes()
        if stage=="save":
            assert lease.ticket is None and not backend.queue()
            (root/"first-identity").write_text(str(written[0].stat().st_ino)+":"+written[0].name)
        else:
            assert (root/"first-identity").read_text()==str(written[0].stat().st_ino)+":"+written[0].name
            assert lease.media_kind=="written-cdr" and backend.observe()["state"]=="pause"
            assert len(backend.queue())==1
        print("PX9_WRITTEN_DESKTOP_OWNER_PASS",stage,flush=True)
    dest.unlink(missing_ok=True)
finally:
    p.terminate();p.wait(timeout=5);os.close(reader)
