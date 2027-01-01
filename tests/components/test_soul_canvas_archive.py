import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import importlib.util
import io
from PIL import Image

SCRIPT=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"


class CanvasArchiveTest(unittest.TestCase):
    def test_direct_import_resolves_exact_sibling_file_target(self):
        # A direct spec load does not add the owner's directory to sys.path.
        # Use a fresh isolated interpreter so an earlier test cannot mask it.
        code = (
            "import importlib.util, pathlib, sys\n"
            "script = pathlib.Path(sys.argv[1]).resolve()\n"
            "spec = importlib.util.spec_from_file_location('canvas_archive', script)\n"
            "owner = importlib.util.module_from_spec(spec)\n"
            "spec.loader.exec_module(owner)\n"
            "assert pathlib.Path(owner.FileTarget.__file__).resolve() == script.with_name('canvas_file_target.py')\n"
        )
        proc = subprocess.run([sys.executable, "-I", "-B", "-c", code, str(SCRIPT)], capture_output=True, text=True)
        self.assertEqual(proc.returncode, 0, proc.stderr)

    def test_file_object_managed_asset_placement_and_strict_archive(self):
        spec=importlib.util.spec_from_file_location("canvas_archive",SCRIPT);owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)
        with tempfile.TemporaryDirectory() as td:
            old=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=td
            try:
                raw=io.BytesIO();Image.new("RGBA",(16,8),(14,32,255,128)).save(raw,"PNG")
                imported=owner.admit_picture(raw.getvalue());rect={"version":1,"revision":2,"x":9,"y":12,"width":32,"height":16}
                mark=dict(imported["image"],object=rect)
                layer={"id":"layer-1","name":"File Object","visible":True,"opacity":50,"storageType":"file-object","content":[mark]}
                board={"version":2,"name":"Managed source","x":0,"y":0,"width":64,"height":48,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":96,"unit":"px","colorExpression":"RGB","project":1,"paperColor":None},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
                saved=owner.run({"operation":"save","source":None,"document":board})["entry"]
                opened=owner.run({"operation":"open","ref":saved["ref"]});self.assertEqual(opened["entry"]["document"],board);self.assertEqual(opened["assetSources"][mark["sha256"]],imported["source"])
                frame={"width":64,"height":48,"paperColor":None,"layers":[{"id":"layer-1","opacity":50,"blendMode":"normal","folderId":"","refs":[0],"storageType":"file-object"}],"folders":[]}
                timeline={"version":1,"enabled":True,"paused":False,"frames":[frame],"marks":[mark]}
                owner.timelapse_record(timeline)
                for invalid in (dict(layer,storageType="vector"),dict(layer,content=[mark,mark]),dict(layer,content=[dict(mark,object=dict(rect,revision=0))]),dict(layer,content=[dict(mark,object=dict(rect,x=1000000))]),dict(layer,content=[dict(mark,object=dict(rect,width=1.5))]),dict(layer,linkGroupId="link-1")):
                    with self.assertRaises(owner.Refused):owner.run({"operation":"save","source":None,"document":dict(board,layers=[invalid])})
                affine=dict(rect,version=2,angle=90,flipX=True,flipY=False);amark=dict(mark,object=affine)
                advanced=dict(board,layers=[dict(layer,content=[amark])],timelapse=dict(timeline,marks=[amark]))
                entry=owner.run({"operation":"save","source":None,"document":advanced})["entry"]
                opened=owner.run({"operation":"open","ref":entry["ref"]})
                self.assertEqual(opened["entry"]["document"],advanced)
                self.assertEqual(opened["assetSources"][mark["sha256"]],imported["source"])
                for wrong in (dict(affine,angle=180),dict(affine,angle=True),dict(affine,flipX=1),dict(affine,version=1),dict(affine,extra=1)):
                    with self.assertRaises(owner.Refused):owner.run({"operation":"save","source":None,"document":dict(board,layers=[dict(layer,content=[dict(mark,object=wrong)])])})
                path=owner.read_asset(owner.folder(False),mark);path.write_bytes(b"bad")
                with self.assertRaises(owner.Refused):owner.run({"operation":"open","ref":saved["ref"]})
            finally:
                if old is None:os.environ.pop("XDG_DATA_HOME",None)
                else:os.environ["XDG_DATA_HOME"]=old

    def test_ruler_frame_guides_exact_cold_and_malformed_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            ruler={"version":1,"kind":"ruler","points":[[-12,20],[90,23]],"snap":True}
            frame={"version":1,"kind":"frame","points":[[8,8],[90,70]],"snap":False}
            a={"id":"layer-1","name":"Ruler","visible":True,"opacity":100,"storageType":"ruler-frame","content":[],"rulerFrame":ruler}
            b={"id":"layer-2","name":"Frame","visible":True,"opacity":80,"storageType":"ruler-frame","content":[],"rulerFrame":frame}
            board={"version":1,"name":"Guide","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[a,b],"selectedLayerId":"layer-2","nextLayerId":3}
            saved=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":saved["ref"]})["entry"]["document"],board)
            for invalid in (dict(b,rulerFrame=dict(frame,snap=True)),dict(b,rulerFrame=dict(frame,points=[[1,1],[1,5]])),dict(b,rulerFrame=dict(frame,points=[[True,1],[7,5]])),dict(b,mask={"version":1,"enabled":True,"content":[]})):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(board,layers=[a,invalid])})["ok"])

    def test_soft_edge_pen_pencil_eraser_pixel_exact_archive(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            marks=[{"kind":"stroke","tool":tool,"color":"#ff0000","width":3,"opacity":100,"points":[[10,10],[20,20]],"softEdge":True} for tool in ("pen","pencil","eraser","pixel")]
            layer={"id":"layer-1","name":"Soft","visible":True,"opacity":100,"content":marks}
            board={"version":1,"name":"Soft edge","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for change in ({"softEdge":False},{"softEdge":1},{"tool":"stamp"},{"tool":"brush"},{"tool":"pixel","points":[[0,0],[8192,0]]}):
                bad=dict(board,layers=[dict(layer,content=[dict(marks[0],**change)])])
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_stabilizer_and_soft_edge_exact_cold_reopen(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            mark={"kind":"stroke","tool":"brush","color":"#ff0000","width":5,"opacity":100,"points":[[10,10],[20,18.5],[30,30]],"stabilizer":85,"softEdge":False,"brush":{"hardness":1,"density":75}}
            layer={"id":"layer-1","name":"Brush","visible":True,"opacity":100,"content":[mark]}
            board={"version":1,"name":"Stabilizer","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for change in ({"stabilizer":0},{"stabilizer":101},{"stabilizer":True},{"softEdge":True},{"softEdge":0},{"tool":"pixel"}):
                bad=dict(board,layers=[dict(layer,content=[dict(mark,**change)])])
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_logical_hard_stroke_recipe_cold_reopen(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            stroke={"kind":"stroke","tool":"pen","color":"#ff0000","width":1.5,"opacity":100,"points":[[10,10],[30,30]],"antialias":False}
            layer={"id":"layer-1","name":"Hard","visible":True,"opacity":100,"content":[stroke]}
            board={"version":1,"name":"Hard stroke","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for change in ({"antialias":True},{"antialias":0},{"tool":"pixel"},{"tool":"figure"},{"tool":"eraser","gridEraser":True},{"points":[[0,0],[0,1000000],[0,0]],"width":1000}):
                bad=dict(board,layers=[dict(layer,content=[dict(stroke,**change)])])
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_reference_role_exact_cold_reopen(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            layer={"id":"layer-1","name":"Lineart","visible":True,"opacity":100,"referenceLayer":True,"content":[{"kind":"stroke","tool":"pen","color":"#000000","width":1,"opacity":100,"points":[[10,10],[30,30]]}]}
            target={"id":"layer-2","name":"Color","visible":True,"opacity":100,"content":[]}
            board={"version":1,"name":"Reference","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer,target],"selectedLayerId":"layer-2","nextLayerId":3}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for bad in (1,"true",None):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(board,layers=[dict(layer,referenceLayer=bad),target])})["ok"])

    def test_fractional_large_brush_width_exact_cold_roundtrip(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            marks=[{"kind":"stroke","tool":tool,"color":"#ff0000","width":size,"opacity":100,"points":[[600,600]]} for tool in ("pen","pencil","brush","eraser","spray") for size in (1.5,1000)]
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":marks}
            board={"version":1,"name":"Widths","x":20,"y":30,"size":1200,"worldWidth":2000,"worldHeight":2000,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for tool,size in (("pen",1.25),("brush",1001),("pixel",1.5),("pixel",4),("line",1000)):
                bad=dict(board,layers=[dict(layer,content=[dict(marks[0],tool=tool,width=size)])])
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_halftone_single_channel_tone_recipe_and_timelapse(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            tone={"version":1,"spacing":8,"size":100,"angle":45,"shape":"circle","originX":0,"originY":0}
            patch={"kind":"raster-patch","x":10,"y":10,"width":1,"height":1,"runs":[[0,0,1,0,0,0,127]]}
            l={"id":"layer-1","name":"Halftone","visible":True,"opacity":100,"storageType":"halftone","coverageTint":"#ff0000","halftoneRecipe":tone,"content":[patch]}
            frame={"width":120,"height":120,"paperColor":None,"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0],"storageType":"halftone","coverageTint":"#ff0000","halftoneRecipe":tone}],"folders":[]}
            board={"version":1,"name":"Halftone","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[l],"selectedLayerId":"layer-1","nextLayerId":2,"timelapse":{"version":1,"enabled":False,"paused":False,"marks":[patch],"frames":[frame]}}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for invalid in (dict(l,halftoneRecipe=dict(tone,spacing=0)),dict(l,halftoneRecipe=dict(tone,shape="noise")),dict(l,storageType="coverage8"),dict(l,content=[dict(patch,runs=[[0,0,1,10,0,0,127]])]),{k:v for k,v in l.items() if k!="halftoneRecipe"}):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(board,layers=[invalid])})["ok"])

    def test_optional_iss_guide_choice_round_trip(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            board={"version":1,"name":"ISS Guide","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"skyGuide":{"mode":"fixed","lat":-18,"lon":8,"utc":"2026-12-30T19:00:00"},"skyIss":True}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            self.assertFalse(call({"operation":"save","source":None,"document":dict(board,skyIss="true")})["ok"])

    def test_linked_layer_groups_cold_reopen_and_dormant_singleton(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            first={"id":"layer-1","name":"First","visible":True,"opacity":100,"linkGroupId":"link-1","content":[]}
            second=dict(first,id="layer-2",name="Second")
            board={"version":1,"name":"Linked Layers","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[first,second],"selectedLayerId":"layer-1","nextLayerId":3,"nextLinkGroupId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            single=dict(board,name="Single",layers=[first])
            entry=call({"operation":"save","source":None,"document":single})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],single)
            for invalid in (dict(board,nextLinkGroupId=1),dict(board,layers=[dict(first,linkGroupId="layer-1")]),dict(board,layers=[dict(first,linkGroupId="link-2")]),{k:v for k,v in board.items() if k!="nextLinkGroupId"}):
                self.assertFalse(call({"operation":"save","source":None,"document":invalid})["ok"])

    def test_perspective_stage_and_box_exact_relationship(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                return json.loads(subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True).stdout)
            stage=dict(id="layer-1",name="Stage",visible=True,opacity=75,content=[],storageType="perspective3d",perspective3d=dict(version=1,role="stage",x=.5,y=.56,scale=.55,yaw=35,pitch=22,roll=0,fov=55,distance=5,width=364,depth=273,divX=8,divZ=6))
            box=dict(id="layer-2",name="Box",visible=False,opacity=40,content=[],storageType="perspective3d",perspective3d=dict(version=1,role="box",stageId="layer-1",x=0,y=0,z=0,width=100,height=100,depth=100))
            plane=dict(id="layer-3",name="Plane",visible=True,opacity=60,content=[],storageType="perspective3d",perspective3d=dict(version=1,role="plane",stageId="layer-1",x=20,y=0,z=0,width=140,depth=120,divX=9,divZ=5))
            doc=dict(version=1,name="Perspective",x=20,y=30,size=120,worldWidth=960,worldHeight=720,camera=dict(x=0,y=0,zoom=1),content=[],layers=[stage,box,plane],selectedLayerId="layer-2",nextLayerId=4)
            entry=call(dict(operation="save",source=None,document=doc))["entry"]
            self.assertEqual(call(dict(operation="open",ref=entry["ref"]))["entry"]["document"],doc)
            rotated=dict(plane,perspective3d=dict(plane["perspective3d"],rotationX=35.5,rotationY=24,rotationZ=0))
            explicit=dict(doc,layers=[stage,box,rotated],classicPerspectiveTargetId="layer-3")
            ref=call(dict(operation="save",source=None,document=explicit))["entry"]["ref"]
            self.assertEqual(call(dict(operation="open",ref=ref))["entry"]["document"],explicit)
            panned=dict(stage,perspective3d=dict(stage["perspective3d"],panRight=.8,panUp=-.45))
            panned_doc=dict(explicit,layers=[panned,box,rotated])
            panned_ref=call(dict(operation="save",source=None,document=panned_doc))["entry"]["ref"]
            self.assertEqual(call(dict(operation="open",ref=panned_ref))["entry"]["document"],panned_doc)
            self.assertFalse(call(dict(operation="save",source=None,document=dict(explicit,layers=[dict(stage,perspective3d=dict(stage["perspective3d"],panRight=1)),box,rotated])))["ok"])
            bank=dict(version=1,nextId=2,views=[dict(id=1,pose=dict(yaw=35,pitch=-22,roll=0,fov=55,distance=6,panRight=.8,panUp=-.45))])
            stage_views=dict(panned,perspective3d=dict(panned["perspective3d"],cameraViews=bank))
            view_doc=dict(explicit,layers=[stage_views,box,rotated])
            view_ref=call(dict(operation="save",source=None,document=view_doc))["entry"]["ref"]
            self.assertEqual(call(dict(operation="open",ref=view_ref))["entry"]["document"],view_doc)
            invalid=dict(bank,views=[dict(id=1,pose=dict(yaw=999,pitch=-22,roll=0,fov=55,distance=6))])
            self.assertFalse(call(dict(operation="save",source=None,document=dict(explicit,layers=[dict(stage_views,perspective3d=dict(stage_views["perspective3d"],cameraViews=invalid)),box,rotated])))["ok"])
            for bad in (dict(explicit,classicPerspectiveTargetId="layer-99"),dict(explicit,layers=[stage,box,dict(plane,perspective3d=dict(plane["perspective3d"],rotationX=35))]),dict(explicit,layers=[stage,box,dict(rotated,perspective3d=dict(rotated["perspective3d"],rotationZ=181))])):
                self.assertFalse(call(dict(operation="save",source=None,document=bad))["ok"])
            for ls in ([box],[box,plane],[stage,box,dict(plane,perspective3d=dict(plane["perspective3d"],stageId="layer-2"))],[stage,dict(box,perspective3d=dict(box["perspective3d"],stageId="layer-2"))],[dict(stage,perspective3d=dict(stage["perspective3d"],divX=65)),box],[stage,dict(box,protectAlpha=True)],[stage,dict(box,perspective3d=dict(box["perspective3d"],width=0))]):
                self.assertFalse(call(dict(operation="save",source=None,document=dict(doc,layers=ls)))["ok"])

    def test_adjustment_layer_durable_and_strict(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            art={"kind":"stroke","tool":"pen","color":"#ff0000","width":12,"opacity":50,"points":[[15,15]]}
            source={"id":"layer-1","name":"Art","visible":True,"opacity":100,"content":[art]}
            recipe={"version":1,"brightness":20,"contrast":-10,"hue":120,"saturation":-35}
            adjustment={"id":"layer-2","name":"Adjustment","visible":True,"opacity":65,"content":[],"storageType":"adjustment","adjustment":recipe}
            frame={"width":120,"height":120,"paperColor":None,"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0]},{"id":"layer-2","opacity":65,"blendMode":"normal","folderId":"","refs":[],"storageType":"adjustment","adjustment":recipe}],"folders":[]}
            doc={"version":1,"name":"Adjustment","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[source,adjustment],"selectedLayerId":"layer-2","nextLayerId":3,"timelapse":{"version":1,"enabled":False,"paused":False,"marks":[art],"frames":[frame]}}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            grey=dict(art,color="#808080")
            masked=dict(adjustment,mask={"version":1,"enabled":True,"content":[grey]})
            saved=dict(doc,layers=[source,masked],timelapse=dict(doc["timelapse"],marks=[art,grey],frames=[dict(frame,layers=[frame["layers"][0],dict(frame["layers"][1],maskRefs=[1])])]))
            entry=call({"operation":"save","source":None,"document":saved})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],saved)
            clipped=dict(doc,layers=[source,dict(adjustment,clipBaseId="layer-1")],timelapse=dict(doc["timelapse"],frames=[dict(frame,layers=[frame["layers"][0],dict(frame["layers"][1],clipBaseId="layer-1")])]))
            entry=call({"operation":"save","source":None,"document":clipped})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],clipped)
            enhanced=[
                {"version":2,"kind":"levels","inputBlack":12,"inputWhite":244,"gamma":125,"outputBlack":4,"outputWhite":245},
                {"version":2,"kind":"curves","points":[4,77,123,213,252]},
                {"version":2,"kind":"black-white","red":21,"green":72,"blue":7},
            ]
            for advanced in enhanced:
                saved=dict(clipped,layers=[source,dict(clipped["layers"][1],adjustment=advanced)],timelapse=dict(clipped["timelapse"],frames=[dict(frame,layers=[frame["layers"][0],dict(frame["layers"][1],clipBaseId="layer-1",adjustment=advanced)])]))
                entry=call({"operation":"save","source":None,"document":saved})["entry"]
                self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],saved)
            for bad_recipe in (dict(enhanced[0],inputBlack=244),dict(enhanced[0],gamma=0),dict(enhanced[1],points=[0,1]),dict(enhanced[1],points=[0,1,2,3,256]),dict(enhanced[2],red=0,green=0,blue=0),dict(enhanced[2],red=True),dict(enhanced[2],unknown=1)):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[source,dict(adjustment,adjustment=bad_recipe)])})["ok"])
            for bad in (dict(adjustment,adjustment=dict(recipe,hue=181)),dict(adjustment,content=[art]),dict(adjustment,clipBaseId="invalid"),dict(adjustment,blendMode="multiply"),dict(adjustment,storageType="raster"),dict(adjustment,mask={"version":1,"enabled":True,"content":[art]})):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[source,bad])})["ok"])

    def test_layer_style_durable_and_strict(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            art={"kind":"stroke","tool":"pen","color":"#ff0000","width":12,"opacity":50,"points":[[15,15]]}
            style={"version":1,"colorOverlay":{"enabled":True,"color":"#00ff00","opacity":50}}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[art],"layerStyle":style}
            frame={"width":120,"height":120,"paperColor":None,"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0],"layerStyle":style}],"folders":[]}
            doc={"version":1,"name":"Style","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"timelapse":{"version":1,"enabled":False,"paused":False,"marks":[art],"frames":[frame]}}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            linked=dict(doc,layers=[dict(layer,linkGroupId="link-1"),dict(layer,id="layer-2",name="Other",linkGroupId="link-1",content=[])],nextLayerId=3,nextLinkGroupId=2)
            entry=call({"operation":"save","source":None,"document":linked})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],linked)
            outline=dict(style,version=2,outline={"enabled":True,"color":"#ffffff","opacity":80,"size":7})
            styled=dict(doc,layers=[dict(layer,layerStyle=outline)],timelapse=dict(doc["timelapse"],frames=[dict(frame,layers=[dict(frame["layers"][0],layerStyle=outline)])]))
            entry=call({"operation":"save","source":None,"document":styled})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],styled)
            soft=dict(outline,version=3,dropShadow={"enabled":True,"color":"#0000ff","opacity":65,"size":8,"offsetX":12,"offsetY":-4},outerGlow={"enabled":True,"color":"#ff00ff","opacity":100,"size":10})
            styled3=dict(doc,layers=[dict(layer,layerStyle=soft)],timelapse=dict(doc["timelapse"],frames=[dict(frame,layers=[dict(frame["layers"][0],layerStyle=soft)])]))
            entry=call({"operation":"save","source":None,"document":styled3})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],styled3)
            screen={"version":1,"spacing":8,"size":100,"angle":45,"shape":"diamond","originX":-2,"originY":5}
            fx=dict(soft,version=4,outline=dict(soft["outline"],antiAlias=False),layerColor={"enabled":True,"dark":"#102030","light":"#f0e0d0"},tone={"enabled":True,"color":"#000000","recipe":screen},watercolorEdge={"enabled":True,"size":5,"strength":80})
            styled4=dict(doc,layers=[dict(layer,layerStyle=fx)],timelapse=dict(doc["timelapse"],frames=[dict(frame,layers=[dict(frame["layers"][0],layerStyle=fx)])]))
            receipt=call({"operation":"save","source":None,"document":styled4})
            self.assertTrue(receipt["ok"],receipt)
            self.assertEqual(call({"operation":"open","ref":receipt["entry"]["ref"]})["entry"]["document"],styled4)
            for bad in (dict(fx,outline=dict(fx["outline"],antiAlias="false")),dict(fx,layerColor=dict(fx["layerColor"],dark="red")),dict(fx,tone=dict(fx["tone"],recipe=dict(screen,spacing=2))),dict(fx,watercolorEdge=dict(fx["watercolorEdge"],strength=101))):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,layerStyle=bad)])})["ok"])
            for fill in (0,50,100):
                filled=dict(styled3,layers=[dict(styled3["layers"][0],fill=fill)],timelapse=dict(styled3["timelapse"],frames=[dict(frame,layers=[dict(frame["layers"][0],layerStyle=soft,fill=fill)])]))
                entry=call({"operation":"save","source":None,"document":filled})["entry"]
                self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],filled)
            for invalid_fill in (-1,101,True,1.5,"50"):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,fill=invalid_fill)])})["ok"])
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,timelapse=dict(doc["timelapse"],frames=[dict(frame,layers=[dict(frame["layers"][0],fill=invalid_fill)])]))})["ok"])
            for invalid in (dict(soft,dropShadow=dict(soft["dropShadow"],offsetX=33)),dict(soft,outerGlow=dict(soft["outerGlow"],size=0)),dict(outline,outline=dict(outline["outline"],size=33)),dict(outline,outline=dict(outline["outline"],size=0)),dict(style,version=2),dict(style,outline={}),dict(style,colorOverlay={"enabled":True,"color":"red","opacity":50}),dict(style,colorOverlay={"enabled":True,"color":"#00ff00","opacity":101})):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,layerStyle=invalid)])})["ok"])

    def test_protect_alpha_durable_raster_only(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            patch={"kind":"raster-patch","x":10,"y":10,"width":1,"height":1,"runs":[[0,0,1,255,0,0,127]]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"storageType":"raster","protectAlpha":True,"content":[patch]}
            board={"version":1,"name":"Protect Alpha","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            for invalid in (dict(layer,protectAlpha="yes"),dict(layer,storageType="vector",content=[]),dict(layer,storageType="coverage8",coverageTint="#000000",content=[])):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(board,layers=[invalid])})["ok"])

    def test_coverage_layers_tint_and_alpha_invariants(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            patch={"kind":"raster-patch","x":10,"y":10,"width":1,"height":1,"runs":[[0,0,1,0,0,0,127]]}
            layer={"id":"layer-1","name":"8-bit Layer 1","visible":True,"opacity":100,"storageType":"coverage8","coverageTint":"#ff0000","content":[patch]}
            board={"version":1,"name":"Coverage","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":board})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],board)
            binary=dict(layer,storageType="coverage1",coverageTint="#0000ff",content=[dict(patch,runs=[[0,0,1,0,0,0,255]])])
            second=dict(board,name="Binary",layers=[binary])
            frame={"width":120,"height":120,"paperColor":None,"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0],"storageType":"coverage1","coverageTint":"#0000ff"}],"folders":[]}
            second["timelapse"]={"version":1,"enabled":False,"paused":False,"marks":binary["content"],"frames":[frame]}
            entry=call({"operation":"save","source":None,"document":second})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],second)
            for invalid in (dict(layer,coverageTint="blue"),dict(layer,storageType="coverage1"),dict(layer,content=[dict(patch,runs=[[0,0,1,10,0,0,127]])]),dict(layer,storageType="raster")):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(board,layers=[invalid])})["ok"])

    def test_raster_eraser_grid_receipt_and_selected_strokes(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            clip={"width":120,"height":120,"runs":[{"x":10,"y":10,"w":20}]}
            mark={"kind":"stroke","tool":"eraser","color":"#000000","width":7,"opacity":100,"points":[[10,10],[20,10]],"gridEraser":True,"clip":clip}
            positive={"kind":"stroke","tool":"pen","color":"#ff0000","width":2,"opacity":100,"points":[[10,10],[20,10]],"clip":clip}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark,positive]}
            doc={"version":1,"name":"Raster Eraser Receipt","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,tool="pen"),dict(mark,gridEraser=False),dict(mark,points=[[0,0],[0,1000000],[0,0],[0,1000000]])):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])

    def test_layer_mask_exact_and_strict_grayscale(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            mark={"kind":"stroke","tool":"pen","color":"#808080","width":10,"opacity":100,"points":[[15,15]],"clip":{"width":120,"height":120,"runs":[{"x":10,"y":10,"w":20}]}}
            art={"kind":"stroke","tool":"pen","color":"#ff0000","width":20,"opacity":100,"points":[[15,15]]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[art],"mask":{"version":1,"enabled":True,"content":[mark]}}
            doc={"version":1,"name":"Layer Mask","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,color="#ff0000"),dict(mark,erase=True),dict(mark,kind="image"),dict(mark,clip={"width":120,"height":120,"runs":[]})):
                bad=dict(doc,layers=[dict(layer,mask={"version":1,"enabled":True,"content":[invalid]})]);self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_editable_fill_layer_recipe_roundtrip(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            recipe={"version":1,"kind":"pattern","colorA":{"hex":"#ff0000","alpha":255},"colorB":{"hex":"#0000ff","alpha":0},"angle":30,"pattern":"checker","size":12}
            mark={"kind":"fill-layer","recipe":recipe}
            layer={"id":"layer-1","name":"Pattern Fill","visible":True,"opacity":100,"storageType":"fill-layer","content":[mark]}
            frame={"width":120,"height":120,"paperColor":None,"folders":[],"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0],"storageType":"fill-layer"}]}
            doc={"version":1,"name":"Editable Fill","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"timelapse":{"version":1,"enabled":False,"paused":False,"marks":[mark],"frames":[frame]}}
            for kind in ("solid","gradient","pattern"):
                mark["recipe"]["kind"]=kind
                saved=call({"operation":"save","source":None,"document":doc})["entry"]
                self.assertEqual(call({"operation":"open","ref":saved["ref"]})["entry"]["document"],doc)
            for bad in (dict(recipe,angle=360),dict(recipe,size=0),dict(recipe,pattern="file"),dict(recipe,colorA={"hex":"#ff0000","alpha":256}),dict(recipe,version=True)):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[dict(mark,recipe=bad)])])})["ok"])
            for bad in (dict(layer,storageType="raster"),dict(layer,content=[]),dict(layer,content=[mark,mark]),dict(layer,protectAlpha=True)):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[bad])})["ok"])

    def test_selection_mask_basis_and_timelapse(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            art={"kind":"stroke","tool":"pen","color":"#ff0000","width":20,"opacity":100,"points":[[15,15]]}
            region={"width":120,"height":120,"runs":[{"x":10,"y":10,"w":20}]}
            mask={"version":2,"enabled":True,"base":0,"region":region,"content":[]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[art],"mask":mask}
            frame={"width":120,"height":120,"paperColor":None,"folders":[],"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0],"maskRefs":[],"maskBasis":{"base":0,"region":region}}]}
            doc={"version":1,"name":"Selection Mask","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"timelapse":{"version":1,"enabled":False,"paused":False,"marks":[art],"frames":[frame]}}
            saved=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":saved["ref"]})["entry"]["document"],doc)
            for bad in (dict(mask,base=128),dict(mask,base=True),dict(mask,region=dict(region,runs=[])),dict(mask,region=dict(region,runs=[{"x":119,"y":10,"w":2}]))):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,mask=bad)])})["ok"])
            broken=dict(frame,layers=[dict(frame["layers"][0],maskBasis={"base":17,"region":region})])
            self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,timelapse=dict(doc["timelapse"],frames=[broken]))})["ok"])

    def test_layer_clip_exact_stable_reference_and_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            base={"id":"layer-1","name":"Base","visible":True,"opacity":50,"content":[]}
            clip={"id":"layer-2","name":"Clip","visible":True,"opacity":100,"content":[],"clipBaseId":"layer-1"}
            doc={"version":1,"name":"Clip layers","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[base,clip],"selectedLayerId":"layer-2","nextLayerId":3}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            orphan=dict(doc,layers=[clip]);entry=call({"operation":"save","source":None,"document":orphan})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],orphan)
            for bad in ("layer-2","layer-3","folder-1",True):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[base,dict(clip,clipBaseId=bad)])})["ok"])
            folder={"id":"folder-1","name":"Clip folder","parentId":"","collapsed":False,"blendMode":"normal","opacity":70}
            grouped=dict(doc,layerFolders=[folder],nextLayerFolderId=2,selectedFolderId="",layers=[dict(base,folderId="folder-1"),dict(clip,clipBaseId="folder-1")])
            grouped_entry=call({"operation":"save","source":None,"document":grouped})["entry"]
            self.assertEqual(call({"operation":"open","ref":grouped_entry["ref"]})["entry"]["document"],grouped)
            for mode in ("pass-through","multiply"):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(grouped,layerFolders=[dict(folder,blendMode=mode)])})["ok"])
            self.assertFalse(call({"operation":"save","source":None,"document":dict(grouped,layers=[dict(base,folderId="folder-1"),dict(clip,clipBaseId="folder-2")])})["ok"])

    def test_optional_camera_rotation_exact_and_strict(self):
        spec=importlib.util.spec_from_file_location("canvas_archive",SCRIPT);owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)
        with tempfile.TemporaryDirectory() as td:
            old=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=td
            try:
                base={"version":1,"name":"Canvas","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":10.25,"y":11.5,"zoom":1.25},"content":[]}
                prior=owner.run({"operation":"save","source":None,"document":base})["entry"]
                rotated=dict(base,camera=dict(base["camera"],rotation=330))
                newer=owner.run({"operation":"save","source":None,"document":rotated})["entry"]
                self.assertEqual(owner.run({"operation":"open","ref":prior["ref"]})["entry"]["document"],base)
                self.assertEqual(owner.run({"operation":"open","ref":newer["ref"]})["entry"]["document"],rotated)
                for mirror_x,mirror_y in ((True,False),(False,True),(True,True)):
                    mirrored=dict(rotated,camera=dict(rotated["camera"],mirrorX=mirror_x,mirrorY=mirror_y))
                    entry=owner.run({"operation":"save","source":None,"document":mirrored})["entry"]
                    self.assertEqual(owner.run({"operation":"open","ref":entry["ref"]})["entry"]["document"],mirrored)
                    self.assertEqual(mirrored["content"],base["content"])
                for key in ("mirrorX","mirrorY"):
                    for bad in (0,1,"true",[],None):
                        with self.assertRaises(owner.Refused):owner.run({"operation":"save","source":None,"document":dict(base,camera=dict(base["camera"],**{key:bad}))})
                for value in (-30,31,360,True,30.5):
                    with self.assertRaises(owner.Refused):owner.run({"operation":"save","source":None,"document":dict(base,camera=dict(base["camera"],rotation=value))})
            finally:
                if old is None:os.environ.pop("XDG_DATA_HOME",None)
                else:os.environ["XDG_DATA_HOME"]=old

    def test_image_asset_roundtrip_and_tamper(self):
        spec=importlib.util.spec_from_file_location("canvas_archive",SCRIPT);owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)
        with tempfile.TemporaryDirectory() as td:
            old=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=td
            try:
                raw=io.BytesIO();Image.new("RGBA",(64,48),(12,34,56,128)).save(raw,"PNG")
                imported=owner.admit_picture(raw.getvalue());self.assertTrue(imported["ok"])
                rec=imported["image"];self.assertEqual((rec["width"],rec["height"]),(64,48))
                doc={"version":2,"name":"Photo","x":0,"y":0,"width":64,"height":48,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":96,"unit":"px","colorExpression":"RGB","project":1,"paperColor":None},"content":[rec]}
                entry=owner.run({"operation":"save","source":None,"document":doc})["entry"]
                opened=owner.run({"operation":"open","ref":entry["ref"]});self.assertEqual(opened["entry"]["document"],doc);self.assertEqual(opened["assetSources"][rec["sha256"]],imported["source"])
                layered=dict(doc,content=[],layers=[{"id":"layer-1","name":"Layer 1","visible":False,"opacity":37,"content":[rec]},{"id":"layer-3","name":"Layer 3","visible":True,"opacity":100,"content":[]}],selectedLayerId="layer-3",nextLayerId=4)
                typed=owner.run({"operation":"save","source":None,"document":layered})["entry"]
                reopened=owner.run({"operation":"open","ref":typed["ref"]});self.assertEqual(reopened["entry"]["document"],layered);self.assertEqual(reopened["assetSources"][rec["sha256"]],imported["source"])
                for bad in (dict(layered,nextLayerId=3),dict(layered,selectedLayerId="layer-2"),dict(layered,content=[rec]),dict(layered,layers=[layered["layers"][0]]*2)):
                    with self.assertRaises(owner.Refused):owner.run({"operation":"save","source":None,"document":bad})
                erase={"kind":"stroke","tool":"eraser","color":"#ffffff","width":8,"opacity":100,"points":[[10,10]]}
                cut={"kind":"raster-cut","width":64,"height":48,"runs":[{"x":20,"y":20,"w":4}]}
                patch={"kind":"raster-patch","x":20,"y":20,"width":4,"height":1,"runs":[[0,0,4,12,34,56,128]]}
                keep={"kind":"raster-keep","width":64,"height":48,"runs":[{"x":20,"y":20,"w":4}]}
                edited=dict(layered,layers=[dict(layered["layers"][0],content=[rec,erase,cut,patch,keep]),layered["layers"][1]])
                edit_entry=owner.run({"operation":"save","source":None,"document":edited})["entry"]
                edited_open=owner.run({"operation":"open","ref":edit_entry["ref"]});self.assertEqual(edited_open["entry"]["document"],edited);self.assertEqual(edited_open["assetSources"][rec["sha256"]],imported["source"])
                path=owner.read_asset(owner.folder(False),rec)
                with Image.open(path) as img:self.assertEqual(img.getpixel((4,4)),(12,34,56,128))
                with self.assertRaises(owner.Refused):owner.read_asset(owner.folder(False),dict(rec,width=65))
                path.write_bytes(b"bad")
                with self.assertRaises(owner.Refused):owner.run({"operation":"open","ref":entry["ref"]})
            finally:
                if old is None:os.environ.pop("XDG_DATA_HOME",None)
                else:os.environ["XDG_DATA_HOME"]=old

    def test_vector_strokes_exact_and_bounded(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            mark={"kind":"stroke","color":"#ff0000","width":12,"opacity":80,"points":[[10.25,20],[100.5,80.75]]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark]}
            doc={"version":1,"name":"Vector","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            typed=dict(doc,layers=[dict(layer,content=[dict(mark,tool=x) for x in ("pen","pencil","brush","eraser","spray","line")])]); typed_entry=call({"operation":"save","source":None,"document":typed})["entry"];self.assertEqual(call({"operation":"open","ref":typed_entry["ref"]})["entry"]["document"],typed)
            for value in (dict(mark,tool="unknown"),dict(mark,width=0),dict(mark,opacity=101),dict(mark,color="red"),dict(mark,points=[]),dict(mark,points=[[0,0]]*2049),dict(mark,points=[[True,0]])):
                bad=dict(doc,layers=[dict(layer,content=[value])]);self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_region_marks_exact_and_bounded(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            runs=[{"x":10,"y":10,"w":20},{"x":10,"y":11,"w":20}]
            mark={"kind":"region-fill","width":120,"height":120,"runs":runs,"paint":{"kind":"gradient","colorA":{"hex":"#ff0000","alpha":0},"colorB":{"hex":"#0000ff","alpha":255},"opacity":80,"start":[10,10],"end":[30,10]}}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark]}
            doc={"version":1,"name":"Region","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            page_mark=dict(mark,width=2480,height=3508,runs=[{"x":1200,"y":1750,"w":80},{"x":1200,"y":1751,"w":80}],paint={"kind":"solid","color":"#00ff00","opacity":100})
            page=dict(doc,size=3508,worldWidth=4000,worldHeight=4000,layers=[dict(layer,content=[page_mark])])
            saved_page=call({"operation":"save","source":None,"document":page})["entry"]
            self.assertEqual(call({"operation":"open","ref":saved_page["ref"]})["entry"]["document"],page)
            huge=dict(page_mark,width=1000000,height=1000000,runs=[{"x":0,"y":y,"w":1000000} for y in range(17)])
            self.assertFalse(call({"operation":"save","source":None,"document":dict(page,layers=[dict(layer,content=[huge])])})["ok"])
            for invalid in (dict(mark,width=1000001),dict(mark,runs=[]),dict(mark,runs=[{"x":119,"y":0,"w":2}]),dict(mark,runs=[{"x":0,"y":0,"w":2},{"x":2,"y":0,"w":1}]),dict(mark,paint=dict(mark["paint"],end=[10,10]))):
                bad=dict(doc,layers=[dict(layer,content=[invalid])]);self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_custom_brush_dab_recipe_exact_and_bounded(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            mark={"kind":"stroke","tool":"brush","color":"#ff0000","width":20,"opacity":60,"points":[[10,10],[20,16]],"brush":{"hardness":4,"density":25}}
            erase=dict(mark,erase=True)
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark,erase]}
            doc={"version":1,"name":"Brush Dab","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,brush={"hardness":5,"density":25}),dict(mark,brush={"hardness":0,"density":0}),dict(mark,brush={"hardness":2,"density":100}),dict(mark,tool="pixel"),dict(mark,points=[[0,0],[1000000,0]])):
                bad=dict(doc,layers=[dict(layer,content=[invalid])]);self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_pixel_brush_exact_integer_geometry(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            mark={"kind":"stroke","tool":"pixel","color":"#ff0000","width":1,"opacity":100,"points":[[10,10],[20,16]],"clip":{"width":120,"height":120,"runs":[{"x":10,"y":10,"w":20}]}}
            erase=dict(mark,erase=True)
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark,erase]}
            doc={"version":1,"name":"Pixel Brush","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,width=4),dict(mark,points=[[10.2,10]]),dict(mark,points=[[0,0],[32768,0]])):
                bad=dict(doc,layers=[dict(layer,content=[invalid])]);self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_transparent_ink_exact_and_clip_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            runs=[{"x":10,"y":10,"w":20},{"x":10,"y":11,"w":20}]
            stroke={"kind":"stroke","tool":"brush","color":"#ff0000","width":12,"opacity":60,"points":[[10,10],[30,10]],"erase":True,"clip":{"width":120,"height":120,"runs":runs}}
            bucket={"kind":"region-fill","width":120,"height":120,"runs":runs,"paint":{"kind":"erase","opacity":40}}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[stroke,bucket]}
            doc={"version":1,"name":"Transparent Ink","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(stroke,erase=False),dict(stroke,tool="eraser"),dict(stroke,clip={"width":120,"height":120,"runs":[]}),dict(bucket,paint={"kind":"erase","opacity":100,"color":"#ff0000"})):
                bad=dict(doc,layers=[dict(layer,content=[invalid])]);self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_layer_lock_and_custom_tag_exact(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"locked":True,"tagId":"tag-1","blendMode":"multiply","content":[]}
            doc={"version":1,"name":"Tags","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"layerTags":[{"id":"tag-1","name":"Ocean","hex":"#123456"}],"nextLayerTagId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for bad in (dict(doc,layers=[dict(layer,tagId="dark")]),dict(doc,layers=[dict(layer,locked=1)]),dict(doc,layers=[dict(layer,blendMode="fake")]),dict(doc,nextLayerTagId=1),dict(doc,layerTags=[{"id":"tag-1","name":"Red","hex":"#123456"}]),dict(doc,layerTags=[])):
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_raster_patch_and_cut_exact_sparse_records(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            patch={"kind":"raster-patch","x":1240,"y":1754,"width":24,"height":16,"runs":[[0,0,4,255,0,0,255],[4,0,2,0,255,0,128],[6,1,1,0,0,255,255]]}
            cut={"kind":"raster-cut","width":2480,"height":3508,"runs":[{"x":1240,"y":1754,"w":10},{"x":1240,"y":1755,"w":10}]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[patch,cut]}
            doc={"version":2,"name":"Raster patch","x":20,"y":30,"width":2480,"height":3508,"worldWidth":4000,"worldHeight":4000,"metadata":{"dpi":300,"unit":"px","colorExpression":"RGB","project":1,"paperColor":None},"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(patch,width=513),dict(patch,x=1000000),dict(patch,runs=[[0,0,4,1,2,3,0]]),dict(patch,runs=[[0,0,4,1,2,3,4],[4,0,2,1,2,3,4]]),dict(patch,runs=[[0,0,4,1,2,3,4],[3,0,2,4,3,2,1]]),dict(cut,runs=[{"x":0,"y":0,"w":513}]),dict(cut,runs=[{"x":0,"y":0,"w":1},{"x":1,"y":0,"w":1}])):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])

    def test_editable_text_records_exact_and_invalid_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            mark={"kind":"text","id":"text-1","tool":"text","x":12.5,"y":10,"width":130,"height":80,"text":"Hello\n世界 🔥","size":22,"align":"left","ink":{"hex":"#ff0000","alpha":255},"fill":None,"opacity":100}
            bubble=dict(mark,id="text-2",tool="bubble",fill={"hex":"#00ff00","alpha":120},align="center")
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark,bubble]}
            doc={"version":1,"name":"Text","x":20,"y":30,"size":320,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"nextTextId":3}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,text=""),dict(mark,text="x"*513),dict(mark,text="a\u0000b"),dict(mark,text="a\ud800"),dict(mark,size=201),dict(mark,align="justify"),dict(mark,fill=bubble["fill"]),dict(mark,ink={"hex":"#ff0000","alpha":0}),dict(mark,id="text-3")):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])
            self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[mark,mark])])})["ok"])
            bad=dict(doc);del bad["nextTextId"]
            self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_typography_optional_and_strict(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            t={"version":1,"family":"DejaVu Sans","bold":True,"italic":True,"tracking":4,"lineHeight":150,"layout":"point"}
            mark={"kind":"text","id":"text-1","tool":"text","x":12.5,"y":10,"width":4500,"height":1200,"text":"Advanced text","size":400,"align":"left","ink":{"hex":"#ff0000","alpha":255},"fill":None,"opacity":100,"typography":t}
            l={"id":"layer-1","name":"Text","visible":True,"opacity":100,"content":[mark]}
            frame={"width":320,"height":320,"paperColor":None,"folders":[],"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0]}]}
            doc={"version":1,"name":"Typography","x":20,"y":30,"size":320,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[l],"selectedLayerId":"layer-1","nextLayerId":2,"nextTextId":2,"timelapse":{"version":1,"enabled":False,"paused":False,"marks":[mark],"frames":[frame]}}
            for layout in ("point","paragraph"):
                t["layout"]=layout
                entry=call({"operation":"save","source":None,"document":doc})["entry"]
                self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for bad in (dict(t,family='bad"font'),dict(t,bold=1),dict(t,tracking=101),dict(t,lineHeight=301),dict(t,layout="unknown")):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(l,content=[dict(mark,typography=bad)])])})["ok"])
            self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(l,content=[dict(mark,text="世界")])])})["ok"])
            # Zero tracking preserves whole-string shaping for existing scripts.
            unicode_mark=dict(mark,text="世界",typography=dict(t,tracking=0))
            unicode_doc=dict(doc,layers=[dict(l,content=[unicode_mark])],timelapse=dict(doc["timelapse"],marks=[unicode_mark]))
            self.assertTrue(call({"operation":"save","source":None,"document":unicode_doc})["ok"])

    def test_figure_mark_exact_and_invalid_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            figure={"mode":"star","sides":5,"starPoints":5,"inner":45,"bendA":35,"bendB":-25,"strokeAlpha":255,"fill":True,"fillHex":"#00ff00","fillAlpha":255}
            mark={"kind":"stroke","tool":"figure","color":"#ff0000","width":5,"opacity":100,"points":[[10,10],[80,80]],"figure":figure}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark]}
            doc={"version":1,"name":"Figure","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            recipe={"version":1,"kind":"pattern","colorA":{"hex":"#ff0000","alpha":255},"colorB":{"hex":"#0000ff","alpha":0},"angle":90,"size":12,"pattern":"checker"}
            shaped=dict(mark,figure=dict(figure,fillRecipe=recipe))
            frame={"width":120,"height":120,"paperColor":None,"folders":[],"layers":[{"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0]}]}
            typed=dict(doc,layers=[dict(layer,content=[shaped])],timelapse={"version":1,"enabled":False,"paused":False,"marks":[shaped],"frames":[frame]})
            saved=call({"operation":"save","source":None,"document":typed})["entry"]
            self.assertEqual(call({"operation":"open","ref":saved["ref"]})["entry"]["document"],typed)
            for invalid in (dict(shaped,figure=dict(figure,mode="curve",fill=False,fillRecipe=recipe)),dict(shaped,figure=dict(figure,fillRecipe=dict(recipe,size=0)))):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])
            for invalid in (dict(mark,figure=dict(figure,starPoints=33)),dict(mark,figure=dict(figure,mode="curve")),dict(mark,points=[[0,0]]),dict(mark,figure=dict(figure,strokeAlpha=256))):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])

    def test_layer_folders_exact_and_cycle_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[],"folderId":"folder-2"}
            folders=[{"id":"folder-1","name":"Folder 1","parentId":"","collapsed":False},{"id":"folder-2","name":"Folder 2","parentId":"folder-1","collapsed":True}]
            doc={"version":1,"name":"Folders","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"layerFolders":folders,"nextLayerFolderId":3,"selectedFolderId":""}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            styled=dict(doc,layerFolders=[dict(folders[0],visible=True,locked=False,opacity=50,blendMode="multiply"),dict(folders[1],visible=False,locked=True,opacity=75,blendMode="screen")],selectedFolderId="folder-1")
            next_entry=call({"operation":"save","source":None,"document":styled})["entry"]
            self.assertEqual(call({"operation":"open","ref":next_entry["ref"]})["entry"]["document"],styled)
            through=dict(styled,layerFolders=[dict(styled["layerFolders"][0],blendMode="pass-through"),styled["layerFolders"][1]])
            through_entry=call({"operation":"save","source":None,"document":through})["entry"]
            self.assertEqual(call({"operation":"open","ref":through_entry["ref"]})["entry"]["document"],through)
            self.assertFalse(call({"operation":"save","source":None,"document":dict(through,layers=[dict(layer,blendMode="pass-through")])})["ok"])
            for changes in ({"locked":1},{"visible":"true"},{"opacity":101},{"blendMode":"fake"},{"effect":"unsupported"}):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(styled,layerFolders=[dict(styled["layerFolders"][0],**changes),styled["layerFolders"][1]])})["ok"])
            for bad in (dict(doc,layerFolders=[dict(folders[0],parentId="folder-2"),folders[1]]),dict(doc,nextLayerFolderId=2),dict(doc,selectedFolderId="folder-9"),dict(doc,layers=[dict(layer,folderId="folder-9")])):
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])

    def test_stamp_brush_exact_and_refusals(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            recipe={"shape":"star","spacing":100,"density":2,"scatter":25,"rotation":45,"jitter":20,"followPath":True,"inkAlpha":255,"seed":31415}
            mark={"kind":"stroke","tool":"stamp","color":"#aa55dd","width":20,"opacity":80,"points":[[10,10],[80,80]],"stamp":recipe}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark]}
            doc={"version":1,"name":"Stamp","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,stamp=dict(recipe,seed=0)),dict(mark,stamp=dict(recipe,shape="unknown")),dict(mark,stamp=dict(recipe,density=5)),dict(mark,stamp=dict(recipe,followPath=1)),dict(mark,points=[[0,0],[1000000,1000000]])):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])

    def test_timelapse_exact_visible_checkpoints_and_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True);return json.loads(proc.stdout)
            mark={"kind":"stroke","color":"#ff0000","width":10,"opacity":100,"points":[[10,10]]}
            blank={"width":120,"height":120,"paperColor":None,"layers":[],"folders":[]}
            layer={"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0]}
            frame=dict(blank,layers=[layer])
            record={"version":1,"enabled":False,"paused":False,"marks":[mark],"frames":[blank,frame]}
            doc={"version":1,"name":"Timeline","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[{"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark]}],"selectedLayerId":"layer-1","nextLayerId":2,"timelapse":record}
            entry=call({"operation":"save","source":None,"document":doc})["entry"];self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for bad in (dict(record,frames=[blank,blank]),dict(record,frames=[blank,dict(frame,layers=[dict(layer,refs=[1])])]),dict(record,frames=[blank]),dict(record,enabled=1),dict(record,frames=[dict(blank,camera={"zoom":1}),frame])):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,timelapse=bad)})["ok"])

    def test_pixel_only_raster_layer_type(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True);return json.loads(proc.stdout)
            patch={"kind":"raster-patch","x":10,"y":10,"width":1,"height":1,"runs":[[0,0,1,255,0,0,128]]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"storageType":"raster","content":[patch]}
            doc={"version":1,"name":"Raster","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"];self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for bad in (dict(layer,storageType="fake"),dict(layer,content=[{"kind":"stroke","color":"#ff0000","width":10,"opacity":100,"points":[[10,10]]}])):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[bad])})["ok"])

    def test_explicit_vector_layer_retains_paths_and_refuses_pixel_marks(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True);return json.loads(proc.stdout)
            path={"kind":"stroke","tool":"pencil","color":"#ff0000","width":2,"opacity":100,"points":[[10,10],[20,20]]}
            layer={"id":"layer-1","name":"Vector Layer 1","visible":True,"opacity":100,"storageType":"vector","content":[path]}
            doc={"version":1,"name":"Vector","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            for content in ([],[path]):
                expected=dict(doc,layers=[dict(layer,content=content)])
                entry=call({"operation":"save","source":None,"document":expected})["entry"]
                self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],expected)
            patch={"kind":"raster-patch","x":10,"y":10,"width":1,"height":1,"runs":[[0,0,1,255,0,0,255]]}
            for bad in (patch,dict(path,tool="pixel",width=1),dict(path,clip={"width":120,"height":120,"runs":[{"x":1,"y":1,"w":1}]})):
                result=call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[bad])])})
                self.assertFalse(result["ok"]);self.assertIn("VECTOR_LAYER_REQUIRES_PATHS_OR_TEXT",str(result))

    def test_sparse_inverse_mask_exact_and_refusals(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            mark={"kind":"raster-keep","width":2480,"height":3508,"runs":[{"x":900,"y":1450+y,"w":600} for y in range(600)]}
            layer={"id":"layer-1","name":"Layer 1","visible":True,"opacity":100,"content":[mark]}
            doc={"version":2,"name":"Keep","x":0,"y":0,"width":2480,"height":3508,"worldWidth":8000,"worldHeight":8000,"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":300,"unit":"px","colorExpression":"RGB","project":1,"paperColor":None},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            entry=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(call({"operation":"open","ref":entry["ref"]})["entry"]["document"],doc)
            for invalid in (dict(mark,runs=[]),dict(mark,runs=[{"x":2400,"y":0,"w":100}]),dict(mark,runs=[{"x":0,"y":1,"w":100},{"x":100,"y":1,"w":100}]),dict(mark,width=1000000,height=1000000,runs=[{"x":0,"y":i,"w":1000000} for i in range(17)]),dict(mark,paint={})):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(doc,layers=[dict(layer,content=[invalid])])})["ok"])

    def test_roundtrip_cas_copy_and_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",
                                    text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            doc={"version":1,"name":"Sky","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,
                 "camera":{"x":10.25,"y":11.5,"zoom":1.25},"content":[]}
            self.assertEqual(call({"operation":"list"})["entries"],[])
            self.assertFalse((Path(td)/"post-apollo").exists())
            first=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(first["document"],doc)
            self.assertEqual(call({"operation":"open","ref":first["ref"]})["entry"],first)
            doc["name"]="Updated"
            second=call({"operation":"save","source":first["ref"],"document":doc})["entry"]
            self.assertEqual(second["ref"]["id"],first["ref"]["id"])
            self.assertEqual(second["ref"]["revision"],2)
            self.assertEqual(call({"operation":"save","source":first["ref"],"document":doc})["reason"],"STALE_DOCUMENT")
            self.assertEqual(call({"operation":"open","ref":first["ref"]})["reason"],"STALE_DOCUMENT")
            copy=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertNotEqual(copy["ref"]["id"],second["ref"]["id"])
            self.assertEqual(len(call({"operation":"list"})["entries"]),2)
            bad=dict(doc,content=[{"type":"unknown"}])
            self.assertEqual(call({"operation":"save","source":None,"document":bad})["reason"],"CONTENT_NOT_SUPPORTED")
            rect=dict(doc,version=2,width=2480,height=3508,worldWidth=8000,worldHeight=8000,metadata={"dpi":300,"unit":"in","colorExpression":"CMYK","project":3,"paperColor":"#f5e8d0"})
            del rect["size"]
            rect["skySeed"]=123456
            rect["guideOpacity"]=37
            rect["skyGuide"]={"mode":"fixed","lat":0,"lon":0,"utc":"2026-12-30T00:00:00"}
            typed=call({"operation":"save","source":None,"document":rect})["entry"]
            self.assertEqual(call({"operation":"open","ref":typed["ref"]})["entry"]["document"],rect)
            opaque=dict(rect,guideOpacity=100)
            opaque_entry=call({"operation":"save","source":None,"document":opaque})["entry"]
            self.assertEqual(call({"operation":"open","ref":opaque_entry["ref"]})["entry"]["document"],opaque)
            self.assertNotIn("guideOpacity",first["document"])
            for guide in ({"mode":"fixed","observer":"cpu","lat":12.345678,"lon":-54.321,"utc":"2026-12-30T00:00:00"},{"mode":"live","observer":"cpu"}):
                linked=dict(rect,skyGuide=guide)
                linked_entry=call({"operation":"save","source":None,"document":linked})["entry"]
                self.assertEqual(call({"operation":"open","ref":linked_entry["ref"]})["entry"]["document"],linked)
            for guide in ({"mode":"fixed","observer":"cpu"},{"mode":"live","observer":"cpu","lat":0},{"mode":"live","observer":"other"},{"mode":"fixed","observer":"cpu","lat":91,"lon":0,"utc":"2026-12-30T00:00:00"}):
                self.assertFalse(call({"operation":"save","source":None,"document":dict(rect,skyGuide=guide)})["ok"])
            checker=dict(rect,skyGuide={"mode":"checker"})
            checker_entry=call({"operation":"save","source":None,"document":checker})["entry"]
            self.assertEqual(call({"operation":"open","ref":checker_entry["ref"]})["entry"]["document"],checker)
            for bad in (dict(rect,guideOpacity=-1),dict(rect,guideOpacity=101),dict(rect,guideOpacity=True),dict(rect,skyGuide={"mode":"checker","lat":0}),dict(rect,skyGuide=dict(rect["skyGuide"],lat=91)),dict(rect,skyGuide=dict(rect["skyGuide"],utc="2026-02-31T00:00:00")),dict(rect,skySeed=0),dict(rect,skySeed=2**31),dict(rect,skySeed=True),dict(rect,metadata=dict(rect["metadata"],dpi=0)),dict(rect,metadata=dict(rect["metadata"],paperColor="blue"))):
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])
            root=Path(td)/"post-apollo/soul/canvases"
            (root/("a"*32+".json")).symlink_to(root/(copy["ref"]["id"]+".json"))
            self.assertFalse(call({"operation":"list"})["ok"])
            self.assertEqual(call({"operation":"open","ref":copy["ref"]})["entry"],copy)


if __name__=="__main__":
    unittest.main()
