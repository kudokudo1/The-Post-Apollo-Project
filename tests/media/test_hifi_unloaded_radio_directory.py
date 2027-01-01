from pathlib import Path
import sys
import unittest
sys.path.insert(0, str(Path(__file__).resolve().parents[2]/'scripts/media'))
from hifi_radio_directory import search
from headless_mpd import MediaBackendError

ROW = {'lastcheckok':1,'codec':'MP3','stationuuid':'12345678-1234-1234-1234-123456789abc',
       'name':'Fixture Station','url_resolved':'https://radio.example.net/silent-test','countrycode':'US'}

class UnloadedRadioDirectory(unittest.TestCase):
    def test_grant_and_station_metadata_without_player(self):
        calls=[]
        def fetch(params):
            calls.append(params); return [ROW]
        result=search('fixture',permission=lambda:'grant',fetch=fetch)
        self.assertEqual(calls[0]['name'],'fixture')
        row=result['items'][0]
        self.assertEqual(row['ref']['id'],ROW['stationuuid'])
        self.assertNotIn('url',row)
        self.assertFalse(row['playback']['available'])

    def test_offline_and_revocation(self):
        calls=[]
        with self.assertRaises(MediaBackendError):
            search('fixture',permission=lambda:None,fetch=lambda p:calls.append(p))
        self.assertEqual(calls,[])
        grant=['one']
        def fetch(params):
            calls.append(params); grant[0]='two'; return [ROW]
        with self.assertRaises(MediaBackendError):
            search('fixture',permission=lambda:grant[0],fetch=fetch)
        self.assertEqual(len(calls),1)

if __name__=='__main__': unittest.main()
