#!/usr/bin/env python3
import copy
from pathlib import Path
import sys
import tempfile
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/hologram"))
import profile_store_candidate as owner
import canvas_form_contract as forms

def shape(ident,x):
    return dict(id=ident,logicalWidth=320,logicalHeight=180,centerX=x,centerY=0,
        cornerRadius=0,chamferCut=0,lastRadius=24,lastChamfer=24,ellipse=False,polygonSides=0,
        lastPolygonSides=6,starPoints=4,lastStarPoints=4,starInner=453,starCurved=True,
        appliedTexture=None,textureEnabled=False,positiveLayers=[],selectedPositiveId="base",
        negativeHoles=[],selectedNegativeId="",format=None)

def rejected(action,reason):
    try:action()
    except owner.Rejected as e:assert str(e)==reason,(str(e),reason)
    else:raise AssertionError(reason)

with tempfile.TemporaryDirectory(prefix="form-owner-") as path:
    initial=owner.run(path,{"operation":"initialize"})
    base=shape("base",0)
    base["positiveLayers"]=[dict(id="positive-1",insetX=80,insetY=100,opacity=700,color="#963AAF",
        contour="polygon",radius=150,cut=150,sides=5,starPoints=4,starInner=453,starCurved=True)]
    base["selectedPositiveId"]="positive-1"
    base["negativeHoles"]=[dict(id="negative-1",kind="star",centerX=500,centerY=500,width=200,height=250,
        radius=0,cut=100,polygonSides=6,starPoints=5,starInner=350,starCurved=False)]
    base["selectedNegativeId"]="negative-1"
    base["format"]=dict(version=2,borderWidth=3,borderSwatchId="cyan",borderColor="#55CFCA",
        headerPlacement="top",dividerVisible=True,headerSize=18,headerInset=8,headerGap=4,dividerThickness=2,
        dividerLength=80,dividerPattern="wave",repeatCount=7,markSize=50,endpoint="diamond",dividerGlow=True)
    base["appliedTexture"]={"version":2,"layers":[dict(id="layer-1",pattern="wood",density=600,strength=800,mottle=300,
        angle=10,opacity=700,scale=100,bend=0,seed=1,tintHue=10,tintStrength=200)]}
    # Disabled texture remains durably retained.
    second=shape("shape-1",280);second["starPoints"]=0;second["ellipse"]=True
    doc={"kind":forms.KIND,"version":1,"id":"canvas-draft","revision":0,"assembly":{"shapes":[base,second],
        "selectedShapeId":"shape-1","nextShape":2,"nextPositiveLayer":2,"nextNegativeHole":2,"ingredients":[]}}
    def request(state,title="Fixture form",ident="fixture-form",source=None,draft=doc):
        return {"operation":"publish-form","id":ident,"displayName":title,"sourceRef":source,"draft":draft,
            "expectedGeneration":state["state"]["generation"],"expectedStateSha256":state["stateSha256"]}
    first=owner.run(path,request(initial))
    ref=first["published"]
    assert first["state"]["format"]==5 and first["state"]["activeAppearance"]==initial["state"]["activeAppearance"]
    assert owner.run(path,{"operation":"open","ref":ref})["document"]["assembly"]==doc["assembly"]
    assert owner.display_name(first["state"],ref)=="Fixture form"
    rejected(lambda:owner.run(path,request(initial)),"STALE_STATE")
    invalid=copy.deepcopy(doc);invalid["assembly"]["shapes"][0]["futureControl"]="never silently omitted"
    rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_SHAPE")
    invalid=copy.deepcopy(doc);invalid["assembly"]["shapes"][1]["negativeHoles"]=copy.deepcopy(base["negativeHoles"])
    invalid["assembly"]["shapes"][1]["selectedNegativeId"]="negative-1"
    rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_IDENTITIES")
    revised=copy.deepcopy(doc);revised["assembly"]["shapes"][1]["logicalWidth"]=360
    selected=revised["assembly"]["shapes"][0]["positiveLayers"][0]
    selected.update(appliedTexture=copy.deepcopy(base["appliedTexture"]),textureEnabled=False,centerX=620,centerY=440)
    selected["appliedTexture"]["version"]=3
    selected["appliedTexture"]["layers"][0].update(pattern="aluminum",paletteTint={"mode":"linked","swatchId":"dark","color":"#16051F","brightness":8,"variation":10})
    revised["assembly"]["shapes"][0]["centerX"]=14
    revised["assembly"]["shapes"][0]["centerY"]=-9
    for bad in ({"textureEnabled":"false"},{"appliedTexture":None}):
        invalid=copy.deepcopy(revised);invalid["assembly"]["shapes"][0]["positiveLayers"][0].update(bad)
        rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_POSITIVE_TEXTURE")
    # Legacy immutable revision remains unrotated; new revision retains
    # signed rotation exactly through owner/storage and rejects bad angles.
    revised["assembly"]["shapes"][0]["negativeHoles"][0]["rotation"]=-37
    for value in (-181,181,2.5,True,"90"):
        invalid=copy.deepcopy(revised);invalid["assembly"]["shapes"][0]["negativeHoles"][0]["rotation"]=value
        rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_NEGATIVE")
    # V2 records from the first immutable revision stay byte-exact.
    fmt=revised["assembly"]["shapes"][0]["format"]
    fmt.update(version=3,subheaders=[
        dict(id="subheader-1",title="Detail // ☀",placement="top",size=12,gap=4,divider=True),
        dict(id="subheader-3",title="Bottom note",placement="bottom",size=28,gap=0,divider=False)])
    for value in ("", "   ", "\uFEFF", "A\nB", "A\x7fB", "🌟"*33):
        invalid=copy.deepcopy(revised);invalid["assembly"]["shapes"][0]["format"]["subheaders"][0]["title"]=value
        rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_SUBHEADERS")
    for mutate in (lambda rows:rows.append(copy.deepcopy(rows[0])),
                   lambda rows:rows[0].update(size=29),lambda rows:rows[0].update(gap=True),
                   lambda rows:rows[0].update(placement="middle"),lambda rows:rows.clear()):
        invalid=copy.deepcopy(revised);mutate(invalid["assembly"]["shapes"][0]["format"]["subheaders"])
        rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_SUBHEADERS")
    fmt.update(version=4,verticalDividers=[
        dict(id="vertical-1",position=70,offset=40,dividerThickness=2,dividerLength=80,
            dividerPattern="star",repeatCount=7,markSize=50,endpoint="cap",dividerGlow=True,color="#FF9900"),
        dict(id="vertical-2",position=30,offset=0,dividerThickness=1,dividerLength=90,
            dividerPattern="solid",repeatCount=8,markSize=55,endpoint="none",dividerGlow=False,color=None)])
    for change in ({"position":101},{"offset":True},{"color":"bad"},{"endpoint":"bad"},{"id":"vertical-7"}):
        invalid=copy.deepcopy(revised);invalid["assembly"]["shapes"][0]["format"]["verticalDividers"][0].update(change)
        rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_VERTICAL_DIVIDERS")
    invalid=copy.deepcopy(revised);invalid["assembly"]["shapes"][0]["format"]["verticalDividers"].append(copy.deepcopy(fmt["verticalDividers"][0]))
    rejected(lambda:owner.run(path,request(first,source=ref,draft=invalid)),"INVALID_FORM_VERTICAL_DIVIDERS")
    second_saved=owner.run(path,request(first,source=ref,draft=revised))
    r2=second_saved["published"]
    assert r2["revision"]==2 and owner.run(path,{"operation":"open","ref":ref})["document"]["assembly"]==doc["assembly"]
    rejected(lambda:owner.run(path,request(second_saved,source=ref,draft=doc)),"STALE_SOURCE")
    derive=copy.deepcopy(revised);derive["assembly"]["ingredients"]=[r2]
    third=owner.run(path,request(second_saved,"Combined",ident="combined",source=r2,draft=derive))
    assert owner.run(path,{"operation":"open","ref":third["published"]})["document"]["assembly"]["ingredients"]==[r2]
    rejected(lambda:owner.run(path,{"operation":"select","ref":r2,"expectedGeneration":third["state"]["generation"],
       "expectedStateSha256":third["stateSha256"]}),"INVALID_APPEARANCE_REFERENCE")
    # Existing colors can still publish after format 5, without state downgrade.
    color=owner.seed_palette(2);color=copy.deepcopy(color);color["id"]="form-palette";color["palette"]["cyan"]="#123456"
    fourth=owner.run(path,{"operation":"publish","domain":"colors","id":"form-palette","expectedRevision":None,
        "draft":color,"displayName":"Fixture form","expectedGeneration":third["state"]["generation"],
        "expectedStateSha256":third["stateSha256"]})
    assert fourth["state"]["format"]==5 and owner.run(path,{"operation":"open","ref":r2})["document"]["assembly"]==revised["assembly"]
print("FORM_OWNER_PASS exact_geometry=1 layers=1 holes=1 format=1 texture_retained=1 revision=1 stale=1 nonactive=1")
