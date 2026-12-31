"""Actual Gio D-Bus wire to isolated synthetic NetworkManager service.
This test starts its own session bus, never connects to the host system bus."""
import os
import json
import hashlib
import pathlib
import select
import subprocess
import sys
import time
from test_wifi_profiles import p
from gi.repository import Gio, GLib
from test_wifi_profiles import profile, PATH, UUID

DEVICE="/org/freedesktop/NetworkManager/Devices/7"
ACTIVE="/org/freedesktop/NetworkManager/ActiveConnection/1"
NEW="/org/freedesktop/NetworkManager/Settings/24"
ETHERNET="/org/freedesktop/NetworkManager/Settings/25"
ETHERNET_ID="01000000-0000-4000-8000-000000000025"
VPN_A="/org/freedesktop/NetworkManager/Settings/90"
VPN_B="/org/freedesktop/NetworkManager/Settings/91"
VPN_A_ID="01000000-0000-4000-8000-000000000090"
VPN_B_ID="01000000-0000-4000-8000-000000000091"
PAC_PREFIX='function FindProxyForURL(u,h){return "DIRECT";}\r\n// π '
PAC_SOURCE=PAC_PREFIX+"x"*(p.MAX_PAC_SCRIPT-len(PAC_PREFIX.encode("utf-8")))
PAC_DIGEST=hashlib.sha256(PAC_SOURCE.encode("utf-8")).hexdigest()
DCB_FIXTURE={"enabled":True,"app-fcoe-flags":7,"app-fcoe-priority":3,"app-fcoe-mode":"vn2vn","app-iscsi-flags":3,"app-iscsi-priority":4,
             "app-fip-flags":5,"app-fip-priority":7,"priority-flow-control-flags":7,"priority-flow-control":[1,0,1,0,0,0,1,0],
             "priority-group-flags":1,"priority-group-id":[0,0,0,0,1,1,1,1],"priority-group-bandwidth":[60,40,0,0,0,0,0,0],
             "priority-bandwidth":[25]*8,"priority-strict-bandwidth":[1,0,0,0,0,0,0,0],"priority-traffic-class":list(range(8))}

def iface(name,methods="",props=""):
    return GLibNode(f'<node><interface name="{name}">{methods}{props}</interface></node>')

def GLibNode(xml):
    return Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]

def method(name,inputs=(),outputs=()):
    return f'<method name="{name}">'+''.join(f'<arg type="{t}" direction="in"/>' for t in inputs)+''.join(f'<arg type="{t}" direction="out"/>' for t in outputs)+'</method>'

