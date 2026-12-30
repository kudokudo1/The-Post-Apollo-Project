"""Synthetic provider and BlueZ replies exercise actual route observation.

Never instantiate a real D-Bus connection or read live phone data.
"""
from pathlib import Path
import sys
import unittest
ROOT=Path(__file__).resolve().parents[2]
for directory in ("services/phone","services/connections/phone"):
    sys.path.insert(0,str(ROOT/directory))
from PhoneDefaultRouteObservation import observe_default_route, _candidate_device
PROFILE="123e4567-e89b-42d3-a456-426614174000"

class Tests(unittest.TestCase):
    def test_provider_route_observation_rejects_stale_and_ambiguous_device(self):
        address="00:11:22:33:44:55"
        path="/org/bluez/hci0/dev_fixture"
        status=dict(api_version=2,daemon=True,phone_profile_id=PROFILE,map=True,pbap=True)
        class Source:
            def owner(self): return ":1.20"
            def status(self,owner): return status
        source=Source()
        def saved(): return PROFILE,address
        def device(_): return ":1.2",path
        candidate=observe_default_route(PROFILE,source=source,binding=saved,device=device)
        self.assertEqual(candidate.provider_owner,":1.20")
        self.assertEqual(candidate.device_path,path)
        status["map"]=False
        self.assertIsNone(observe_default_route(PROFILE,source=source,binding=saved,device=device))
        status["map"]=True
        observations=iter([(":1.2",path),(":1.3",path)])
        self.assertIsNone(observe_default_route(PROFILE,source=source,binding=saved,
                                               device=lambda _:next(observations)))
        props=dict(Address=address,Paired=True,Bonded=True,Connected=True)
        objects={path:{"org.bluez.Device1":props}}
        class Bus:
            def name_has_owner(self,_): return True
            def get_name_owner(self,_): return ":1.2"
            def get_object(self,owner,root,**kw):
                assert owner==":1.2"
                return self
            def GetManagedObjects(self,**kw): return objects
        class API:
            @staticmethod
            def Interface(obj,_): return obj
        bus=Bus()
        self.assertEqual(_candidate_device(address,bus=bus,dbus_api=API),(":1.2",path))
        props["Bonded"]=False
        self.assertIsNone(_candidate_device(address,bus=bus,dbus_api=API))
        props["Bonded"]=True
        objects["/org/bluez/hci1/dev_fixture"]={"org.bluez.Device1":props}
        self.assertIsNone(_candidate_device(address,bus=bus,dbus_api=API))


if __name__=="__main__": unittest.main()
