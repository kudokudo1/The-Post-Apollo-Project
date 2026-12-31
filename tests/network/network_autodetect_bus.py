#!/usr/bin/python3
"""Private fake services for native Quickshell observers (never the host bus)."""
import os, sys, time, dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
assert os.environ.get("PA_PRIVATE_NETWORK_BUS")=="1"
DBusGMainLoop(set_as_default=True)
bus=dbus.SystemBus()
nm=dbus.service.BusName("org.freedesktop.NetworkManager",bus)
blue=dbus.service.BusName("org.bluez",bus)
M="org.freedesktop.NetworkManager"
D=M+".Device"
W=D+".Wired"
F=D+".Wireless"
P="org.freedesktop.DBus.Properties"
O="org.freedesktop.DBus.ObjectManager"
A="org.bluez.Adapter1"
B="org.bluez.Device1"
N="/org/freedesktop/NetworkManager"
WP=N+"/Devices/1"
AP="/org/bluez/hci0"
BP=AP+"/dev_00_11_22_33_44_55"
def path(v):return dbus.ObjectPath(v)
def arr(v=(),sig="o"):return dbus.Array(v,signature=sig)
def b(v):return dbus.Boolean(v)
def u(v):return dbus.UInt32(v)
def dic(v):return dbus.Dictionary(v,signature="sv")
class Obj(dbus.service.Object):
    def __init__(self,name,p,props):super().__init__(name,p);self.p=p;self.props=props
    @dbus.service.method(P,in_signature="s",out_signature="a{sv}")
    def GetAll(self,i):return dic(self.props.get(i,{}))
    @dbus.service.method(P,in_signature="ss",out_signature="v")
    def Get(self,i,k):return self.props[i][k]
    @dbus.service.method(P,in_signature="ssv")
    def Set(self,i,k,v):raise dbus.exceptions.DBusException("fixture refuses mutation")
    @dbus.service.signal(P,signature="sa{sv}as")
    def PropertiesChanged(self,iface,changed,invalidated):pass
    def change(self,i,**kw):self.props[i].update(kw);self.PropertiesChanged(i,dic(kw),arr(sig="s"))
class Manager(Obj):
    @dbus.service.method(M,in_signature="a{sa{sv}}oo",out_signature="oo")
    def AddAndActivateConnection(self,settings,dev,ap):
        print("UNEXPECTED_ACTIVATION",flush=True);raise dbus.exceptions.DBusException("fixture refuses activation")
    @dbus.service.method(M,in_signature="ooo",out_signature="o")
    def ActivateConnection(self,settings,dev,ap):
        print("UNEXPECTED_ACTIVATION",flush=True);raise dbus.exceptions.DBusException("fixture refuses activation")
    @dbus.service.method(M,out_signature="ao")
    def GetDevices(self):return self.props[M]["Devices"]
    @dbus.service.method(M,out_signature="ao")
    def GetAllDevices(self):return self.GetDevices()
    @dbus.service.signal(M,signature="o")
    def DeviceAdded(self,p):pass
    @dbus.service.signal(M,signature="o")
    def DeviceRemoved(self,p):pass
class Settings(Obj):
    @dbus.service.method(M+".Settings",out_signature="ao")
    def ListConnections(self):return arr()
class Objects(Obj):
    @dbus.service.method(O,out_signature="a{oa{sa{sv}}}")
    def GetManagedObjects(self):return dbus.Dictionary({path(p):dbus.Dictionary({i:dic(v) for i,v in item.props.items()},signature="sa{sv}") for p,item in self.objects.items()},signature="oa{sa{sv}}")
    @dbus.service.signal(O,signature="oa{sa{sv}}")
    def InterfacesAdded(self,p,iface):pass
    @dbus.service.signal(O,signature="oas")
    def InterfacesRemoved(self,p,iface):pass
    def add(self,p,props):
        item=Obj(blue,p,props);self.objects[p]=item;self.InterfacesAdded(path(p),dbus.Dictionary({i:dic(v) for i,v in props.items()},signature="sa{sv}"));return item
    def remove(self,p):
        item=self.objects.pop(p);self.InterfacesRemoved(path(p),arr(list(item.props),"s"));item.remove_from_connection()
