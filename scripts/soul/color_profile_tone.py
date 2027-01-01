"""Bounded, channel-specific CMYK device-ink transfer (0..255 density)."""
import math

CHANNELS=("C","M","Y","K")
def valid(tone):
    if type(tone) is not dict or not tone or not set(tone)<=set(CHANNELS):return False
    def integer(x,a,b):return type(x) is int and a<=x<=b
    def recipe(v):
        if type(v) is not dict or type(v.get("version")) is not int or v["version"]!=2:return False
        if v.get("kind")=="curves":
            return set(v)=={"version","kind","points"} and type(v["points"]) is list and len(v["points"])==5 and all(integer(x,0,255) for x in v["points"])
        if v.get("kind")=="levels":
            return set(v)=={"version","kind","inputBlack","inputWhite","gamma","outputBlack","outputWhite"} and all(integer(v[k],0,255) for k in ("inputBlack","inputWhite","outputBlack","outputWhite")) and v["inputBlack"]<v["inputWhite"] and v["outputBlack"]<=v["outputWhite"] and integer(v["gamma"],10,300)
        return False
    return all(recipe(v) for v in tone.values())
def lut(v):
    if v is None:return list(range(256))
    if v["kind"]=="levels":
        values=[v["outputBlack"]+(v["outputWhite"]-v["outputBlack"])*pow(max(0,min(1,(x-v["inputBlack"])/(v["inputWhite"]-v["inputBlack"]))),100/v["gamma"]) for x in range(256)]
    else:
        xs=[0,64,128,192,255];ys=v["points"]
        values=[]
        for x in range(256):
            i=0 if x<=64 else 1 if x<=128 else 2 if x<=192 else 3
            values.append(ys[i]+(ys[i+1]-ys[i])*(x-xs[i])/(xs[i+1]-xs[i]))
    return [math.floor(x+0.5) for x in values]
def apply(image,tone):
    if tone is None:return image
    if image.mode!="CMYK" or not valid(tone):raise ValueError("INVALID CMYK TONAL CORRECTION")
    return image.point([x for ch in CHANNELS for x in lut(tone.get(ch))])
