# Creation Station — editable SVG Form import

Canvas → Shape → Import SVG opens a local-only file picker. A single local
SVG can also be explicitly dropped on the Canvas preview. The untouched blank
is replaced; an existing Form receives new independent parts to its right
within its ordinary assembly bounds. Import is one reversible draft edit;
Save in the existing Form archive remains explicit. The original SVG stays
untouched. Cancel, invalid input, a changed draft while selecting, or exceeded
limits do not replace work.

The admitted representation contains only typed, bounded coordinates, solid
fill/opacity, fill rule and provenance (source byte SHA-256 and part index).
Native Qt Quick Shapes draws the independent contours with PathSvg generated
from those validated coordinates, not from the source XML. Shape dimensions,
position, color, undo/redo and named Form revision history remain editable.
Compound paths keep actual transparent holes under the declared fill rule.
The compound contour itself is a single part, not separately editable existing
Negative tools. Legacy Forms retain their existing schema and behavior.

First supported subset: single-page UTF-8 SVG, explicit positive viewBox or
numeric dimensions, filled rectangle (including rounded), polygon, ellipse,
circle and closed M/L/H/V/Q/C/Z paths (relative or absolute); nested ordinary
groups with inherited solid fill and positive axis scale/translation. Whole
page fit and padded logical rectangles use the Canvas existing dimension
bounds. Up to six editable parts and 256 commands; source up to 64 KiB.
No QML, SVG runtime, external references, URL content, scripts/entities, CSS,
arbitrary image embedding, text, gradients, strokes, clips, masks, filters,
rotation/skew/reflection, or general path arc/smooth commands. Unsupported
elements or properties explicitly refuse the **whole** import rather than
silently rasterizing or discarding components. Existing Texture, Positive,
Negative and Format editing is not silently mapped onto imported contours;
the existing Look writer refuses vector contours until it can faithfully
preserve them. 3D/glTF remains separate.

Qt's official [svgtoqml](https://doc.qt.io/qt-6/qtqml-tooling-svgtoqml.html)
is a useful reference for static native vectors, but exposing its generated
QML to arbitrary users would be a separate executable input boundary.
This importer instead uses the existing [Qt Quick Shapes](https://doc.qt.io/qt-6/qtquick-shapes-qmlmodule.html)
renderer and a strict data-only importer.
