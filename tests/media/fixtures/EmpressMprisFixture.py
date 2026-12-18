#!/usr/bin/env python3
import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
root = "org.mpris.MediaPlayer2"
player = root + ".Player"
props = "org.freedesktop.DBus.Properties"
name = dbus.service.BusName(root + ".HifiFixture", bus=bus, do_not_queue=True)

class Fixture(dbus.service.Object):
    def __init__(self):
        super().__init__(name, "/org/mpris/MediaPlayer2")
        self.track = "/fixture/TrackA"
    def data(self, interface):
        if interface == root:
            return {"Identity": "Isolated Empress Fixture", "DesktopEntry": "fixture",
                    "CanQuit": False, "CanRaise": False, "HasTrackList": False}
        return {"PlaybackStatus": "Paused", "LoopStatus": "None", "Rate": 1.0,
                "Shuffle": False, "Volume": 0.83, "Position": dbus.Int64(0),
                "Metadata": dbus.Dictionary({"mpris:trackid": dbus.ObjectPath(self.track),
                                             "xesam:title": "Silent Fixture"}, signature="sv"),
                "MinimumRate": 1.0, "MaximumRate": 1.0,
                "CanGoNext": False, "CanGoPrevious": False, "CanPlay": False,
                "CanPause": False, "CanSeek": False, "CanControl": True}
    @dbus.service.method(props, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.data(interface)
    @dbus.service.method(props, in_signature="ss", out_signature="v")
    def Get(self, interface, key):
        return self.data(interface)[key]
    @dbus.service.signal(props, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated):
        pass
    @dbus.service.method("org.postapollo.EmpressFixture", in_signature="", out_signature="")
    def SwitchTrack(self):
        self.track = "/fixture/TrackB"
        self.PropertiesChanged(player, {"Metadata": self.data(player)["Metadata"]}, [])
    @dbus.service.method(props, in_signature="ssv", out_signature="")
    def Set(self, interface, key, value):
        print("MPRIS_SET_FORBIDDEN", interface, key, flush=True)
        raise AssertionError("No MPRIS parameter may be changed by the test")

fixture = Fixture()
print("READY", flush=True)
GLib.MainLoop().run()
