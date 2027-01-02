#!/usr/bin/env python3
"""Soul-owned local Canvas archive. Explicit commands, bounded data-only records."""
import datetime as dt
import base64
import binascii
import fcntl
import io
import selectors
import subprocess
import warnings
import hashlib
import json
import math
import os
import pathlib
import re
import stat
import sys
import tempfile
import time
import uuid

LIMIT = 1_048_576
RGBA_REQUEST_LIMIT = 2*1024*1024
MAX_STROKES = 256
MAX_STROKE_POINTS = 2048
MAX_DOCUMENT_POINTS = 20000
MAX_STROKE_LAYERS = 8
MAX_CANVASES = 256
MAX_WORLD = 1_000_000
MAX_IMAGE_BYTES = 16*1024*1024
MAX_ASSET_BYTES = 64*1024*1024
MAX_IMAGE_PIXELS = 16_000_000
MAX_ASSETS = 256
MAX_ASSET_TOTAL = 512*1024*1024
IMAGE_TYPES = ("image/png","image/jpeg","image/webp")
ID = re.compile(r"[a-f0-9]{32}\Z")
DIGEST = re.compile(r"[a-f0-9]{64}\Z")

# Sibling module from this exact application, not a dynamically loaded profile.
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import canvas_file_target as FileTarget
import cmyk_print as Print
import cmyk_tile_store as Tiles
import rgba_tile_store as Rgba
import rgba_sparse_affine as RgbaAffine
import timelapse_journal as Timeline
import color_profile_store as Icc
import color_profile_catalog as Catalog


class Refused(ValueError):
    pass


def need(ok, reason="INVALID_CANVAS"):
    if not ok:
        raise Refused(reason)


def exact(obj, keys):
    need(isinstance(obj, dict) and set(obj) == set(keys))


def integer(v, lo, hi):
    need(type(v) is int and lo <= v <= hi)
    return v


def finite(v, lo, hi):
    need(type(v) in (int, float) and math.isfinite(v) and lo <= v <= hi)
    return v


def name(v):
    need(isinstance(v, str) and v == v.strip() and 1 <= len(v.encode("utf-16-le")) // 2 <= 48
         and not any(ord(c) < 32 or 127 <= ord(c) <= 159 or ord(c) in (0x2028, 0x2029) for c in v))
    return v


def animation_cel_count(obj):
    """Validate initial authored cel identities, not timelapse checkpoints."""
    if "animation" not in obj:
        return 0
    a=obj["animation"]
    exact(a,("version","celIds","activeCelId"))
    need(type(a["version"]) is int and a["version"]==1,"INVALID_ANIMATION_CELS")
    ids=a["celIds"]
    need(isinstance(ids,list) and 1<=len(ids)<=64 and
         all(isinstance(i,str) and re.fullmatch(r"layer-[1-9][0-9]{0,8}",i) for i in ids)
         and len(set(ids))==len(ids) and a["activeCelId"] in ids,"INVALID_ANIMATION_CEL_IDS")
    need(obj["version"]==2 and obj["metadata"]["colorExpression"]!="CMYK"
         and "printComposite" not in obj and isinstance(obj.get("layers"),list),"INVALID_ANIMATION_CANVAS")
    layers={l["id"]:l for l in obj["layers"]}
    need(obj["selectedLayerId"] not in ids or obj["selectedLayerId"]==a["activeCelId"],"INVALID_ANIMATION_SELECTION")
    for i in ids:
        l=layers.get(i)
        need(l is not None and l["visible"]==(i==a["activeCelId"]) and
             not l.get("folderId") and not l.get("clipBaseId") and not l.get("linkGroupId") and
             not l.get("referenceLayer") and l.get("storageType") not in
             ("adjustment","perspective3d","ruler-frame","file-object"),"INVALID_ANIMATION_CEL_LAYER")
    need(not any(l.get("clipBaseId") in ids for l in obj["layers"]),"ANIMATION_CEL_CLIP_UNSUPPORTED")
    return len(ids)

def mask_metrics(mask,bw,bh):
    strokes=points=runs=0
    mask_has_content=False
    need(isinstance(mask,dict) and type(mask.get("version")) is int and mask["version"] in (1,2),"INVALID_LAYER_MASK");exact(mask,("version","enabled","content")+(("base","region") if mask["version"]==2 else ()));need(type(mask["enabled"]) is bool and isinstance(mask["content"],list) and len(mask["content"])<=128,"INVALID_LAYER_MASK")
    if mask["version"]==2:
        need(type(mask["base"]) is int and mask["base"] in (0,255),"INVALID_MASK_BASE")
        if mask["region"] is not None:
            exact(mask["region"],("width","height","runs"));region_mask(mask["region"]);runs+=len(mask["region"]["runs"]);mask_has_content=True
    for mark in mask["content"]:
        need(isinstance(mark,dict) and mark.get("kind")=="stroke","MASK_STROKES_ONLY");stroke_record(mark,bw,bh,mask=True);strokes+=1;points+=len(mark["points"]);runs+=len(mark.get("clip",{}).get("runs",[]));mask_has_content=True
    return strokes,points,runs,mask_has_content

