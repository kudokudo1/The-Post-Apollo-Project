#!/usr/bin/env python3
"""Existing owner atomic composed appearance revision admission, isolated roots only."""
import copy,json,os,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import profile_store_candidate as owner
import creation_archive as archive
import widget_look_contract as look

class LookTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.data=Path(self.tmp.name)/"data";self.data.mkdir()
        self.env=patch.dict(os.environ,{"XDG_DATA_HOME":str(self.data)});self.env.start();self.addCleanup(self.env.stop)
        self.path=self.data/"post-apollo"/"hologram"
    def draft(self):
        d=look.root(owner);d["id"]="creation-station-look-draft";d["parent"]=look.parent(owner)
        palette=owner.seed_palette(2);palette["id"]="creation-station-draft";palette["palette"]["black"]="#141414"
        d["sections"]["color"]={"kind":"unsaved-color-draft","document":palette}
        d["sections"]["canvas"].update(previewWidth=420,previewHeight=240,radius=24)
        d["sections"]["fonts"].update(pixelSize=18,bold=True,previewGlow={"strengthPercent":70,"colorRole":"blue"})
        return d
    def snapshot(self):return archive.run({"operation":"read"})["snapshot"]
    def request(self,d=None,title="Post Apollo Noir",source=None,expected=None):
        return {"operation":"save-look","displayName":title,"draft":d or self.draft(),
                "sourceRef":source,"expected":expected}
    def test_look_first_save_resumes_only_lock(self):
        self.path.mkdir(parents=True,mode=0o700)
        fd=os.open(self.path/"owner.lock",os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600);os.close(fd)
        self.assertEqual(self.snapshot()["archiveReason"],"BOOTSTRAP_PENDING")
        result=archive.run(self.request())
        self.assertEqual(result["published"]["revision"],1)
        self.assertEqual(self.snapshot()["looks"][0]["ref"],result["published"])
    def test_atomic_named_save_resolve_revision_and_save_as(self):
        d=self.draft();result=archive.run(self.request(d))
        ref=result["published"];color=result["colorRef"]
        self.assertEqual((ref["domain"],ref["revision"],result["displayName"]),("authoring-look",1,"Post Apollo Noir"))
        self.assertTrue(look.internal_palette_id(color["id"]))
        self.assertEqual(result["palette"]["palette"]["black"],"#141414")
        self.assertEqual(result["document"]["sections"]["canvas"]["previewWidth"],420)
        self.assertEqual(result["snapshot"]["user"],[]) # no duplicate internal palette row
        self.assertEqual(result["snapshot"]["looks"][0]["ref"],ref)
        state=owner.run(str(self.path),{"operation":"state"})
        self.assertEqual(state["state"]["format"],4);self.assertEqual(state["state"]["generation"],1)
        self.assertEqual(state["state"]["activeAppearance"],owner.reference("appearance",owner.original_appearance()))
        self.assertIsNone(state["state"]["previousAppearance"])
        self.assertEqual(len(owner.refs(state["state"])),2)
        with self.assertRaisesRegex(owner.Rejected,"INVALID_APPEARANCE_REFERENCE"):
            owner.run(str(self.path),{"operation":"select","ref":ref,"expectedGeneration":1,"expectedStateSha256":state["stateSha256"]})
        # New title from same source with unchanged colors reuses immutable color receipt.
        receipt=result["snapshot"]["archiveReceipt"]
        fork=archive.run(self.request(d,"Post Apollo Noir Study",ref,receipt))
        self.assertEqual(fork["colorRef"],color)
        self.assertNotEqual(fork["published"]["id"],ref["id"])
        # Fresh state/read, edit original saved look, then exact same-title revision.
        next_d=copy.deepcopy(d);next_d["sections"]["color"]["document"]["palette"]["black"]="#222222"
        updated=archive.run(self.request(next_d,"Post Apollo Noir",ref,fork["snapshot"]["archiveReceipt"]))
        self.assertEqual(updated["published"]["revision"],2)
        self.assertEqual(updated["colorRef"]["revision"],2)
        old=owner.run(str(self.path),{"operation":"resolve-look","ref":ref})
        self.assertEqual(old["palette"]["palette"]["black"],"#141414")
        self.assertEqual(updated["palette"]["palette"]["black"],"#222222")
        self.assertEqual(look.root(owner)["sections"]["color"],owner.reference("colors",owner.seed_palette(2)))
        with self.assertRaisesRegex(owner.Rejected,"STALE_SOURCE"):
            archive.run(self.request(d,"Post Apollo Noir",ref,updated["snapshot"]["archiveReceipt"]))
        latest=owner.run(str(self.path),{"operation":"state"})
        self.assertEqual(latest["state"]["activeAppearance"],state["state"]["activeAppearance"])
    def test_texture_retained_snapshot_exact_and_refusal_before_storage(self):
        d=self.draft()
        layer={"id":"layer-14","pattern":"scratches","density":990,"strength":730,"mottle":240,
            "angle":0,"opacity":1000,"scale":240,"bend":0,"seed":13,"tintHue":204,"tintStrength":90}
        d["sections"]["textures"]={"applied":False,"recipe":{"version":2,"layers":[layer]}}
        result=archive.run(self.request(d))
        self.assertEqual(result["document"]["sections"]["textures"],d["sections"]["textures"])
        before=(self.path/"state.json").read_bytes()
        for mutate in (lambda x:x["sections"]["textures"]["recipe"]["layers"][0].update(scale=999),
            lambda x:x["sections"]["canvas"].update(previewWidth=1),
            lambda x:x["sections"]["fx"]["headingHash"].update(samples=10),
            lambda x:x["coverage"]["canvas"].update(positive="EDITABLE")):
            wrong=copy.deepcopy(d);mutate(wrong)
            with self.assertRaises(owner.Rejected):
                archive.run(self.request(wrong,"Other",None,result["snapshot"]["archiveReceipt"]))
            self.assertEqual((self.path/"state.json").read_bytes(),before)
    def test_material_catalog_recipe_enum_exact_validation(self):
        fields={"id":"layer-1","density":800,"strength":700,"mottle":400,"angle":45,
            "opacity":1000,"scale":120,"bend":200,"seed":30,"tintHue":35,"tintStrength":600}
        names=("drips","wood","rubber","aluminum","leather","paper","plastic-purple","plastic-black","caustics","paint","leopard","zebra","tiger","cow")
        for pattern in names:
            recipe={"version":2,"layers":[dict(fields,pattern=pattern)]}
            self.assertEqual(look.normalize_recipe(recipe,owner),recipe)
        with self.assertRaises(owner.Rejected):
            look.normalize_recipe({"version":2,"layers":[dict(fields,pattern="optical-refraction")]},owner)
    def test_copper_oxidation_and_pixel_style_roundtrip(self):
        d=self.draft()
        layer={"id":"layer-1","pattern":"copper","density":640,"strength":760,"mottle":700,
            "angle":0,"opacity":1000,"scale":100,"bend":0,"seed":37,"tintHue":27,"tintStrength":0,
            "oxidation":537,"pixelArt":True}
        d["sections"]["textures"]={"applied":True,"recipe":{"version":2,"layers":[layer]}}
        result=archive.run(self.request(d,title="Copper patina"))
        self.assertEqual(result["document"]["sections"]["textures"],d["sections"]["textures"])
        for change in ({"oxidation":1001},{"pixelArt":1},{"pattern":"wood"}):
            with self.assertRaises(owner.Rejected):
                look.normalize_recipe({"version":2,"layers":[dict(layer,**change)]},owner)
    def test_interruption_never_admits_partial_color_or_look(self):
        initial=archive.run(self.request(title="Original study"))
        old=(self.path/"state.json").read_bytes()
        d=self.draft();d["sections"]["color"]["document"]["palette"]["black"]="#333333"
        with patch.object(owner,"state_write",side_effect=owner.Rejected("DISPOSABLE_INTERRUPTION")):
            with self.assertRaisesRegex(owner.Rejected,"DISPOSABLE_INTERRUPTION"):
                archive.run(self.request(d,"Interrupted",None,initial["snapshot"]["archiveReceipt"]))
        self.assertEqual((self.path/"state.json").read_bytes(),old)
        self.assertEqual([row["name"] for row in self.snapshot()["looks"]],["Original study"])
        # Explicit retry from current receipt admits both only together.
        result=archive.run(self.request(d,"Interrupted",None,self.snapshot()["archiveReceipt"]))
        self.assertEqual(result["displayName"],"Interrupted")
        self.assertEqual(result["palette"]["palette"]["black"],"#333333")
    def test_legacy_named_color_format3_then_composed_format4(self):
        pal=owner.seed_palette(2);pal["id"]="legacy"
        first=archive.run({"operation":"save","displayName":"Legacy Colors","draft":pal,
            "sourceKind":"original","sourceRef":None,"extraCount":0,"expected":None})
        state=owner.run(str(self.path),{"operation":"state"});self.assertEqual(state["state"]["format"],3)
        result=archive.run(self.request(expected=first["snapshot"]["archiveReceipt"]))
        self.assertEqual(result["snapshot"]["user"][0]["name"],"Legacy Colors")
        self.assertEqual(owner.run(str(self.path),{"operation":"state"})["state"]["format"],4)

    def test_color_and_look_human_titles_are_distinct_collections(self):
        title="Original Post Apollo"
        palette=owner.seed_palette(2);palette["id"]="creation-station-draft"
        saved=archive.run({"operation":"save","displayName":title,"draft":palette,
            "sourceKind":"original","sourceRef":None,"extraCount":0,"expected":None})
        look_saved=archive.run(self.request(title=title,expected=saved["snapshot"]["archiveReceipt"]))
        self.assertEqual(look_saved["snapshot"]["user"][0]["name"],title)
        self.assertEqual(look_saved["snapshot"]["looks"][0]["name"],title)
        self.assertEqual(look_saved["snapshot"]["user"][0]["ref"]["domain"],"colors")
        self.assertEqual(look_saved["snapshot"]["looks"][0]["ref"]["domain"],owner.LOOK_DOMAIN)
        with self.assertRaisesRegex(owner.Rejected,"PRESET_NAME_EXISTS"):
            archive.run(self.request(title=title,expected=look_saved["snapshot"]["archiveReceipt"]))

if __name__=="__main__":unittest.main()
