"""Private, hardware-free actual Weather Radio and Hi-Fi dual-owner witness."""
from pathlib import Path
import json
import os
import shutil
import shlex
import socket
import struct
import subprocess
import sys
import time

ROOT = Path.cwd()
RUNTIME = Path(os.environ["XDG_RUNTIME_DIR"])
assert ROOT.parent == Path("/var/tmp") and ROOT.name.startswith("pa-weather-audio-test.")
assert RUNTIME == ROOT / "runtime"
assert os.readlink("/proc/self/ns/net") != os.environ["HOST_NET_NS"]
assert socket.if_nameindex() == [(1, "lo")]
assert not list(Path("/dev/snd").glob("*"))
MEDIA = Path(sys.argv[1])
sys.path.insert(0, str(MEDIA))
from dedicated_weather_radio_owner import CLIENT, endpoint, send_weather
from hifi_owner_identity import birth_ticks
from media_controller_cli import send
from media_controller_server import default_socket
children = []


def launch(name, args):
    with (ROOT / (name + ".log")).open("wb") as log:
        child = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)
    children.append(child)
    return child


def wait(condition, *procs):
    for _ in range(100):
        for proc in procs:
            assert proc.poll() is None, f"private actor exited: {proc.args[0]}"
        try:
            result = condition()
            if result:
                return result
        except (OSError, KeyError):
            pass
        time.sleep(.075)
    raise AssertionError("private resource did not respond")


def process_has_socket(path, proc):
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(.5)
        connection.connect(str(path))
        return struct.unpack("3i", connection.getsockopt(socket.SOL_SOCKET,
                             socket.SO_PEERCRED, 12))[:2] == (proc.pid, os.getuid())


def props():
    tree = json.loads(subprocess.check_output(["pw-dump"], timeout=4))
    vals = [node.get("info", {}).get("props", {}) for node in tree]
    assert vals and not any(item.get("device.api") in ("alsa", "bluez5", "v4l2") for item in vals)
    return vals


INJECT = r'''
import contextlib, os, socket, struct, sys, time
from pathlib import Path
mode, media = sys.argv.pop(1), sys.argv.pop(1)
sys.path.insert(0, media)
import dedicated_weather_radio_owner as weather
import dedicated_hifi_owner as hifi
from radio_browser_catalog import RadioBrowserCatalogSource
from radio_stream_relay import RadioStreamRelay
# No external DNS, HTTP, systemd or hardware. Real MPD, controller socket,
# PipeWire graph/gain/ownership and local guarded token relay are in use.
target = "https://example.org/weather-fixture.mp3"
target2 = "https://example.org/weather-fixture-replacement.mp3"
buf = Path("fixture.mp3").read_bytes()
class Synthetic:
    def read(self, size):
        time.sleep(.055)
        return (buf * (size // len(buf) + 1))[:size]
    def close(self): pass
def open_synthetic(uri):
    assert uri in (target, target2)
    return Synthetic(), Synthetic()
RadioBrowserCatalogSource._request = lambda self, params: [{
    "stationuuid":"c3082509-4676-4a65-8113-09a0444935e0",
    "name":"Synthetic Directory", "lastcheckok":1, "codec":"MP3", "hls":0, "url_resolved":target
}, {
    "stationuuid":"f42d0555-1e8e-4c57-a03d-396faba6f337",
    "name":"Synthetic Replacement", "lastcheckok":1, "codec":"MP3", "hls":0, "url_resolved":target2
}]
@contextlib.contextmanager
def pin_fixture_graph(runtime, work):
    path = runtime / "pipewire-0"
    os.link(path, work / "pipewire-0")
    with socket.socket(socket.AF_UNIX) as peer:
        peer.connect(str(path))
        pid, uid, _ = struct.unpack("3i", peer.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
        assert uid == os.getuid() and pid == int(os.environ["PA_PRIVATE_PIPEWIRE_PID"])
    fd = os.pidfd_open(pid)
    try: yield fd
    finally: os.close(fd)
for owner in (hifi, weather):
    owner.pin_graph = pin_fixture_graph
    owner.RadioStreamRelay = lambda: RadioStreamRelay(opener=open_synthetic)
raise SystemExit((weather if mode == "weather" else hifi).main())
'''


