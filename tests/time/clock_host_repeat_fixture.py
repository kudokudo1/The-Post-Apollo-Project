#!/usr/bin/env python3
"""Private synthetic TimeHostControl subprocess only; never mutates host time."""
import json,os,pathlib,sys,time
assert os.environ.get('CI')==os.environ.get('GITHUB_ACTIONS')=='true'
assert os.environ.get('PA_CLOCK_HOST_REPEAT')=='PRIVATE_SYNTHETIC_ONLY'
root=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve()
assert root.is_relative_to(pathlib.Path(os.environ['PA_CLOCK_REPEAT_ROOT']).resolve())
args=sys.argv[1:]
if args==['login-sync','off']:
    print(json.dumps({'status':'disabled','message':'SYNTHETIC LOGIN OFF'}));sys.exit(0)
if args!=['status']:
    raise SystemExit('unexpected synthetic operation')
trace=root/'host-repeat-fixture.trace';trace.parent.mkdir(parents=True,exist_ok=True)
count=len(trace.read_text().splitlines())+1 if trace.exists() else 1
with trace.open('a') as f:f.write(f'{count}\n')
value={'status':'ready','timezone':f'Fixture/Read{count}','abbreviation':'TEST','utcOffset':'UTC+00:00','dstActive':False,'ntpEnabled':'no','ntpSynchronized':'no','rtcLocal':'no'}
print('{invalid' if count==3 else json.dumps(value),flush=True)
# Give the UI a genuine outstanding process interval after output. A failed
# exit cannot replace the preceding confirmed host snapshot.
os.close(1);time.sleep(.8)
sys.exit(3 if count==2 else 0)