def document(obj):
    need(isinstance(obj, dict) and type(obj.get("version")) is int and obj["version"] in (1, 2))
    common=("version", "name", "x", "y", "worldWidth", "worldHeight", "camera", "content")
    if "skySeed" in obj:
        integer(obj["skySeed"],1,2**31-1)
        common+=("skySeed",)
    if "skyGuide" in obj:
        guide=obj["skyGuide"]
        if isinstance(guide,dict) and guide.get("mode")=="checker":
            exact(guide,("mode",))
        elif isinstance(guide,dict) and guide.get("mode")=="live" and guide.get("observer")=="cpu":
            exact(guide,("mode","observer"))
        else:
            if isinstance(guide,dict) and guide.get("mode")=="fixed" and guide.get("observer")=="cpu":
                exact(guide,("mode","observer","lat","lon","utc"))
            else:
                exact(guide,("mode","lat","lon","utc"))
            need(guide["mode"] in ("fixed","live"))
            finite(guide["lat"],-90,90);finite(guide["lon"],-180,180)
            need(isinstance(guide["utc"],str) and re.fullmatch(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}",guide["utc"]))
            try:dt.datetime.fromisoformat(guide["utc"])
            except ValueError:raise Refused("INVALID_UTC")
        common+=("skyGuide",)
    if "skyIss" in obj:
        need(type(obj["skyIss"]) is bool,"INVALID_ISS_TRACKER_SETTING");common+=("skyIss",)
    if "guideOpacity" in obj:
        # Every explicit value, including 100 (solid gray), is retained.
        # An absent legacy field remains absent; the shared viewer default is 40.
        integer(obj["guideOpacity"],0,100)
        common+=("guideOpacity",)
    if "proofProfile" in obj:
        need(not isinstance(obj.get("metadata"),dict) or obj["metadata"].get("colorExpression")!="CMYK","RGB DOCUMENT PROOF REQUIRED")
        Icc.ref(obj["proofProfile"]);common+=("proofProfile",)
    if "workingProfile" in obj:
        need(not isinstance(obj.get("metadata"),dict) or obj["metadata"].get("colorExpression")=="RGB","WORKING RGB DOCUMENT REQUIRED")
        Icc.working_ref(obj["workingProfile"]);common+=("workingProfile",)
    if "animation" in obj:common+=("animation",)
    if "soloVisibility" in obj:common+=("soloVisibility",)
    if "timelapse" in obj:common+=("timelapse",)
    if "printComposite" in obj:common+=("printComposite",)
    if "layers" in obj:
        common+=("layers","selectedLayerId","nextLayerId")
        if "classicPerspectiveTargetId" in obj:common+=("classicPerspectiveTargetId",)
        if "nextTextId" in obj:common+=("nextTextId",)
        if "nextLinkGroupId" in obj:common+=("nextLinkGroupId",);integer(obj["nextLinkGroupId"],1,1000000000)
        if "layerTags" in obj or "nextLayerTagId" in obj:
            common+=("layerTags","nextLayerTagId")
        if any(k in obj for k in ("layerFolders","nextLayerFolderId","selectedFolderId")):
            common+=("layerFolders","nextLayerFolderId","selectedFolderId")
    exact(obj, common + (("size",) if obj["version"] == 1 else ("width", "height", "metadata")))
    name(obj["name"])
    if obj["version"] == 1:
        bw=bh=integer(obj["size"],8,MAX_WORLD)
    else:
        bw=integer(obj["width"],8,MAX_WORLD)
        bh=integer(obj["height"],8,MAX_WORLD)
        meta=obj["metadata"]
        exact(meta,("dpi","colorExpression","unit","project","paperColor")+(("paperColorMemory",) if isinstance(meta,dict) and "paperColorMemory" in meta else ()))
        if "paperColorMemory" in meta: need(isinstance(meta["paperColorMemory"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",meta["paperColorMemory"]),"INVALID_PAPER_SWATCH")
        integer(meta["dpi"],1,2400)
        need(meta["colorExpression"] in ("RGB","CMYK","Grayscale") and meta["unit"] in ("px","in","cm"))
        integer(meta["project"],1,6)
        need(meta["paperColor"] is None or isinstance(meta["paperColor"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",meta["paperColor"]))
    width = integer(obj["worldWidth"], 64, MAX_WORLD)
    height = integer(obj["worldHeight"], 64, MAX_WORLD)
    integer(obj["x"], 0, width - bw)
    integer(obj["y"], 0, height - bh)
    cam = obj["camera"]
    exact(cam, ("x", "y", "zoom")+tuple(k for k in ("rotation","mirrorY","mirrorX") if isinstance(cam,dict) and k in cam))
    for k in ("mirrorY","mirrorX"):
        if k in cam: need(type(cam[k]) is bool)
    if "rotation" in cam:
        integer(cam["rotation"],0,330)
        need(cam["rotation"]%30==0)
    finite(cam["x"], 0, MAX_WORLD)
    finite(cam["y"], 0, MAX_WORLD)
    finite(cam["zoom"], 1 / 4096, 16)
    content=obj["content"]
    need(isinstance(content,list) and len(content)<=1,"CONTENT_NOT_SUPPORTED")
    if content:
        need(obj["version"]==2,"CONTENT_NOT_SUPPORTED")
        image_record(content[0]);need("object" not in content[0],"INVALID_FILE_OBJECT_LAYER")
    if "layers" in obj:
        need(not content,"AMBIGUOUS_LAYER_CONTENT")
        layers=obj["layers"];need(isinstance(layers,list) and len(layers)<=128,"LAYER_LIMIT")
        next_id=integer(obj["nextLayerId"],1,1000000000)
        preset_tags={"none","red","orange","yellow","green","omnitrix","cyan","blue","magenta","purple","rose","black","white"}
        tag_ids=set(preset_tags);tag_names=set(preset_tags)
        if "layerTags" in obj:
            tags=obj["layerTags"];next_tag=integer(obj["nextLayerTagId"],1,1000000000);need(isinstance(tags,list) and len(tags)<=64,"TAG_LIMIT")
            for tag in tags:
                exact(tag,("id","name","hex"));name(tag["name"])
                need(isinstance(tag["id"],str) and re.fullmatch(r"tag-[1-9][0-9]{0,8}",tag["id"]) and int(tag["id"][4:])<next_tag and tag["id"] not in tag_ids,"INVALID_TAG_ID")
                need(tag["name"].strip().lower() not in tag_names and isinstance(tag["hex"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",tag["hex"]),"INVALID_TAG")
                tag_ids.add(tag["id"]);tag_names.add(tag["name"].strip().lower())
        folder_ids={""};folder_map={}
        if "layerFolders" in obj:
            folders=obj["layerFolders"];next_folder=integer(obj["nextLayerFolderId"],1,1000000000);need(isinstance(folders,list) and len(folders)<=64,"FOLDER_LIMIT")
            for folder in folders:
                exact(folder,("id","name","parentId","collapsed")+tuple(k for k in ("visible","locked","opacity","blendMode","mask") if k in folder));name(folder["name"])
                if "visible" in folder:need(type(folder["visible"]) is bool,"INVALID_FOLDER_VISIBILITY")
                if "locked" in folder:need(type(folder["locked"]) is bool,"INVALID_FOLDER_LOCK")
                if "opacity" in folder:integer(folder["opacity"],0,100)
                if "blendMode" in folder:need(folder["blendMode"] in ("pass-through","normal","darken","multiply","color-burn","linear-burn","subtract","lighten","screen","color-dodge","glow-dodge","add","add-glow","overlay","soft-light","hard-light","difference","vivid-light"),"INVALID_FOLDER_BLEND")
                need(isinstance(folder["id"],str) and re.fullmatch(r"folder-[1-9][0-9]{0,8}",folder["id"]) and int(folder["id"][7:])<next_folder and folder["id"] not in folder_ids and type(folder["collapsed"]) is bool,"INVALID_FOLDER")
                need(isinstance(folder["parentId"],str),"INVALID_FOLDER");folder_ids.add(folder["id"]);folder_map[folder["id"]]=folder["parentId"]
            for key in folder_map:
                seen=set();cursor=key
                while cursor:
                    need(cursor in folder_map and cursor not in seen and len(seen)<8,"FOLDER_CYCLE_OR_DEPTH")
                    seen.add(cursor);cursor=folder_map[cursor]
            need(isinstance(obj["selectedFolderId"],str) and obj["selectedFolderId"] in folder_ids,"INVALID_SELECTED_FOLDER")
        ids=set();images=0;strokes=0;points=0;stroke_layers=set();runs=0;text_ids=set();text_chars=0
        next_text=integer(obj.get("nextTextId",1),1,1000000000)
        need(sum(isinstance(l,dict) and isinstance(l.get("rulerFrame"),dict) and l["rulerFrame"].get("snap") is True for l in layers)<=1,"MULTIPLE_RULER_FRAME_SNAP_TARGETS")
        for layer in layers:
            exact(layer,("id","name","visible","opacity","content")+tuple(k for k in ("locked","tagId","blendMode","folderId","storageType","clipBaseId","mask","coverageTint","protectAlpha","linkGroupId","layerStyle","adjustment","halftoneRecipe","referenceLayer","draftLayer","perspective3d","rulerFrame","fill","positionLocked") if k in layer))
            if "positionLocked" in layer:need(type(layer["positionLocked"]) is bool and layer.get("storageType") not in ("adjustment","perspective3d") and not any(isinstance(m,dict) and "cmyk" in m for m in layer["content"]),"INVALID_POSITION_LOCK")
            if "draftLayer" in layer:need(type(layer["draftLayer"]) is bool,"INVALID_DRAFT_LAYER")
            if "layerStyle" in layer:
                layer_style_record(layer["layerStyle"]);need(not (layer["layerStyle"].get("tone",{}).get("enabled") and layer.get("storageType") in ("coverage8","coverage1","halftone")),"INVALID_LAYER_TONE")
            if layer.get("storageType")=="adjustment":
                adjustment_record(layer.get("adjustment"))
                need(layer["content"]==[] and layer.get("blendMode","normal")=="normal" and not any(k in layer for k in ("protectAlpha","layerStyle","linkGroupId","coverageTint","halftoneRecipe")),"INVALID_ADJUSTMENT_LAYER")
            else:need("adjustment" not in layer,"INVALID_ADJUSTMENT_LAYER")
            if layer.get("storageType")=="perspective3d":
                perspective_layer_record(layer.get("perspective3d"))
                need(layer["content"]==[] and layer.get("blendMode","normal")=="normal" and not layer.get("protectAlpha") and not layer.get("referenceLayer") and not any(k in layer for k in ("clipBaseId","mask","layerStyle","linkGroupId","coverageTint","halftoneRecipe","adjustment")),"INVALID_PERSPECTIVE_LAYER")
            else:need("perspective3d" not in layer,"INVALID_PERSPECTIVE_LAYER")
            if layer.get("storageType")=="ruler-frame":
                ruler_frame_record(layer.get("rulerFrame"))
                need(layer["content"]==[] and layer.get("blendMode","normal")=="normal" and not layer.get("protectAlpha") and not layer.get("referenceLayer") and not any(k in layer for k in ("clipBaseId","mask","layerStyle","linkGroupId","coverageTint","halftoneRecipe","adjustment","perspective3d")),"INVALID_RULER_FRAME_LAYER")
            else:need("rulerFrame" not in layer,"INVALID_RULER_FRAME_LAYER")
            if "storageType" in layer:need(layer["storageType"] in ("raster","vector","coverage8","coverage1","halftone","adjustment","perspective3d","ruler-frame","file-object","fill-layer"),"INVALID_LAYER_STORAGE")
            coverage=layer.get("storageType") in ("coverage8","coverage1","halftone")
            need((coverage and isinstance(layer.get("coverageTint"),str) and re.fullmatch(r"#[0-9a-fA-F]{6}",layer["coverageTint"])) or (not coverage and "coverageTint" not in layer),"INVALID_COVERAGE_TINT")
            if layer.get("storageType")=="halftone":halftone_record(layer.get("halftoneRecipe"))
            else:need("halftoneRecipe" not in layer,"INVALID_HALFTONE_RECIPE")
            if "locked" in layer:need(type(layer["locked"]) is bool,"INVALID_LAYER_LOCK")
            if "referenceLayer" in layer:need(type(layer["referenceLayer"]) is bool and (not layer["referenceLayer"] or layer.get("storageType")!="adjustment"),"INVALID_REFERENCE_LAYER")
            if "linkGroupId" in layer:need(isinstance(layer["linkGroupId"],str) and re.fullmatch(r"link-[1-9][0-9]{0,8}",layer["linkGroupId"]) and "nextLinkGroupId" in obj and int(layer["linkGroupId"][5:])<obj["nextLinkGroupId"],"INVALID_LAYER_LINK")
            if "clipBaseId" in layer:
                clip=layer["clipBaseId"];need(isinstance(clip,str),"INVALID_CLIP_BASE")
                if re.fullmatch(r"folder-[1-9][0-9]{0,8}",clip):
                    need("layerFolders" in obj and int(clip[7:])<next_folder,"INVALID_CLIP_BASE")
                    folder=next((f for f in folders if f["id"]==clip),None)
                    need(folder is None or folder.get("blendMode","normal")=="normal","CLIP_BASE_FOLDER_REQUIRES_NORMAL")
                else:need(re.fullmatch(r"layer-[1-9][0-9]{0,8}",clip) and clip!=layer["id"] and int(clip[6:])<next_id,"INVALID_CLIP_BASE")
            if "folderId" in layer:need(isinstance(layer["folderId"],str) and layer["folderId"] in folder_ids,"INVALID_LAYER_FOLDER")
            if "blendMode" in layer:need(layer["blendMode"] in ("normal","darken","multiply","color-burn","linear-burn","subtract","lighten","screen","color-dodge","glow-dodge","add","add-glow","overlay","soft-light","hard-light","difference","vivid-light"),"INVALID_BLEND_MODE")
            if "tagId" in layer:need(isinstance(layer["tagId"],str) and layer["tagId"] in tag_ids,"INVALID_LAYER_TAG")
            need(isinstance(layer["id"],str) and re.fullmatch(r"layer-[1-9][0-9]{0,8}",layer["id"]))
            need(layer["id"] not in ids and int(layer["id"][6:])<next_id)
            ids.add(layer["id"]);name(layer["name"]);need(type(layer["visible"]) is bool)
            integer(layer["opacity"],0,100)
            records=layer["content"]
            need(isinstance(records,list) and len(records)<=MAX_STROKES+1,"CONTENT_NOT_SUPPORTED")
            if "fill" in layer:
                integer(layer["fill"],0,100)
                need(layer.get("storageType") not in ("adjustment","perspective3d","ruler-frame") and not any(isinstance(m,dict) and "cmyk" in m for m in records),"INVALID_LAYER_FILL")
            if "protectAlpha" in layer:
                need(type(layer["protectAlpha"]) is bool and (not layer["protectAlpha"] or layer.get("storageType")=="raster" or ("storageType" not in layer and bool(records) and all(isinstance(m,dict) and m.get("kind") in ("raster-patch","raster-cut","raster-keep") for m in records))),"INVALID_PROTECT_ALPHA")
            if layer.get("storageType")=="file-object":
                need(obj["version"]==2 and len(records)==1 and isinstance(records[0],dict) and records[0].get("kind")=="image" and "object" in records[0] and "cmyk" not in records[0] and not layer.get("protectAlpha") and "linkGroupId" not in layer,"INVALID_FILE_OBJECT_LAYER")
            else:need(not any(isinstance(m,dict) and "object" in m for m in records),"INVALID_FILE_OBJECT_LAYER")
            need((layer.get("storageType")=="fill-layer" and len(records)==1 and isinstance(records[0],dict) and records[0].get("kind")=="fill-layer" and not layer.get("protectAlpha") and "linkGroupId" not in layer) or (layer.get("storageType")!="fill-layer" and not any(isinstance(m,dict) and m.get("kind")=="fill-layer" for m in records)),"INVALID_FILL_LAYER")
            image_count=0;has_stroke=False
            for mark in records:
                need(isinstance(mark,dict),"CONTENT_NOT_SUPPORTED")
                if layer.get("storageType") in ("raster","coverage8","coverage1","halftone"):need(mark.get("kind") in ("raster-cut","raster-patch","raster-keep") or layer.get("storageType")=="raster" and mark.get("kind")=="rgba-tiled","RASTER_LAYER_REQUIRES_PIXELS")
                if layer.get("storageType")=="vector":need(mark.get("kind")=="text" or mark.get("kind")=="stroke" and mark.get("tool")!="pixel" and "clip" not in mark and "gridEraser" not in mark,"VECTOR_LAYER_REQUIRES_PATHS_OR_TEXT")
                if mark.get("kind")=="image":
                    need(obj["version"]==2 and image_count==0 and not has_stroke,"CONTENT_NOT_SUPPORTED")
                    image_record(mark);images+=1;image_count+=1
                elif mark.get("kind")=="rgba-tiled":
                    need(obj["version"]==2 and obj["metadata"]["colorExpression"]=="RGB" and layer.get("storageType")=="raster" and len(records)==1 and (bw,bh)==(mark.get("width"),mark.get("height")),"RGBA_TILE_LAYER_REQUIRED")
                    Rgba.validate_mark(mark)
                elif mark.get("kind")=="fill-layer":
                    exact(mark,("kind","recipe"));fill_layer_recipe(mark["recipe"])
                elif mark.get("kind")=="stroke":
                    stroke_record(mark,bw,bh);strokes+=1;points+=len(mark["points"]);runs+=len(mark.get("clip",{}).get("runs",[]));has_stroke=True
                elif mark.get("kind")=="region-fill":
                    region_record(mark);runs+=len(mark["runs"]);strokes+=1;has_stroke=True
                elif mark.get("kind") in ("raster-patch","raster-cut","raster-keep"):
                    raster_record(mark)
                    if coverage and mark["kind"]=="raster-patch":need(all(r[3:6]==[0,0,0] and (layer["storageType"]!="coverage1" or r[6]==255) for r in mark["runs"]),"INVALID_COVERAGE_PIXELS")
                    runs+=len(mark["runs"]);strokes+=1;has_stroke=True
                elif mark.get("kind")=="text":
                    text_record(mark);need(mark["id"] not in text_ids and int(mark["id"][5:])<next_text,"INVALID_TEXT_ID");text_ids.add(mark["id"]);text_chars+=len(mark["text"].encode("utf-16-le"))//2;strokes+=1;has_stroke=True
                else:raise Refused("CONTENT_NOT_SUPPORTED")
            if "mask" in layer:
                ms,mp,mr,mh=mask_metrics(layer["mask"],bw,bh);strokes+=ms;points+=mp;runs+=mr;has_stroke|=mh
            if has_stroke:stroke_layers.add(layer["id"])
        for folder in obj.get("layerFolders",[]):
            if "mask" in folder:
                ms,mp,mr,mh=mask_metrics(folder["mask"],bw,bh);strokes+=ms;points+=mp;runs+=mr
                if mh:stroke_layers.add(folder["id"])
        if "classicPerspectiveTargetId" in obj:
            target=obj["classicPerspectiveTargetId"]
            need(isinstance(target,str) and (target=="" or any(l["id"]==target and l.get("storageType")=="perspective3d" for l in layers)),"INVALID_PERSPECTIVE_TARGET")
        stages={l["id"] for l in layers if l.get("perspective3d",{}).get("role")=="stage"}
        need(all(l["perspective3d"]["stageId"] in stages for l in layers if l.get("perspective3d",{}).get("role") in ("box","plane")),"ORPHAN_PERSPECTIVE_BOX")
        cel_count=animation_cel_count(obj)
        ordinary_stroke_layers=stroke_layers.difference(obj["animation"]["celIds"]) if cel_count else stroke_layers
        allowed_stroke_layers=MAX_STROKE_LAYERS-(1 if cel_count else 0)
        need(strokes<=MAX_STROKES and points<=MAX_DOCUMENT_POINTS and runs<=32768 and text_chars<=32768 and len(ordinary_stroke_layers)<=allowed_stroke_layers,"DRAWING_LIMIT")
        need(images<=32,"IMAGE_LAYER_LIMIT")
        tiled=[l for l in layers if any(m.get("kind")=="rgba-tiled" for m in l["content"])]
        need(len(tiled)<=Rgba.MAX_LAYERS and bw*bh*len(tiled)<=Rgba.MAX_BOARD_PIXELS,"RGBA_TILE_BOARD_LIMIT")
        if any(l["visible"] and l["opacity"] and (l.get("blendMode","normal")!="normal" or "clipBaseId" in l or l.get("mask",{}).get("enabled") and (l["mask"].get("version")==2 or l["mask"]["content"])) for l in layers):
            need(sum(bool(l["visible"] and l["opacity"] and l["content"]) for l in layers)<=16,"BLEND_LAYER_LIMIT")
        need(obj["selectedLayerId"] in ids or obj["selectedLayerId"]=="" and not ids)

    if "soloVisibility" in obj:
        q=obj["soloVisibility"];exact(q,("version","target","rows"));need(type(q["version"]) is int and q["version"]==1 and "layers" in obj and "animation" not in obj,"INVALID_SOLO")
        ls=obj["layers"];fs=obj.get("layerFolders",[]);rows=ls+fs
        need(isinstance(q["rows"],list) and len(q["rows"])==len(rows),"INVALID_SOLO_ROWS")
        for row,original in zip(rows,q["rows"]):
            exact(original,("id","visible"));need(original["id"]==row["id"] and type(original["visible"]) is bool,"INVALID_SOLO_ROW")
        before={v["id"]:v["visible"] for v in q["rows"]}
        byfolder={f["id"]:f for f in fs}
        def path(fid):
            result=set()
            while fid:
                need(fid in byfolder and fid not in result,"INVALID_SOLO_FOLDER")
                result.add(fid);fid=byfolder[fid]["parentId"]
            return result
        t=next((l for l in ls if l["id"]==q["target"]),None)
        f=byfolder.get(q["target"])
        need(t is not None or f is not None,"INVALID_SOLO_TARGET")
        if t is not None:
            need(t.get("storageType") not in ("adjustment","perspective3d","ruler-frame") and not any("cmyk" in m for m in t["content"]),"INVALID_SOLO_TYPE")
            shown={t["id"]}|path(t.get("folderId",""))
            if t.get("clipBaseId"):
                base=next((l for l in ls if l["id"]==t["clipBaseId"]),None)
                if t["clipBaseId"].startswith("folder-"):
                    basefolder=byfolder.get(t["clipBaseId"]);need(basefolder is not None and basefolder["parentId"]==t.get("folderId","") and basefolder.get("blendMode","normal")=="normal","INVALID_SOLO_CLIP")
                    shown.add(basefolder["id"]);shown|={l["id"] for l in ls if basefolder["id"] in path(l.get("folderId","")) and before[l["id"]]};shown|={v["id"] for v in fs if basefolder["id"] in path(v["id"]) and before[v["id"]]}
                else:
                    need(base is not None and base.get("folderId","")==t.get("folderId",""),"INVALID_SOLO_CLIP")
                    shown.add(base["id"])
        else:
            shown=path(f["id"])
            shown|={l["id"] for l in ls if f["id"] in path(l.get("folderId","")) and before[l["id"]]}
            shown|={v["id"] for v in fs if f["id"] in path(v["id"]) and before[v["id"]]}
        need(all(row.get("visible",True)==(row["id"] in shown) for row in rows),"INVALID_SOLO_PROJECTION")
    if "animation" in obj:need("layers" in obj,"ANIMATION_CEL_LAYERS_REQUIRED")
    print_marks=[m for l in obj.get("layers",[]) for m in l["content"] if m.get("kind")=="image" and "cmyk" in m]
    need(not any("cmyk" in m for m in content),"PRINT_CMYK_LAYER_REQUIRED")
    if print_marks:
        need("soloVisibility" not in obj,"INVALID_SOLO_PRINT")
        mark=print_marks[0];layers=obj["layers"]
        need(obj["version"]==2 and obj["metadata"]["colorExpression"]=="CMYK" and obj["metadata"]["dpi"]==mark["cmyk"]["dpi"] and obj["metadata"]["paperColor"] is None and not obj.get("layerFolders") and "timelapse" not in obj and (bw,bh)==(mark["width"],mark["height"]),"PRINT_CMYK_LAYER_REQUIRED")
        if "printComposite" in obj:
            composite=image_record(obj["printComposite"])
            tiled=mark["cmyk"]["version"]==3
            if tiled:
                need(all(m["cmyk"]["version"]==3 and "stackSha256" not in m["cmyk"] for m in print_marks) and composite.get("cmyk",{}).get("version")==3 and "stackSha256" in composite["cmyk"],"PRINT_TILE_STACK_RECEIPT")
            else:need(all(m["cmyk"]["version"]!=3 for m in print_marks) and composite.get("cmyk",{}).get("version")==2,"PRINT_CMYK_STACK_LIMIT")
            need(len(layers)==len(print_marks) and len(layers)<=(Tiles.MAX_STACK_LAYERS if tiled else Print.MAX_STACK_LAYERS) and bw*bh*len(layers)<=(Tiles.MAX_STACK_PIXELS if tiled else Print.MAX_STACK_SAMPLES),"PRINT_CMYK_STACK_LIMIT")
            signature=lambda m:(m["width"],m["height"],m["cmyk"]["profileSha256"],m["cmyk"]["dpi"])
            need(signature(composite)==signature(mark) and all(signature(m)==signature(mark) for m in print_marks),"PRINT_CMYK_LAYER_PROFILE_OR_GEOMETRY")
        else:
            need(len(layers)==1 and len(print_marks)==1 and layers[0]["visible"] and layers[0]["opacity"]==100 and "stackSha256" not in mark["cmyk"],"PRINT_CMYK_FLAT_SEPARATIONS_ONLY")
        for l in layers:
            need(len(l["content"])==1 and "cmyk" in l["content"][0] and l.get("blendMode","normal")=="normal" and not any(k in l for k in ("folderId","storageType","clipBaseId","mask","coverageTint","protectAlpha","linkGroupId","layerStyle","adjustment","halftoneRecipe")) and not l.get("referenceLayer") and not l.get("draftLayer"),"PRINT_CMYK_UNSUPPORTED_LAYER")
    else:need("printComposite" not in obj,"PRINT_CMYK_LAYER_REQUIRED")
    if "timelapse" in obj:timelapse_record(obj["timelapse"])
    return obj


def perspective_camera_views(bank):
    exact(bank,("version","nextId","views"));integer(bank["version"],1,1)
    serial=integer(bank["nextId"],1,1000000)
    need(isinstance(bank["views"],list) and len(bank["views"])<=8,"INVALID_CAMERA_VIEWS")
    seen=set()
    for row in bank["views"]:
        exact(row,("id","pose"));rid=integer(row["id"],1,serial-1)
        need(rid not in seen,"DUPLICATE_CAMERA_VIEW");seen.add(rid)
        pose=row["pose"];need(isinstance(pose,dict),"INVALID_CAMERA_VIEW")
        pan=("panRight","panUp") if "panRight" in pose or "panUp" in pose else ()
        exact(pose,("yaw","pitch","roll","fov","distance")+pan)
        for k,lo,hi in (("yaw",-180,180),("pitch",-89,89),("roll",-180,180),("fov",20,120),("distance",2,24)):integer(pose[k],lo,hi)
        for k in pan:
            n=pose[k];need(type(n) in (int,float) and -16<=n<=16,"INVALID_CAMERA_VIEW_PAN")

def ruler_frame_record(value):
    exact(value,("version","kind","points","snap"))
    need(type(value["version"]) is int and value["version"]==1 and value["kind"] in ("ruler","frame") and type(value["snap"]) is bool,"INVALID_RULER_FRAME")
    points=value["points"];need(isinstance(points,list) and len(points)==2,"INVALID_RULER_FRAME")
    for p in points:
        need(isinstance(p,list) and len(p)==2,"INVALID_RULER_FRAME")
        for coordinate in p:finite(coordinate,-1000000,1000000)
    dx=points[1][0]-points[0][0];dy=points[1][1]-points[0][1]
    need((dx*dx+dy*dy>=4 if value["kind"]=="ruler" else abs(dx)>=2 and abs(dy)>=2),"INVALID_RULER_FRAME")
    return value


def perspective_layer_record(value):
    need(isinstance(value,dict) and type(value.get("version")) is int and value["version"]==1,"INVALID_PERSPECTIVE_LAYER")
    rotation=("rotationX","rotationY","rotationZ")
    optional=rotation if any(k in value for k in rotation) else ()
    if value.get("role")!="stage":
        for key in optional:
            n=value.get(key);need(type(n) in (int,float) and -180<=n<=180,"INVALID_PERSPECTIVE_ROTATION")
    if value.get("role")=="stage":
        pan=("panRight","panUp") if "panRight" in value or "panUp" in value else ()
        exact(value,("version","role","x","y","scale","yaw","pitch","roll","fov","distance","width","depth","divX","divZ")+pan+(("cameraViews",) if "cameraViews" in value else ()))
        if "cameraViews" in value:perspective_camera_views(value["cameraViews"])
        for k in pan:
            n=value[k];need(type(n) in (int,float) and -16<=n<=16,"INVALID_CAMERA_PAN")
        ranges=(("x",-2,3),("y",-2,3),("scale",.05,2),("width",1,1000),("depth",1,1000))
        for key,lo,hi in (("yaw",-180,180),("pitch",-89,89),("roll",-180,180),("fov",20,120),("distance",2,24),("divX",1,64),("divZ",1,64)):integer(value[key],lo,hi)
    elif value.get("role")=="plane":
        exact(value,("version","role","stageId","x","y","z","width","depth","divX","divZ")+optional)
        need(isinstance(value["stageId"],str) and re.fullmatch(r"layer-[1-9][0-9]{0,8}",value["stageId"]),"INVALID_PERSPECTIVE_LAYER")
        integer(value["divX"],1,64);integer(value["divZ"],1,64)
        ranges=(("x",-1000,1000),("y",-1000,1000),("z",-1000,1000),("width",1,1000),("depth",1,1000))
    else:
        exact(value,("version","role","stageId","x","y","z","width","height","depth")+optional)
        need(value["role"]=="box" and isinstance(value["stageId"],str) and re.fullmatch(r"layer-[1-9][0-9]{0,8}",value["stageId"]),"INVALID_PERSPECTIVE_LAYER")
        ranges=(("x",-1000,1000),("y",-1000,1000),("z",-1000,1000),("width",1,1000),("height",1,1000),("depth",1,1000))
    for key,lo,hi in ranges:
        n=value[key];need(type(n) in (int,float) and lo<=n<=hi,"INVALID_PERSPECTIVE_LAYER")
    return value

def adjustment_record(value):
    need(isinstance(value,dict) and type(value.get("version")) is int,"INVALID_ADJUSTMENT")
    if value["version"]==1:
        exact(value,("version","brightness","contrast","hue","saturation"))
        for k in ("brightness","contrast","saturation"):integer(value[k],-100,100)
        integer(value["hue"],-180,180)
    else:
        need(value["version"]==2,"INVALID_ADJUSTMENT")
        kind=value.get("kind")
        if kind=="levels":
            exact(value,("version","kind","inputBlack","inputWhite","gamma","outputBlack","outputWhite"))
            for k in ("inputBlack","inputWhite","outputBlack","outputWhite"):integer(value[k],0,255)
            integer(value["gamma"],10,300)
            need(value["inputBlack"]<value["inputWhite"] and value["outputBlack"]<=value["outputWhite"],"INVALID_ADJUSTMENT_LEVELS")
        elif kind=="curves":
            exact(value,("version","kind","points"))
            need(isinstance(value["points"],list) and len(value["points"])==5,"INVALID_ADJUSTMENT_CURVE")
            for n in value["points"]:integer(n,0,255)
        elif kind=="black-white":
            exact(value,("version","kind","red","green","blue"))
            for k in ("red","green","blue"):integer(value[k],0,200)
            need(sum(value[k] for k in ("red","green","blue"))>0,"INVALID_ADJUSTMENT_WEIGHTS")
        else:need(False,"INVALID_ADJUSTMENT_KIND")
    return value

def layer_style_record(style):
    need(isinstance(style,dict) and type(style.get("version")) is int and style["version"] in (1,2,3,4),"INVALID_LAYER_STYLE")
    exact(style,("version","colorOverlay")+(("outline",) if style["version"]>=2 else ())+(("dropShadow","outerGlow") if style["version"]>=3 else ())+(("layerColor","tone","watercolorEdge") if style["version"]==4 else ()))
    overlay=style["colorOverlay"];exact(overlay,("enabled","color","opacity"))
    need(type(overlay["enabled"]) is bool and isinstance(overlay["color"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",overlay["color"]),"INVALID_LAYER_STYLE")
    integer(overlay["opacity"],0,100)
    if style["version"]>=2:
        outline=style["outline"];exact(outline,("enabled","color","opacity","size")+(("antiAlias",) if style["version"]==4 else ()))
        if style["version"]==4:need(type(outline["antiAlias"]) is bool,"INVALID_LAYER_OUTLINE")
        need(type(outline["enabled"]) is bool and isinstance(outline["color"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",outline["color"]),"INVALID_LAYER_OUTLINE")
        integer(outline["opacity"],0,100);integer(outline["size"],1,32)
    if style["version"]>=3:
        for key in ("dropShadow","outerGlow"):
            fx=style[key];exact(fx,("enabled","color","opacity","size")+(("offsetX","offsetY") if key=="dropShadow" else ()))
            need(type(fx["enabled"]) is bool and isinstance(fx["color"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",fx["color"]),"INVALID_LAYER_STYLE_BLUR")
            integer(fx["opacity"],0,100);integer(fx["size"],1,32)
            if key=="dropShadow":integer(fx["offsetX"],-32,32);integer(fx["offsetY"],-32,32)
    if style["version"]==4:
        layer_color=style["layerColor"];exact(layer_color,("enabled","dark","light"))
        need(type(layer_color["enabled"]) is bool and all(isinstance(layer_color[k],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",layer_color[k]) for k in ("dark","light")),"INVALID_LAYER_COLOR")
        tone=style["tone"];exact(tone,("enabled","color","recipe"))
        need(type(tone["enabled"]) is bool and isinstance(tone["color"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",tone["color"]),"INVALID_LAYER_TONE")
        halftone_record(tone["recipe"])
        edge=style["watercolorEdge"];exact(edge,("enabled","size","strength"))
        need(type(edge["enabled"]) is bool,"INVALID_WATERCOLOR_EDGE")
        integer(edge["size"],1,32);integer(edge["strength"],0,100)
    return style


def timelapse_record(record,single=False):
    if isinstance(record,dict) and record.get("version")==2 and not single:
        return Timeline.ref(record)
    exact(record,("version","enabled","paused","marks","frames"))
    need(type(record["version"]) is int and record["version"]==1 and type(record["enabled"]) is bool and type(record["paused"]) is bool,"INVALID_TIMELAPSE")
    need(isinstance(record["marks"],list) and len(record["marks"])<=(4096 if single else 2048) and isinstance(record["frames"],list) and len(record["frames"])<=(1 if single else 512) and len(canon(record))<=(Timeline.FRAME_BYTES if single else 128000),"TIMELAPSE_LIMIT")
    need(bool(record["frames"]) or record["paused"],"INVALID_TIMELAPSE_EMPTY")
    marks=record["marks"];need(all(isinstance(m,dict) for m in marks),"INVALID_TIMELAPSE_MARK");need(len({canon(m) for m in marks})==len(marks),"DUPLICATE_TIMELAPSE_MARK")
    used=set();prior=None
    for frame in record["frames"]:
        exact(frame,("width","height","paperColor","layers","folders"))
        need(prior is None or prior!=frame,"DUPLICATE_TIMELAPSE_FRAME");prior=frame
        w=integer(frame["width"],8,MAX_WORLD);h=integer(frame["height"],8,MAX_WORLD)
        paper=frame["paperColor"];need(paper is None or isinstance(paper,str) and re.fullmatch(r"#[0-9a-fA-F]{6}",paper),"INVALID_TIMELAPSE_PAPER")
        need(isinstance(frame["layers"],list) and len(frame["layers"])<=128 and isinstance(frame["folders"],list) and len(frame["folders"])<=64,"TIMELAPSE_LIMIT")
        layers=[];folders=[];max_layer=max_folder=0;max_text=0
        for f in frame["folders"]:
            exact(f,("id","parentId","opacity","blendMode")+tuple(k for k in ("maskRefs","maskBasis") if k in f));need(isinstance(f["id"],str) and re.fullmatch(r"folder-[1-9][0-9]{0,8}",f["id"]),"INVALID_TIMELAPSE_FOLDER");max_folder=max(max_folder,int(f["id"][7:]));integer(f["opacity"],1,100)
            value={k:v for k,v in f.items() if k not in ("maskRefs","maskBasis")};value.update(name="Folder",collapsed=False,visible=True)
            if "maskRefs" in f:
                refs=f["maskRefs"];need(isinstance(refs,list) and (0 if "maskBasis" in f else 1)<=len(refs)<=128,"INVALID_TIMELAPSE_MASK")
                content=[]
                for index in refs:integer(index,0,len(marks)-1);used.add(index);content.append(marks[index])
                value["mask"]={"version":1,"enabled":True,"content":content}
                if "maskBasis" in f:exact(f["maskBasis"],("base","region"));value["mask"].update(version=2,**f["maskBasis"])
            elif "maskBasis" in f:raise Refused("MASK_BASIS_REQUIRES_REFS")
            folders.append(value)
        for layer in frame["layers"]:
            exact(layer,("id","opacity","blendMode","folderId","refs")+tuple(k for k in ("clipBaseId","maskRefs","maskBasis","storageType","coverageTint","layerStyle","adjustment","halftoneRecipe","draftLayer","fill") if k in layer));need(isinstance(layer["id"],str) and re.fullmatch(r"layer-[1-9][0-9]{0,8}",layer["id"]),"INVALID_TIMELAPSE_LAYER");max_layer=max(max_layer,int(layer["id"][6:]));integer(layer["opacity"],1,100)
            need(isinstance(layer["folderId"],str) and isinstance(layer["refs"],list) and (0 if layer.get("storageType")=="adjustment" else 1)<=len(layer["refs"])<=MAX_STROKES+1,"TIMELAPSE_LIMIT")
            content=[]
            for index in layer["refs"]:
                integer(index,0,len(marks)-1);used.add(index);m=marks[index];content.append(m)
                if m.get("kind")=="text" and isinstance(m.get("id"),str) and re.fullmatch(r"text-[1-9][0-9]{0,8}",m["id"]):max_text=max(max_text,int(m["id"][5:]))
            value={"id":layer["id"],"name":"Layer","visible":True,"opacity":layer["opacity"],"blendMode":layer["blendMode"],"content":content}
            if layer["folderId"]:value["folderId"]=layer["folderId"]
            if "draftLayer" in layer:need(type(layer["draftLayer"]) is bool,"INVALID_DRAFT_LAYER");value["draftLayer"]=layer["draftLayer"]
            if "fill" in layer:value["fill"]=integer(layer["fill"],0,100)
            if "clipBaseId" in layer:value["clipBaseId"]=layer["clipBaseId"]
            if "layerStyle" in layer:
                value["layerStyle"]=layer_style_record(layer["layerStyle"]);need(not (value["layerStyle"].get("tone",{}).get("enabled") and layer.get("storageType") in ("coverage8","coverage1","halftone")),"INVALID_LAYER_TONE")
            if layer.get("storageType")=="adjustment":
                value.update(storageType="adjustment",adjustment=adjustment_record(layer.get("adjustment")));need("coverageTint" not in layer and "halftoneRecipe" not in layer,"INVALID_ADJUSTMENT_LAYER")
            elif layer.get("storageType")=="raster":
                need("coverageTint" not in layer and "halftoneRecipe" not in layer,"INVALID_TIMELAPSE_RASTER")
                value["storageType"]="raster"
            elif layer.get("storageType") in ("file-object","fill-layer"):
                need("coverageTint" not in layer and "halftoneRecipe" not in layer,"INVALID_TIMELAPSE_FILE_OBJECT")
                value["storageType"]=layer["storageType"]
            elif "storageType" in layer or "coverageTint" in layer or "halftoneRecipe" in layer:
                need(layer.get("storageType") in ("coverage8","coverage1","halftone") and "coverageTint" in layer,"INVALID_TIMELAPSE_COVERAGE")
                value.update(storageType=layer["storageType"],coverageTint=layer["coverageTint"])
                if layer["storageType"]=="halftone":value["halftoneRecipe"]=halftone_record(layer.get("halftoneRecipe"))
                else:need("halftoneRecipe" not in layer,"INVALID_HALFTONE_RECIPE")
            if "adjustment" in layer:need(layer.get("storageType")=="adjustment","INVALID_ADJUSTMENT_LAYER")
            if "maskRefs" in layer:
                refs=layer["maskRefs"];need(isinstance(refs,list) and (0 if "maskBasis" in layer else 1)<=len(refs)<=128,"INVALID_TIMELAPSE_MASK")
                content=[]
                for index in refs:integer(index,0,len(marks)-1);used.add(index);content.append(marks[index])
                value["mask"]={"version":1,"enabled":True,"content":content}
                if "maskBasis" in layer:
                    exact(layer["maskBasis"],("base","region"))
                    value["mask"].update(version=2,**layer["maskBasis"])
            elif "maskBasis" in layer:raise Refused("MASK_BASIS_REQUIRES_REFS")
            layers.append(value)
        sample={"version":2,"name":"Timelapse","x":0,"y":0,"width":w,"height":h,"worldWidth":max(64,w),"worldHeight":max(64,h),"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":96,"colorExpression":"RGB","unit":"px","project":1,"paperColor":paper},"content":[],"layers":layers,"selectedLayerId":layers[0]["id"] if layers else "","nextLayerId":max_layer+1,"nextTextId":max_text+1}
        if folders:sample.update(layerFolders=folders,nextLayerFolderId=max_folder+1,selectedFolderId="")
        document(sample)
    need(used==set(range(len(marks))),"UNREFERENCED_TIMELAPSE_MARK")
    return record


def halftone_record(value):
    exact(value,("version","spacing","size","angle","shape","originX","originY"))
    need(type(value["version"]) is int and value["version"]==1,"INVALID_HALFTONE_RECIPE")
    integer(value["spacing"],3,64);integer(value["size"],25,200);integer(value["angle"],0,179)
    need(value["shape"] in ("circle","square","diamond"),"INVALID_HALFTONE_RECIPE")
    integer(value["originX"],-MAX_WORLD,MAX_WORLD);integer(value["originY"],-MAX_WORLD,MAX_WORLD)
    return value

def raster_record(value):
    kind=value.get("kind")
    if kind=="raster-keep":
        exact(value,("kind","width","height","runs"))
        region_mask(value)
        return value
    if kind=="raster-cut":
        exact(value,("kind","width","height","runs"))
        w=integer(value["width"],8,MAX_WORLD);h=integer(value["height"],8,MAX_WORLD)
        runs=value["runs"];need(isinstance(runs,list) and 1<=len(runs)<=32768,"RASTER_CUT_LIMIT")
        x0=w;y0=h;x1=0;y1=0;last_y=-1;last_end=-1;pixels=0
        for run in runs:
            exact(run,("x","y","w"));x=integer(run["x"],0,w-1);y=integer(run["y"],0,h-1);n=integer(run["w"],1,w)
            need(x+n<=w and (y>last_y or y==last_y and x>last_end),"RASTER_CUT_RUN_ORDER")
            last_y=y;last_end=x+n;x0=min(x0,x);y0=min(y0,y);x1=max(x1,x+n);y1=max(y1,y+1);pixels+=n
        need(x1-x0<=512 and y1-y0<=512 and pixels<=262144,"RASTER_CUT_LIMIT")
        return value
    exact(value,("kind","x","y","width","height","runs"));need(kind=="raster-patch","RASTER_PATCH_INVALID")
    w=integer(value["width"],1,512);h=integer(value["height"],1,512)
    integer(value["x"],0,MAX_WORLD-w);integer(value["y"],0,MAX_WORLD-h)
    runs=value["runs"];need(isinstance(runs,list) and 1<=len(runs)<=32768,"RASTER_PATCH_LIMIT")
    last_y=-1;last_end=-1;last_rgba=None;pixels=0
    for run in runs:
        need(isinstance(run,list) and len(run)==7,"RASTER_PATCH_INVALID")
        x=integer(run[0],0,w-1);y=integer(run[1],0,h-1);n=integer(run[2],1,w)
        rgba=tuple(integer(v,0,255) for v in run[3:]);need(rgba[3]>0 and x+n<=w,"RASTER_PATCH_INVALID")
        need(y>last_y or y==last_y and x>=last_end and not (x==last_end and rgba==last_rgba),"RASTER_PATCH_RUN_ORDER")
        last_y=y;last_end=x+n;last_rgba=rgba;pixels+=n
    need(pixels<=262144,"RASTER_PATCH_LIMIT")
    return value


def text_record(value):
    exact(value,("kind","id","tool","x","y","width","height","text","size","align","ink","fill","opacity")+(("typography",) if "typography" in value else ()))
    need(value["kind"]=="text" and value["tool"] in ("text","bubble"),"INVALID_TEXT")
    need(isinstance(value["id"],str) and re.fullmatch(r"text-[1-9][0-9]{0,8}",value["id"]),"INVALID_TEXT_ID")
    finite(value["x"],0,MAX_WORLD);finite(value["y"],0,MAX_WORLD)
    integer(value["width"],24,8192 if "typography" in value else 2048);integer(value["height"],24,8192 if "typography" in value else 2048);integer(value["size"],8,1000 if "typography" in value else 200);integer(value["opacity"],1,100)
    label=value["text"]
    need(isinstance(label,str) and bool(label.strip()) and not re.search(r"[\u0000-\u0009\u000b-\u001f\u007f-\u009f\u2028\u2029\ud800-\udfff]",label) and len(label.encode("utf-16-le"))//2<=512,"INVALID_TEXT")
    if "typography" in value:
        t=value["typography"];exact(t,("version","family","bold","italic","tracking","lineHeight","layout"))
        need(type(t["version"]) is int and t["version"]==1 and isinstance(t["family"],str) and 1<=len(t["family"])<=96 and not re.search(r'["\\;\u0000-\u001f\u007f-\u009f]',t["family"]),"INVALID_TEXT_FONT")
        need(type(t["bold"]) is bool and type(t["italic"]) is bool and t["layout"] in ("paragraph","point") and (value["tool"]!="bubble" or t["layout"]=="paragraph"),"INVALID_TYPOGRAPHY")
        integer(t["tracking"],-20,100);integer(t["lineHeight"],70,300);need(t["tracking"]>=-(value["size"]//3),"INVALID_TEXT_TRACKING")
        need(t["tracking"]==0 or re.fullmatch(r"[\x20-\x7e\u00a0-\u00ff\n]*",label),"TRACKING_REQUIRES_LATIN_TEXT")
    need(value["align"] in ("left","center","right"),"INVALID_TEXT_ALIGNMENT")
    def ink(c):
        exact(c,("hex","alpha"));need(isinstance(c["hex"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",c["hex"]),"INVALID_TEXT_INK");integer(c["alpha"],0,255)
    ink(value["ink"])
    if value["tool"]=="bubble":
        ink(value["fill"]);need(value["ink"]["alpha"]>0 or value["fill"]["alpha"]>0,"INVALID_TEXT_INK")
    else:need(value["fill"] is None and value["ink"]["alpha"]>0,"INVALID_TEXT_INK")
    return value


def stroke_record(value,w,h,mask=False):
    fields=("kind","color","width","opacity","points","tool") if "tool" in value else ("kind","color","width","opacity","points")
    if value.get("tool")=="figure":fields+=("figure",)
    if value.get("tool")=="stamp":fields+=("stamp",)
    if "brush" in value:fields+=("brush",);need(value.get("tool")=="brush","INVALID_BRUSH_RECIPE");exact(value["brush"],("hardness","density"));integer(value["brush"]["hardness"],0,4);integer(value["brush"]["density"],1,100);need(value["brush"]!={"hardness":2,"density":100},"LEGACY_BRUSH_RECIPE")
    if "pressure" in value:fields+=("pressure",);need(value.get("tool") in ("pen","pencil","brush","eraser"),"INVALID_PRESSURE_STROKE")
    if "stabilizer" in value:fields+=("stabilizer",);integer(value["stabilizer"],1,100);need(value.get("tool") in ("pen","pencil","brush","eraser","spray","stamp"),"INVALID_STABILIZER_STROKE")
    if "softEdge" in value:fields+=("softEdge",);need((value["softEdge"] is False and value.get("tool")=="brush") or (value["softEdge"] is True and value.get("tool") in ("pen","pencil","eraser","pixel")),"INVALID_SOFT_EDGE_STROKE")
    if "antialias" in value:fields+=("antialias",);need(value["antialias"] is False and value.get("tool") in ("pen","pencil","brush","eraser","spray","stamp","line") and "gridEraser" not in value,"INVALID_ANTIALIAS_STROKE")
    if "gridEraser" in value:fields+=("gridEraser",);need(not mask and value["gridEraser"] is True and value.get("tool")=="eraser","INVALID_GRID_ERASER")
    if "erase" in value:fields+=("erase",);need(not mask and value["erase"] is True and value.get("tool")!="eraser","INVALID_TRANSPARENT_INK")
    if "clip" in value:fields+=("clip",);exact(value["clip"],("width","height","runs"));region_mask(value["clip"])
    exact(value,fields)
    need(value.get("tool","pencil") in ("pen","pencil","brush","eraser","spray","line","figure","stamp","pixel"),"CONTENT_NOT_SUPPORTED")
    need(value["kind"]=="stroke" and isinstance(value["color"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",value["color"]))
    if mask:need(value["color"][1:3].lower()==value["color"][3:5].lower()==value["color"][5:7].lower(),"MASK_GRAYSCALE_REQUIRED")
    tool=value.get("tool","pencil")
    if tool in ("line","figure"):integer(value["width"],1,200)
    elif tool=="pixel":integer(value["width"],1,3)
    else:
        finite(value["width"],1,1000);need(value["width"]*2==int(value["width"]*2),"INVALID_STROKE_WIDTH")
    integer(value["opacity"],1,100)
    points=value["points"];need(isinstance(points,list) and 1<=len(points)<=MAX_STROKE_POINTS,"DRAWING_LIMIT")
    if "pressure" in value:
        samples=value["pressure"];need(isinstance(samples,list) and len(samples)==len(points),"INVALID_PRESSURE_SAMPLES")
        for point,sample in zip(points,samples):
            need(isinstance(point,list) and len(point)==2 and isinstance(sample,list) and len(sample)==2,"INVALID_PRESSURE_SAMPLES")
            finite(point[0],0,MAX_WORLD);finite(point[1],0,MAX_WORLD);integer(sample[0],0,1000);integer(sample[1],0,1000)
        def pw(factor):return max(.5,value["width"]*factor/1000)
        count=1;work=(pw(samples[0][0])+4)**2
        for a,b,s0,s1 in zip(points,points[1:],samples,samples[1:]):
            n=max(1,math.ceil(math.hypot(b[0]-a[0],b[1]-a[1])/max(.25,min(pw(s0[0]),pw(s1[0]))*.20)))
            count+=n;need(count<=4096,"PRESSURE_STROKE_LIMIT")
            for j in range(1,n+1):
                work+=(pw(math.floor(s0[0]+(s1[0]-s0[0])*j/n+.5))+4)**2
                need(work<=16000000,"PRESSURE_STROKE_LIMIT")
    if (value.get("antialias") is False and value.get("tool") not in ("spray","stamp")) or (value.get("gridEraser") is True and value.get("softEdge") is True):
        for point in points:need(isinstance(point,list) and len(point)==2);finite(point[0],0,MAX_WORLD);finite(point[1],0,MAX_WORLD)
        margin=math.ceil(value["width"]*(math.sqrt(2) if value.get("tool")=="pen" else 1)+4)
        work=margin+sum(math.ceil(abs(b[1]-a[1]))+margin for a,b in zip(points,points[1:]));need(work*(3 if value.get("tool")=="pen" else 1)<=131072,"HARD_STROKE_WORK_LIMIT")
    if "gridEraser" in value:
        for point in points:need(isinstance(point,list) and len(point)==2);finite(point[0],0,MAX_WORLD);finite(point[1],0,MAX_WORLD)
        work=math.ceil(value["width"]+2)+sum(math.ceil(abs(b[1]-a[1])+value["width"]+2) for a,b in zip(points,points[1:]));need(work<=2000000,"RASTER_ERASER_STROKE_LIMIT")
    if value.get("tool")=="pixel":
        integer(value["width"],1,3)
        need(all(isinstance(p,list) and len(p)==2 and all(type(v) is int for v in p) for p in points),"INVALID_PIXEL_COORDINATES")
        need(1+sum(max(abs(b[0]-a[0]),abs(b[1]-a[1])) for a,b in zip(points,points[1:]))<=(8192 if value.get("softEdge") is True else 32768),"PIXEL_STROKE_LIMIT")
    if value.get("tool")=="line":need(len(points)<=2,"CONTENT_NOT_SUPPORTED")
    if value.get("tool")=="figure":
        f=value["figure"];exact(f,("mode","sides","starPoints","inner","bendA","bendB","strokeAlpha","fill","fillHex","fillAlpha")+(("fillRecipe",) if "fillRecipe" in f else ()))
        if "fillRecipe" in f:need(not mask and f["mode"] in ("rectangle","ellipse","polygon","star"),"INVALID_SHAPE_FILL");fill_layer_recipe(f["fillRecipe"])
        need(f["mode"] in ("curve","polyline","continuous-curve","bezier","rectangle","ellipse","polygon","star"),"INVALID_FIGURE")
        need(len(points)>=2 and (f["mode"] in ("polyline","continuous-curve") or len(points)==2),"INVALID_FIGURE_POINTS")
        integer(f["sides"],3,64);integer(f["starPoints"],3,32);integer(f["inner"],10,95);integer(f["bendA"],-100,100);integer(f["bendB"],-100,100)
        integer(f["strokeAlpha"],0,255);integer(f["fillAlpha"],0,255);need(type(f["fill"]) is bool and (not f["fill"] or f["mode"] in ("rectangle","ellipse","polygon","star")) and isinstance(f["fillHex"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",f["fillHex"]),"INVALID_FIGURE_STYLE")
    if mask and value.get("tool")=="figure":
        fill=value["figure"]["fillHex"].lower();need(fill[1:3]==fill[3:5]==fill[5:7],"MASK_GRAYSCALE_REQUIRED")
    if "brush" in value or value.get("softEdge") is False:
        for point in points:
            need(isinstance(point,list) and len(point)==2);finite(point[0],0,MAX_WORLD);finite(point[1],0,MAX_WORLD)
        travel=sum(math.hypot(b[0]-a[0],b[1]-a[1]) for a,b in zip(points,points[1:]))
        count=1+math.ceil(travel/max(0.5,value["width"]*.22))
        need(count<=4096 and count*(value["width"]+2)**2<=16000000,"BRUSH_DAB_LIMIT")
    if value.get("tool")=="stamp":
        r=value["stamp"];exact(r,("shape","spacing","density","scatter","rotation","jitter","followPath","inkAlpha","seed"))
        need(r["shape"] in ("circle","diamond","star","cross","ring") and type(r["followPath"]) is bool,"INVALID_STAMP")
        integer(r["spacing"],10,200);integer(r["density"],1,4);integer(r["scatter"],0,100);integer(r["rotation"],-180,180);integer(r["jitter"],0,180);integer(r["inkAlpha"],1,255);integer(r["seed"],1,2147483647)
        for point in points:
            need(isinstance(point,list) and len(point)==2);finite(point[0],0,MAX_WORLD);finite(point[1],0,MAX_WORLD)
        travel=sum(math.hypot(b[0]-a[0],b[1]-a[1]) for a,b in zip(points,points[1:]))
        count=(1+math.floor((travel+1e-8)/max(1,value["width"]*r["spacing"]/100)))*r["density"]
        need(count<=2048 and (value["width"]<=200 or count*(value["width"]+2)**2<=64000000),"STAMP_COUNT_LIMIT")
    # Existing marks may extend past a subsequently shrunken canvas; the real
    # renderer clips at board edges rather than deleting the original artwork.
    for point in points:
        need(isinstance(point,list) and len(point)==2)
        finite(point[0],0,MAX_WORLD);finite(point[1],0,MAX_WORLD)
    return value


def fill_layer_recipe(value):
    exact(value,("version","kind","colorA","colorB","angle","pattern","size"))
    need(type(value["version"]) is int and value["version"]==1 and value["kind"] in ("solid","gradient","pattern"),"INVALID_FILL_RECIPE")
    for c in (value["colorA"],value["colorB"]):
        exact(c,("hex","alpha"));need(isinstance(c["hex"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",c["hex"]),"INVALID_FILL_INK");integer(c["alpha"],0,255)
    integer(value["angle"],0,359);integer(value["size"],4,1024);need(value["pattern"] in ("stripe","checker"),"INVALID_FILL_PATTERN")
    return value


def region_mask(value):
    w=integer(value["width"],1,MAX_WORLD);h=integer(value["height"],1,MAX_WORLD)
    runs=value["runs"];need(isinstance(runs,list) and 1<=len(runs)<=32768,"REGION_LIMIT")
    prior_y=-1;prior_end=-1;pixels=0
    for run in runs:
        exact(run,("x","y","w"));x=integer(run["x"],0,w-1);y=integer(run["y"],0,h-1);n=integer(run["w"],1,w)
        need(x+n<=w and (y>prior_y or y==prior_y and x>prior_end),"REGION_RUN_ORDER")
        prior_y=y;prior_end=x+n;pixels+=n;need(pixels<=16777216,"REGION_PIXEL_LIMIT")
    return w,h


def region_record(value):
    exact(value,("kind","width","height","runs","paint"))
    need(value["kind"]=="region-fill","CONTENT_NOT_SUPPORTED")
    w,h=region_mask(value)
    paint=value["paint"];need(isinstance(paint,dict),"CONTENT_NOT_SUPPORTED")
    def rgb(color):need(isinstance(color,str) and re.fullmatch(r"#[0-9a-fA-F]{6}",color),"CONTENT_NOT_SUPPORTED")
    if paint.get("kind")=="solid":
        exact(paint,("kind","color","opacity"));rgb(paint["color"])
    elif paint.get("kind")=="erase":
        exact(paint,("kind","opacity"))
    elif paint.get("kind")=="gradient":
        exact(paint,("kind","colorA","colorB","opacity","start","end"))
        for key in ("colorA","colorB"):
            c=paint[key];exact(c,("hex","alpha"));rgb(c["hex"]);integer(c["alpha"],0,255)
        for key in ("start","end"):
            point=paint[key];need(isinstance(point,list) and len(point)==2);finite(point[0],0,w);finite(point[1],0,h)
        dx=paint["start"][0]-paint["end"][0];dy=paint["start"][1]-paint["end"][1];need(dx*dx+dy*dy>=1,"CONTENT_NOT_SUPPORTED")
    else:raise Refused("CONTENT_NOT_SUPPORTED")
    integer(paint["opacity"],1,100)
    return value


def image_record(value):
    need(isinstance(value,dict) and set(value) in ({"kind","sha256","width","height"},{"kind","sha256","width","height","cmyk"},{"kind","sha256","width","height","object"}),"CONTENT_NOT_SUPPORTED")
    need(value["kind"]=="image" and isinstance(value["sha256"],str) and DIGEST.fullmatch(value["sha256"]),"CONTENT_NOT_SUPPORTED")
    w=integer(value["width"],1,8192)
    h=integer(value["height"],1,8192)
    need(w*h<=MAX_IMAGE_PIXELS,"IMAGE_PIXEL_LIMIT")
    if "object" in value:
        o=value["object"];need(isinstance(o,dict) and type(o.get("version")) is int and o["version"] in (1,2),"INVALID_FILE_OBJECT")
        exact(o,("version","revision","x","y","width","height")+(("angle","flipX","flipY") if o["version"]==2 else ()))
        if o["version"]==2:
            integer(o["angle"],-180,179);need(type(o["flipX"]) is bool and type(o["flipY"]) is bool,"INVALID_FILE_OBJECT")
        integer(o["revision"],1,1000000000);integer(o["x"],0,MAX_WORLD);integer(o["y"],0,MAX_WORLD)
        integer(o["width"],1,MAX_WORLD);integer(o["height"],1,MAX_WORLD)
        need(o["x"]+o["width"]<=MAX_WORLD and o["y"]+o["height"]<=MAX_WORLD,"INVALID_FILE_OBJECT")
    if "cmyk" in value:
        q=value["cmyk"];need(type(q) is dict,"PRINT_CMYK_RECEIPT")
        version=integer(q.get("version"),1,3);exact(q,("version","sourceSha256","profileSha256","profileName","dpi")+(("alphaSha256",) if version==2 else ("tileProofs",)+(("stackSha256",) if "stackSha256" in q else ()) if version==3 else ()))
        if version==2:need(type(q["alphaSha256"]) is str and DIGEST.fullmatch(q["alphaSha256"]),"PRINT_CMYK_RECEIPT")
        integer(q["dpi"],1,2400)
        need(all(isinstance(q[k],str) and DIGEST.fullmatch(q[k]) for k in ("sourceSha256","profileSha256")) and isinstance(q["profileName"],str) and 1<=len(q["profileName"])<=96 and q["profileName"].isprintable(),"PRINT_CMYK_RECEIPT")
        if version==3:
            Tiles.geometry(w,h);need(value["sha256"]==q["sourceSha256"],"PRINT_TILE_RECEIPT")
            if "stackSha256" in q:need(type(q["stackSha256"]) is str and DIGEST.fullmatch(q["stackSha256"]),"PRINT_TILE_STACK_RECEIPT")
            entries=q["tileProofs"];need(type(entries) is list and len(entries)==((w+255)//256)*((h+255)//256),"PRINT_TILE_RECEIPT")
            for i,t in enumerate(entries):
                exact(t,("sha256","x","y","width","height"))
                need(type(t["sha256"]) is str and DIGEST.fullmatch(t["sha256"]) and all(type(t[k]) is int for k in ("x","y","width","height")) and tuple(t[k] for k in ("x","y","width","height"))==Tiles.dimensions(w,h,i),"PRINT_TILE_RECEIPT")
        else:Print.geometry(w,h)
    return value


def canon(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def digest(obj):
    return hashlib.sha256(canon(obj)).hexdigest()


def ref(obj):
    exact(obj, ("id", "revision", "sha256"))
    need(isinstance(obj["id"], str) and ID.fullmatch(obj["id"]))
    integer(obj["revision"], 1, 2**31 - 1)
    need(isinstance(obj["sha256"], str) and DIGEST.fullmatch(obj["sha256"]))
    return obj


def folder(create):
    data = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share")
    need(data.is_absolute(), "UNSAFE_DATA_PARENT")
    data = data.resolve()
    if create:
        data.mkdir(parents=True, exist_ok=True)
    current = data
    for component in ("post-apollo", "soul", "canvases"):
        current = current / component
        if create:
            current.mkdir(mode=0o700, exist_ok=True)
        if not current.exists():
            need(not current.is_symlink(), "UNSAFE_STORAGE")
            return None
        info = current.lstat()
        need(stat.S_ISDIR(info.st_mode) and not current.is_symlink() and info.st_uid == os.getuid()
             and not info.st_mode & 0o022, "UNSAFE_STORAGE")
    return current


def read_file(path):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW)
    try:
        st = os.fstat(fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid() and st.st_size <= LIMIT,
             "UNSAFE_STORAGE")
        with os.fdopen(fd, "rb", closefd=False) as f:
            data = f.read(LIMIT + 1)
        need(len(data) <= LIMIT)
        record = json.loads(data)
        exact(record, ("ref", "document", "updatedNs"))
        key = ref(record["ref"])
        need(path.name == key["id"] + ".json")
        doc = document(record["document"])
        integer(record["updatedNs"], 1, 2**63 - 1)
        need(key["sha256"] == digest({"id": key["id"], "revision": key["revision"], "document": doc}),
             "DOCUMENT_DIGEST_MISMATCH")
        return record
    finally:
        os.close(fd)


def asset_folder(root,create):
    p=root/"assets"
    if create:p.mkdir(mode=0o700,exist_ok=True)
    need(p.exists() and not p.is_symlink(),"ASSET_MISSING")
    st=p.lstat()
    need(stat.S_ISDIR(st.st_mode) and st.st_uid==os.getuid() and not st.st_mode&0o022,"UNSAFE_STORAGE")
    return p


def read_asset(root,record):
    value=image_record(record)
    path=asset_folder(root,False)/(value["sha256"]+".png")
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    try:
        st=os.fstat(fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and 0<st.st_size<=MAX_ASSET_BYTES,"ASSET_INVALID")
        with os.fdopen(fd,"rb",closefd=False) as source:
            raw=source.read(MAX_ASSET_BYTES+1)
        need(len(raw)==st.st_size and hashlib.sha256(raw).hexdigest()==value["sha256"],"ASSET_DIGEST_MISMATCH")
        from PIL import Image
        with Image.open(io.BytesIO(raw),formats=("PNG",)) as probe:
            need(probe.size==(value["width"],value["height"]) and probe.format=="PNG","ASSET_GEOMETRY_MISMATCH")
            probe.verify()
        if "cmyk" in value:
            source=read_print_source(root,value)
            pixels,icc=Print.decode(source,value["cmyk"]["profileSha256"])
            with pixels,Print.proof(pixels,icc) as expected,Image.open(io.BytesIO(raw),formats=("PNG",)) as actual:
                if value["cmyk"]["version"]==2:
                    with Print.decode_alpha(read_print_alpha(root,value),pixels.size) as alpha:expected.putalpha(alpha)
                need(actual.mode==expected.mode and expected.tobytes()==actual.tobytes(),"PRINT_CMYK_PROOF_MISMATCH")
        return path
    finally:os.close(fd)


def read_print_source(root,record):
    value=image_record(record);q=value.get("cmyk")
    need(q is not None,"PRINT_CMYK_SOURCE_REQUIRED")
    path=asset_folder(root,False)/(q["sourceSha256"]+".tiff")
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    try:
        st=os.fstat(fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and 0<st.st_size<=Print.MAX_BYTES,"PRINT_CMYK_SOURCE_INVALID")
        with os.fdopen(fd,"rb",closefd=False) as source:raw=source.read(Print.MAX_BYTES+1)
        need(len(raw)==st.st_size and Print.sha(raw)==q["sourceSha256"],"PRINT_CMYK_SOURCE_DIGEST")
        pixels,icc=Print.decode(raw,q["profileSha256"])
        with pixels:need(pixels.size==(value["width"],value["height"]) and Print.profile_label(icc)==q["profileName"] and pixels.info.get("dpi")==tuple([float(q["dpi"])]*2),"PRINT_CMYK_RECEIPT")
        return raw
    finally:os.close(fd)


def read_print_alpha(root,record):
    value=image_record(record);q=value["cmyk"]
    need(q["version"]==2,"PRINT_CMYK_ALPHA_REQUIRED")
    path=asset_folder(root,False)/(q["alphaSha256"]+".png")
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
    try:
        st=os.fstat(fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and 0<st.st_size<=Print.MAX_BYTES,"PRINT_CMYK_ALPHA_INVALID")
        with os.fdopen(fd,"rb",closefd=False) as source:raw=source.read(Print.MAX_BYTES+1)
        need(len(raw)==st.st_size and Print.sha(raw)==q["alphaSha256"],"PRINT_CMYK_ALPHA_DIGEST")
        with Print.decode_alpha(raw,(value["width"],value["height"])):pass
        return raw
    finally:os.close(fd)


def admit_print_pair(raw,png,dpi,alpha_raw=None):
    pixels,icc=Print.decode(raw)
    with pixels:
        w,h=pixels.size
        from PIL import Image
        with Print.proof(pixels,icc) as expected,Image.open(io.BytesIO(png),formats=("PNG",)) as actual:
            if alpha_raw is not None:
                with Print.decode_alpha(alpha_raw,pixels.size) as alpha:expected.putalpha(alpha)
            need(actual.mode==expected.mode and actual.size==expected.size and actual.tobytes()==expected.tobytes(),"PRINT_CMYK_PROOF_MISMATCH")
    record={"kind":"image","sha256":Print.sha(png),"width":w,"height":h,"cmyk":{"version":1,"sourceSha256":Print.sha(raw),"profileSha256":Print.sha(icc),"profileName":Print.profile_label(icc),"dpi":dpi}}
    if alpha_raw is not None:record["cmyk"].update(version=2,alphaSha256=Print.sha(alpha_raw))
    image_record(record)
    root=folder(True);assets=asset_folder(root,True)
    lock=os.open(root/".lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
    try:
        st=os.fstat(lock);need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid(),"UNSAFE_STORAGE")
        fcntl.flock(lock,fcntl.LOCK_EX)
        pending=[(assets/(record["sha256"]+".png"),png),(assets/(record["cmyk"]["sourceSha256"]+".tiff"),raw)]
        if alpha_raw is not None:pending.append((assets/(record["cmyk"]["alphaSha256"]+".png"),alpha_raw))
        existing=[p for p in assets.iterdir() if p.suffix in (".png",".tiff")]
        new=[(path,data) for path,data in pending if not path.exists()]
        need(len(existing)+len(new)<=MAX_ASSETS and sum(p.lstat().st_size for p in existing)+sum(len(data) for _,data in new)<=MAX_ASSET_TOTAL,"ASSET_LIBRARY_LIMIT")
        for path,data in new:
            fd,temp=tempfile.mkstemp(prefix=".asset-",dir=assets)
            try:
                with os.fdopen(fd,"wb") as out:out.write(data);out.flush();os.fsync(out.fileno())
                os.link(temp,path,follow_symlinks=False)
            finally:os.unlink(temp)
        dirfd=os.open(assets,os.O_DIRECTORY)
        try:os.fsync(dirfd)
        finally:os.close(dirfd)
        return {"ok":True,"image":record,"source":read_asset(root,record).as_uri()}
    finally:os.close(lock)


def choose_print_file(save=False, name="Canvas"):
    os.environ.setdefault("GIO_USE_VFS","local")
    sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"hologram"))
    import creation_picture_picker as picker
    picker.prefer_native_wayland()
    import gi
    gi.require_version("Gtk","3.0")
    from gi.repository import Gtk
    need(Gtk.init_check([])[0],"PRINT_CMYK_PICKER_UNAVAILABLE")
    action=Gtk.FileChooserAction.SAVE if save else Gtk.FileChooserAction.OPEN
    dialog=Gtk.FileChooserDialog(title="Export CMYK separated TIFF" if save else "Choose CMYK ICC print profile",action=action)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Export new file" if save else "_Choose profile",Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK);dialog.set_local_only(True)
    if save:
        dialog.set_do_overwrite_confirmation(True);dialog.set_current_name(re.sub(r"[^A-Za-z0-9._ -]","_",name).strip(". ")[:48]+".tiff")
    else:
        filt=Gtk.FileFilter();filt.set_name("ICC color profiles");filt.add_pattern("*.icc");filt.add_pattern("*.icm");filt.add_pattern("*.ICC");filt.add_pattern("*.ICM");dialog.add_filter(filt)
    picker.show_over_deck(dialog,namespace="post-apollo-soul-cmyk")
    try:
        path=dialog.get_filename() if dialog.run()==Gtk.ResponseType.OK else None
        need(path is not None,"PRINT_CMYK_SELECTION_CANCELLED")
        return path
    finally:dialog.destroy()


def print_stack_data(layers):
    need(type(layers) is list and 1<=len(layers)<=Print.MAX_STACK_LAYERS,"PRINT_CMYK_STACK_LIMIT")
    root=folder(False);need(root is not None,"PRINT_CMYK_SOURCE_REQUIRED")
    data=[];basis=None;ids=set()
    for layer in layers:
        exact(layer,("id","image","visible","opacity"));ident=layer["id"]
        need(type(ident) is str and re.fullmatch(r"layer-[1-9][0-9]{0,8}",ident) and ident not in ids,"PRINT_CMYK_LAYER_ID");ids.add(ident)
        image=image_record(layer["image"]);q=image.get("cmyk")
        need(q is not None and q["version"]!=3 and type(layer["visible"]) is bool,"PRINT_CMYK_SOURCE_REQUIRED")
        integer(layer["opacity"],0,100)
        signature=(image["width"],image["height"],q["profileSha256"],q["dpi"])
        if basis is None:
            basis=signature
            need(image["width"]*image["height"]*len(layers)<=Print.MAX_STACK_SAMPLES,"PRINT_CMYK_STACK_WORK_LIMIT")
        need(signature==basis,"PRINT_CMYK_LAYER_PROFILE_OR_GEOMETRY")
        read_asset(root,image)
        data.append((read_print_source(root,image),read_print_alpha(root,image) if q["version"]==2 else None,layer["visible"],layer["opacity"]))
    raw,png,alpha=Print.compose_layers(data,basis[2],basis[3])
    return raw,png,alpha,basis[3]


def sources(root,doc,allow_missing_proof=False):
    images=[image for layer in doc["layers"] for image in layer["content"] if image["kind"] in ("image","rgba-tiled")] if "layers" in doc else list(doc["content"])
    if "printComposite" in doc:
        c=doc["printComposite"]
        rows=[{"id":l["id"],"image":l["content"][0],"visible":l["visible"],"opacity":l["opacity"]} for l in doc["layers"]]
        if c["cmyk"]["version"]==3:
            store=Tiles.TileStore(asset_folder(root,False));inputs,paths=tile_stack_inputs(store,rows);receipt,_=store.open_image(c)
            store.verify_stack(c["cmyk"]["stackSha256"],inputs,receipt)
        else:
            raw,png,alpha,dpi=print_stack_data(rows)
            actual,icc=Print.decode(read_print_source(root,c),c["cmyk"]["profileSha256"])
            expected,expected_icc=Print.decode(raw,c["cmyk"]["profileSha256"])
            with actual,expected,Print.decode_alpha(read_print_alpha(root,c),actual.size) as aa,Print.decode_alpha(alpha,expected.size) as ea:
                need(actual.size==expected.size and icc==expected_icc and actual.tobytes()==expected.tobytes() and aa.tobytes()==ea.tobytes(),"PRINT_CMYK_COMPOSITE_MISMATCH")
        images.append(c)
    if doc.get("timelapse",{}).get("version")==1:images+= [m for m in doc["timelapse"]["marks"] if m["kind"] in ("image","rgba-tiled")]
    elif doc.get("timelapse",{}).get("version")==2:
        # Validate this exact durable prefix. Historical frame assets are
        # checked when admitted and on streaming frame read, not loaded all at once.
        timeline_owner(root).status(doc["timelapse"])
    paths={}
    if doc.get("workingProfile"):
        profile=doc["workingProfile"]
        try:_,path=Icc.verify_working(asset_folder(root,False),profile);paths[profile["digest"]]=path.as_uri()
        except (OSError,ValueError,ImportError):
            if not allow_missing_proof:raise Refused("WORKING ICC ASSET UNAVAILABLE // RESELECT OR ASSIGN sRGB") from None
    if doc.get("proofProfile"):
        profile=doc["proofProfile"]
        try:paths[profile["digest"]]=Icc.verify(asset_folder(root,False),profile).as_uri()
        except (OSError,ValueError,ImportError):
            if not allow_missing_proof:raise Refused("SAVED ICC ASSET UNAVAILABLE // RESELECT OR REMOVE PROOF") from None
    for image in images:
        if image["kind"]=="rgba-tiled":paths.update(Rgba.RgbaStore(asset_folder(root,False)).paths(image))
        elif image.get("cmyk",{}).get("version")==3:
            _,proofs=Tiles.TileStore(asset_folder(root,False)).open_image(image);paths.update(proofs)
        else:paths[image["sha256"]]=read_asset(root,image).as_uri()
    return paths


def bounded_process(command,limit,timeout=5):
    process=subprocess.Popen(command,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL)
    out=bytearray()
    try:
        with selectors.DefaultSelector() as poll:
            poll.register(process.stdout,selectors.EVENT_READ)
            end=time.monotonic()+timeout
            while True:
                remain=end-time.monotonic()
                need(remain>0 and poll.select(remain),"CLIPBOARD_TIMEOUT")
                chunk=os.read(process.stdout.fileno(),min(65536,limit+1-len(out)))
                if not chunk:break
                out.extend(chunk)
                need(len(out)<=limit,"IMAGE_FILE_LIMIT")
        need(process.wait(timeout=max(.01,end-time.monotonic()))==0,"CLIPBOARD_IMAGE_UNAVAILABLE")
        return bytes(out)
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
        process.stdout.close()


def clipboard_bytes():
    available=bounded_process(["/usr/bin/wl-paste","--list-types"],8192).decode("utf-8","strict").splitlines()
    mime=next((x for x in IMAGE_TYPES if x in available),None)
    need(mime is not None,"CLIPBOARD_HAS_NO_SUPPORTED_IMAGE")
    return bounded_process(["/usr/bin/wl-paste","--no-newline","--type",mime],MAX_IMAGE_BYTES)


def chosen_photo_bytes(title="Choose a local Canvas photo"):
    os.environ.setdefault("GIO_USE_VFS","local")
    sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"hologram"))
    import creation_picture_picker as picker
    import picture_palette_candidate as owner
    picker.prefer_native_wayland()
    import gi
    gi.require_version("Gtk","3.0")
    from gi.repository import Gtk
    need(Gtk.init_check([])[0],"PHOTO_PICKER_UNAVAILABLE")
    path=picker.choose(Gtk,title=title)
    need(path is not None,"PHOTO_SELECTION_CANCELLED")
    return owner.read_picture(path)


def normalize_picture(raw,local_format=None,retain_rgb_source=False,convert_for_target=False,target_raw=None):
    from PIL import Image, ImageFile, ImageOps
    need(isinstance(raw,bytes) and 0<len(raw)<=(FileTarget.LIMIT if local_format else MAX_IMAGE_BYTES) and not ImageFile.LOAD_TRUNCATED_IMAGES,"IMAGE_FILE_LIMIT")
    declared_size=None;working=None;output_profile=None;cmyk_input=False
    if local_format=="svg":
        # Only the self-contained flattened SVG produced by Save As is admitted.
        match=re.fullmatch(rb'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="([0-9]+)" height="([0-9]+)" viewBox="0 0 \1 \2"><title>Flattened artwork export</title><image width="\1" height="\2" xlink:href="data:image/png;base64,([A-Za-z0-9+/=]+)"/></svg>\n',raw)
        need(match is not None,"ONLY_SELF_CONTAINED_SOUL_SVG_SUPPORTED")
        declared_size=(int(match.group(1)),int(match.group(2)));raw=base64.b64decode(match.group(3),validate=True);local_format="png"
    formats=("PNG","JPEG","WEBP","GIF","TIFF") if local_format else ("PNG","JPEG","WEBP")
    with warnings.catch_warnings():
        warnings.simplefilter("error",Image.DecompressionBombWarning)
        with Image.open(io.BytesIO(raw),formats=formats) as probe:
            w,h=probe.size
            if declared_size:need((w,h)==declared_size,"IMAGE_DIMENSION_MISMATCH")
            if local_format:need(probe.format.lower()==local_format,"IMAGE_EXTENSION_MISMATCH")
            need(1<=w<=8192 and 1<=h<=8192 and w*h<=(16_777_216 if local_format else MAX_IMAGE_PIXELS) and getattr(probe,"n_frames",1)==1,"IMAGE_PIXEL_LIMIT")
            probe.verify()
        with Image.open(io.BytesIO(raw),formats=formats) as source:
            need(source.size==(w,h),"IMAGE_DECODE_MISMATCH")
            source.load()
            # Retain numerical RGB/alpha. An explicit Open carries a valid
            # embedded working profile separately, never as a duplicate raw
            # image tag that could be converted by the display twice.
            raw_icc=source.info.get("icc_profile")
            if retain_rgb_source and source.mode=="CMYK":
                cmyk_input=True
                if raw_icc:
                    try:
                        q=Icc.proof_ref(raw_icc,"relative")
                        if q["space"]=="CMYK":output_profile=raw_icc
                    except (ValueError,ImportError):output_profile=None
            if retain_rgb_source and raw_icc and source.mode in ("RGB","RGBA","P","PA"):
                try:Icc.working_receipt(raw_icc);working=raw_icc
                except (ValueError,ImportError):working=None
            with ImageOps.exif_transpose(source) as oriented:
                with oriented.convert("RGBA") as pixels:
                    w,h=pixels.size
                    if (convert_for_target or retain_rgb_source and source.mode=="CMYK") and (raw_icc or target_raw is not None):
                        from PIL import ImageCms
                        from color_profile_proof import checked_profile
                        target_profile=checked_profile(target_raw) if target_raw is not None else ImageCms.createProfile("sRGB")
                        source_profile=ImageCms.createProfile("sRGB");mode="RGB";actual=pixels.convert("RGB")
                        if raw_icc:
                            try:
                                candidate=checked_profile(raw_icc)
                                c=candidate.profile.xcolor_space.strip()
                                if c=="RGB" and oriented.mode in ("RGB","RGBA","P","PA"):source_profile=candidate
                                elif c=="CMYK" and oriented.mode=="CMYK":source_profile=candidate;mode="CMYK";actual=oriented
                            except (ValueError,ImageCms.PyCMSError):pass # invalid embedded metadata; default numeric fallback
                        if raw_icc or target_raw is not None:
                            try:
                                t=ImageCms.buildTransform(source_profile,target_profile,mode,"RGB",renderingIntent=ImageCms.Intent.RELATIVE_COLORIMETRIC)
                                converted=ImageCms.applyTransform(actual,t);converted.putalpha(pixels.getchannel("A"));pixels=converted
                            except ImageCms.PyCMSError:raise Refused("IMAGE ICC CONVERSION UNAVAILABLE // NO IMPORT") from None
                    target=io.BytesIO();pixels.save(target,format="PNG",icc_profile=None)
                png=target.getvalue()
    need(0<len(png)<=MAX_ASSET_BYTES,"IMAGE_ASSET_LIMIT")
    return (png,w,h,working,output_profile,cmyk_input) if retain_rgb_source else (png,w,h)


def admit_picture(raw,local_format=None,retain_rgb_source=False,convert_for_target=False,target_working=None):
    target_raw=None
    if target_working is not None:
        root=folder(False);need(root is not None,"WORKING ICC ASSET UNAVAILABLE")
        try:target_raw,_=Icc.verify_working(asset_folder(root,False),target_working)
        except (ValueError,OSError,ImportError):raise Refused("WORKING ICC ASSET UNAVAILABLE") from None
    if retain_rgb_source:png,w,h,working,output_profile,cmyk_input=normalize_picture(raw,local_format,True)
    else:png,w,h=normalize_picture(raw,local_format,False,convert_for_target,target_raw);working=None;output_profile=None;cmyk_input=False
    root=folder(True);assets=asset_folder(root,True)
    sha=hashlib.sha256(png).hexdigest()
    record={"kind":"image","sha256":sha,"width":w,"height":h}
    path=assets/(sha+".png")
    if not path.exists():
        existing=[p for p in assets.iterdir() if p.suffix in (".png",".tiff")]
        need(len(existing)<MAX_ASSETS and sum(p.lstat().st_size for p in existing)+len(png)<=MAX_ASSET_TOTAL,"ASSET_LIBRARY_LIMIT")
        fd,temp=tempfile.mkstemp(prefix=".asset-",dir=assets)
        try:
            with os.fdopen(fd,"wb") as out:
                out.write(png);out.flush();os.fsync(out.fileno())
            os.replace(temp,path)
            dir_fd=os.open(assets,os.O_DIRECTORY)
            try:os.fsync(dir_fd)
            finally:os.close(dir_fd)
        finally:
            if os.path.exists(temp):os.unlink(temp)
    result={"ok":True,"image":record,"source":read_asset(root,record).as_uri()}
    if working is not None:
        q,path=Icc.admit_working_bytes(assets,working)
        result["working"]={"profile":q,"source":path.as_uri()}
    if cmyk_input:
        if output_profile is not None:
            # An opened flattened CMYK bitmap is editable as converted sRGB,
            # but same-file Save keeps its actual CMYK output profile.
            q,path=Icc.admit_proof_bytes(assets,output_profile,"relative",hashlib.sha256(output_profile).hexdigest())
            result["openedOutputProfile"]=q
        else:result["requiresSaveAs"]=True
    return result


def listing(root):
    if root is None:
        return []
    paths = [p for p in root.iterdir() if p.suffix == ".json"]
    need(len(paths) <= MAX_CANVASES, "ARCHIVE_LIMIT")
    summaries=[]
    for path in paths:
        r=read_file(path);doc=r["document"]
        summaries.append({"ref":r["ref"],"name":doc["name"],"width":doc.get("width",doc.get("size")),"height":doc.get("height",doc.get("size")),"updatedNs":str(r["updatedNs"])})
    summaries.sort(key=lambda r:(int(r["updatedNs"]),r["ref"]["id"]),reverse=True)
    return summaries


def get(root, key):
    key = ref(key)
    need(root is not None, "DOCUMENT_NOT_FOUND")
    path = root / (key["id"] + ".json")
    need(path.exists(), "DOCUMENT_NOT_FOUND")
    value = read_file(path)
    need(value["ref"] == key, "STALE_DOCUMENT")
    return value


def atomic(root, path, payload):
    encoded = canon(payload) + b"\n"
    need(len(encoded) <= LIMIT)
    fd, temp = tempfile.mkstemp(prefix=".canvas-", dir=root)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(encoded)
            f.flush()
            os.fsync(f.fileno())
        os.replace(temp, path)
        dir_fd = os.open(root, os.O_DIRECTORY)
        try:
            os.fsync(dir_fd)
        finally:
            os.close(dir_fd)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)


def tile_owner(root,action,create=False,store_type=Tiles.TileStore):
    """Use the existing archive lock and guarded asset hierarchy, never a
    second writer. The sole callback returns immutable manifest/proof data."""
    assets=asset_folder(root,create)
    lock=os.open(root/".lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
    try:
        st=os.fstat(lock);need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid(),"UNSAFE_STORAGE")
        fcntl.flock(lock,fcntl.LOCK_EX)
        return action(store_type(assets,create))
    finally:os.close(lock)


def tile_image_result(store,receipt):
    image,paths=store.image_record(receipt)
    return {"ok":True,"image":image,"assetSources":paths}


def create_tiled_print(w,h,dpi,icc,ink,transparent):
    return tile_owner(folder(True),lambda store:tile_image_result(store,store.create(w,h,dpi,icc,ink,0 if transparent else 255)),True)


def patch_tiled_print(root,image,rect,ink,coverage=None):
    def apply(store):
        receipt,_=store.open_image(image)
        if coverage is None and rect==[0,0,image["width"],image["height"]]:
            m=store.manifest(receipt)
            next=store.create(*rect[2:],m["dpi"],store.profile(m),ink,255)
        else:
            need(type(rect) is list and len(rect)==4 and all(type(x) is int for x in rect) and 1<=rect[2]<=512 and 1<=rect[3]<=512,"PRINT_TILE_RECT")
            next=store.patch(receipt,rect,ink,coverage if coverage is not None else bytes([255])*(rect[2]*rect[3]),ink is None)
        return tile_image_result(store,next)
    return tile_owner(root,apply)


def tile_stack_inputs(store,rows):
    need(type(rows) is list and 1<=len(rows)<=Tiles.MAX_STACK_LAYERS,"PRINT_TILE_STACK_LIMIT")
    inputs=[];paths={}
    for row in rows:
        exact(row,("id","image","visible","opacity"));image=image_record(row["image"])
        need(image.get("cmyk",{}).get("version")==3 and "stackSha256" not in image["cmyk"],"PRINT_TILE_STACK_SOURCE")
        receipt,proofs=store.open_image(image);paths.update(proofs)
        inputs.append({"id":row["id"],"receipt":receipt,"visible":row["visible"],"opacity":row["opacity"]})
    store.stack_inputs(inputs)
    return inputs,paths


def edit_tiled_print_stack(root,req):
    def apply(store):
        rows=req["layers"];inputs,paths=tile_stack_inputs(store,rows)
        previous=req.get("previous");previous_digest=None
        if previous is not None:
            previous=image_record(previous)
            need(previous["cmyk"]["version"]==3 and "stackSha256" in previous["cmyk"],"PRINT_TILE_STACK_RECEIPT")
            composite,_=store.open_image(previous);previous_digest=previous["cmyk"]["stackSha256"]
            prior,_,_=store.stack_record(previous_digest,inputs)
            need(prior["composite"]==composite,"PRINT_TILE_STACK_BASIS_CHANGED")
        else:need(len(rows)==1 and rows[0]["visible"] and rows[0]["opacity"]==100,"PRINT_TILE_STACK_BASIS_CHANGED")
        action,id,value=req["action"],req["id"],req["value"]
        need(type(id) is str and re.fullmatch(r"layer-[1-9][0-9]{0,8}",id),"PRINT_TILE_STACK_LAYER")
        selected=next((i for i,l in enumerate(rows) if l["id"]==id),None)
        if action=="add":
            need(selected is None and value is None and len(rows)<Tiles.MAX_STACK_LAYERS,"PRINT_TILE_STACK_LIMIT")
            base=store.manifest(inputs[0]["receipt"])
            need(base["width"]*base["height"]*(len(rows)+1)<=Tiles.MAX_STACK_PIXELS,"PRINT_TILE_STACK_LIMIT")
            receipt=store.create(base["width"],base["height"],base["dpi"],store.profile(base))
            image,newpaths=store.image_record(receipt);paths.update(newpaths)
            rows=rows+[{"id":id,"image":image,"visible":True,"opacity":100}]
            inputs=inputs+[{"id":id,"receipt":receipt,"visible":True,"opacity":100}]
        else:
            need(selected is not None,"PRINT_TILE_STACK_LAYER")
            row=rows[selected];source=inputs[selected]
            if action=="delete":
                need(value is None and len(rows)>1,"PRINT_CMYK_LAST_LAYER")
                rows=rows[:selected]+rows[selected+1:];inputs=inputs[:selected]+inputs[selected+1:]
            elif action=="visible":
                need(type(value) is bool,"PRINT_TILE_STACK_OPACITY");row["visible"]=source["visible"]=value
            elif action=="opacity":row["opacity"]=source["opacity"]=integer(value,0,100)
            elif action in ("patch","stroke"):
                need(row["visible"],"PRINT_CMYK_LAYER_HIDDEN")
                exact(value,("rect","ink")+(("coverage",) if action=="stroke" else ()))
                rect=value["rect"];ink=value["ink"];old=source["receipt"]
                if action=="patch" and rect==[0,0,old["width"],old["height"]]:
                    m=store.manifest(old);receipt=store.create(old["width"],old["height"],old["dpi"],store.profile(m),ink,255)
                else:
                    need(type(rect) is list and len(rect)==4 and all(type(i) is int for i in rect) and 1<=rect[2]<=512 and 1<=rect[3]<=512,"PRINT_TILE_RECT")
                    n=rect[2]*rect[3]
                    if action=="stroke":
                        encoded=value["coverage"];need(type(encoded) is str and len(encoded)==4*((n+2)//3),"PRINT_TILE_COVERAGE")
                        try:coverage=base64.b64decode(encoded,validate=True)
                        except (ValueError,binascii.Error):raise Refused("PRINT_TILE_COVERAGE") from None
                    else:coverage=bytes([255])*n
                    receipt=store.patch(old,rect,ink,coverage,ink is None)
                image,newpaths=store.image_record(receipt);paths.update(newpaths);row["image"]=image;source["receipt"]=receipt
            else:raise Refused("PRINT_TILE_STACK_ACTION")
        receipt,digest=store.compose_stack(inputs,previous_digest)
        image,newpaths=store.image_record(receipt,stack_digest=digest);paths.update(newpaths)
        # Return only current source/composite proof paths, not historical
        # source paths; retained history already owns its exact prior map.
        wanted={v["sha256"] for mark in [r["image"] for r in rows]+[image] for v in mark["cmyk"]["tileProofs"]}
        return {"ok":True,"layers":rows,"composite":image,"assetSources":{k:paths[k] for k in wanted}}
    return tile_owner(root,apply)


def timeline_assets(root,marks):
    return sources(root,{"content":[m for m in marks if m["kind"] in ("image","rgba-tiled")]})

def timeline_owner(root):
    need(root is not None,"TIMELAPSE_STORAGE_MISSING")
    return Timeline.Journal(root,lambda r:timelapse_record(r,single=True),lambda marks:timeline_assets(root,marks))

def timeline_legacy_frame(legacy,index):
    old=legacy["frames"][index]
    frame=json.loads(canon(old));marks=[];lookup={}
    for layer in frame["layers"]+frame["folders"]:
        for key in ("refs","maskRefs"):
            if key not in layer:continue
            indexes=[]
            for ref_index in layer[key]:
                if ref_index not in lookup:
                    lookup[ref_index]=len(marks);marks.append(legacy["marks"][ref_index])
                indexes.append(lookup[ref_index])
            layer[key]=indexes
    return {"version":1,"enabled":True,"paused":False,"marks":marks,"frames":[frame]}

def timeline_command(req):
    op=req["operation"]
    if op in ("timelapse-start","timelapse-append"):
        root=folder(True)
        lock=os.open(root/".lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
        try:
            st=os.fstat(lock);need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid(),"UNSAFE_STORAGE")
            fcntl.flock(lock,fcntl.LOCK_EX)
            owner=timeline_owner(root)
            if op=="timelapse-start":
                exact(req,("operation","checkpoint")+(("legacy",) if "legacy" in req else ()))
                legacy=req.get("legacy")
                if legacy is not None:
                    timelapse_record(legacy);need(legacy["version"]==1,"INVALID_TIMELAPSE_LEGACY")
                owner.checkpoint(req["checkpoint"]) # validate before creating identity
                current=owner.create()
                try:
                    if legacy is not None:
                        for i in range(len(legacy["frames"])):current=owner.append(current,timeline_legacy_frame(legacy,i))
                    current=owner.append(current,req["checkpoint"])
                except (Refused,Timeline.Refused,OSError,ValueError) as exc:
                    # No prior recording is replaced. The partially created
                    # migration stays private and the original v1 remains valid.
                    return {"ok":False,"reason":str(exc) if isinstance(exc,(Refused,Timeline.Refused)) else "TIMELAPSE_STORAGE_WRITE_FAILED","receipt":current if legacy is None else None}
            else:
                exact(req,("operation","receipt","checkpoint"))
                current=owner.append(req["receipt"],req["checkpoint"])
            return {"ok":True,"receipt":current,"storageBytes":owner.path(current["sessionId"]).stat().st_size}
        finally:os.close(lock)
    if op=="timelapse-status":
        exact(req,("operation","receipt"))
        owner=timeline_owner(folder(False));current=owner.status(req["receipt"]);return {"ok":True,"receipt":current,"storageBytes":owner.path(current["sessionId"]).stat().st_size}
    if op=="timelapse-frame":
        exact(req,("operation","receipt","index"))
        root=folder(False);frame=timeline_owner(root).frame(req["receipt"],req["index"])
        return {"ok":True,**frame,"assetSources":timeline_assets(root,frame["record"]["marks"])}
    raise Refused("UNSUPPORTED_TIMELAPSE_OPERATION")

def export_print_destination(req,path):
    root=folder(False);image=image_record(req["image"]);need(root is not None and "cmyk" in image,"PRINT_CMYK_SOURCE_REQUIRED")
    if image["cmyk"]["version"]==3:
        store=Tiles.TileStore(asset_folder(root,False));receipt,_=store.open_image(image)
        if "stackSha256" in image["cmyk"]:
            stack_digest=image["cmyk"]["stackSha256"];entry,_,_=store.stack_record(stack_digest);store.verify_stack(stack_digest,entry["layers"],receipt)
        return {"ok":True,"name":store.export(receipt,path,req.get("flatten",False))}
    read_asset(root,image);raw=read_print_source(root,image);q=image["cmyk"]
    if q["version"]==2:
        raw=Print.alpha_tiff(raw,q["profileSha256"],q["dpi"],read_print_alpha(root,image),req.get("flatten",False))
        out=Print.write_new_bytes(path,raw)
    else:out=Print.write_new(path,raw,q["profileSha256"])
    return {"ok":True,"name":out}


def run(req):
    need(isinstance(req, dict) and isinstance(req.get("operation"), str))
    op = req["operation"]
    if op.startswith("timelapse-"):return timeline_command(req)
    if op=="stage-working-profile":
        if "catalogProfile" in req:
            exact(req,("operation","catalogProfile"))
            try:raw=Catalog.resolve(req["catalogProfile"],"RGB");key,path=Icc.admit_working_bytes(asset_folder(folder(True),True),raw)
            except (ValueError,ImportError):raise Refused("ICC CATALOG PROFILE CHANGED OR UNAVAILABLE") from None
        else:
            exact(req,("operation","uri"))
            try:key,path=Icc.admit_working(asset_folder(folder(True),True),req["uri"])
            except (ValueError,ImportError):raise Refused("WORKING RGB ICC REQUIRED") from None
        return {"ok":True,"profile":key,"source":path.as_uri()}
    if op=="stage-color-proof":
        exact(req,("operation","uri","intent","digest")+(("tone",) if "tone" in req else ()))
        try:key,path=Icc.admit(asset_folder(folder(True),True),req["uri"],req["intent"],req["digest"],req.get("tone"))
        except ValueError as exc:
            raise Refused("ICC CHANGED // RESELECT PROFILE" if str(exc)=="ICC CHANGED // RESELECT PROFILE" else "PROFILE SAVE REFUSED") from None
        return {"ok":True,"profile":key,"source":path.as_uri()}
    if op == "list":
        exact(req, ("operation",))
        return {"ok": True, "entries": listing(folder(False))}
    if op == "open":
        exact(req, ("operation", "ref"))
        root=folder(False);entry=get(root,req["ref"])
        return {"ok":True,"entry":entry,"assetSources":sources(root,entry["document"],allow_missing_proof=True)}
    if op in ("open-local-image","import-local-image"):
        exact(req,("operation","path","identity","size","modified","change")+(("targetWorking",) if op=="import-local-image" and "targetWorking" in req else ()))
        try:raw,receipt=FileTarget.read_selected(req["path"],req["identity"],req["size"],req["modified"],req["change"])
        except FileTarget.Invalid as exc:raise Refused(str(exc)) from None
        result=admit_picture(raw,receipt["format"],retain_rgb_source=op=="open-local-image",convert_for_target=op=="import-local-image",target_working=req.get("targetWorking"))
        if op=="open-local-image":
            if result.get("openedOutputProfile"):receipt["background"]="paper"
            result["fileTarget"]=receipt
        return result
    if op in ("import-clipboard","import-photo","import-file-object-clipboard","import-file-object-photo"):
        existing=op.startswith("import-file-object-")
        exact(req,("operation",)+(("targetWorking",) if existing and "targetWorking" in req else ()))
        return admit_picture(clipboard_bytes() if op in ("import-clipboard","import-file-object-clipboard") else chosen_photo_bytes("Choose a local File Object source" if op=="import-file-object-photo" else "Choose a local Canvas photo"),retain_rgb_source=not existing,convert_for_target=existing,target_working=req.get("targetWorking"))
    if op=="stage-rgba-affine":
        exact(req,("operation","width","height","layers","runs","matrix"))
        return tile_owner(folder(False),lambda store:RgbaAffine.transform_layers(store,req["width"],req["height"],req["layers"],req["runs"],req["matrix"]),False,Rgba.RgbaStore)
    if op=="patch-rgba-tiled":
        exact(req,("operation","basis","width","height","rect","rgba")+(("mask",) if "mask" in req else ()))
        w,h=req["width"],req["height"];Tiles.geometry(w,h)
        rect=req["rect"];need(type(rect) is list and len(rect)==4 and all(type(v) is int for v in rect) and 1<=rect[2]<=Rgba.MAX_PATCH and 1<=rect[3]<=Rgba.MAX_PATCH,"RGBA_TILE_RECT")
        encoded=req["rgba"];n=rect[2]*rect[3]*4;need(type(encoded) is str and len(encoded)==4*((n+2)//3),"RGBA_TILE_PIXELS")
        try:rgba=base64.b64decode(encoded,validate=True)
        except (ValueError,binascii.Error):raise Refused("RGBA_TILE_PIXELS") from None
        mask=None
        if "mask" in req:
            encoded_mask=req["mask"];need(type(encoded_mask) is str and len(encoded_mask)==4*((n//4+2)//3),"RGBA_TILE_MASK")
            try:mask=base64.b64decode(encoded_mask,validate=True)
            except (ValueError,binascii.Error):raise Refused("RGBA_TILE_MASK") from None
        basis=req["basis"]
        if basis is not None:
            Rgba.validate_mark(basis);need((basis["width"],basis["height"])==(w,h),"RGBA_TILE_GEOMETRY")
        def apply(store):
            initial=store.create(w,h) if basis is None else basis
            mark=store.patch(initial,rect,rgba,mask)
            return {"ok":True,"mark":mark,"assetSources":store.paths(mark)}
        return tile_owner(folder(True),apply,True,Rgba.RgbaStore)
    if op=="create-print-cmyk":
        exact(req,("operation","width","height","dpi","ink")+(("transparent",) if "transparent" in req else ())+(("tiled",) if "tiled" in req else ())+(("profileUri",) if "profileUri" in req else ())+(("catalogProfile",) if "catalogProfile" in req else ()))
        need(type(req.get("transparent",False)) is bool,"PRINT_CMYK_ALPHA_REQUIRED")
        need(type(req.get("tiled",False)) is bool,"PRINT_TILE_RECEIPT")
        (Tiles.geometry if req.get("tiled") else Print.geometry)(req["width"],req["height"]);Print.valid_dpi(req["dpi"]);Print.channels(req["ink"])
        # Explicit catalog receipt or existing exact Credenza file, never both.
        if "catalogProfile" in req:
            need("profileUri" not in req,"PRINT_CMYK_PROFILE_SELECTION_INVALID")
            try:raw_profile=Catalog.resolve(req["catalogProfile"],"CMYK")
            except ValueError:raise Refused("ICC CATALOG PROFILE CHANGED OR UNAVAILABLE") from None
        else:
            if "profileUri" in req:
                sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"media"))
                from credenza_picker_uri import local_path
                try:path=local_path(req["profileUri"])
                except ValueError:raise Refused("PRINT_CMYK_PROFILE_SELECTION_INVALID") from None
                need(pathlib.Path(path).suffix.lower() in (".icc",".icm"),"PRINT_CMYK_PROFILE_SELECTION_INVALID")
            else:path=choose_print_file() # standalone legacy invocation only
            sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"hologram"))
            from picture_palette_candidate import read_picture
            raw_profile=read_picture(path)
        if req.get("tiled"):return create_tiled_print(req["width"],req["height"],req["dpi"],raw_profile,req["ink"],req.get("transparent",False))
        if req.get("transparent"):
            raw,png,alpha=Print.create_transparent(req["width"],req["height"],req["dpi"],raw_profile)
            return admit_print_pair(raw,png,req["dpi"],alpha)
        raw,png=Print.create(req["width"],req["height"],req["dpi"],raw_profile,req["ink"])
        return admit_print_pair(raw,png,req["dpi"])
    if op=="new-print-layer":
        exact(req,("operation","basis"))
        basis=image_record(req["basis"]);root=folder(False)
        need(root is not None and "cmyk" in basis and basis["cmyk"]["version"]!=3,"PRINT_TILE_SINGLE_LAYER_ONLY")
        read_asset(root,basis);pixels,icc=Print.decode(read_print_source(root,basis),basis["cmyk"]["profileSha256"])
        with pixels:raw,png,alpha=Print.create_transparent(*pixels.size,basis["cmyk"]["dpi"],icc)
        return admit_print_pair(raw,png,basis["cmyk"]["dpi"],alpha)
    if op=="compose-print-cmyk":
        exact(req,("operation","layers"));raw,png,alpha,dpi=print_stack_data(req["layers"])
        return admit_print_pair(raw,png,dpi,alpha)
    if op=="edit-print-stack":
        exact(req,("operation","layers","action","id","value")+(("previous",) if "previous" in req else ()))
        rows=req["layers"]
        if type(rows) is list and rows and type(rows[0]) is dict and type(rows[0].get("image")) is dict and rows[0]["image"].get("cmyk",{}).get("version")==3:
            root=folder(False);need(root is not None,"PRINT_TILE_STACK_SOURCE");return edit_tiled_print_stack(root,req)
        need("previous" not in req,"PRINT_CMYK_STACK_ACTION");print_stack_data(rows) # validates current exact records
        action=req["action"];ident=req["id"];value=req["value"]
        need(type(ident) is str and re.fullmatch(r"layer-[1-9][0-9]{0,8}",ident),"PRINT_CMYK_LAYER_ID")
        selected=next((l for l in rows if l["id"]==ident),None)
        if action=="add":
            need(selected is None and value is None and len(rows)<Print.MAX_STACK_LAYERS,"PRINT_CMYK_STACK_LIMIT")
            need(rows[0]["image"]["width"]*rows[0]["image"]["height"]*(len(rows)+1)<=Print.MAX_STACK_SAMPLES,"PRINT_CMYK_STACK_WORK_LIMIT")
            result=run({"operation":"new-print-layer","basis":rows[0]["image"]})
            rows=rows+[{"id":ident,"image":result["image"],"visible":True,"opacity":100}]
        else:
            need(selected is not None,"PRINT_CMYK_LAYER_ID")
            if action=="delete":
                need(value is None and len(rows)>1,"PRINT_CMYK_LAST_LAYER");rows=[l for l in rows if l["id"]!=ident]
            elif action=="visible":
                need(type(value) is bool,"PRINT_CMYK_LAYER_OPACITY");selected["visible"]=value
            elif action=="opacity":
                selected["opacity"]=integer(value,0,100)
            elif action in ("patch","stroke"):
                need(selected["visible"],"PRINT_CMYK_LAYER_HIDDEN")
                exact(value,("rect","ink")+(("coverage",) if action=="stroke" else ()))
                result=run({"operation":action+"-print-cmyk","image":selected["image"],**value})
                selected["image"]=result["image"]
            else:raise Refused("PRINT_CMYK_STACK_ACTION")
        # Explicit stack action migrates legacy opaque layers to a full
        # independent alpha plane, preserving exact source separations.
        from PIL import Image
        root=folder(False)
        for layer in rows:
            image=layer["image"]
            if image["cmyk"]["version"]==1:
                original=read_print_source(root,image);pixels,icc=Print.decode(original,image["cmyk"]["profileSha256"])
                with pixels,Image.new("L",pixels.size,255) as full:
                    layer["image"]=admit_print_pair(original,Print.transparent_proof(pixels,icc,full),image["cmyk"]["dpi"],Print.alpha_png(full))["image"]
        raw,png,alpha,dpi=print_stack_data(rows)
        composite=admit_print_pair(raw,png,dpi,alpha)
        root=folder(False)
        assets={l["image"]["sha256"]:read_asset(root,l["image"]).as_uri() for l in rows}
        assets[composite["image"]["sha256"]]=composite["source"]
        return {"ok":True,"layers":rows,"composite":composite["image"],"assetSources":assets}
    if op=="patch-print-cmyk":
        exact(req,("operation","image","rect","ink"))
        root=folder(False);image=image_record(req["image"]);need(root is not None and "cmyk" in image,"PRINT_CMYK_SOURCE_REQUIRED")
        if image["cmyk"]["version"]==3:return patch_tiled_print(root,image,req["rect"],req["ink"])
        read_asset(root,image);q=image["cmyk"];raw=read_print_source(root,image)
        if q["version"]==2:
            out,png,alpha=Print.transparent_edit(raw,q["profileSha256"],q["dpi"],read_print_alpha(root,image),req["rect"],req["ink"])
            return admit_print_pair(out,png,q["dpi"],alpha)
        out,png=Print.patch(raw,q["profileSha256"],q["dpi"],req["rect"],req["ink"])
        return admit_print_pair(out,png,q["dpi"])
    if op=="stroke-print-cmyk":
        exact(req,("operation","image","rect","ink","coverage"))
        rect=req["rect"];need(type(rect) is list and len(rect)==4 and all(type(v) is int for v in rect),"PRINT_CMYK_STROKE_LIMIT")
        w,h=rect[2:];need(0<w<=512 and 0<h<=512,"PRINT_CMYK_STROKE_LIMIT")
        encoded=req["coverage"];need(type(encoded) is str and len(encoded)==4*((w*h+2)//3),"PRINT_CMYK_COVERAGE_BYTES")
        try:coverage=base64.b64decode(encoded,validate=True)
        except (ValueError,binascii.Error):raise Refused("PRINT_CMYK_COVERAGE_BYTES") from None
        root=folder(False);image=image_record(req["image"]);need(root is not None and "cmyk" in image,"PRINT_CMYK_SOURCE_REQUIRED")
        if image["cmyk"]["version"]==3:return patch_tiled_print(root,image,rect,req["ink"],coverage)
        read_asset(root,image);q=image["cmyk"];raw=read_print_source(root,image)
        if q["version"]==2:
            out,png,alpha=Print.transparent_edit(raw,q["profileSha256"],q["dpi"],read_print_alpha(root,image),rect,req["ink"],coverage,req["ink"] is None)
            return admit_print_pair(out,png,q["dpi"],alpha)
        out,png=Print.coverage_patch(raw,q["profileSha256"],q["dpi"],rect,req["ink"],coverage)
        return admit_print_pair(out,png,q["dpi"])
    if op=="export-print-cmyk":
        exact(req,("operation","image","name")+(("flatten",) if "flatten" in req else ())+(("destination",) if "destination" in req else ()));name(req["name"]);need(type(req.get("flatten",False)) is bool,"PRINT_CMYK_EXPORT_MODE")
        if "destination" in req:
            sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"media"))
            import credenza_new_file as destination
            try:
                with destination.selected(req["destination"],{".tiff",".tif"}) as path:return export_print_destination(req,path)
            except destination.Refused as exc:raise Refused(str(exc)) from None
        return export_print_destination(req,choose_print_file(True,req["name"]))
    need(op == "save", "UNSUPPORTED_OPERATION")
    exact(req, ("operation", "source", "document"))
    doc = document(req["document"])
    source = req["source"]
    if source is not None:
        ref(source)
    root = folder(True)
    sources(root,doc)
    lock_fd = os.open(root / ".lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    try:
        st = os.fstat(lock_fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid(), "UNSAFE_STORAGE")
        fcntl.flock(lock_fd, fcntl.LOCK_EX)
        if source is not None:
            previous = get(root, source)
            identity = previous["ref"]["id"]
            revision = previous["ref"]["revision"] + 1
            need(revision < 2**31, "REVISION_LIMIT")
        else:
            need(len(listing(root)) < MAX_CANVASES, "ARCHIVE_LIMIT")
            identity = uuid.uuid4().hex
            revision = 1
        core = {"id": identity, "revision": revision, "document": doc}
        published = {"id": identity, "revision": revision, "sha256": digest(core)}
        record = {"ref": published, "document": doc, "updatedNs": time.time_ns()}
        path = root / (identity + ".json")
        atomic(root, path, record)
        need(read_file(path) == record, "OUTCOME_UNKNOWN")
        return {"ok": True, "entry": record, "entries": listing(root)}
    finally:
        os.close(lock_fd)


def framed_result(raw,timeline_only=False):
    try:
        need(len(raw)<=RGBA_REQUEST_LIMIT and raw.endswith(b"\n"),"REQUEST_LIMIT")
        request=json.loads(raw)
        operation=request.get("operation","") if isinstance(request,dict) else ""
        need(type(operation) is str,"INVALID_REQUEST")
        need(not timeline_only or operation.startswith("timelapse-"),"UNSUPPORTED_TIMELAPSE_OPERATION")
        need(len(raw)<=LIMIT or operation in ("patch-rgba-tiled","stage-rgba-affine") or operation.startswith("timelapse-"),"REQUEST_LIMIT")
        return run(request)
    except (Refused,Print.Refused,Timeline.Refused) as exc:
        return {"ok":False,"reason":str(exc)}
    except (OSError, ValueError, UnicodeError, OverflowError, ImportError, subprocess.TimeoutExpired, Warning, Timeline.sqlite3.Error):
        return {"ok":False,"reason":"UNAVAILABLE_OR_INVALID_ARCHIVE"}

if __name__ == "__main__":
    streaming=sys.argv[1:]==["--timelapse-stream"]
    if len(sys.argv)>1 and not streaming:sys.exit(2)
    while True:
        raw=sys.stdin.buffer.readline(RGBA_REQUEST_LIMIT+1)
        if not raw:break
        result=framed_result(raw,streaming)
        print(json.dumps(result,ensure_ascii=False,separators=(",",":")),flush=True)
        if not streaming or len(raw)>RGBA_REQUEST_LIMIT or not raw.endswith(b"\n"):break
