import json
import sys
from pathlib import Path
p=Path(sys.argv[1])
if '--verify' in sys.argv:
    vol=json.loads((p/'px5-card-volume-v1.json').read_text())['id']
    assert not (p/'hi-fi-library-favorites.json').exists()
    rows=json.loads((p/'save-card-volumes'/vol/'hi-fi-library-favorites.json').read_text())['tracks']
    assert any(row['title']=='Written on Card' for row in rows)
    assert not any(row['title']=='Refused outside mount' for row in rows)
    print('PX5_CARD_VOLUME_WRITE_PASS')
else:
    (p/'hi-fi-radio-favorites.json').write_text(json.dumps({'version':1,'stations':[{'id':'11111111-1111-1111-1111-111111111111','title':'Fixture Radio','artist':''}]}))
    (p/'hi-fi-library-favorites.json').write_text(json.dumps({'version':1,'tracks':[{'folder':'/test-only','path':'/test-only/silent.ogg','title':'Fixture Silent Track'}]}))
    (p/'hi-fi-docked-layout-v1.json').write_text(json.dumps({'version':1,'output':'FIXTURE-OTHER','width':2200,'height':1400,'caseHeight':400,'top':0,'x':120,'y':30,'tick':67,'locks':{'dimension':False,'position':False},'open':{'optical':True,'px6':False,'px7':False,'receiver':False,'tray':True}}))