manager=Manager(nm,N,{M:{"Devices":arr(),"AllDevices":arr(),"ActiveConnections":arr(),"State":u(20),"Connectivity":u(1),"NetworkingEnabled":b(True),"WirelessEnabled":b(True),"WirelessHardwareEnabled":b(True),"ConnectivityCheckAvailable":b(False),"ConnectivityCheckEnabled":b(False),"PrimaryConnection":path("/"),"Version":"1.54"}})
settings=Settings(nm,N+"/Settings",{M+".Settings":{"Connections":arr(),"Hostname":"fictional"}})
obj=Objects(blue,"/",{});obj.objects={}
base={D:{"Interface":"fixture0","IpInterface":"fixture0","DeviceType":u(1),"InterfaceFlags":u(1),"State":u(30),"StateReason":dbus.Struct((u(30),u(0))),"Managed":b(True),"Autoconnect":b(False),"HwAddress":"00:11:22:33:44:55","ActiveConnection":path("/"),"AvailableConnections":arr(),"Ip4Config":path("/"),"Ip6Config":path("/"),"Driver":"fixture"}}
base[W]={"Carrier":b(False),"Speed":u(0),"HwAddress":"00:11:22:33:44:55","PermHwAddress":"00:11:22:33:44:55"}
class Wifi(Obj):
    @dbus.service.method(F,in_signature="a{sv}")
    def RequestScan(self,options):
        print("SCAN_REQUESTED",flush=True)
        if os.environ.get("PA_PRIVATE_NETWORK_CONTINUOUS_FIXTURE")=="1":
            self.scan_count=getattr(self,"scan_count",0)+1
            print("SCAN_WITNESS",self.scan_count,int(time.time()*1000),flush=True)
            def completed():
                self.change(F,LastScan=dbus.Int64(int(time.clock_gettime(time.CLOCK_BOOTTIME)*1000)))
                if self.scan_count>=2 and len(self.props[F]["AccessPoints"])==1:add_refresh_ap()
                if self.scan_count>=3:ap.change(FI,Strength=dbus.Byte(83))
            after(250,completed)
    @dbus.service.method(F,out_signature="ao")
    def GetAccessPoints(self):return self.props[F]["AccessPoints"]
    @dbus.service.method(F,out_signature="ao")
    def GetAllAccessPoints(self):return self.GetAccessPoints()
    @dbus.service.signal(F,signature="o")
    def AccessPointAdded(self,p):pass
    @dbus.service.signal(F,signature="o")
    def AccessPointRemoved(self,p):pass
WF=N+"/Devices/2"
FP=N+"/AccessPoint/1"
FI=M+".AccessPoint"
def add_wifi():
    global wifi
    props={D:dict(base[D]),F:{"AccessPoints":arr(),"ActiveAccessPoint":path("/"),"HwAddress":"00:11:22:33:44:77","PermHwAddress":"00:11:22:33:44:77","Mode":u(2),"Bitrate":u(0),"WirelessCapabilities":u(0x3f),"LastScan":dbus.Int64(-1)}}
    props[D].update({"Interface":"fixturewifi0","DeviceType":u(2)})
    wifi=Wifi(nm,WF,props)
    paths=arr([*manager.GetDevices(),path(WF)]);manager.change(M,Devices=paths,AllDevices=paths);manager.DeviceAdded(path(WF))
def add_ap():
    global ap
    ap=Obj(nm,FP,{FI:{"Ssid":dbus.ByteArray(b"Fixture secured access point"),"HwAddress":"00:11:22:33:44:99","Flags":u(1),"WpaFlags":u(0),"RsnFlags":u(0x108),"Frequency":u(2412),"Mode":u(2),"MaxBitrate":u(54000),"Strength":dbus.Byte(64),"LastSeen":dbus.Int32(1)}})
    wifi.change(F,AccessPoints=arr([path(FP)]));wifi.AccessPointAdded(path(FP))
