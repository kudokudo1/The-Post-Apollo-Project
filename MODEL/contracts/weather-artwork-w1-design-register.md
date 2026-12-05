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
This first register is intentionally incomplete: H9 deterministic seeds/bands, AP14/AP18 particle coordinates, AP15 fragments, SM10 ribbons, HUR09 masks/drops, TH04/TH15/TH16 vessel and trails, T1/MW4 parked geometry need separate full numerical capture and comparison with original accepted previews. Do not substitute plausible artwork. No asset files have been generated by this document.

## Integration checkpoint
At inspected main 003a0c447ead8a9a0ecc800fa79df7f85319b429:
- services/weather/WeatherService.qml exposes condition/code, cloudCover, precipMm, uvIndex, wind, temperature and forecast samples.
- WeatherDockPolicy.js groups conditions and prioritizes fresh UV/AQI warnings. Preserve this safety behavior; artwork selection can be finer without rewriting the warning policy.
- WeatherCyclePolicy.js supplies solar/lunar state; no invented elevation or forecast intensity.
- Full and compact instruments: widgets/weather/StationWeatherInstrumentTerminal.qml and StationWeatherOverviewCompactInstrument.qml; each has current/hourly/daily artwork. StationSky.qml also has its own current/hourly/daily/lunar placements. components/WeatherCelestialGlyph.qml is shared. modules/Weather.qml dock remains unchanged in first widget migration.
- Use existing tests/weather fixtures and W15–W22 layout contracts; check actual Qt SVG rendering, independent glow planes, font-dependent glyph parity, clipping, actual widget sizes, no extra polling. Missing measurements stay unknown. Rain probability is not intensity. Hazard alerts require a verified source; no inferred flood warnings.
- Proposed next: finish geometry recovery, build static assets/registry, then selection adapter and widget replacement. Dock special-event slot design remains unapproved. Remaining artwork: drought, air quality, atmospheric optics, ocean, geological and astronomical phenomena, fire/ice/snow/coastal hazards. Animation last.
- No local write, no runtime tests, no live Hospital registration or ownership certification. Operator final acceptance remains separate.
