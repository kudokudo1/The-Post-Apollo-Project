# Canvas → Draw

Draw adds a local sketch surface alongside the existing Shape, Positive,
Negative, Format and Forms modes. Begin with mouse or tablet pen, lift to
review a single stroke, choose CORRECT ON/OFF and the amount, then COMMIT or
CANCEL. STROKE makes an actual editable open round-capped native vector
stroke. OUTLINE requires a closed gesture and creates a filled contour.
The gray trace preserves raw sampled points until commit; the colored preview
shows the proposed contour. Correction applies a weighted neighborhood
smoothing pass and a bounded polyline simplification, deliberately leaving
the original samples unchanged. OFF retains the sampled path. The amount
sets the simplification tolerance and smoothing weight; it is not shape
classification or artistic AI.

The draft uses the same bounded Canvas Form assembly. Each committed drawing
is a distinct vector part with a typed drawing-origin record, not a false SVG
source digest. The untouched blank is replaced once; subsequent strokes
append at the sketch's stage coordinates. The sketch stage displays existing
vector parts faintly; all ordinary shape/material previews remain under Shape.
Existing width, height, X/Y, color, undo and redo are available after commit.
Named Form Save remains explicit. Open stroke thickness is a normalized
intrinsic contour width and scales with its part. A Form changed while a
sketch is pending cannot receive that stale sketch.

A stroke is bounded to 1024 raw coalesced samples and the existing 128-command
individual/256-command assembly limits. Overflow or unclosed OUTLINE refuses
commit rather than silently truncating. Correction OFF can require a shorter
stroke. This first slice is not brush pressure/tilt simulation, eraser,
automatic ellipse/rectangle recognition, editable spline handles, external
desktop annotation, or any live OS/input configuration. Qt's native
PointHandler accepts mouse, stylus and airbrush; native testing uses mouse
pointer and synthetic Qt tablet events (not physical tablet hardware).
