"""Real native local-open/save witness with exact tagged CMYK TIFF bytes."""
import hashlib,io,json,os,shutil,subprocess,sys,tempfile
from decimal import Decimal
from pathlib import Path
from PIL import Image,ImageCms
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_archive as Archive
import canvas_export as Export
import color_profile_store as Store
icc=next(p for p in [Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/ghostscript/iccprofiles/default_cmyk.icc")),Path("/usr/share/color/icc/ghostscript/default_cmyk.icc")] if p.is_file()).read_bytes()
with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp);env=dict(os.environ,XDG_DATA_HOME=str(d/"data"),QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="rhi",QSG_RHI_BACKEND="opengl")
    for k in ("WAYLAND_DISPLAY","SWAYSOCK","DBUS_SESSION_BUS_ADDRESS"):env.pop(k,None)
    prev=os.environ.get("XDG_DATA_HOME");os.environ["XDG_DATA_HOME"]=env["XDG_DATA_HOME"]
    try:
        i=Image.new("CMYK",(16,16));i.putdata([(0,0,0,180),(80,50,20,100),(0,0,0,255),(160,20,190,40)]*64)
        a=d/"original.tiff";i.save(a,icc_profile=icc,compression="tiff_deflate")
        assets=Archive.asset_folder(Archive.folder(True),True)
        q,_=Store.admit_proof_bytes(assets,icc,"absolute",hashlib.sha256(icc).hexdigest(),{"C":{"version":2,"kind":"curves","points":[0,32,64,96,128]}})
        b=d/"curve-absolute.tiff";rgba=Image.new("RGBA",(16,16),(0,255,0,255))
        meta={"format":"tiff","width":16,"height":16,"dpi":96,"paper":"#ffffff","name":"Tone","background":"paper","target":None,"outputProfile":q,"embedIcc":True}
        with b.open("wb") as f:Export.encoded_image(meta,rgba,f)
        c=d/"reviewed.tiff";shutil.copyfile(a,c)
        def row(p):
            st=p.stat();return {"path":str(p),"identity":[str(st.st_dev),str(st.st_ino)],"sizeBytes":st.st_size,"modifiedExact":str(Decimal(st.st_mtime_ns)/1000000000),"changeExact":str(Decimal(st.st_ctime_ns)/1000000000)}
        before=[(p.read_bytes(),p.stat().st_ino,p.stat().st_mtime_ns) for p in (a,b,c)]
        env["PA_CMYK_SAVE_ROWS"]=json.dumps([row(p) for p in (a,b,c)])
        fixture=ROOT/".soul-cmyk-save-native.qml"
        if fixture.exists():raise AssertionError("temporary fixture already exists")
        try:
            shutil.copyfile(ROOT/"tests/fixtures/SoulCmykReopenSaveNative.qml",fixture)
            r=subprocess.run(["qs","--no-color","-p",str(fixture)],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=35)
            logs="\n".join(l for l in r.stdout.splitlines() if "CMYK_" in l or "ERROR:" in l)
            print(logs);assert r.returncode==0 and "CMYK_REOPEN_SAVE_NATIVE_PASS" in logs
        finally:fixture.unlink(missing_ok=True)
        for idx,p in enumerate((a,b)):
            assert (p.read_bytes(),p.stat().st_ino,p.stat().st_mtime_ns)==before[idx],"clean CMYK bytes or inode changed"
            with Image.open(p) as im:assert im.mode=="CMYK" and im.info["icc_profile"]==icc
        assert c.read_bytes()!=before[2][0]
        with Image.open(c) as im:assert im.mode=="CMYK" and im.info["icc_profile"]==icc
        # Unchanged original K-only and mixed ink survived bit for bit.
        with Image.open(a) as im:assert im.getpixel((0,0))==(0,0,0,180) and im.getpixel((1,0))==(80,50,20,100)
        print("CMYK_SAVE_BYTES_PASS untouched original + corrected absolute TIFF, explicit edited replacement")
    finally:
        if prev is None:os.environ.pop("XDG_DATA_HOME",None)
        else:os.environ["XDG_DATA_HOME"]=prev