def prop(name,t):return f'<property name="{name}" type="{t}" access="read"/>'

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    # Explicit private address inherited from the harness.
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",GLib.Variant("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",GLib.Variant("(su)",("org.fedoraproject.FirewallD1",0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    eth=profile("802-3-ethernet");eth["connection"]["uuid"]=GLib.Variant("s",ETHERNET_ID)
    eth["802-3-ethernet"]["mtu"]=GLib.Variant("u",1470)
    eth["ipv4"]["dns-search"]=GLib.Variant("as",["synthetic.test"])
    def vpn(uid):
        return {"connection":{"id":GLib.Variant("s","Same VPN"),"uuid":GLib.Variant("s",uid),"type":GLib.Variant("s","vpn")},
                "vpn":{"service-type":GLib.Variant("s","org.freedesktop.NetworkManager.openvpn")}}
    state={"paths":[PATH,ETHERNET,VPN_A,VPN_B],"data":{PATH:profile(),ETHERNET:eth,VPN_A:vpn(VPN_A_ID),VPN_B:vpn(VPN_B_ID)},"version":{PATH:42,ETHERNET:100,VPN_A:1,VPN_B:1},"active":[]}
    def methods(conn,sender,path,interface,name,args,inv):
        try:
            if name=="getZones":out=GLib.Variant("(as)",(["home","work"],))
            elif name=="ListConnections": out=GLib.Variant("(ao)",(state["paths"],))
            elif name=="GetDevices":out=GLib.Variant("(ao)",([DEVICE],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["data"][path]))
            elif name=="Update2":
                mapping=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert opts=={"version-id":state["version"][path]} and flags==(97 if path==NEW or path==ETHERNET and 106<=state["version"][path]<=108 else 65)
                if path==ETHERNET:
                    assert p.value(mapping["802-3-ethernet"],"mtu")==1470
                    assert p.value(mapping["ipv4"],"dns-search")==(["lab.example","test.example"] if state["version"][path]==109 else ["synthetic.test"])
                    version=state["version"][path]
                    if version==100:
                        assert set(mapping["dcb"])==set(DCB_FIXTURE)-{"enabled"}
                        for key,want in DCB_FIXTURE.items():
                            if key=="enabled":continue
                            assert p.value(mapping["dcb"],key)==want
                            assert mapping["dcb"][key].get_type_string()==("au" if key in p.DCB_ARRAYS else p.DCB_SCALARS[key][0] if key in p.DCB_SCALARS else "s")
                    elif version==101:
                        assert p.value(mapping["dcb"],"priority-flow-control-flags")==0
                        assert p.value(mapping["dcb"],"priority-flow-control",[0]*8)==[0]*8
                        assert p.value(mapping["dcb"],"app-fcoe-flags")==7
                    elif version==102:assert "dcb" not in mapping
                    elif version in (103,104):
                        assert "dcb" not in mapping
                        raw=p.value(mapping["proxy"],"pac-script")
                        assert type(raw) is str and len(raw.encode("utf-8"))==p.MAX_PAC_SCRIPT and hashlib.sha256(raw.encode("utf-8")).hexdigest()==PAC_DIGEST
                        assert p.value(mapping["proxy"],"method")==1
                        assert p.value(mapping["proxy"],"browser-only",False)==(version==104)
                    elif version==105:
                        assert not p.value(mapping["proxy"],"pac-script","") and p.value(mapping["proxy"],"method")==0
                    elif version==106:
                        g=mapping["802-1x"]
                        assert p.value(g,"eap")==["peap"] and g["eap"].get_type_string()=="as"
                        assert p.value(g,"identity")=="wire@example.test" and p.value(g,"phase2-auth")=="mschapv2"
                        assert p.value(g,"domain-suffix-match")=="radius.example.test" and p.value(g,"system-ca-certs") is True
                        assert g["password"].get_type_string()=="s" and g.pop("password").unpack()=="fixture-enterprise-secret"
                    elif version==107:
                        g=mapping["802-1x"]
                        assert p.value(g,"eap")==["peap"] and p.value(g,"identity")=="wire-changed@example.test"
                        assert "password" not in g and p.value(g,"domain-suffix-match")=="radius.example.test"
                    elif version==108:
                        assert "802-1x" not in mapping
                    elif version==109:
                        for fam in (4,6):
                            g=mapping[f"ipv{fam}"]
                            assert g["address-data"].get_type_string()=="aa{sv}" and len(p.value(g,"address-data"))==2
                            assert g["route-data"].get_type_string()=="aa{sv}" and len(p.value(g,"route-data"))==1
                            assert g["dns-data"].get_type_string()=="as" and g["dns-search"].get_type_string()=="as"
                            assert p.value(g,"may-fail") is False and p.value(g,"ignore-auto-routes") is True and p.value(g,"never-default") is True
                        assert mapping["ipv6"]["ip6-privacy"].get_type_string()=="i" and p.value(mapping["ipv6"],"ip6-privacy")==2
                        assert mapping["ipv6"]["addr-gen-mode"].get_type_string()=="i" and p.value(mapping["ipv6"],"addr-gen-mode")==1
                        assert p.value(mapping["ipv4"],"dhcp-client-id")=="fixture-client" and p.value(mapping["ipv6"],"dhcp-duid")=="stable-uuid"
                    else:raise AssertionError("unexpected Ethernet update")
                elif path==NEW:
                    sec=mapping.get(p.WIFI_SEC_GROUP,{})
                    version=state["version"][path]
                    expected={1:"none",2:"owe",3:"leap",4:"dynamic-wep",5:"wpa-eap",6:"wpa-psk",7:"sae"}[version]
                    assert p.wifi_security_summary(mapping)["mode"]==expected
                    for group,field in ((p.WIFI_SEC_GROUP,"psk"),(p.WIFI_SEC_GROUP,"leap-password"),("802-1x","password")):
                        if field in mapping.get(group,{}):
                            assert mapping[group].pop(field).unpack()=="fixture-wire-new-secret"
                    assert p.value(mapping["802-11-wireless"],"ssid")==list(b"Hidden fixture")
                elif "psk" in mapping.get("802-11-wireless-security",{}):
                    assert mapping["802-11-wireless-security"].pop("psk").unpack()=="fixture-correct"
                elif path==PATH and 43<=state["version"][path]<=45:
                    version=state["version"][path]
                    assert not state["active"]
                    assert p.value(mapping["connection"],"secondaries",[])=={43:[VPN_B_ID],44:[VPN_A_ID],45:[]}[version]
                    if version<45:assert mapping["connection"]["secondaries"].get_type_string()=="as"
                    assert p.value(mapping["connection"],"autoconnect-priority")==19
                    assert p.value(mapping["proxy"],"pac-url")=="https://example.test/proxy.pac"
                elif path==PATH and state["version"][path]==46:
                    w=mapping["802-11-wireless"];c=mapping["connection"]
                    assert not state["active"] and p.value(c,"interface-name")=="fixture-wifi"
                    assert p.value(w,"ssid")==list("Wire café".encode()) and w["ssid"].get_type_string()=="ay"
                    assert p.value(w,"mode")=="infrastructure" and p.value(w,"band")=="bg" and p.value(w,"channel")==6 and w["channel"].get_type_string()=="u"
                    assert p.value(w,"bssid")==list(bytes.fromhex("02aabbccddee"))
                    assert p.value(w,"mac-address")==list(bytes.fromhex("021234567890"))
                    assert p.value(w,"assigned-mac-address")=="stable-ssid" and w["assigned-mac-address"].get_type_string()=="s"
                    assert p.value(w,"mtu")==1420 and p.value(mapping["802-11-wireless-security"],"key-mgmt")=="wpa-psk"
                    assert p.value(c,"autoconnect-priority")==19 and not p.value(c,"secondaries",[])
                else:
                    assert state["version"][path]==42
                    assert p.value(mapping["connection"],"zone")=="home"
                    assert mapping["connection"]["metered"].get_type_string()=="i" and p.value(mapping["connection"],"metered")==2
                    assert p.value(mapping["connection"],"permissions")==[p.local_permission()]
                    assert p.value(mapping["proxy"],"pac-url")=="https://example.test/proxy.pac"
                    assert p.value(mapping["802-11-wireless"],"mtu")==1450
                    assert p.value(mapping["802-11-wireless-security"],"key-mgmt")=="wpa-psk" and "psk" not in mapping["802-11-wireless-security"]
                state["data"][path]=mapping;state["version"][path]+=1
                out=GLib.Variant("(a{sv})",({},))
            elif name=="DeactivateConnection":
                assert args.unpack()==(ACTIVE,)
                state["active"]=[];out=GLib.Variant("()",())
            elif name=="Delete":
                assert not state["active"]
                state["paths"].remove(path);out=GLib.Variant("()",())
            elif name=="AddAndActivateConnection2":
                settings=p.groups(args.get_child_value(0))
                assert args.get_child_value(1).unpack()==DEVICE and args.get_child_value(2).unpack()=="/"
                assert args.get_child_value(3).unpack()=={"persist":"disk"}
                assert p.value(settings["802-11-wireless-security"],"psk")=="fixture-correct"
                settings["802-11-wireless-security"].pop("psk")
                state["data"][NEW]=settings;state["version"][NEW]=1;state["paths"].append(NEW);state["active"]=[ACTIVE]
                out=GLib.Variant("(ooa{sv})",(NEW,ACTIVE,{}))
            else:raise AssertionError("unexpected method")
            inv.return_value(out)
        except Exception:
            inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","Synthetic wire assertion refused")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return GLib.Variant("t",state["version"][path])
        if name=="ActiveConnections":return GLib.Variant("ao",state["active"])
        if name in {"WirelessEnabled","WirelessHardwareEnabled","Managed"}:return GLib.Variant("b",True)
        if name=="DeviceType" or name=="State":return GLib.Variant("u",2)
        if name=="Interface":return GLib.Variant("s","fixture-wifi")
        if name=="PermHwAddress":return GLib.Variant("s","02:12:34:56:78:90")
        if name=="ActiveConnection":return GLib.Variant("o",state["active"][0] if state["active"] else "/")
        if name=="Connection":return GLib.Variant("o",NEW)
        return None
    objects=[
       ("/org/fedoraproject/FirewallD1",iface("org.fedoraproject.FirewallD1.zone",method("getZones",(),("as",)))),
       (p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",))+method("DeactivateConnection",("o",))+method("AddAndActivateConnection2",("a{sa{sv}}","o","o","a{sv}"),("o","o","a{sv}")),prop("ActiveConnections","ao")+prop("WirelessEnabled","b")+prop("WirelessHardwareEnabled","b"))),
       (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
       (DEVICE,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o"))),
       (DEVICE,iface(p.NM_NAME+".Device.Wireless",props=prop("PermHwAddress","s"))),
       (ACTIVE,iface(p.NM_NAME+".Connection.Active",props=prop("State","u")+prop("Connection","o")))]
    for path in (PATH,NEW,ETHERNET,VPN_A,VPN_B):
        objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",))+method("Delete"),prop("VersionId","t"))))
    for path,info in objects:
        bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True)
    GLib.MainLoop().run()

def harness():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        address=daemon.stdout.readline().strip()
        assert address.startswith("unix:")
        os.environ["DBUS_SYSTEM_BUS_ADDRESS"]=address
        service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=os.environ)
        assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
        backend=p.Native()
        inventory=p.execute({"action":"list","type":"wifi"},backend)
        row=inventory["profiles"][0];assert row["id"]==UUID and inventory["devices"][0]["ready"] and inventory["firewallZones"]==["home","work"]
        request={k:row[k] for k in ("id","version","owner","path")}
        saved=p.execute({**request,"action":"edit","draft":{"priority":19,
            "general":{"allUsers":False,"zone":"home","confirmZone":True,"metered":2},
            "link":{"mtu":1450},"proxy":{"method":1,"pacUrl":"https://example.test/proxy.pac"}}},backend)["profile"]
        assert saved["priority"]==19 and saved["version"]=="43" and saved["general"]["zone"]=="home" and not saved["general"]["allUsers"] and saved["general"]["metered"]==2
        try:p.execute({**request,"action":"delete","confirmed":True},backend)
        except p.Refused:pass
        else:raise AssertionError("stale deletion accepted")
        assert inventory["vpnProfiles"]==[{"id":VPN_A_ID,"name":"Same VPN"},{"id":VPN_B_ID,"name":"Same VPN"}]
        for target,version in ((VPN_B_ID,"44"),(VPN_A_ID,"45"),("","46")):
            request={k:saved[k] for k in ("id","version","owner","path")}
            saved=p.execute({**request,"action":"edit","draft":{"general":{"vpnId":target,"confirmVpn":True}}},backend)["profile"]
            assert saved["version"]==version and saved["general"]["vpnId"]==target and saved["general"]["vpnEnabled"]==bool(target)
            assert not saved["active"] and saved["priority"]==19
            reopened=p.execute({"action":"list","type":"wifi"},backend)["profiles"][0]
            assert reopened["general"]["vpnId"]==target and reopened["version"]==version
        wifi_link={"ssid":"Wire café","mode":"infrastructure","band":"bg","channel":6,"bssid":"02:AA:BB:CC:DD:EE","interfaceName":"fixture-wifi","macAddress":"02:12:34:56:78:90","clonedMac":"stable-ssid","mtu":1420}
        request={k:saved[k] for k in ("id","version","owner","path")}
        saved=p.execute({**request,"action":"edit","draft":{"link":wifi_link}},backend)["profile"]
        assert saved["version"]=="47" and all(saved["link"][k]==v for k,v in wifi_link.items()) and saved["id"]==UUID and not saved["active"]
        request={k:saved[k] for k in ("id","version","owner","path")}
        password=p.execute({**request,"action":"password","password":"fixture-correct"},backend)
        assert password["profile"]["version"]=="48" and "fixture-correct" not in str(password)
        request={k:password["profile"][k] for k in ("id","version","owner","path")}
        assert p.execute({**request,"action":"delete","confirmed":True},backend)["ok"]
        result=p.execute({"action":"create-hidden","owner":inventory["owner"],"device":DEVICE,"ssid":"Hidden fixture","security":"wpa-psk","password":"fixture-correct","connect":True},backend)
        assert result["profile"]["active"] and result["profile"]["hidden"] and result["notice"].startswith("CONNECTED")
        assert "fixture-correct" not in str(result)
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        assert not p.execute({**request,"action":"disconnect","confirmed":True},backend)["profile"]["active"]
        for draft in ({"mode":"none","confirmReplace":True},{"mode":"owe","confirmReplace":True},
                      {"mode":"leap","identity":"fixture-user","password":"fixture-wire-new-secret","confirmReplace":True},
                      {"mode":"dynamic-wep","confirmReplace":True,"enterprise":{"enabled":True,"method":"md5","identity":"fixture","password":"fixture-wire-new-secret"}},
                      {"mode":"wpa-eap","confirmReplace":True,"enterprise":{"enabled":True,"method":"pwd","identity":"fixture","password":"fixture-wire-new-secret"}},
                      {"mode":"wpa-psk","password":"fixture-wire-new-secret","confirmReplace":True},
                      {"mode":"sae","password":"fixture-wire-new-secret","confirmReplace":True}):
            secured=p.execute({**request,"action":"wifi-security","draft":draft},backend)
            assert secured["profile"]["securityDetails"]["wifi"]["mode"]==draft["mode"] and not secured["profile"]["active"]
            assert "fixture-wire-new-secret" not in str(secured)
            request={k:secured["profile"][k] for k in ("id","version","owner","path")}

        eth=p.execute({"action":"list","type":"ethernet"},backend)["profiles"][0]
        assert eth["id"]==ETHERNET_ID and not eth["dcb"]["enabled"]
        request={k:eth[k] for k in ("id","version","owner","path")}
        saved=p.execute({**request,"action":"edit","draft":{"dcb":DCB_FIXTURE}},backend)["profile"]
        assert saved["dcb"]["enabled"] and saved["version"]=="101"
        assert saved["dcb"]["fields"]["priority-traffic-class"]==list(range(8))
        request={k:saved[k] for k in ("id","version","owner","path")}
        saved=p.execute({**request,"action":"edit","draft":{"dcb":{"priority-flow-control-flags":0}}},backend)["profile"]
        assert saved["version"]=="102" and saved["dcb"]["fields"]["priority-flow-control"]==[0]*8
        request={k:saved[k] for k in ("id","version","owner","path")}
        saved=p.execute({**request,"action":"edit","draft":{"dcb":{"enabled":False}}},backend)["profile"]
        assert saved["version"]=="103" and not saved["dcb"]["enabled"]
        # Actual long bounded JSON stdin and private Gio D-Bus transport.
        request={k:saved[k] for k in ("id","version","owner","path")}
        script=pathlib.Path(p.__file__)
        def cli(req):
            completed=subprocess.run([sys.executable,"-B",str(script)],input=json.dumps(req,ensure_ascii=False)+"\n",capture_output=True,text=True,env=os.environ,check=True,timeout=15)
            return json.loads(completed.stdout)
        result=cli({**request,"action":"edit","draft":{"proxy":{"method":1,"pacScript":PAC_SOURCE}}})
        assert result["ok"] and result["profile"]["version"]=="104" and "FindProxyForURL" not in str(result)
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        assert cli({**request,"action":"read-proxy"})["proxyDetails"]["pacScript"]==PAC_SOURCE
        result=cli({**request,"action":"edit","draft":{"proxy":{"browserOnly":True}}})
        assert result["ok"] and result["profile"]["version"]=="105"
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        assert cli({**request,"action":"read-proxy"})["proxyDetails"]["pacScript"]==PAC_SOURCE
        assert not cli({**request,"action":"edit","draft":{"proxy":{"pacScript":PAC_SOURCE+"x"}}})["ok"]
        assert not cli({"action":"list","type":"wifi","junk":"x"*70000})["ok"]
        result=cli({**request,"action":"edit","draft":{"proxy":{"method":0,"pacScript":""}}})
        assert result["ok"] and result["profile"]["version"]=="106" and not result["profile"]["proxy"]["pacScriptConfigured"]
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        enterprise={"enabled":True,"method":"peap","identity":"wire@example.test","password":"fixture-enterprise-secret",
            "systemCaCerts":True,"domainSuffixMatch":"radius.example.test","phase2Auth":"mschapv2","phase2Eap":""}
        result=cli({**request,"action":"enterprise","draft":enterprise})
        assert result["ok"] and result["profile"]["version"]=="107"
        assert result["profile"]["securityDetails"]["enterprise"]["method"]=="peap" and "fixture-enterprise-secret" not in str(result)
        assert not cli({**request,"action":"enterprise","draft":{"enabled":False,"confirmDisable":True}})["ok"]
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        result=cli({**request,"action":"enterprise","draft":{"enabled":True,"identity":"wire-changed@example.test"}})
        assert result["ok"] and result["profile"]["version"]=="108" and result["profile"]["securityDetails"]["enterprise"]["identity"]=="wire-changed@example.test"
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        result=cli({**request,"action":"enterprise","draft":{"enabled":False,"confirmDisable":True}})
        assert result["ok"] and result["profile"]["version"]=="109" and not result["profile"]["securityDetails"]["enterprise"]["enabled"]
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        ip4={"method":"manual","addresses":["192.0.2.9/255.255.255.0","198.51.100.5/24"],"gateway":"192.0.2.1","dns":["192.0.2.53"],"dnsSearch":["lab.example","test.example"],"ignoreAutoDns":True,"dhcpId":"fixture-client","routes":[{"dest":"203.0.113.0","prefix":"24","nextHop":"192.0.2.1","metric":"40"}]}
        ip6={"method":"manual","addresses":["2001:db8::5/64","2001:db8:1::2/64"],"gateway":"2001:db8::1","dns":["2001:db8::53"],"dnsSearch":["lab.example"],"ignoreAutoDns":True,"dhcpId":"stable-uuid","routes":[{"dest":"2001:db8:2::","prefix":"64","nextHop":"2001:db8::1","metric":"40"}],"privacy":2,"addrGenMode":1}
        ip4["gateway"]="";ip6["gateway"]=""
        result=cli({**request,"action":"edit","draft":{"ipv4":ip4,"ipv6":ip6,"ipv4Options":{"mayFail":False,"ignoreAutoRoutes":True,"neverDefault":True},"ipv6Options":{"mayFail":False,"ignoreAutoRoutes":True,"neverDefault":True}}})
        assert result["ok"] and result["profile"]["version"]=="110",result
        assert result["profile"]["ipv4"]["addresses"]==["192.0.2.9/24","198.51.100.5/24"]
        assert result["profile"]["ipv6"]["routes"]==ip6["routes"] and result["profile"]["ipv6"]["privacy"]==2
        print("NETWORK_PROFILE_WIRE_PASS // DCB, exact PAC source, enterprise typed stdin and explicit no-autoconnect/no-reapply")
    finally:
        if service:service.terminate();service.wait(timeout=3)
        daemon.terminate();daemon.wait(timeout=3)

if __name__=="__main__":
    serve() if "--serve" in sys.argv else harness()
