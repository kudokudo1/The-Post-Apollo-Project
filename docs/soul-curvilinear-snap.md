# Soul — Point and curvilinear drawing guides

Stable Point slot 8 remains in place. Reserved slot 6 and the separate Room
horizon/floor guide are unchanged. Arm Point with the existing star, then
choose POINT (straight), 4 CURVE, or 5 CURVE. Each has its own saved geometry;
switching variants does not replace the other variants' anchors. Escape
discards staged coordinates and shows the chosen variant's saved guide.

POINT accepts any distinct logical vanishing anchors within the bounded
layout receipt, finishing by double-click. A single point is valid; the
second click is not added as a second anchor. Straight strokes choose the
closest direction through their exact press.

4 CURVE asks for left, right, top and bottom vanishing poles in that order.
Two families of real circle pencils are drawn through the opposing pairs.
The straight central axis is the degenerate member of each circle family.
During a stroke, the first movement selects the family with the closest
tangent through the exact press; the stroke follows the resulting circle
through that press and its two poles. 5 CURVE authors the same two pairs
plus a central vanishing point, adding straight center rays to the actual
stroke selection. This is a practical editable curvilinear drawing
construction, not a physically calibrated lens or a set of straight rays
relabelled as fisheye. Grid seeds are defined in document coordinates, so
pan and zoom only clip/tessellate the same guide, with a bounded shared
render budget.

Poles and other ruler anchors may be authored directly outside the page in
workspace space, including after zooming out. Off-page dots are a viewport
overlay only; guide lines and artwork remain clipped to the document.
Large distant arcs are sampled only in the angular intervals intersecting
the visible document, not via a fixed whole-circle mesh. During calibration
the same renderer shows a tentative valid curved family from the current
hover and staged points. Only a valid final click writes the chosen curved
variant. Distinct, non-degenerate crossing pole axes are required.

The native fixture exercises both full curved calibrations, off-page
positions, exact preview/commit equality, independent straight/four/five
receipts, actual Pencil circles through both vanishing poles and the
press, center-ray strokes, and true cold preference reload. No artwork
is authored merely by calibrating a guide.