def add_refresh_ap():
    global ap2
    p=N+"/AccessPoint/2"
    ap2=Obj(nm,p,{FI:{"Ssid":dbus.ByteArray(b"Fixture refreshed access point"),"HwAddress":"00:11:22:33:44:AA","Flags":u(0),"WpaFlags":u(0),"RsnFlags":u(0),"Frequency":u(2437),"Mode":u(2),"MaxBitrate":u(54000),"Strength":dbus.Byte(58),"LastSeen":dbus.Int32(1)}})
    wifi.change(F,AccessPoints=arr([*wifi.GetAccessPoints(),path(p)]));wifi.AccessPointAdded(path(p))
def remove_ap():
    wifi.change(F,AccessPoints=arr());wifi.AccessPointRemoved(path(FP));ap.remove_from_connection()
def remove_wifi():
    paths=arr([p for p in manager.GetDevices() if p!=path(WF)]);manager.change(M,Devices=paths,AllDevices=paths);manager.DeviceRemoved(path(WF));wifi.remove_from_connection()
def add_wire():
    global wire
    wire=Obj(nm,WP,{i:dict(v) for i,v in base.items()});paths=arr([*manager.GetDevices(),path(WP)]);manager.change(M,Devices=paths,AllDevices=paths);manager.DeviceAdded(path(WP))
def add_bt():
    global adapter, device
    adapter=obj.add(AP,{A:{"Address":"00:11:22:33:44:55","Alias":"Fixture radio","Name":"Fixture radio","Powered":b(True),"Discovering":b(False),"Discoverable":b(False),"Pairable":b(False),"DiscoverableTimeout":u(0),"PairableTimeout":u(0),"UUIDs":arr(sig="s")}})
    device=obj.add(BP,{B:{"Adapter":path(AP),"Address":"00:11:22:33:44:66","Alias":"Fixture headphones","Name":"Fixture headphones","Icon":"audio-headphones","Paired":b(True),"Bonded":b(True),"Connected":b(False),"Trusted":b(False),"Blocked":b(False),"ServicesResolved":b(False),"UUIDs":arr(sig="s")}})
def set_wire():
    wire.change(D,InterfaceFlags=u(0x10003),State=u(100),StateReason=dbus.Struct((u(100),u(0))))
    wire.change(W,Carrier=b(True),Speed=u(1000))
def off_wire():
    wire.change(D,InterfaceFlags=u(1),State=u(30),StateReason=dbus.Struct((u(30),u(0))))
    wire.change(W,Carrier=b(False),Speed=u(0))
def remove_wire():
    paths=arr([p for p in manager.GetDevices() if p!=path(WP)]);manager.change(M,Devices=paths,AllDevices=paths);manager.DeviceRemoved(path(WP));wire.remove_from_connection()
def after(ms,fn):
    GLib.timeout_add(ms,lambda:(fn(),False)[1])
# Initial enumeration of hardware without carrier; later real D-Bus signals.
add_wire();add_bt();add_wifi()
if os.environ.get("PA_PRIVATE_NETWORK_CONTINUOUS_FIXTURE")=="1":
    add_ap()
elif os.environ.get("PA_PRIVATE_NETWORK_AP_FIXTURE")=="1":
    add_ap()
    after(9000,remove_ap)
else:
    after(5000,set_wire)
    after(6500,lambda:device.change(B,Connected=b(True)))
    after(8000,lambda:adapter.change(A,Powered=b(False)))
    after(9500,off_wire)
    after(10500,lambda:manager.change(M,WirelessEnabled=b(False)))
    after(11000,lambda:obj.remove(BP))
    after(11500,remove_wifi)
    after(12500,remove_wire)
    after(14000,lambda:obj.remove(AP))
    after(16000,add_wire)
    after(16500,add_bt)
    after(17000,add_wifi)
    after(18000,lambda:manager.change(M,WirelessEnabled=b(True)))
print("PRIVATE_NETWORK_BUS_READY",flush=True)
GLib.MainLoop().run()
