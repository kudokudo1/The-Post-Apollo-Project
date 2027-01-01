"""Native GIO local file handoff to an isolated real desktop receiver."""
import json
import io
import base64
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts/soul'))
import canvas_app_handoff as export

with tempfile.TemporaryDirectory() as directory:
    root=Path(directory); runtime=root/'runtime';runtime.mkdir(mode=0o700)
    data=root/'data';apps=data/'applications';apps.mkdir(parents=True)
    config=root/'config';config.mkdir()
    os.environ.update(XDG_RUNTIME_DIR=str(runtime),XDG_DATA_HOME=str(data),XDG_DATA_DIRS=str(root/'empty-data'),XDG_CONFIG_HOME=str(config),XDG_CONFIG_DIRS=str(root/'empty-config'),GIO_USE_VFS='local')
    receipt=root/'receipt.json'; receiver=root/'receiver.py'
    receiver.write_text('from PIL import Image\nimport json,sys,pathlib\nresult=[]\nfor p in sys.argv[1:]:\n    with Image.open(p) as im:result.append({"name":pathlib.Path(p).name,"size":im.size,"pixel":im.getpixel((0,0))})\nopen('+repr(str(receipt))+',"w").write(json.dumps(result))\n')
    ident='org.postapollo.TestArtworkReceiver.desktop'
    (apps/ident).write_text('[Desktop Entry]\nType=Application\nName=Fixture Artwork Receiver\nExec=/usr/bin/python3 '+str(receiver)+' %F\nMimeType=image/png;\nNoDisplay=false\nTerminal=false\n')
    (config/'mimeapps.list').write_text('[Default Applications]\nimage/png='+ident+';\n[Added Associations]\nimage/png='+ident+';\n')
    subprocess.run(['update-desktop-database',str(apps)],check=True)
    import gi
    gi.require_version('Gtk','3.0')
    from gi.repository import Gtk,Gio,GLib
    assert ident in export.admitted_apps(Gio)
    if Gtk.init_check([])[0]:
        original=Gtk.AppChooserDialog.new_for_content_type
        def cancel(*args):
            dialog=original(*args)
            GLib.timeout_add(500,lambda:(dialog.response(Gtk.ResponseType.CANCEL),False)[1]);return dialog
        Gtk.AppChooserDialog.new_for_content_type=cancel
        try:assert export.choose_app() is None
        finally:Gtk.AppChooserDialog.new_for_content_type=original
        assert not (runtime/'post-apollo-soul-app-handoff').exists()
        # Native chooser's default recommended exact application receives OK.
        def select(*args):
            dialog=original(*args)
            GLib.timeout_add(700,lambda:(dialog.response(Gtk.ResponseType.OK),False)[1]);return dialog
        Gtk.AppChooserDialog.new_for_content_type=select
        try:selected=export.choose_app()
        finally:Gtk.AppChooserDialog.new_for_content_type=original
        assert selected==ident,selected
        print('SOUL_APP_CHOOSER_NATIVE_PASS actual GTK selected and canceled')
    else:selected=ident
    meta={'format':'png','width':2,'height':2,'dpi':300,'paper':None,'name':'Fixture'}
    with Image.new('RGBA',(2,2),(20,30,40,128)) as image:
        assert export.handoff(selected,meta,image)=='Fixture Artwork Receiver'
        for _ in range(50):
            if receipt.exists():break
            time.sleep(.1)
        assert json.loads(receipt.read_text())==[{'name':'Artwork.png','size':[2,2],'pixel':[20,30,40,128]}]
        copies=list((runtime/'post-apollo-soul-app-handoff').glob("copy-*"));assert len(copies)==1
        assert copies[0].stat().st_mode&0o077==0
        try:export.handoff('does-not-exist.desktop',meta,image)
        except export.Refused:pass
        else:raise AssertionError('unknown app admitted')
        assert len(list((runtime/'post-apollo-soul-app-handoff').glob("copy-*")))==1
    def framed(w,h,rgba):
        meta={"format":"png","width":w,"height":h,"dpi":96,"paper":None,"name":"Page"}
        tile={"x":0,"y":0,"width":w,"height":h,"rgba":base64.b64encode(bytes(rgba)*w*h).decode()}
        return ("\n".join(json.dumps(v) for v in (meta,tile,{"end":True}))+"\n").encode()
    batch=framed(2,2,(200,20,40,128))+framed(3,1,(10,40,220,255))
    receipt.unlink();result=export.handoff_pages(2,io.BytesIO(batch),lambda:ident);assert result["pages"]==2
    for _ in range(50):
        if receipt.exists():break
        time.sleep(.1)
    assert json.loads(receipt.read_text())==[{"name":"Page-001.png","size":[2,2],"pixel":[200,20,40,128]},{"name":"Page-002.png","size":[3,1],"pixel":[10,40,220,255]}]
    before=set((runtime/'post-apollo-soul-app-handoff').glob("copy-*"))
    try:export.handoff_pages(2,io.BytesIO(batch),lambda:None)
    except export.Refused:pass
    else:raise AssertionError("cancel handed off pages")
    assert set((runtime/'post-apollo-soul-app-handoff').glob("copy-*"))==before
print('SOUL_APP_HANDOFF_NATIVE_PASS genuine GIO receiver, ordered page copies and exact artwork alpha')
