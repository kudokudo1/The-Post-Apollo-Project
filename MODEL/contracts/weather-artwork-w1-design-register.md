# Weather artwork W1 // Design recovery register

> Status: documentation checkpoint, recovered from operator design sessions through 2026-12-05. Accepted visual targets are not native implementation or runtime certification. Exact source previews must be compared before asset promotion; this register is not a substitute for missing SVGs.

Owner: Weather Station / SKY presentation. Shared semantic authority: [Syntagma icon grammar](https://github.com/kudokudo1/Meta-Apollo-Logos-Syntagma/blob/main/OPERATE/POST-APOLLO-ICON-GRAMMAR.md). Local effects: [visual recipes](../components/visual-language-recipes.md). Existing [Weather roadmap](../../docs/weather-station-backend-first-roadmap.md) remains in force.

## Operator direction
Static SVG first, animation last. Preserve accepted geometry rather than redesigning during transfer. Install existing artwork in the widget first; redesign dock module and special-event slot second; resume remaining artwork thereafter. Keep legacy glyph fallback, existing measurements, freshness and warning semantics. No new provider, polling, subprocess, host mutation or activation in this documentation step.

## Revision register
IDs are design-session recovery labels, not yet runtime keys.

| Family | Selected revision | State / distinguishing design |
|---|---|---|
| Rain | R40 | Accepted; blue cloud, 3/5/8 drops |
| Sky | Shared Sky V1 | Accepted; fixed independent white stars |
| Clouds | C3 | Accepted; 1/2/3 overlapping yellow clouds, masked rear outlines |
| Sun | UV family | Accepted; orange four-point solar core, five ray-density patterns |
| Partly sunny | PS6 | Accepted; sun behind clouds, 60/30/10% transmission |
| Moon | M2 | Accepted; eight phases, yellow lit face, magenta perimeter |
| Snow | S1/S8/S5 | Accepted; light/moderate cloudless, heavy cloud |
| Ice precipitation | I4 | Accepted; freezing rain, faceted sleet, white hail with cyan accents |
| Wind/pollen | W6 | Accepted; green wind and three-leaf pollen |
| Mist/fog | F6A/F6B/F11 | Accepted; yellow flowing mist, fog bands, dense layered fog |
| Haze | H9 | Accepted; deterministic uneven yellow bands, progressive star dimming |
| Sand/soot | AP14 + AP18 | Accepted; green wind, yellow sand/orange soot, trailing clusters |
| Dust | AP18 | Accepted direction; fine particles inherit wind dispersal anatomy |
| Volcanic ash | AP15 | Accepted; orange cloud and angular falling fragments |
| Smoke | SM10 | Accepted; regular/dense rising ribbons |
| Rotating storms | HUR09 | Accepted static; tornado, waterspout, hurricane; ocean fill 90%, funnel fill 75% |
| Thermometer | TH04 | Accepted; five ticks; native instrument separate from weather art |
| Heat | TH15 | Accepted; orange/red radiating trails, no glass contact |
| Cold/frost | TH16 | Accepted; cold/extreme cold crystals and frost/heavy frost on glass |
| Sunrise/sunset | SR03 | Accepted direction; yellow/magenta horizon with directional chevron; final sky/clip parity pending |
| Moonrise/moonset | MR01 | Accepted; magenta horizon, phase and elevation live inputs |
| Rainbow | RB06 | Accepted; staggered rainbow waterfall from cloud |
| Blizzard | BL09 | Accepted for now; cloudless wind-carried crystals; optional later size refinement |
| Flood wave | FL19 | Accepted for now; blue continuous foam contour; lower join/fill approximation known |
| Other flood concepts | FL01 | Rising water, flooded ground, heavy flooding; reconstructed concepts only, not final geometry |
| Lunar weather | MW4 | Parked; moon/cloud/precipitation combinations |
| Lightning | T1 | Parked; cloud always present; animation pass |

## Shared construction (recovered numerical recipes)
Reference viewBox 0 0 144 128, preview chassis #100b19 radius 6, artwork origin (72,58) unless specified. Chassis is preview context, not a decision to paint opaque rectangles over native widget backgrounds. Palette preview values: blue #649cff, cyan #55cfca, green #80db46, yellow #ffe45c, orange #ffb746, magenta #ee79e9, red #ff5058, white stars. Native palette and glow parity require testing. Glow preview duplicates semantic geometry with Gaussian sigma 2.5 and opacity .85; stars independently white, no glow. Do not double-apply native and asset glow.

Shared Sky V1 stars [x,y,size,kind,opacity]:
```js
[[-41,-30,4.5,"open",1],[-28.5,-40,1.2,"dot",1],[-6.5,-48.5,2.8,"solid",1],[26.5,-42,3.3,"celestial",1],[51,-16,1.4,"dot",1],[53,21.5,7.2,"open",1],[-54,9,1.2,"dot",1],[-50.5,34,2.8,"celestial",1],[48,47.5,3.4,"celestial",1],[-30,23.5,2.3,"solid",1],[34,31,1,"dot",1],[-17,47,1.2,"dot",1],[17,59,3.1,"solid",1],[9,16.5,1.1,"dot",1],[-56,-17.5,2,"solid",1],[39,-28.5,2.3,"solid",1],[-7.5,33,.85,"dot",.35],[-54,-39,.85,"dot",.35],[48.5,-41.5,.85,"dot",.35]]
```
Dot radius=size. Celestial path M0 -5 Q.7 -.7 5 0 Q.7 .7 0 5 Q-.7 .7 -5 0 Q-.7 -.7 0 -5Z scale(size/4). Digital stars scale(size/24): open four rectangles x=-4.25 y=-24 w=8.5 h=17.75 rotated 0/90/180/270; solid plus rectangles x=-4.25 y=-24 w=8.5 h=48 and x=-24 y=-4.25 w=48 h=8.5.

R16 cloud outline (round stroke 2.6):
```svg
M-36 5 C-51 5 -51 -15 -35 -15 A14 14 0 0 1 -7 -15 M-12 -25 C-7 -44 20 -45 29 -25 C33 -17 32 -12 31 -10 C47 -12 52 5 36 5 L-36 5
```
Fill silhouette dark .75:
```svg
M-36 5 C-51 5 -51 -15 -35 -15 A14 14 0 0 1 -12 -25.72 C-7 -44 20 -45 29 -25 C33 -17 32 -12 31 -10 C47 -12 52 5 36 5 Z
```
R40 drops [x,y,size,opacity] = [[-41,11.5,9,1],[-7,11,15,1],[33.5,9,11,1],[-26.5,32,11,1],[17.5,25.5,14,1],[-42.5,51.5,9,1],[2.5,42,10,1],[34,45.5,12,1]]. First 3/5/8; path M0 0 C-1 3 -3.5 6 -3.5 8.5 A3.5 3.5 0 0 0 3.5 8.5 C3.5 6 1 3 0 0Z, translate(x,y) rotate(18) scale(size/12).

C3 cloud layers [x,y,scale]: [[[0,14,1]],[[17,-6,.65],[-9,18,.95]],[[-22,-13,.65],[23,-3,.72],[-3,25,1.05]]]. Mask rear layers with later silhouettes expanded by gap 2; mask stroke width (4+2.6*frontScale)/frontScale. PS6 sun (-9,-13), scale .83; cloud layers [[[16,28,.65]],[[9,23,.95]],[[-20,2,.65],[12,29,1]]]; mask sun by cloud transmission 60/30/10 percent; keep stars fixed.

Solar core M0 -28 Q3 -4 28 0 Q3 4 0 28 Q-3 4 -28 0 Q-3 -4 0 -28Z. Center (72,64). Rays [angle,inner,outer], repeated in four quadrants:
```js
[[[45,16,24]],[[22.5,25,32],[45,16,29],[67.5,25,32]],[[15,29,36],[30,21,29],[45,18,37],[60,21,29],[75,29,36]],[[12,30,39],[24,25,32],[36,22,42],[45,18,35],[54,22,42],[66,25,32],[78,30,39]],[[10,32,44],[20,27,36],[30,24,48],[40,19,35],[45,18,43],[50,19,35],[60,24,48],[70,27,36],[80,32,44]]]
```
Stroke width 2.1 if outer-inner>23, otherwise 1.5, round. UV bands 0–2,3–5,6–7,8–10,11+; UV is not temperature or visible brightness. Unknown UV must remain unknown.

M2 radius 29, center (72,64), opaque dark disk, magenta perimeter 1.5. Phase index 0 new,4 full; otherwise lit path M0 -29 A29 29 0 0 1 0 29 Ck 19.33 k -19.33 0 -29 Z, k=[0,27,0,-27,0,-27,0,27][phase], mirror for waning indices >4. Approximate phase artwork. Glow lit face only.

Snow crystal six arms rotated 0..300: M0 0 V-29 M-9 -22 L0 -13 L9 -22 (width 2.8); M-5 -29 L0 -24 L5 -29 (width 2). Scale radius/29. Light [0,6,29,0]; moderate [[0,-8,24,0],[-31,30,10.8,15],[32,34,16.8,0]]; heavy use R40 drops [x,y+size*.5+3,size*.6,angle], angles [37,59,52,43,16,58,9,48]. Cloud only heavy.
I4 sleet gemstone M-14 -20 H14 L25 -7 L0 26 L-25 -7Z, facets M-25 -7 H25 M-14 -20 L-10 -7 L0 26 L10 -7 L14 -20 M-10 -7 L0 -20 L10 -7. Sleet scale size*.73*.68/25, cyan fill .18, facets 4.5. Hail scale size*.6/25, white fill, cyan facets 3. Freezing rain blue drop cyan outline 1.8. Ice cloud cyan.

W6 wind glyph ༄ y=19.5 size=82 green, font-dependent; convert faithfully to vector only after comparing native glyph. Pollen leaves rotated 0/120/240: M0 0 C-8 -6 -23 -12 -21 -24 C-19 -35 -7 -34 0 -24 C7 -34 19 -35 21 -24 C23 -12 8 -6 0 0Z; stem M0 0 Q9 28 -14 43; group translate(0,-3), dark .75 fill, green 2.6 stroke.
F6A mist M-46 -17 C-27 -17 -25 -30 -10 -30 S10 -9 25 -9 S39 -17 46 -17 M-44 4 C-28 4 -23 -9 -8 -9 S12 12 27 12 S39 4 45 4 M-38 25 C-23 25 -19 14 -5 14 S13 33 27 33 S39 25 44 25.
F6B M-43 0 C-56 0 -54 -19 -38 -19 A14 14 0 0 1 -11 -19 M-15 -28 C-6 -45 19 -42 27 -25 Q33 -15 29 -10 C47 -13 52 0 38 0 M-44 12 H39 M-31 24 H46 M-45 36 H15. Yellow 2.6. Mist/fog star opacity multiplied by 1-.25*exp(-((y-7)/35)^2).
F11 rear same F6B cloud through (29,-10); front M29 -10 C49 -14 55 10 27 10 H-48, pathLength100 dasharray 25.5 5 100 0; bands M-34 20 H48 M-48 30 H15 M25 30 H43; lower R16 cloud translate(23,40) scale(.7); star multiplier 1-.65*exp(-((y-7)/48)^2).

BL09 final crystals [x,y,r,angle]:
[[-44,19,3.996,37],[-15.29,-5.76,9,59],[14.35,-31.5,6.6,52],[27.5,-23.5,6.6,43],[42.5,0,8.4,16],[33.5,28,5.4,58],[-36,37,6,9],[4,32,7.2,48],[-37,-15,4.8,22],[-7,-28,3.534,12],[-17,16,2.6,37]]. W6 wind unchanged; star multiplier 1-.35*exp(-(x*x+y*y)/2400). Cloudless by operator choice.

RB06 cloud translate(28,25.5) scale(.74), yellow stroke 2.6/.74; composition translate(-2.5,-20). Rainbow translate(-5,38), seven colors magenta/blue/cyan/green/yellow/orange/red; radius 24+j*4.2, vertical arm lengths [.5,9,23,13,6,12,9.5], path M-r length V0 A r r 0 0 1 r*.7071 -r*.7071; stroke 2.4, mask cloud silhouette from rainbow. No separate double-rainbow approval.

MR01 horizons: rise M-48 8 H-12 L0 -4 L12 8 H48; set M-48 -8 H-12 L0 4 L12 -8 H48. Stroke 2.6. Clip lunar disk above respective horizon: rise M-72 -58 H72 V8 H12 L0 -4 L-12 8 H-72Z; set M-72 -58 H72 V-8 H12 L0 4 L-12 -8 H-72Z. Phase/elevation are live parameters, not frozen preview settings. SR03 same directional horizon grammar, sunrise yellow, sunset magenta, sun orange; full sky and clipping parity still pending.

FL19 transform translate(72 64) scale(.86) translate(-68 -64), blue stroke 3 round:
```svg
M17 108 C-1 83 12 41 36 23 C57 5.625 80.75 6.25 98 19 C105.675 25 98.325 29 85.75 24 C84.25 23.675 84.25 25.975 88 28 C99 34 110 46 101 51 C94 56 84 37 69 34 C58 29.75 47 31 42 36 C61 29 66 44 53 47 C42 47 34 50 29 57 C46 48.9 63 58 60 68 C57 79 43 72 34 77 C23 82 19 95 17 108Z
M78 36.8 C56 49 69 86 128 108 C114 125 85 123 61 115 Q34 102 17 108
```
Dark fill .9 uses same upper path through (101,51), then C94 56 84 37 78 43 C56 58 82 91 128 108 C114 125 85 123 61 115 Q34 102 17 108Z. Accepted approximate join and fill mismatch; FL20 rejected. No cyan independent ribbon.

## Remaining geometry recovery
The supplement records additional recovered geometry. Original preview comparison, complete SVG assembly, font-dependent outlines and native rendering remain outstanding. Do not substitute plausible artwork. No asset files have been generated by this document.

## Integration checkpoint
At inspected main 003a0c447ead8a9a0ecc800fa79df7f85319b429:
- services/weather/WeatherService.qml exposes condition/code, cloudCover, precipMm, uvIndex, wind, temperature and forecast samples.
- WeatherDockPolicy.js groups conditions and prioritizes fresh UV/AQI warnings. Preserve this safety behavior; artwork selection can be finer without rewriting the warning policy.
- WeatherCyclePolicy.js supplies solar/lunar state; no invented elevation or forecast intensity.
- Full and compact instruments: widgets/weather/StationWeatherInstrumentTerminal.qml and StationWeatherOverviewCompactInstrument.qml; each has current/hourly/daily artwork. StationSky.qml also has its own current/hourly/daily/lunar placements. components/WeatherCelestialGlyph.qml is shared. modules/Weather.qml dock remains unchanged in first widget migration.
- Use existing tests/weather fixtures and W15–W22 layout contracts; check actual Qt SVG rendering, independent glow planes, font-dependent glyph parity, clipping, actual widget sizes, no extra polling. Missing measurements stay unknown. Rain probability is not intensity. Hazard alerts require a verified source; no inferred flood warnings.
- Proposed next: finish geometry recovery, build static assets/registry, then selection adapter and widget replacement. Dock special-event slot design remains unapproved. Remaining artwork: drought, air quality, atmospheric optics, ocean, geological and astronomical phenomena, fire/ice/snow/coastal hazards. Animation last.
- No local write, no runtime tests, no live Hospital registration or ownership certification. Operator final acceptance remains separate.

## Supplement // recovered detailed recipes

These numerical records are recovered from the design checkpoint, not independently pixel-compared against the original previews.

### H9 haze
```js
seeds=[54,62,20]; variations=[50,130,110];
lines=[[[-29,-27,16],[-46,-6,-13],[3,-6,43],[-34,16,29],[-19,38,23]],[[-29,-3,23],[-43,-2,38],[-51,-1,48],[-48,0,51],[-46,1,43],[-35,2,39],[-23,3,26]],[[-25,-4,20],[-37,-3,33],[-46,-2,43],[-51,-1,48],[-48,0,51],[-50,1,46],[-42,2,47],[-33,3,36],[-20,4,24]]];
jitter=(i,j,k)=>{const n=Math.sin(seeds[i]*78.233+i*13.17+j*47.21+k*91.7)*43758.5453;return (n-Math.floor(n)-.5)*32*variations[i]/100};
geometry=lines.map((ls,i)=>ls.map((l,j)=>[Math.max(-57,l[0]+jitter(i,j,0)),i===0?l[1]:i===1?6+((j-1)*14.4-36)*.99:6+l[1]*12*.85,Math.min(57,l[2]+jitter(i,j,1))]).filter((l,j)=>i!==1||j!==0));
```
Yellow horizontal stroke 2 round; star multiplier 1-[.25,.45,.65][i]*exp(-((y-7)/35)^2).

### AP14/AP18 wind dispersal
```js
sand=[[-47,21,2.8],[-33.59,20.7,1.8],[-21.01,-7.47,2.3],[-6.86,-3.21,3.2],[6.05,-.963,1.6],[-25,19,2.5],[-20,14,1.9],[17.95,-23.05,2.7],[-5,13,1.4],[30.5,-15,2.4],[37.5,-7,1.7],[41.5,5,2.9],[25.5,21,1.6],[39.5,15,2.2],[31.5,27,1.4],[21.5,34,1.8],[-34,34,1.5],[-16,29,2]];
soot=[[-44,19,4.5],[-15.29,-5.76,3],[2.14,-1.22,5.2],[-24,10,2.5],[-19,17,3.8],[14.35,-31.5,1.7],[27.5,-23.5,4.3],[42.5,0,2.8],[40.5,15,5],[33.5,28,3.1],[22.5,37,1.7],[-36,37,2.2],[4,32,3]];
sandExtra=[[-37,-16,2.1],[-28,-25,2.7],[-3,-29,1.6]];
sootExtra=[[-36,-15,2.4],[-7,-28,3.5]];
dustExtra=[[-41,-15,.8],[-35,-20,1.4],[-28,-25,1.1],[-10,-30,.7],[-2,-29,1.3]];
```
Sand yellow path M-3 -1 L-1.5 -2.5 L1.8 -2 L3 .5 L1.4 2.4 L-2 1.8Z, rotate(j*47), scale(size/3). Soot orange M-3 -2 L1 -4 L4 0 L2 3 L-3 2Z, rotate(j*37), scale(size/3.5). Dust uses sand base positions, radius size*.48; for j%3!==0 second circle x+3*cos(j*2.4), y+4*sin(j*2.4), r=.75. Dust extra third field is radius. W6 green wind. Upper cluster shift +12 was a carried-forward preview default, not separately selected by operator; compare before promotion.
AP15 orange R16 cloud and fragments [[-41,15,3],[-7,15,4],[33.5,13,3],[-26.5,32,4],[17.5,27,3],[-42.5,51.5,2.5],[2.5,42,3.5],[34,45.5,3]], path M-3 -3 L3 -1 L1 4 L-2 2Z, rotate(j*51), scale(size/3*1.25).

### SM10 smoke
```js
formations=[[[-24,0,.78],[2,-5,1],[28,4,.76]],[[-34,4,.85],[-11,-3,1.08],[14,-5,1],[37,5,.78]]];
coords=[[-8,48],[-34,27],[-27,10],[-7,-7],[13,-24],[17,-34],[-5,-48],[27,-36],[29,-19],[4,-1],[-16,14],[-23,30],[-8,48]];
path=p=>{const a=coords.map((c,j)=>{const extra=[0,-26,-19,0,0,0,0,0,0,0,-19,-26,0][j]*.5;const x=p[0]+(c[0]+extra)*p[2]*.6,y=p[1]+c[1]*p[2],k=Math.max(0,Math.min(1,(c[1]+7)/55))*.45;return [x*(1-k),y+(85-y)*k*.2].join(" ")});return "M"+a[0]+" C"+a[1]+" "+a[2]+" "+a[3]+" C"+a[4]+" "+a[5]+" "+a[6]+" C"+a[7]+" "+a[8]+" "+a[9]+" C"+a[10]+" "+a[11]+" "+a[12]+"Z"};
```
Orange fill; third ribbon translate(-5,2.5) regular, (0,2.5) dense. Star multiplier 1-[.25,.6][i]*exp(-(x*x+y*y)/1800).

### HUR09
Glyph 🌪︎ (U+1F32A FE0E) x0 y6 size82, green tornado/waterspout, blue hurricane. Font-dependent; no arbitrary substitute. Water variants clip M-70 35 H1.5 L-3.5 42 H13.5 L18.5 35 H70 V-65 H-70 Z; mask black ocean silhouette M-38 0 Q-29 -7 -19 0 T0 0 T19 0 T38 0 V16 H-38 Z translate(0,37.5). Hurricane green detached glyph accents clipped to M-42 -45 H-12 V-36 Q-26 -35 -38 -28 L-44 -30 Z M-50 -5 H-34 Q-30 7 -22 15 L-24 20 H-50 Z M33 -11 H49 V15 H26 Q33 4 33 -11 Z.
Ocean translate(0,40.5), fill dark .9 path M-38 0 Q-29 -7 -19 0 T0 0 T19 0 T38 0 Q38 10.4 28 16 H-28 Q-38 10.4 -38 0 Z; blue stroke 2.6 path M-38 0 Q-29 -7 -19 0 T0 0 T19 0 T38 0 M-28 11 Q-21 5 -14 11 T0 11 T14 11 T28 11.
Funnel fill dark .75 M-32 -14 C-39 -27 -22 -35 0 -35 C21 -35 34 -27 33 -16 Q32 -5 24 0 Q24 10 16 15 Q23 24 12 35 L5 42 H-7 Q5 26 4 21 Q-10 21 -13 13 Q-25 10 -25 0 Q-34 -4 -32 -14 Z.
Drops [x,y,size,angle,bend,widthPercent] = [[-42,4.5,10,61,-32,95],[39.5,-12.5,11,-62,30,75],[-16,15.5,9,59,-32,75],[26.5,20.5,10,-58,36,55],[-4.5,38,8,125,-30,95],[21,37.5,8,-99,29,65]]. Waterspout indices 0,1,4,5; hurricane all. Path M0 0 C(-1+bend*.08) 3 -3.5 6 -3.5 8.5 A3.5 3.5 0 0 0 3.5 8.5 C3.5 6 (1+bend*.08) 3 0 0Z; scale(size/12*widthPercent/100,size/12). Hurricane is symbolic, not literal storm structure.

### TH04 / TH15 / TH16
Native vessel 17x35, artwork scale(2.31) translate(-8.5,-17.5).
Outer M8.5 1.2 Q12.2 1.2 12.2 5.2 V19.3 C12.2 20 12.304 20.32 12.884 20.98 A6.2 7.1 0 0 1 8.5 33.1 A6.2 7.1 0 0 1 4.116 20.98 C4.696 20.32 4.8 20 4.8 19.3 V5.2 Q4.8 1.2 8.5 1.2Z
Inner M8.5 3.2 Q9.75 3.2 9.75 5.2 V21.6 C9.75 22.15 10.531 22.127 11.081 22.747 A3.65 4.6 0 0 1 8.5 30.6 A3.65 4.6 0 0 1 5.919 22.747 C6.469 22.127 7.25 22.15 7.25 21.6 V5.2 Q7.25 3.2 8.5 3.2Z.
Five ticks y=[4.6,8,11.4,14.8,18.2], width alternating 3/2, x=11-width, height1.25. Glass stroke1.5. Liquid clip inner, rect y=30.6-27.4*level.
TH15 trails [x,y,rotation,scale,mirror]: [[-15.37,-18.5,-5,.85,-1],[16.43,-13.5,3,.85,1],[-16.65,-14,-6,.85,-1],[15.01,-18.5,4,.85,1],[-23.42,11,-16,.646,-1],[23.01,-1,15,.646,1]]. bends [-9,-9,-7.5,-9,-13,-12]. Path M(3+b*.36) 24 C(10+b*.06) 10 (-5+b*.001) 1 (b*.09) -12 S(-7+b*.526) -29 b -40. Trail1 only: add 2.75*.35 to final S control x and 2.75 to endpoint x. Stroke2.6 round, transform translate rotate scale(scale*mirror,scale). First2 orange regular, next4 additional red extreme; behind glass dark .75, liquid .8/1.
TH16 cold arrays [[[-34,-19,12,15],[35,24,10,0]],[[-35,-28,16,15],[36,-3,15,0],[-32,31,10,15]]]. Translate(x*.34+sign(x)*2.31*(y>15?5.5:3.2)*.55,y), rotate(angle), scale(r/29*.85), six crystal arms combined main+secondary path stroke3.5. Cold blue liquid .3, extreme white .13 cyan crystals.
Frost arrays [[[-9,-25,13,-65],[13,22,13,60]],[[-9,-30,15,-65],[9,-12,11,65],[-10,8,12,-80],[13,24,16,75],[-7,35,10,-125]]]. Translate rotate scale(r/20*70/85), cyan stroke2.4, path M0 3 V-20 M0 -5 L-9 -12 M0 -5 L9 -12 M0 -13 L-5 -18 M0 -13 L5 -18 M-5 -9 L-5 -15 M5 -9 L5 -15; heavy extra M0 0 L-10 -3 L-14 -9 M0 0 L10 -3 L14 -9. Liquid cyan .24/.13. Draw frost over glass. No invented thermal thresholds.

### Parked T1 / MW4
T1 magenta bolt M3 -25 L-18 4 H-3 L-10 28 L20 -8 H4 L14 -25Z, arrays [[[0,6,1.15,0]],[[0,27,.85,0]],[[-25,23,.67,-8],[5,34,1,0],[32,17,.56,8]]], scale91%, R40 sky/cloud always present. No animation until later; avoid unsafe flashing.
MW4 moon anchor(-9,-13), scale .83, transmission60/30/10. Mostly clear clouds [[13,23,.65]], partly [[9,23,.95]], mostly [[-20,2,.65],[12,29,1]]. Clear night no clouds. Rain variants 3/5/8 drops, experimental translate(x*.85+7,y*.55+32) rotate18 scale(size/14). Not accepted final artwork.

## W1c // Candidate inventory and promotion gate

Inventory: [registry.json](../../BUILD/assets/weather/w1-candidates/registry.json). 59 unique recovered candidates, all runtime-ineligible. Registry IDs are inventory IDs, not provider condition codes. Source readback on PR #3351 branch checked expected viewBox, 19 white star groups, closing SVG tag and absence of NaN/Infinity/undefined tokens for every candidate. This is not XML validation, native rendering, or visual acceptance. Eight assets contain text, eight masks, thirteen clip paths; dense fog also needs dash/pathLength verification. Preview values are not live inputs.

Promotion requires:
- Validate XML, unique IDs and local references; reconcile inventory with actual files.
- Render on target Qt/Quickshell at actual current/hourly/daily icon sizes and 24/42/64/96px inspection sizes; compare against original accepted artwork. Test masks, clips, text baseline/font, dash behavior, star opacity and independent semantic glow. Never replace font glyphs with guessed shapes.
- Verify transparent chassis, no double glow, no clipping/cropping and stable resource use. Record per-asset evidence and remaining differences.
- Preserve legacy fallback for unavailable or unpromoted art; no selection based on absent measurements. No changes to warning/freshness precedence, provider, polling or dock during W1c.
- Keep partly-sunny UV, horizon elevation/phase and thermal liquid levels as preview-only until live parameter binding is verified. Parked lightning/lunar weather and unfinished flood concepts excluded.

Known unresolved differences: FL19 lower join/fill approximation accepted for now; SR03 reconstructed full sky/clip; wind/tornado font parity; sleet perimeter, hail glow, dense fog dash support, pollen layering, particle overlay and thermal liquid/glow comparison. Native render evidence and operator acceptance remain outstanding.

### C3 operator clarification — 2026-12-09

Visible rear-cloud outlines through translucent foreground clouds are intentional. Operator explicitly prefers the unmasked overlapping composition; retain full original cloud silhouettes, 75% dark body opacity, yellow outlines, positions and layer ordering. Supersedes C3 rear-cloud masking/occlusion guidance for layered cloud candidates. Do not remove overlap as a compatibility or cosmetic repair. Partly sunny sunlight transmission and rainbow composition retain their existing design; change only demonstrated rendering defects. HUR09 remains deferred in #3399. Native visual acceptance and runtime promotion remain separate gates.
