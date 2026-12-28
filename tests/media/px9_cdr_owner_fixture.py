"""Private MPD FIFO and actual production controller socket for mounted witness."""
import os,pathlib,socket,subprocess,sys,time,wave
from headless_mpd import MpdBackend
from dedicated_hifi_owner import OwnedLocalController
from optical_take_lease import OpticalTakeLease
from media_controller_server import HiFiServer,default_socket,prepare_directory
from hifi_owner_identity import birth_ticks
root=pathlib.Path(sys.argv[1])
catalog=root/"catalog";catalog.mkdir()
takes=root/"hi-fi-takes";takes.mkdir(mode=0o700)
runtime=root/"mpd-private";runtime.mkdir(mode=0o700)
sock=root/"mpd.sock";fifo=root/"pcm"
os.mkfifo(fifo)
reader=os.open(fifo,os.O_RDONLY|os.O_NONBLOCK)
conf=root/"mpd.conf";conf.write_text(f'music_directory "{catalog}"\ndb_file "{root}/db"\nbind_to_address "{sock}"\naudio_output {{\n type "fifo"\n name "Private Optical"\n path "{fifo}"\n format "48000:16:2"\n}}\n')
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
        os.chmod(dest,0o600);service.timeout=.15
        (root/"peer").write_text(f"{os.getpid()}:{birth_ticks(os.getpid())}")
        while not (root/"stop").exists():
            service.handle_request();controller.tick_optical_take()
            try:os.read(reader,65536)
            except BlockingIOError:pass
        assert lease.media_kind=="written-cdr" and backend.observe()["state"]=="play"
        assert len(backend.queue())==1
        source=root/"Music"/"Silent.wav"
        written=list((root/"hi-fi-optical-discs").glob("*.data-cdr.wav"))
        assert len(written)==1 and written[0].read_bytes()==source.read_bytes()
        print("PX9_CDR_MOUNTED_OWNER_PASS",flush=True)
finally:
    p.terminate();p.wait(timeout=5);os.close(reader)
