#!/usr/bin/env python3
"""Run the actual available ATRAC encoder on synthetic PCM, never on PipeWire."""
import contextlib
import io
import json
import os
from pathlib import Path
import signal
import struct
import subprocess
import sys
import tempfile
import threading
import time
from unittest.mock import patch
from types import SimpleNamespace
from urllib.parse import unquote, urlsplit
import wave

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/audio"))
import hifi_record_take as take


def test(encoder, intent=b"stop\n", *, mode="opus", fault=None, channel_mode=None, receipt_sink=None):
    real_popen = subprocess.Popen
    timeline = []
    verified = []
    launched_encoder = threading.Event()
    recording_ready = threading.Event()
    original_emit = take.emit

    def witnessed_emit(**event):
        original_emit(**event)
        if event.get("state") == "recording":
            recording_ready.set()


    def popen(argv, **kwargs):
        timeline.append(argv[0])
        if argv[0] == "/usr/bin/pw-cat":
            return real_popen([sys.executable, "-c",
                               "import os,time\nwhile True: os.write(1,b'\\x00\\x20\\x00\\x10'*960);time.sleep(.02)"],
                              **kwargs)
        if argv[0] == encoder and ("libopus" in argv or "libvorbis" in argv or "flac" in argv or "libmp3lame" in argv or "aac" in argv or "pcm_s16be" in argv or "alac" in argv or "wmav2" in argv):
            if channel_mode is not None:
                # Witness the real private PCM staging input, before lossy coding.
                with wave.open(str(argv[argv.index("-i") + 1]), "rb") as raw:
                    assert (raw.getnchannels(), raw.getsampwidth(), raw.getframerate()) == (2, 2, 48000)
                    expected = (6144, 6144) if channel_mode == "mono" else (8192, 4096)
                    pcm = raw.readframes(min(200, raw.getnframes()))
                    assert pcm and all(pair == expected for pair in struct.iter_unpack("<hh", pcm))
            launched_encoder.set()
            if fault == "encoder-failed":
                return real_popen(["/usr/bin/false"], **kwargs)
            if fault == "cancel-encoding":
                return real_popen(["/usr/bin/sleep", "10"], **kwargs)
        return real_popen(argv, **kwargs)

    def linked(*_args, **_kwargs):
        verified.append(True)
        return fault != "route-lost" or len(verified) == 1

    def button(fd):
        recording_ready.wait(timeout=2)
        time.sleep(.14)
        os.write(fd, intent)
        if fault == "cancel-encoding" and launched_encoder.wait(timeout=4):
            os.kill(os.getpid(), signal.SIGTERM)
        os.close(fd)

    with tempfile.TemporaryDirectory() as directory:
        folder = Path(directory) / "takes"
        rfd, wfd = os.pipe()
        output = io.StringIO()
        signals = [signal.getsignal(s) for s in (signal.SIGINT, signal.SIGTERM)]
        sender = threading.Thread(target=button, args=(wfd,))
        try:
            with os.fdopen(rfd) as control, contextlib.redirect_stdout(output), (
                patch.object(sys, "stdin", control)
            ), patch.object(sys, "argv", ["test", "--directory", str(folder)]
                            + (["--record-patch", "fixture-port", "0123456789abcdef0123456789abcdef", "--channel-mode", channel_mode] if channel_mode else ["--serial", "11"])
                            + (["--format", mode] if mode else [])), (
                patch.object(take, "OPUS_ENCODER", "/nonexistent/ffmpeg" if fault == "missing-encoder" else encoder)
            ), patch.object(take, "nodes", return_value=[]), (
                patch.object(take, "exact_playback", return_value=7)
            ), patch.object(take, "resolve_output", return_value=SimpleNamespace(serial="11",node_id=7)), (
                patch.object(take, "record_link", side_effect=linked)
            ), patch.object(take, "linked", side_effect=linked), (
                patch.object(subprocess, "Popen", side_effect=popen)
            ), patch.object(take, "emit", side_effect=witnessed_emit):
                if fault != "missing-encoder":
                    sender.start()
                code = take.main()
                if fault == "missing-encoder":
                    os.close(wfd)
        finally:
            if sender.ident is not None:
                sender.join()
            for signum, handler in zip((signal.SIGINT, signal.SIGTERM), signals):
                signal.signal(signum, handler)
        event = [json.loads(row) for row in output.getvalue().splitlines()][-1]
        if fault == "missing-encoder":
            assert not timeline and not folder.exists()
            assert event["reason"] == mode.upper() + " ENCODER NOT AVAILABLE"
            return code, event["state"]
        assert timeline.count("/usr/bin/pw-cat") == 1
        assert not list(folder.glob(".take-*")), "Temporary files leaked"
        if event["state"] != "saved":
            assert not list(folder.iterdir()), "Failed capture published a file"
            return code, event["state"]
        file = Path(unquote(urlsplit(event["take"]).path))
        assert list(folder.iterdir()) == [file] and file.stat().st_mode & 0o077 == 0
        if mode == "opus":
            assert file.suffix == ".opus" and event["codec"] == "opus" and event["format"] == "ogg"
            assert event["path"] == str(file)
            assert event["identity"] == take.take_identity(file.stat())
            assert timeline.count(encoder) == 3 and len(verified) >= 2
            probe = json.loads(subprocess.check_output(
                ["/usr/bin/ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", str(file)]))
            [audio] = probe["streams"]
            assert (probe["format"]["format_name"], audio["codec_name"], audio["sample_rate"], audio["channels"]) == (
                "ogg", "opus", "48000", 2)
            assert abs(float(probe["format"]["duration"]) - event["seconds"]) < .10
            decoded = subprocess.check_output(["/usr/bin/ffmpeg", "-v", "error", "-i", str(file),
                                               "-c:a", "pcm_s16le", "-f", "s16le", "-"])
            assert abs(len(decoded) / (48000 * 4) - event["seconds"]) < .10
            assert max(abs(s[0]) for s in struct.iter_unpack("<h", decoded)) > 100
            assert take.recent_takes(folder) == ([], {})
        elif mode == "vorbis":
            assert file.suffix == ".ogg" and event["codec"] == "vorbis" and event["format"] == "ogg"
            assert event["path"] == str(file) and event["identity"] == take.take_identity(file.stat())
            assert len(verified) >= 2 and take.recent_takes(folder) == ([], {})
            probe = json.loads(subprocess.check_output(["/usr/bin/ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", str(file)]))
            [audio] = probe["streams"]
            assert (probe["format"]["format_name"],audio["codec_name"],audio["sample_rate"],audio["channels"]) == ("ogg","vorbis","48000",2)
            assert abs(float(probe["format"]["duration"])-event["seconds"]) < .15
            lease = str(ROOT / "scripts/audio/hifi_voice_replay_lease.py")
            command = [sys.executable,"-B",lease,str(folder),str(file),event["identity"]]
            assert subprocess.run(command,input=b"",capture_output=True).returncode == 1 # not Opus
            reply=subprocess.run(command+["vorbis"],input=b"",capture_output=True,check=True)
            assert json.loads(reply.stdout)["kind"]=="px7-ogg-vorbis"
            assert subprocess.run(command[:-1]+["0:0:0:0:0","vorbis"],input=b"",capture_output=True).returncode == 1
        elif mode == "aac":
            assert file.suffix==".m4a" and event["codec"]=="aac" and event["format"]=="m4a"
            assert event["path"]==str(file) and event["identity"]==take.take_identity(file.stat())
            assert len(verified)>=2 and take.recent_takes(folder)==([], {})
            probe=json.loads(subprocess.check_output(["/usr/bin/ffprobe","-v","error","-show_streams","-show_format","-of","json",str(file)]))
            [audio]=probe["streams"]
            assert "m4a" in probe["format"]["format_name"].split(",")
            assert (audio["codec_name"],audio["profile"],audio["sample_rate"],audio["channels"])==("aac","LC","48000",2)
            assert abs(float(probe["format"]["duration"])-event["seconds"])<.15
            source=str(ROOT/"scripts/media/hifi_minidisc_source.py")
            command=[sys.executable,"-B",source]
            proof=json.loads(subprocess.check_output(command+["--verify",str(file),event["identity"]]))
            assert (proof["kind"],proof["codec"],proof["format"],proof["identity"])==("dataplay-aac","aac","m4a",event["identity"])
            reply=subprocess.run(command+["--play-lease",str(file),event["identity"]],input=b"",capture_output=True,check=True)
            assert json.loads(reply.stdout)["kind"]=="dataplay-aac"
            assert subprocess.run(command+["--verify",str(file),"0:0:0:0:0"],capture_output=True).returncode!=0
        elif mode in ("aiff","alac","wma2"):
            codec, container, extension, _, kind = take.EXTRA_TYPED_OUTPUTS[mode]
            assert file.name.endswith("."+extension) and (event["codec"],event["format"])==(codec,container)
            assert event["path"]==str(file) and event["identity"]==take.take_identity(file.stat())
            assert len(verified)>=2 and take.recent_takes(folder)==([], {})
            probe=json.loads(subprocess.check_output(["/usr/bin/ffprobe","-v","error","-show_streams","-show_format","-of","json",str(file)]))
            [audio]=probe["streams"]
            assert container in probe["format"]["format_name"].split(",")
            assert (audio["codec_name"],audio["sample_rate"],audio["channels"])==(codec,"48000",2)
            assert abs(float(probe["format"]["duration"])-event["seconds"])<.15
            decoded=subprocess.check_output(["/usr/bin/ffmpeg","-nostdin","-v","error","-i",str(file),"-c:a","pcm_s16le","-f","s16le","-"])
            assert abs(len(decoded)/(48000*4)-event["seconds"])<.15
            if mode in ("aiff","alac"):
                expected=(6144,6144) if channel_mode=="mono" else (8192,4096)
                assert decoded and all(pair==expected for pair in struct.iter_unpack("<hh",decoded)), "lossless typed source samples"
            if mode=="aiff":
                assert audio["bits_per_sample"]==16
            elif mode=="alac":
                assert audio["bits_per_raw_sample"]=="16"
                # The DataPlay AAC owner may not consume an ALAC/M4A file.
                source=str(ROOT/"scripts/media/hifi_minidisc_source.py")
                assert subprocess.run([sys.executable,"-B",source,"--verify",str(file),event["identity"]],capture_output=True).returncode!=0
            else:
                assert audio["bit_rate"]=="192000"
            lease=str(ROOT/"scripts/audio/hifi_voice_replay_lease.py")
            command=[sys.executable,"-B",lease,str(folder),str(file),event["identity"]]
            reply=subprocess.run(command+[mode],input=b"",capture_output=True,check=True)
            proof=json.loads(reply.stdout)
            assert (proof["kind"],proof["codec"],proof["format"],proof["identity"])==(kind,codec,container,event["identity"])
            for wrong in ("opus","flac","aac","aiff","alac","wma2"):
                if wrong != mode:
                    assert subprocess.run(command+[wrong],input=b"",capture_output=True).returncode==1
            assert subprocess.run(command[:-1]+["0:0:0:0:0",mode],input=b"",capture_output=True).returncode==1
        elif mode in ("data-cdr-wav", "mini-cdr-wav"):
            from hifi_cd_wav_profile import CD_WAV_MODES, valid_name
            extension, kind = CD_WAV_MODES[mode]
            assert valid_name(file, mode) and (event["codec"], event["format"]) == ("pcm_s16le", "wav")
            assert event["path"] == str(file) and event["identity"] == take.take_identity(file.stat())
            assert len(verified)>=2 and take.recent_takes(folder)==([], {}) and encoder not in timeline
            with wave.open(str(file), "rb") as raw:
                assert (raw.getframerate(), raw.getnchannels(), raw.getsampwidth()) == (48000, 2, 2)
                expected=(6144,6144) if channel_mode=="mono" else (8192,4096)
                pcm=raw.readframes(raw.getnframes())
                assert pcm and all(pair==expected for pair in struct.iter_unpack("<hh",pcm))
            lease=str(ROOT/"scripts/audio/hifi_voice_replay_lease.py")
            command=[sys.executable,"-B",lease,str(folder),str(file),event["identity"]]
            reply=subprocess.run(command+[mode],input=b"",capture_output=True,check=True)
            proof=json.loads(reply.stdout)
            assert (proof["kind"],proof["codec"],proof["format"],proof["identity"])==(kind,"pcm_s16le","wav",event["identity"])
            other=next(m for m in CD_WAV_MODES if m!=mode)
            assert subprocess.run(command+[other],input=b"",capture_output=True).returncode==1
            assert subprocess.run(command[:-1]+["0:0:0:0:0",mode],input=b"",capture_output=True).returncode==1
        elif mode in ("flac", "mp3"):
            assert file.suffix == "."+mode and event["codec"]==mode and event["format"]==mode
            assert event["path"]==str(file) and event["identity"]==take.take_identity(file.stat())
            assert len(verified)>=2 and take.recent_takes(folder)==([], {})
            probe=json.loads(subprocess.check_output(["/usr/bin/ffprobe","-v","error","-show_streams","-show_format","-of","json",str(file)]))
            [audio]=probe["streams"]
            assert (probe["format"]["format_name"],audio["codec_name"],audio["sample_rate"],audio["channels"])==(mode,mode,"48000",2)
            assert abs(float(probe["format"]["duration"])-event["seconds"])<.15
            decoded=subprocess.check_output(["/usr/bin/ffmpeg","-v","error","-i",str(file),"-c:a","pcm_s16le","-f","s16le","-"])
            assert abs(len(decoded)/(48000*4)-event["seconds"])<.10
            if mode=="flac":
                assert audio["bits_per_raw_sample"]=="16"
                expected=(6144,6144) if channel_mode=="mono" else (8192,4096)
                assert decoded and all(pair==expected for pair in struct.iter_unpack("<hh",decoded)), "FLAC is bit-exact captured PCM"
            else:
                assert audio["bit_rate"]=="320000"
            lease=str(ROOT/"scripts/audio/hifi_voice_replay_lease.py")
            command=[sys.executable,"-B",lease,str(folder),str(file),event["identity"]]
            assert subprocess.run(command+["vorbis"],input=b"",capture_output=True).returncode==1
            reply=subprocess.run(command+[mode],input=b"",capture_output=True,check=True)
            assert json.loads(reply.stdout)["kind"]=="px7-"+mode+"-recorded"
            assert subprocess.run(command[:-1]+["0:0:0:0:0",mode],input=b"",capture_output=True).returncode==1
        else:
            assert encoder not in timeline and "format" not in event
            with wave.open(str(file), "rb") as raw:
                assert (raw.getframerate(), raw.getnchannels()) == (48000, 2)
            assert take.recent_takes(folder)[0] == [file.as_uri()]
        if receipt_sink is not None:
            receipt_sink(event)
        return code, event["state"]


if __name__ == "__main__":
    encoder = str(Path(sys.argv[1]).resolve()) if len(sys.argv) == 2 else take.OPUS_ENCODER
    if not os.access(encoder, os.X_OK):
        raise SystemExit("Supply an existing FFmpeg with libopus; the test does not install one.")
    assert test(encoder) == (0, "saved")
    assert test(encoder, mode=None) == (0, "saved")
    assert test(encoder, b"cancel\n") == (0, "cancelled")
    assert test(encoder, b"") == (0, "cancelled")
    assert test(encoder, fault="route-lost") == (1, "error")
    assert test(encoder, fault="missing-encoder") == (1, "error")
    assert test(encoder, fault="encoder-failed") == (1, "error")
    assert test(encoder, fault="cancel-encoding") == (0, "cancelled")
    print("PASS: actual Ogg Opus decode, WAV default, exact link, cancel/EOF/SIGTERM, dependency and encoder failure")
