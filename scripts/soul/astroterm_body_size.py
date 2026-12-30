"""Approximate apparent diameters, independent from AstroTerm chart positions.

JPL SSD Table 1 (1800--2050): https://ssd.jpl.nasa.gov/planets/approx_pos.html
NASA NSSDC physical diameters: https://nssdc.gsfc.nasa.gov/planetary/factsheet/
Earth-Moon barycenter approximates geocenter; ignores observer parallax, light
time and aberration. Moon uses mean distance only; no fabricated phase.
Outside JPL range return None; renderer then uses a neutral readable symbol.
"""
import datetime as dt
import math
AU=149597870.7
DIAM={"sun":1392000,"mercury":4879,"venus":12104,"mars":6792,"jupiter":142984,"saturn":120536,"uranus":51118,"neptune":49528,"moon":3475}
ELEMENTS={
"mercury":((.38709927,.20563593,7.00497902,252.25032350,77.45779628,48.33076593),(.00000037,.00001906,-.00594749,149472.67411175,.16047689,-.12534081)),
"venus":((.72333566,.00677672,3.39467605,181.97909950,131.60246718,76.67984255),(.00000390,-.00004107,-.00078890,58517.81538729,.00268329,-.27769418)),
"earth":((1.00000261,.01671123,-.00001531,100.46457166,102.93768193,0),(.00000562,-.00004392,-.01294668,35999.37244981,.32327364,0)),
"mars":((1.52371034,.09339410,1.84969142,-4.55343205,-23.94362959,49.55953891),(.00001847,.00007882,-.00813131,19140.30268499,.44441088,-.29257343)),
"jupiter":((5.20288700,.04838624,1.30439695,34.39644051,14.72847983,100.47390909),(-.00011607,-.00013253,-.00183714,3034.74612775,.21252668,.20469106)),
"saturn":((9.53667594,.05386179,2.48599187,49.95424423,92.59887831,113.66242448),(-.00125060,-.00050991,.00193609,1222.49362201,-.41897216,-.28867794)),
"uranus":((19.18916464,.04725744,.77263783,313.23810451,170.95427630,74.01692503),(-.00196176,-.00004397,-.00242939,428.48202785,.40805281,.04240589)),
"neptune":((30.06992276,.00859048,1.77004347,-55.12002969,44.96476227,131.78422574),(.00026291,.00005105,.00035372,218.45945325,-.32241464,-.00508664))}
def position(body,t):
    a,e,i,l,p,n=[x+y*t for x,y in zip(*ELEMENTS[body])]
    i,w,n=map(math.radians,(i,p-n,n))
    m=math.radians((l-p+180)%360-180)
    E=m
    for _ in range(12):
        E-=(E-e*math.sin(E)-m)/(1-e*math.cos(E))
    x=a*(math.cos(E)-e);y=a*math.sqrt(1-e*e)*math.sin(E)
    xx=x*math.cos(w)-y*math.sin(w); yy=x*math.sin(w)+y*math.cos(w)
    return (xx*math.cos(n)-yy*math.sin(n)*math.cos(i),xx*math.sin(n)+yy*math.cos(n)*math.cos(i),yy*math.sin(i))
def apparent_arcseconds(body,utc):
    when=dt.datetime.fromisoformat(utc)
    if not 1800<=when.year<2051:return None
    if body not in DIAM:return None
    t=(when-dt.datetime(2000,1,1,12)).total_seconds()/86400/36525
    if body=="moon":distance=384400
    else:
        earth=position("earth",t)
        loc=(0,0,0) if body=="sun" else position(body,t)
        distance=math.dist(earth,loc)*AU
    return round(math.degrees(2*math.atan(DIAM[body]/(2*distance)))*3600,2)
