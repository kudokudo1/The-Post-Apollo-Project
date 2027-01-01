"""No compositor required: the summary must never certify partial/fallback runs."""
import unittest
from run_full_shell import summarize, marker

LOG='''STARTUP_MILESTONE // top-assigned // from-first-ms=0
STARTUP_MILESTONE // camera // from-first-ms=1
STARTUP_MILESTONE // event-loop // from-first-ms=100
STARTUP_MILESTONE // top-frame // from-first-ms=140
STARTUP_MILESTONE // dock-frame // from-first-ms=200
STARTUP_MILESTONE // rails-ready // from-first-ms=201
WIDGET_LIFECYCLE // shell // event-loop // ms=900
WIDGET_LIFECYCLE // shell // rails-rendered // ms=1001
POST APOLLO STARTUP FRAME // 75% // terminal=False
POST APOLLO STARTUP FRAME // 100% // terminal=True
measured terminal receipt handed to Apollo
[window 0x123][gui thread] syncAndRender: frame rendered in 10ms, polish=1, sync=2, render=3, swap=4, perWindowFrameDelta=17
'''
class Evidence(unittest.TestCase):
    def summary(self,log=LOG,**kwargs):
        return summarize(log,variant="baseline",elapsed_ms=1200,exit_code=kwargs.get("code",0),timed_out=kwargs.get("timeout",False))
    def test_valid(self):
        result=self.summary();self.assertTrue(result['ready']);self.assertEqual(result['eventLoopToRailsMs'],101)
        self.assertEqual(result['sceneTiming']['maxFrameMs'],10)
        self.assertEqual(result['sceneTiming']['maxRenderMs'],3)
    def test_refusals(self):
        for log in (LOG.replace('terminal=True','terminal=False'),LOG.replace('measured terminal receipt handed to Apollo',''),LOG+'STARTUP OVERLAY UNAVAILABLE: fake',LOG.replace('rails-ready // from-first-ms=201','rails-ready // from-first-ms=99'),LOG.replace('STARTUP_MILESTONE // dock-frame','STARTUP_MILESTONE // private')):
            self.assertFalse(self.summary(log)['ready'])
        self.assertFalse(self.summary(code=1)['ready']);self.assertFalse(self.summary(timeout=True)['ready'])
    def test_privacy_and_duplicates(self):
        r=self.summary(LOG+'\nSTARTUP_MILESTONE // private-title // from-first-ms=999\nsecret=personal\nmodule "QtWebEngine" is not installed')
        self.assertNotIn('private-title',str(r)); self.assertNotIn('secret',str(r)); self.assertEqual(r['missingQmlModules'],['QtWebEngine'])
        self.assertIsNone(marker('FULL_GIT_DOCK_HANDLER {"wallMs":1}\nFULL_GIT_DOCK_HANDLER {"wallMs":2}', 'FULL_GIT_DOCK_HANDLER'))
        self.assertEqual(marker('FULL_GIT_DOCK_HANDLER {"wallMs":1}', 'FULL_GIT_DOCK_HANDLER'),{'wallMs':1})
if __name__=='__main__':unittest.main()
