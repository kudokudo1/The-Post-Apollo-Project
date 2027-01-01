#!/usr/bin/env python3
"""Metadata-only fixtures for exact paired profile labels and native category."""
import json
from pathlib import Path
import subprocess
import sys
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/phone"))
from PhoneNotificationIdentity import resolve

P="11111111-1111-4111-8111-111111111111"
Q="22222222-2222-4222-8222-222222222222"
def observed(profile=P, label="Synthetic iPhone", state="BLUETOOTH_CONNECTED"):
    return {"schema":"post-apollo.phone.device-observation.v0",
            "execution":"READ_ONLY_DEVICE_OBSERVATION","state":state,
            "profileId":profile,"displayName":label,"contentAccessEnabled":False,
            "trustedPhoneLink":"UNVERIFIED"}
def nickname(args, *, observer):
    return {"schema":"post-apollo.phone.nickname-action.v0",
            "execution":"LOCAL_DISPLAY_METADATA","profileId":args[1],"state":"PRESENT",
            "nickname":"Registered Synthetic iPhone","contentAccessEnabled":False,
            "trustedPhoneLink":"UNVERIFIED"}
class Policy(unittest.TestCase):
    def test_paired_exact(self):
        self.assertEqual(resolve(P,observer=observed,nickname=nickname)["name"],"Registered Synthetic iPhone")
        self.assertEqual(resolve(Q,observer=observed,nickname=nickname)["state"],"UNAVAILABLE")
        self.assertEqual(resolve(P,observer=lambda:observed(state="PROFILE_ONLY"),nickname=nickname)["state"],"UNAVAILABLE")
        self.assertEqual(resolve("not-a-profile",observer=observed,nickname=nickname)["state"],"UNAVAILABLE")
        self.assertEqual(resolve(P,observer=observed,nickname=lambda *a,**kw: {})["name"],"Synthetic iPhone")
        self.assertEqual(resolve(P,observer=lambda:observed(label="bad\nname"),nickname=lambda *a,**kw: {})["state"],"UNAVAILABLE")
    def test_js_native_category_and_label(self):
        src=(ROOT/"services/notifications/NotificationNativeIcon.js").read_text()
        facets=(ROOT/"services/notifications/NotificationFacets.js").read_text()
        node=r"""
const vm=require('vm'),assert=require('assert');const [native,facets,p]=process.argv.slice(1);
const n={},f={};vm.runInNewContext(native.replace('.pragma library',''),n);vm.runInNewContext(facets.replace('.pragma library',''),f);
const action=[{identifier:'default',text:'Open conversation'}];
const original='BlueFerry',icon='phone-symbolic';
const message=n.effectiveCategory('generic',original,icon,action);
assert.equal(message,'im.received');
assert.equal(f.facetsFor({source:original,category:message}).domain,'social');
assert.equal(f.facetsFor({source:original,category:n.effectiveCategory('generic',original,icon,[{identifier:'default',text:'Open'}])}).domain,'apps');
assert.equal(n.effectiveCategory('network.error',original,icon,action),'network.error');
assert.equal(n.effectiveCategory('generic','Other',icon,action),'generic');
assert.equal(n.historicalCategory({category:'generic',source:original,appIcon:icon,messagePresentation:true}),'im.received');
assert.equal(n.historicalCategory({category:'generic',source:original,appIcon:icon,messagePresentation:false}),'generic');
assert.equal(n.historicalCategory({category:'generic',source:original,appIcon:icon,messagePresentation:true,inlineReplyOffered:true}),'generic');
assert.equal(n.blueFerryProfileHint(original,icon,{'x-post-apollo-phone-profile-v1':p}),p);
assert.equal(n.blueFerryProfileHint('Other',icon,{'x-post-apollo-phone-profile-v1':p}),'');
assert.equal(n.blueFerryProfileHint(original,icon,{'x-post-apollo-phone-profile-v1':'malformed'}),'');
assert.equal(n.displaySource(original,'Registered Synthetic iPhone'),'Registered Synthetic iPhone');
assert.equal(n.displaySource(original,''),'Phone');
assert.equal(n.displaySource('Other','Wrong label'),'Other');
"""
        subprocess.run(["node","-e",node,src,facets,P],check=True)

if __name__=="__main__": unittest.main()
