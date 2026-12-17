"""Run the owned Mixer witness only as an explicit disposable fixture."""

if __name__ != "__main__":
    import unittest

    raise unittest.SkipTest("Dedicated Hi-Fi Mixer native witness requires explicit isolated-fixture execution")

import os,sys,subprocess,threading,socket
from pathlib import Path
sys.path[:0]=[str(Path("scripts/media").resolve()),str(Path("tests/media").resolve())]
from test_dedicated_hifi_gain_native import start,wait_for_socket,refuse
from dedicated_hifi_gain import DedicatedHifiGain
from media_controller import MediaController
from media_controller_server import HiFiServer,default_socket,prepare_directory
from headless_mpd import MediaBackendError
if sys.argv[1:] != ["--isolated-fixture"] or os.path.exists("/dev/snd") or socket.if_nameindex() != [(1,"lo")]:
 raise SystemExit("Use only a disposable namespace without network interfaces or audio devices")
runtime=Path(os.environ["XDG_RUNTIME_DIR"])
if runtime.parent != Path("/tmp") or not runtime.name.startswith("hifi-native.") or not (runtime/"pipewire-0").is_socket():
 raise SystemExit("Private PipeWire runtime required")
if os.environ.get("PIPEWIRE_REMOTE") != "pipewire-0" or os.environ.get("POST_APOLLO_HIFI_OWNED_GAIN_UI") != "1":
 raise SystemExit("Explicit private audio and Mixer opt-in required")
if not Path("shell.qml").read_bytes().startswith(b"// Stage at the checkout root before running this disposable fixture."):
 raise SystemExit("Stage only the dedicated Hi-Fi Mixer fixture as shell.qml")
a=start(runtime/"owned","hifi-test-sink")
b=start(runtime/"competing","hifi-test-sink")
try:
 for root,process in [("owned",a),("competing",b)]:wait_for_socket(runtime/root,process)
 gain=DedicatedHifiGain(runtime/"owned",a,target="hifi-test-sink")
 competing=DedicatedHifiGain(runtime/"competing",b,target="hifi-test-sink")
 gain.set_percent(41)
 initial_other=competing.read()
 try:
  MediaController().dispatch("hifi_gain_set",{"epoch":"0"*32,"percent":99})
  raise AssertionError("shared MPD unexpectedly reachable")
 except MediaBackendError: pass
 controller=MediaController(dedicated_gain=gain)
 try:
  controller.dispatch("hifi_gain_set",{"epoch":"0"*32,"percent":98})
  raise AssertionError("old owner token accepted")
 except MediaBackendError: pass
 assert gain.read()==41
 dest=default_socket(); prepare_directory(dest)
 with HiFiServer(str(dest),controller) as service:
  owner=threading.Thread(target=service.serve_forever,daemon=True);owner.start()
  try:
   result=subprocess.run(["/usr/bin/qs","--log-rules","qml.debug=true;scene.debug=true","-p","shell.qml"],timeout=7,capture_output=True,text=True)
   print("\n".join(x for x in result.stdout.splitlines()+result.stderr.splitlines() if "HIFI_" in x or "ERROR" in x))
   assert "HIFI_MIXER_OWNED_GAIN_PASS" in result.stdout+result.stderr
  finally: service.shutdown()
 assert gain.read()==42 and competing.read()==initial_other
 print("HIFI_MIXER_NATIVE_OWNER_ISOLATION_PASS")
finally:
 for proc in [a,b]:
  if proc.poll() is None: proc.terminate()
  proc.wait(timeout=2)
