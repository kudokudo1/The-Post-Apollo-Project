"""Exact private Optical MPD gain, independent second daemon, silent cue."""
import json, os, sys, subprocess, threading, time, wave
from contextlib import ExitStack
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/media"))
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/audio"))
import test_socket_defined_audio_patch as f
from dedicated_hifi_gain import DedicatedHifiGain,dedicated_config,CONFIG_NAME,SOCKET_NAME,OPTICAL_OUTPUT_NAME,OUTPUT_NAME
from dedicated_hifi_owner import OwnedLocalController,OwnedMpdBackend
from optical_take_lease import OpticalTakeLease
from hifi_record_take import take_identity
from headless_mpd import MediaBackendError
from media_controller_server import HiFiServer,default_socket,prepare_directory
from hifi_owner_identity import birth_ticks

def main():
    f.assert_private_graph()
    runtime=Path(os.environ['XDG_RUNTIME_DIR'])
    f.command('pw-cli','create-node','adapter','{ factory.name=support.null-audio-sink node.name=fixture-line media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }')
    f.eventually_endpoint('fixture-line')
    with ExitStack() as stack:
        def owner(name,output):
            root=runtime/name;root.mkdir(mode=0o700)
            (root/'music').mkdir();(root/'playlists').mkdir()
            config=root/CONFIG_NAME;config.write_text(dedicated_config(root,target='fixture-line',output_name=output));config.chmod(0o600)
            proc=f.start(stack,['/usr/bin/mpd','--no-daemon',str(config)],stdout=subprocess.DEVNULL)
            f.wait_for(lambda:(root/SOCKET_NAME).is_socket())
            gain=DedicatedHifiGain(root,proc,target='fixture-line',output_name=output)
            return root,gain,OwnedMpdBackend(gain)
        root,gain,backend=owner('optical',OPTICAL_OUTPUT_NAME)
        _,other,_=owner('other',OUTPUT_NAME)
        other.set_percent(62)
        commands={line.split(': ',1)[-1] for line in backend.command('commands')}
        assert 'setvol' in commands and not commands.intersection({'setrate','speed','settempo','setpitch','rate','playbackrate'}),commands
        source=runtime/'takes';source.mkdir(mode=0o700)
        take=source/'Hi-Fi Take 2026-12-21 010203 aabbccdd.wav'
        with wave.open(str(take),'wb') as w:
            w.setparams((2,2,48000,0,'NONE','not compressed'));w.writeframes(bytes(48000*4*4))
        take.chmod(0o600)
        lease=OpticalTakeLease(backend,source,root)
        ctrl=OwnedLocalController(backend,gain,optical_take=lease)
        read=ctrl.dispatch('hifi_gain_read'); token=read['epoch']
        assert ctrl.dispatch('hifi_gain_set',{'epoch':token,'percent':40})['percent']==40
        seat=ctrl.exchange_optical_take({'action':'seat','uri':take.as_uri(),'identity':take_identity(take.stat())})
        assert seat['state']=='stop' and lease.ticket
        assert ctrl.dispatch('hifi_gain_read')['percent']==40
        assert ctrl.dispatch('hifi_gain_set',{'epoch':token,'percent':27})['percent']==27
        assert gain.read()==27 and other.read()==62 and lease.ticket==tuple(seat['ticket']) and backend.observe()['state']=='stop'
        for args in ({'epoch':'0'*32,'percent':88},{'epoch':token,'percent':101},{'epoch':token,'percent':True}):
            try: ctrl.dispatch('hifi_gain_set',args)
            except MediaBackendError:pass
            else:raise AssertionError('invalid or stale gain admitted')
        assert gain.read()==27 and other.read()==62
        # Real production QML helper invokes the real CLI through the exact
        # peer-attested Unix server, not an injected gain value.
        fixture=runtime/'qml';fixture.mkdir()
        repo=Path(__file__).resolve().parents[2]
        for part in ('widgets','components','scripts','services','assets'):
            (fixture/part).symlink_to(repo/part)
        (fixture/'shell.qml').write_text((repo/'tests/fixtures/Px9LineOwnerNative.qml').read_text())
        dest=default_socket().with_name('owned-optical.sock');prepare_directory(dest)
        with HiFiServer(str(dest),ctrl) as service:
            thread=threading.Thread(target=service.serve_forever,daemon=True);thread.start()
            try:
                env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',
                         PA_PX9_PEER=f'{os.getpid()}:{birth_ticks(os.getpid())}')
                result=subprocess.run(['/usr/bin/qs','--no-color','-p',str(fixture/'shell.qml')],env=env,
                                      capture_output=True,text=True,timeout=18)
                print(result.stdout+result.stderr)
                assert result.returncode==0 and 'PX9_LINE_QML_PASS' in result.stdout+result.stderr
            finally:service.shutdown()
        assert gain.read()==33 and other.read()==62 and lease.ticket==tuple(seat['ticket'])
        ctrl.exchange_optical_take({'action':'eject','ticket':seat['ticket']})
        assert not lease.ticket and backend.queue()==[] and take.exists()
        print('PX9_LINE_NATIVE_PASS exact optical software gain, independent owner unchanged, silent private take preserved; no MPD varispeed command')
if __name__=='__main__':main()
