# Creation Station // director's seat

Operator-directed V34: Eames-inspired lounge, director, throne and workstation chair, with separate material colors and thin armrest knockouts. The approved geometry is preserved in `creation-station-chair-source.svg`. Dark fill in this source marks occlusion, **not** painted background in the production icon.

`creation-station-chair.svg` is compiled with `scripts/creation/compile-chair-icon.py` (PySide6 6.10.1). Qt SVG does not honor the source's global clip path on its normal Image route, so the compiler subtracts both slot and dark occlusion geometry from earlier painted layers. The exported icon has real alpha in the headrest, backrest, seat and slots. The 15% Post Apollo Dark shadow and intentional white/colored ink remain.

The dock uses Projector's existing spectrum, background, border and 50px face at an 8px gap to Cherry's left. No Creation Station workspace or action authority has been invented; interaction stays unavailable until there is an actual owner. No Projector or Cherry placement changes.
