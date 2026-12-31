"""Real libnm verification plus synthetic exact profile owner transaction."""
from test_wifi_profiles import p, v, profile, PATH, UUID
from gi.repository import NM, GLib
import unittest

DEV="/org/freedesktop/NetworkManager/Devices/9"
PORT="/org/freedesktop/NetworkManager/Settings/24"
MAC="02:AA:BB:CC:DD:91"
def bridge():
    s=profile("bridge")
    s["connection"]["interface-name"]=v("s","br-fixture")
    s["bridge"]={"vlan-filtering":v("b",True)}
    return s

class Backend:
    owner=":1.23"
    def __init__(self):self.rows={PATH:(bridge(),42)};self.active=set();self.calls=[]
    def paths(self):return list(self.rows)
    def active_paths(self):return self.active.copy()
    def read(self,path,active):s,n=self.rows[path];return p.groups(p.encode(s)),n
    def ethernet_devices(self):return [{"path":DEV,"name":"fixture-eth","ready":True,"active":False,"permanentMac":MAC}]
    def update(self,path,version,settings):assert self.rows[path][1]==version;self.rows[path]=(p.groups(settings),version+1);self.calls.append(("update",path))
    def update_enterprise(self,path,version,settings):assert self.rows[path][1]==version;self.rows[path]=(p.groups(settings),version+1);self.calls.append(("blocked-update",path))
    def add(self,settings):self.rows[PORT]=(p.groups(settings),1);self.calls.append(("blocked-add",PORT));return PORT
    def req(self,action,**kw):return {"action":action,"path":PATH,"owner":self.owner,"id":UUID,"version":str(self.rows[PATH][1]),**kw}
    def member(self,operation,draft,member=None):return p.execute(self.req("controller-member",operation=operation,draft=draft,**({"member":{k:member[k] for k in ("owner","path","id","version")}} if member else {})),self)
    def add_draft(self):return {"devicePath":DEV,"deviceName":"fixture-eth","deviceMac":MAC,"name":"Fixture bridge port","mtu":1500}

class Test(unittest.TestCase):
    def test_bridge_actual_ranges_and_full_readback(self):
        b=Backend();row=p.execute({"action":"list","type":"bridge"},b)["profiles"][0];self.assertEqual(row["link"]["ageingTime"],300);self.assertEqual(row["link"]["ranges"]["priority"],[0,65535]);self.assertEqual(row["members"],[])
        d={"interfaceName":"br-test","ageingTime":320,"multicastSnooping":False,"stp":True,"priority":4096,"forwardDelay":16,"helloTime":2,"maxAge":20,"groupForwardMask":8}
        saved=p.execute(b.req("edit",draft={"link":d}),b)["profile"]
        self.assertEqual({k:saved["link"][k] for k in d},d);self.assertTrue(p.value(b.rows[PATH][0]["bridge"],"vlan-filtering"));self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.rows[PATH][0])).verify())
        with self.assertRaises(p.Refused):p.execute(b.req("edit",draft={"link":{"forwardDelay":31}}),b)
        self.assertEqual(len(b.calls),1)
    def test_member_add_edit_detach_same_uuid(self):
        b=Backend();added=b.member("add",b.add_draft());r=added["profile"]["members"][0];uid=r["id"];self.assertEqual(r["association"],"uuid");self.assertFalse(p.value(b.rows[PORT][0]["connection"],"autoconnect"));self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.rows[PORT][0])).verify())
        with self.assertRaises(p.Refused):b.member("add",b.add_draft())
        edited=b.member("edit",{"name":"Edited exact port","mtu":1600},r);r2=edited["profile"]["members"][0];self.assertEqual(r2["id"],uid);self.assertEqual(r2["mtu"],1600)
        with self.assertRaises(p.Refused):b.member("detach",{"confirmed":True},r)
        b.active={PORT}
        with self.assertRaises(p.Refused):b.member("detach",{"confirmed":True},r2)
        b.active.clear();detached=b.member("detach",{"confirmed":True},r2);self.assertEqual(detached["profile"]["members"],[]);self.assertEqual(detached["member"]["id"],uid);self.assertIn(PORT,b.rows);self.assertFalse(p.value(b.rows[PORT][0]["connection"],"autoconnect"));self.assertEqual(b.calls,[("blocked-add",PORT),("blocked-update",PORT),("blocked-update",PORT)])
    def test_name_reference_readonly_and_rename_guard(self):
        b=Backend();r=b.member("add",b.add_draft())["profile"]["members"][0];s,n=b.rows[PORT];s["connection"]["controller"]=s["connection"]["master"]=v("s","br-fixture");b.rows[PORT]=s,n+1
        row=p.execute({"action":"list","type":"bridge"},b)["profiles"][0];self.assertEqual(row["members"][0]["association"],"interface");self.assertFalse(row["members"][0]["editable"])
        with self.assertRaises(p.Refused):p.execute(b.req("edit",draft={"link":{"interfaceName":"other-br"}}),b)
        with self.assertRaises(p.Refused):b.member("detach",{"confirmed":True},row["members"][0])
        self.assertEqual(len(b.calls),1)

if __name__=="__main__":unittest.main()
