# Creation Station / Copper

The material catalog's Copper recipe is original procedural work inspired
by the reference progression from fresh orange copper through browns and
green/teal patina. No game textures, sprites, or Qt built-in metal asset are
used. The default is smooth organic pigment. Pixel Art is a separate optional
square-tile sampling of the same field, not the default.

Oxidation is an independent 0–100% authored parameter. Grain (density),
strength, variation, scale, seed, tint hue/amount and opacity remain ordinary
layer controls. Changing oxidation changes the pigment coverage, not the
geometry or tint setting. The deterministic seed is part of the saved
recipe; wear simulation or timed oxidation are not implemented.

The 2D swatch and actual Canvas/Apply Shape/Form render this field through
the existing texture owner and shape masks. 3D Finish samples the shared
pigment and local analytic gloss over the actual geometry; patina progressively
weakens the highlight. It is not measured metallic reflectance, ray tracing or
a physical oxidation simulation, and the copper surface has no invented
heightfield. Existing Form negative openings remain genuine cutouts.

Copper layers in the existing v2 recipe require exactly two extra typed
fields (integer oxidation 0–1000 and Boolean pixelArt). Other material layers
retain their exact historical keys; unknown keys or incorrect types refuse.
The same existing Hologram Archive owner preserves the values without global
application or user desktop changes.
