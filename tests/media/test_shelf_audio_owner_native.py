"""Actual stopped Optical seat of exact local selected media, private silent PCM FIFO only."""
from pathlib import Path
import os, select, socket, subprocess, sys, time, wave
from headless_mpd import MpdBackend, MediaBackendError
from dedicated_hifi_owner import OwnedLocalController
from optical_take_lease import OpticalTakeLease
from credenza_media_source import fingerprint, inspect_audio

root=Path(sys.argv[1]); catalog=root/'catalog'; catalog.mkdir(); shelf=root/'selected'; shelf.mkdir()
run=root/'run'; run.mkdir(mode=0o700)
source=shelf/'Silent.wav'
with wave.open(str(source),'wb') as wav:
    wav.setparams((2,2,48000,0,'NONE','not compressed'))
    wav.writeframes(bytes(48000*4))
for ext,codec in [('mp3','libmp3lame'),('flac','flac'),('ogg','libvorbis'),('oga','libvorbis')]:
    subprocess.run(['/usr/bin/ffmpeg','-nostdin','-v','error','-i',str(source),'-c:a',codec,str(shelf/('Silent.'+ext))],check=True)
sock=root/'mpd.sock'; fifo=root/'silent-pcm'; os.mkfifo(fifo); reader=os.open(fifo,os.O_RDONLY|os.O_NONBLOCK)
conf=root/'mpd.conf'; conf.write_text(f'music_directory "{catalog}"\ndb_file "{root}/db"\nbind_to_address "{sock}"\naudio_output {{\n type "fifo"\n name "Private silent sink"\n path "{fifo}"\n format "48000:16:2"\n}}\n')
class PrivateMpd(MpdBackend):
    def connect(self):
        s=socket.socket(socket.AF_UNIX); s.connect(str(sock)); return s

def refused(call):
    try: call()
    except (MediaBackendError, OSError, ValueError, subprocess.SubprocessError): return
    raise AssertionError('invalid receipt or unsupported media admitted')

p=subprocess.Popen(['/usr/bin/mpd','--no-daemon',str(conf)],stdout=subprocess.DEVNULL)
try:
    for _ in range(100):
        if sock.is_socket(): break
        time.sleep(.03)
    backend=PrivateMpd(); lease=OpticalTakeLease(backend,root/'absent-recorder',run)
    owner=OwnedLocalController(backend,None,optical_take=lease)
    for ext in ['mp3','flac','wav','ogg','oga']:
        path=shelf/('Silent.'+ext); st=path.stat(); original=path.read_bytes()
        expected=(st.st_dev,st.st_ino,st.st_size,st.st_mtime_ns)
        proof=inspect_audio(str(path),str(shelf),expected)
        format_name='ogg' if ext=='oga' else ext
        assert proof['format']==format_name and proof['identity']==fingerprint(st)
        request={'action':'seat-shelf-audio','path':str(path),'folder':str(shelf),'identity':proof['identity']}
        if ext!='mp3': refused(lambda: owner.exchange_optical_take({**request,'action':'seat-shelf-mp3'}))
        ready=owner.exchange_optical_take(request); ticket=ready['ticket']
        assert ready['state']=='stop' and ticket[1:]==[path.as_uri(),proof['identity']]
        assert lease.alias.suffix=='.'+format_name and lease.alias.read_bytes()==original
        try: assert os.read(reader,65536)==b''
        except BlockingIOError: pass
        refused(lambda: owner.exchange_optical_take(request))
        refused(lambda: owner.exchange_optical_take({'action':'play','ticket':['wrong']}))
        owner.exchange_optical_take({'action':'play','ticket':ticket})
        seen=b''; deadline=time.monotonic()+6
        while time.monotonic()<deadline:
            select.select([reader],[],[],.04)
            try: seen+=os.read(reader,65536)
            except BlockingIOError: pass
            state=backend.observe()
            if state['state']=='stop' and seen: break
        assert seen and max(seen)==0, (ext,len(seen),state)
        owner.exchange_optical_take({'action':'eject','ticket':ticket})
        assert backend.queue()==[] and path.read_bytes()==original and not list(run.iterdir())
        print('SHELF_PRIVATE_AUDIO_PASS',ext,len(seen),flush=True)
    wrong=shelf/'wrong.flac'; wrong.write_bytes(source.read_bytes())
    refused(lambda: inspect_audio(str(wrong),str(shelf),fingerprint(wrong.stat())))
    alias=shelf/'alias.wav'; alias.symlink_to(source)
    refused(lambda: inspect_audio(str(alias),str(shelf),fingerprint(source.stat())))
    refused(lambda: inspect_audio(str(source),str(catalog),fingerprint(source.stat())))
    empty=shelf/'empty.wav'
    with wave.open(str(empty),'wb') as wav: wav.setparams((2,2,48000,0,'NONE','not compressed'))
    refused(lambda: inspect_audio(str(empty),str(shelf),fingerprint(empty.stat())))
    request={'action':'seat-shelf-audio','path':str(source),'folder':str(shelf),'identity':fingerprint(source.stat())}
    owner.exchange_optical_take(request); source.rename(shelf/'replacement.wav')
    assert lease.expire_if_changed() and backend.queue()==[]
    refused(lambda: owner.exchange_optical_take(request))
    print('SHELF_AUDIO_OWNER_PASS exact identity, refusal, stopped cue and actual private silent PCM')
finally:
    p.terminate();p.wait();os.close(reader)