def result(payload, ok=True):
    assert payload["ok"] is ok, payload
    return payload["result"] if ok else payload["error"]


def stamp(snapshot):
    return {key: snapshot[key] for key in ("ownerEpoch", "generation")}


try:
    pw = launch("pipewire", ["pipewire"])
    wait(lambda: process_has_socket(RUNTIME / "pipewire-0", pw), pw)
    os.environ["PA_PRIVATE_PIPEWIRE_PID"] = str(pw.pid)
    wp = launch("wireplumber", ["wireplumber"])
    subprocess.run(["pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                    "node.name=pa-weather-radio-synthetic-only node.description=Fixture media.class=Audio/Sink "
                    "device.serial=WEATHER-SYNTHETIC node.virtual=true object.linger=true audio.position=[ FL FR ] }"],
                   check=True, timeout=5)
    sink = "pa-weather-radio-synthetic-only"
    serial = wait(lambda: next((p["object.serial"] for p in props() if p.get("node.name") == sink), None), pw, wp)
    subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
                    "-t", "2", "-f", "mp3", str(ROOT/"fixture.mp3")], check=True, timeout=8)
    music = ROOT / "music"
    music.mkdir()
    flags = ["--run", "--sink-node", sink, "--sink-serial", str(serial)]
    hifi = launch("hifi", ["/usr/bin/python3", "-IB", "-c", INJECT, "hifi", str(MEDIA),
                          *flags, "--guarded-deck-radio", "--music-directory", str(music)])
    if os.environ.get("PA_MOUNT_WEATHER_ROUTE") == "1":
        other_path = default_socket().with_name("owned-hifi.sock")
        wait(lambda: process_has_socket(other_path, hifi), hifi)
        other_peer = f"{hifi.pid}:{birth_ticks(hifi.pid)}"
        os.environ["PA_WEATHER_FIXTURE_HIFI_PEER"] = other_peer
        def other(op, args=None):
            return result(send(other_path, op, args, owner_peer=other_peer))
        other_ref = other("search", {"source":"radio-browser","query":"Synthetic"})["browse"]["items"][0]["ref"]
        other("load", {"ref":other_ref,"autoplay":False})
        other("play")
        other_gain = other("hifi_gain_read")
        other("hifi_gain_set", {"epoch":other_gain["epoch"], "percent":62})
        other_generation = other("snapshot")["generation"]
        # Test source transport is a scratch override, not a production flag.
        candidate = ROOT / "candidate"
        candidate.mkdir()
        app = MEDIA.parent.parent
        for entry in ("widgets", "components", "services", "assets"):
            (candidate / entry).symlink_to(app / entry)
        shutil.copytree(MEDIA, candidate / "scripts" / "media")
        fixture = app / "tests" / "fixtures" / "WeatherRadioRouteNative.qml"
        qml = fixture.read_text()
        if os.environ.get("PA_WEATHER_ROUTE_TEST_DECK") == "1":
            module = candidate / "WeatherRouteProof"
            module.mkdir()
            (module / "qmldir").write_text("module WeatherRouteProof\nplugin routekeyproof\n")
            src = module / "RouteKeyProbe.cpp"
            shutil.copyfile(app / "tests" / "media" / "weather_route_key_probe.cpp", src)
            libexec = subprocess.check_output(
                ["pkg-config", "--variable=libexecdir", "Qt6Core"], text=True, timeout=3).strip()
            subprocess.run([str(Path(libexec) / "moc"), str(src),
                            "-o", str(module / "RouteKeyProbe.moc")], check=True, timeout=8)
            flags = shlex.split(subprocess.check_output(
                ["pkg-config", "--cflags", "--libs", "Qt6Test", "Qt6Quick", "Qt6Qml"],
                text=True, timeout=3))
            subprocess.run(["c++", "-fPIC", "-shared", str(src),
                            "-o", str(module / "libroutekeyproof.so"), *flags], check=True, timeout=35)
            os.environ["QML_IMPORT_PATH"] = str(candidate)
        else:
            # The Weather-only witness does not need the Deck's keyboard probe.
            qml = qml.replace("import WeatherRouteProof\n", "").replace(
                "RouteKeyProbe { id: keyProbe }", "QtObject { id: keyProbe }")
        (candidate / "shell.qml").write_text(qml)
        local_media = candidate / "scripts" / "media"
        script = local_media / "dedicated_weather_radio_owner.py"
        script.rename(local_media / "fixture_weather_impl.py")
        script.write_text("import sys\nsys.argv[1:1]=['weather', " + repr(str(local_media)) + "]\n"
                          + INJECT.replace("import dedicated_weather_radio_owner as weather",
                                           "import fixture_weather_impl as weather"))
        (local_media / "weather_radio_client.py").write_text(
            (MEDIA / "weather_radio_client.py").read_text().replace("from dedicated_weather_radio_owner",
                                                                      "from fixture_weather_impl"))
        cfg = ROOT / "sway.conf"
        cfg.write_text("output HEADLESS-1 mode 1600x900\n")
        os.environ.update(WLR_BACKENDS="headless", WLR_HEADLESS_OUTPUTS="1",
                          WLR_RENDERER="pixman", WLR_LIBINPUT_NO_DEVICES="1")
        compositor = launch("sway", ["sway", "--unsupported-gpu", "-c", str(cfg)])
        os.environ["WAYLAND_DISPLAY"] = wait(lambda: next((p.name for p in RUNTIME.glob("wayland-*")
                                                           if p.is_socket()), None), compositor)
        mounted = launch("mounted", ["qs", "--path", str(candidate)])
        try:
            assert mounted.wait(timeout=22) == 0
            output = (ROOT / "mounted.log").read_text()
            assert "WEATHER_RADIO_ROUTE_PASS" in output, output
        except BaseException:
            print((ROOT / "mounted.log").read_text())
            raise
        print(next(line for line in output.splitlines() if "WEATHER_RADIO_ROUTE_PASS" in line))
        if os.environ.get("PA_WEATHER_ROUTE_TEST_DECK") == "1":
            print(next(line for line in output.splitlines() if "WEATHER_RADIO_DECK_MODE_PASS" in line))
            print(next(line for line in output.splitlines() if "WEATHER_RADIO_DECK_TRANSPORT_PASS" in line))
        assert not default_socket().exists()
        other_final = other("snapshot")
        assert other_final["session"]["state"] == "play"
        assert other_final["generation"] == other_generation, "Weather actions issued a hidden Hi-Fi command"
        assert other("hifi_gain_read")["percent"] == 62
        print("WEATHER_RADIO_ROUTE_OTHER_PASS Hi-Fi remained playing at 62%")
        raise SystemExit(0)
    weather = launch("weather", ["/usr/bin/python3", "-IB", "-c", INJECT, "weather", str(MEDIA), *flags])
    wx_path = endpoint()
    hf_path = default_socket().with_name("owned-hifi.sock")
    wait(lambda: process_has_socket(wx_path, weather) and process_has_socket(hf_path, hifi), weather, hifi)
    wx_peer = f"{weather.pid}:{birth_ticks(weather.pid)}"
    hf_peer = f"{hifi.pid}:{birth_ticks(hifi.pid)}"
    assert not default_socket().exists()

    def wx(op, args=None, ok=True):
        return result(send_weather(op, args or {}, owner_peer=wx_peer), ok)

    def hf(op, args=None, ok=True):
        return result(send(hf_path, op, args, owner_peer=hf_peer), ok)

    result(send(wx_path, "snapshot", {"client": "default"}, owner_peer=wx_peer), False)
    result(send(wx_path, "hifi_gain_set", {"client": CLIENT, "epoch": "bad", "percent": 1},
                owner_peer=wx_peer), False)
    for op, args in (("queue_add", {}), ("next", {}), ("load", {"autoplay": True}),
                     ("search", {"source": "local-mpd", "query": ""})):
        wx(op, args, ok=False)
    try:
        send_weather("snapshot", {}, owner_peer=hf_peer)
    except RuntimeError:
        pass
    else:
        raise AssertionError("accepted the other owner's peer")

    ref = wx("search", {"query": "Synthetic"})["browse"]["items"][0]["ref"]
    assert hf("search", {"source": "radio-browser", "query": "Synthetic"})["browse"]["items"][0]["ref"] == ref
    before = wx("snapshot")
    assert before["loaded"] is None and before["session"]["state"] == "unloaded"
    staged = wx("load", {"ref": ref, "expectedController": stamp(before)})
    assert staged["autoplay"] is False and staged["loaded"]["queueId"] is None
    ready = wx("snapshot")
    assert ready["session"]["state"] == "stop" and not ready["session"]["ownedByController"]
    target = {"stageId": staged["loaded"]["stageId"], "ref": ref}
    wx("play", {"expectedLoaded": target, "expectedController": stamp(before)}, ok=False)
    wx("play", {"expectedLoaded": {**target, "stageId": "1" * 32},
                "expectedController": stamp(ready)}, ok=False)

    # Start Hi-Fi first through its unchanged owner; Weather remains staged.
    gain_hifi = hf("hifi_gain_read")
    assert hf("hifi_gain_set", {"epoch": gain_hifi["epoch"], "percent": 62})["percent"] == 62
    hf("load", {"ref": ref, "autoplay": False})
    hf("play")
    assert wx("snapshot")["session"]["state"] == "stop"
    wx("play", {"expectedLoaded": target, "expectedController": stamp(ready)})
    wait(lambda: wx("snapshot")["radioHealth"]["state"] == "streaming"
         and hf("snapshot")["radioHealth"]["state"] == "streaming", weather, hifi)
    nodes = wait(lambda: {item.get("node.name") for item in props()}
        >= {"mpd.post-apollo-hifi-owned", "mpd.post-apollo-weather-radio-owned"}, weather, hifi)
    assert nodes
    gain_weather = wx("weather_gain_read")
    assert wx("weather_gain_set", {"epoch": gain_weather["epoch"], "percent": 34})["percent"] == 34
    assert hf("hifi_gain_read")["percent"] == 62
    active = wx("snapshot")
    assert active["playbackOwner"] == CLIENT and active["session"]["state"] == "play"
    assert active["session"]["current"]["ref"] == ref and "cueUri" not in active["loaded"]
    wrong_target = {"queueId":"0", "ref":ref}
    assert wx("pause", {"expectedController": stamp(active), "expectedCurrent":wrong_target},
              ok=False)["code"] == "RADIO_CURRENT_CHANGED"
    assert wx("snapshot")["session"]["state"] == "play"
    exact_target = {"queueId":active["session"]["current"]["queueId"], "ref":ref}
    wx("pause", {"expectedController": stamp(active), "expectedCurrent":exact_target})
    paused = wx("snapshot")
    assert paused["session"]["state"] == "pause" and hf("snapshot")["session"]["state"] == "play"
    wx("play", {"expectedController": stamp(paused),
                "expectedLoaded": {key: paused["loaded"][key] for key in ("queueId", "ref")}})
    assert wx("snapshot")["session"]["state"] == "play"
    wx("stop", {"expectedController": stamp(wx("snapshot"))})
    assert wx("snapshot")["session"]["state"] == "stop"
    assert hf("snapshot")["session"]["state"] == "play" and hf("hifi_gain_read")["percent"] == 62
    weather.terminate()
    weather.wait(timeout=6)
    assert not wx_path.exists() and hf("snapshot")["session"]["state"] == "play"
    restarted = launch("weather-restarted", ["/usr/bin/python3", "-IB", "-c", INJECT,
                                             "weather", str(MEDIA), *flags])
    wait(lambda: process_has_socket(wx_path, restarted), restarted, hifi)
    old_peer = wx_peer
    wx_peer = f"{restarted.pid}:{birth_ticks(restarted.pid)}"
    reset = wx("snapshot")
    assert reset["loaded"] is None and reset["session"]["state"] == "unloaded"
    assert reset["ownerEpoch"] != active["ownerEpoch"]
    wx("weather_gain_set", {"epoch": gain_weather["epoch"], "percent": 50}, ok=False)
    try:
        send_weather("snapshot", {}, owner_peer=old_peer)
    except RuntimeError:
        pass
    else:
        raise AssertionError("old Weather process identity was accepted after restart")
    assert hf("snapshot")["session"]["state"] == "play" and hf("hifi_gain_read")["percent"] == 62
    assert not default_socket().exists()
    print("WEATHER_RADIO_NATIVE_PASS separate real MPD/stream, Weather 34 vs Hi-Fi 62, stage/auth/pause/resume/cleanup/no-restart-resume")
finally:
    for proc in reversed(children):
        if proc.poll() is None:
            proc.terminate()
    for proc in reversed(children):
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()
