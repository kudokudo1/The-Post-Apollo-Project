# Soul // 3D Perspective guide

The new P tool initially sits beside S in the default upper rail. The
ordinary shared menu has Add 3D Perspective (independent camera rig),
active-rig selector, 3D Grid Snap, XY/XZ/YZ plane visibility controls,
Yaw, Pitch, Roll, Field of View, Camera Distance, Place Grid Origin, and
Reset Selected Grid. Up to eight local typed independent camera rigs.
The first default rig is ready to show without modifying the artboard.

The 3D perspective mode has stable ID 10, appended provisionally. All
existing stable 2D guides and settings are retained unchanged. Selecting
another snap guide or Off never changes a camera rig. A prior exact v6
layout receipt gains the independent camera collection; existing saved
tool placement is retained and the P tool inserted beside S on migration.

The guide is a true pinhole projection of a bounded XYZ world grid; yaw,
pitch and roll define an orthonormal camera frame. Perspective divides by
camera-space depth and clips segments to a positive near plane before
projecting and clipping to the actual visible page. Camera distance and
FOV change the projection; these do not change the 2D workspace camera.
At least one plane is visible. Visible planes supply their world axes,
and a stroke through the pressed document point chooses the best matching
projected axis based on its initial movement, then locks the exact line.
No fake finite vanishing point is required when an axis is parallel to
the projection plane. The existing guide Canvas draws the projected
segments and normal artwork renderer sees only the resulting Pencil/Pen
stroke points.

Star or Place Grid Origin stages normalized document-space placement,
including off-page, and previews the exact camera projection before
commit. Escape cancels without altering the saved rig. It does not paint
or change the artboard archive. This is a drawing guide, not an editable
3D object or mesh scene. The P menu can be extended without changing the
stable core model.
