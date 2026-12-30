#!/usr/bin/env python3
"""Synthetic D-Bus group notification only, on fixture's private session."""
import os,sys,json,dbus
if os.environ.get('PA_GROUP_PRIVATE')!='YES_SYNTHETIC_ONLY':sys.exit(3)
assert len(sys.argv)==2
media=json.loads(sys.argv[1]);assert media['groupId']=='g1'
bus=dbus.SessionBus();iface='org.freedesktop.Notifications';proxy=dbus.Interface(bus.get_object(iface,'/org/freedesktop/Notifications'),iface)
proxy.Notify('Synthetic messenger',dbus.UInt32(0),'phone-symbolic','Native live group','Synthetic group body',dbus.Array([],signature='s'),dbus.Dictionary({'category':'im.received','x-post-apollo-group-id':'g1','x-post-apollo-group-name':'Synthetic group','x-post-apollo-sender-id':'member1','x-post-apollo-sender-name':'Synthetic sender','x-post-apollo-group-media-v1':sys.argv[1]},signature='sv'),dbus.Int32(12000))
print('GROUP_NATIVE_DELIVERY',flush=True)
