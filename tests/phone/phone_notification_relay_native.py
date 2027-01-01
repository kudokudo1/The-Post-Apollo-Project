"""Actual patched Quickshell / private D-Bus / disposable root peer.
No live phone, credentials, real provider, actual grant or Send.
"""
import json
import os
from pathlib import Path
import queue
import socket
import subprocess
import sys
import threading
import time
from gi.repository import Gio, GLib
ROOT=Path(__file__).resolve().parents[2]
for directory in (ROOT, ROOT/"services/phone", ROOT/"services/connections/phone"):
    sys.path.insert(0,str(directory))
from PhoneNativeRelaySession import PrivateRelaySession

SERVER="org.freedesktop.Notifications"
PROVIDER="io.weirdware.BlueFerry"
PPATH="/io/weirdware/BlueFerry"
PIFACE=PROVIDER+".Messages1"
NPATH="/org/freedesktop/Notifications"
SCHEMA="post-apollo.phone.native-notification-relay.v1"
PROFILE="11111111-1111-4111-8111-111111111111"
TOKEN="a"*64
CHALLENGE="b"*64
XML=f"""<node><interface name="{PIFACE}"><method name="ResolveNotificationReply">
<arg type="u" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="out"/>
</method></interface></node>"""

def main():
    assert os.environ.get("PA_PHONE_RELAY_NATIVE_WITNESS")=="1"
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.geteuid()==0
    binary,fixture=sys.argv[1:]
    root=Path("/run/post-apollo")
    assert not root.exists(),"disposable root required"
    root.mkdir(mode=0o755);path=root/"phone";path.mkdir(mode=0o755)
    endpoint=path/"notification-relay-v1.sock"
    listener=socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET)
    listener.setsockopt(socket.SOL_SOCKET,socket.SO_PASSCRED,1)
    listener.bind(str(endpoint));endpoint.chmod(0o660);listener.listen(1)
    listener.settimeout(5)
    flags=Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT|Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION
    address=os.environ["DBUS_SESSION_BUS_ADDRESS"]
    def connection():return Gio.DBusConnection.new_for_address_sync(address,flags,None,None)
    provider=connection();outsider=connection();observer=connection()
    def call(conn,service,obj,iface,method,args,reply=None):
        return conn.call_sync(service,obj,iface,method,args,reply,Gio.DBusCallFlags.NONE,3000,None)
    def owner(name):
        return call(observer,"org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus",
                    "GetNameOwner",GLib.Variant("(s)",(name,))).unpack()[0]
    result=call(provider,"org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus",
                "RequestName",GLib.Variant("(su)",(PROVIDER,4))).unpack()[0]
    assert result==1
    received=queue.Queue();pending=queue.Queue();hold=[False]
    def provider_method(_conn,sender,_path,_iface,method,args,invocation):
        assert method=="ResolveNotificationReply"
        nid,token,challenge=args.unpack()
        observed=owner(SERVER)
        received.put((sender,observed,nid,token,challenge))
        data=dict(schema="post-apollo.blueferry-notification-binding.v1",notificationId=nid,
                  token=token,challenge=challenge,profile=PROFILE,incomingHandle="fixture-handle")
        if hold[0]:pending.put((invocation,data))
        else:invocation.return_value(GLib.Variant("(s)",(json.dumps(data),)))
    node=Gio.DBusNodeInfo.new_for_xml(XML)
    provider.register_object(PPATH,node.interfaces[0],provider_method,None,None)
    loop=GLib.MainLoop()
    t=threading.Thread(target=loop.run,daemon=True);t.start()
    env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software")
    process=subprocess.Popen([binary,"--no-color","-p",fixture],env=env,
                            stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    logs=queue.Queue()
    def reader():
        for line in process.stdout:
            print(line,end="",flush=True);logs.put(line)
    threading.Thread(target=reader,daemon=True).start()
    def log(label,expected):
        end=time.monotonic()+5
        while time.monotonic()<end:
            try:line=logs.get(timeout=.1)
            except queue.Empty:continue
            assert "PHONE_RELAY_NATIVE_FAIL" not in line
            if "PHONE_RELAY_ATTEMPT" in line and label in line:
                assert expected in line,line
                return
        raise AssertionError("missing pointer route marker")
    def notify(conn,label,replaces=0):
        hints={"x-post-apollo-phone-reply-token-v1":GLib.Variant("s",TOKEN),
               "x-post-apollo-phone-profile-v1":GLib.Variant("s",PROFILE)}
        return call(conn,SERVER,NPATH,SERVER,"Notify",GLib.Variant("(susssasa{sv}i)",
            ("BlueFerry",replaces,"phone-symbolic",label,"synthetic",["default","Open conversation"],hints,60000))).unpack()[0]
    def accept(nid):
        conn,_=listener.accept();conn.settimeout(5)
        conn.setsockopt(socket.SOL_SOCKET,socket.SO_PASSCRED,1)
        exchange=PrivateRelaySession(conn)
        req=exchange.read_request()
        assert req.notification_id==nid and req.provider_owner==owner(PROVIDER)
        assert req.server_owner==owner(SERVER) and req.profile==PROFILE and req.token==TOKEN
        assert exchange.kernel_peer[0]==process.pid
        exchange.send_challenge(CHALLENGE)
        return conn,exchange,req
    try:
        for _ in range(100):
            try:
                if owner(SERVER):break
            except GLib.Error:pass
            assert process.poll() is None
            time.sleep(.05)
        else:raise AssertionError("notification server absent")
        notify(outsider,"spoof");log("spoof","false")
        nid=notify(provider,"native-provider");log("native-provider","true")
        conn,exchange,req=accept(nid)
        with conn,exchange:
            sender,server,actual,token,challenge=received.get(timeout=5)
            assert sender==server==req.server_owner and (actual,token,challenge)==(nid,TOKEN,CHALLENGE)
            binding=exchange.read_binding()
            assert binding is not None and binding.incoming_handle=="fixture-handle"
        time.sleep(.3)
        # Actual replacement/readback race: a previously requested binding
        # must not be handed out after the native card's revision changes.
        hold[0]=True
        nid=notify(provider,"pending-provider");log("pending-provider","true")
        conn,exchange,req=accept(nid)
        with conn,exchange:
            sender,server,actual,_,_=received.get(timeout=5)
            invocation,data=pending.get(timeout=5);assert sender==server and actual==nid
            assert notify(provider,"replacement",nid)==nid
            GLib.idle_add(lambda:(invocation.return_value(GLib.Variant("(s)",(json.dumps(data),))),False)[1])
            assert exchange.read_binding() is None
        print("PHONE_RELAY_NATIVE_PASS // original native server sender, spoof refusal and replacement race")
    finally:
        if process.poll() is None:process.terminate();process.wait(timeout=5)
        loop.quit();listener.close()
        for bus in (provider,outsider,observer):bus.close_sync(None)
        endpoint.unlink(missing_ok=True);path.rmdir();root.rmdir()

if __name__=="__main__":main()
