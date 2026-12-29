# Creation Station // director's seat

Operator-directed V34: Eames-inspired lounge, director, throne and workstation chair, with separate material colors and thin armrest knockouts. The approved geometry (with dock strokes increased 35%, except the contact shadow and star) is preserved in `creation-station-chair-source.svg`. Dark fill in this source marks occlusion, **not** painted background in the production icon.

`creation-station-chair.svg` is compiled with `scripts/creation/compile-chair-icon.py` (PySide6 6.10.1). Qt SVG does not honor the source's global clip path on its normal Image route, so the compiler subtracts both slot and dark occlusion geometry from earlier painted layers. The exported icon has real alpha in the headrest, backrest, seat and slots. The 15% Post Apollo Dark shadow and intentional white/colored ink remain.

The dock uses Projector's existing spectrum, background, border and 50px face at an 8px gap to Projector's right. The standard component now accepts pointer and keyboard activation and emits its toggle signal. The initial empty horizontal managed workspace opens and closes through the actual button; editing authority remains unconnected. Art fills a 48px square within the 50px face. No Projector or Cherry placement changes. The horizontal workshop reserves the portrait Projector footprint when on the same output.
