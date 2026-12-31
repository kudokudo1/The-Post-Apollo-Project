# Soul // four-click reference-line vanishing snap

Visual slot 3 now uses stable mode ID 6, formerly reserved. The original
Hash stable mode ID 3 moves to visual slot 6, retaining its saved spacing
and origin. Other modes and the straight/four/five Point variants retain
their IDs and independent saved calibration.

Select the new icon, then the existing recalibrate star. Click start and
end of the first reference line, then start and end of the second. Until
the fourth hover, only actually placed/hovered reference dots and segments
are shown. The fourth hover constructs the exact final guide. Escape
restores the preceding saved calibration; no calibration action paints.

For nonparallel line references, extend both lines and intersect in
normalized page coordinates. The finite intersection may lie outside the
page. All resulting straight guides and constrained strokes pass through
that point (converging/diverging). The actual stroke starts at its press
rather than jumping to a decorative sampled line. The guide clips to page;
the derived point also appears in the off-page workspace when reachable.

Parallel and coincident references are valid: this is the vanishing-point
at infinity limit. Numerically near-parallel references (normalized cross
product relative to vector lengths at most 1e-7), or intersections beyond
the existing finite coordinate admission bound, resolve to the aligned
mean direction, not a synthetic distant point. The preview family uses
perpendicular separation of the references, falling back to the existing
32-unit default if coincident or too close. Strokes lock that common
direction. A line shorter than four document units cannot complete.

The same v6 layout receipt retains exact four normalized authored anchors
under the new `vanish` field, and prior exact v6 shapes migrate by adding
only this default field. A historical reserved ID6 cannot silently become
selected. No artwork/archive schema changes.
