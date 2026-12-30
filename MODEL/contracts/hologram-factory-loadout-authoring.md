# Hologram // factory Loadout authoring

- **Factory Original Post Apollo** is the exact packaged Original Widget Look and canonical palette, not a fabricated full desktop capture. It covers the shared frame/heading source and the established preview recipe only. Uncaptured widget/module overrides and other unsupported capabilities are explicitly excluded.
- Library → Archive → Loadouts: select Original Post Apollo (FACTORY), Edit. Existing Palette, Canvas and Fonts/Texture shared-look editors make a temporary developer or user draft. Save As under a user title creates one logical preset. Ordinary Save with that title updates the same entry; immutable revisions are kept inside the owner. The protected factory remains unchanged.
- Captured running Loadouts are a separate input scope in the same Archive. They retain exact observed widget/module records; edits preserve unsupported fields and carry exact source lineage. Neither scope applies a theme or mutates startup.
- **Developer promotion is explicit and reviewable.** Save a named user variation, obtain the exact admitted reference from the owner, then invoke `python3 scripts/hologram/export_loadout_factory_candidate.py --store <existing-authorized-owner> --ref '<exact-reference-json>'`. This emits a data-only review candidate on stdout, including immutable source and coverage. A developer may intentionally save that artifact as a proposed repository change for review. It is not automatically admitted as a bundled theme, and no consumer UI writes factory files. Current factory catalog has Original only; Neon Retro/Plastic or additional variants require verified real source recipes and a separately reviewed bundle-admission step.

## Rich capture promotion (reviewed package)
A reviewed live v1/v2 capture can be promoted into a protected rich v4
factory profile. Export the exact admitted capture first. Use
`prepare_bundled_loadout_candidate.py --source <export> --id <protected-id>
--name <title> --revision <n> --reviewed-font <exact-family> ...
--approve-public-appearance`. Review the actual complete exported appearance
and every requested/resolved font name; the explicit approval is for public
repository appearance data. Unknown widget IDs outside the actual registered
shell targets are refused, as are extra fields, stale digests and unreviewed
fonts. No path, content, geometry, font bytes, or executable payload is added.

The tool emits canonical, digestable reviewed-package bytes to stdout only.
A developer can propose a new `services/hologram/loadouts/<id>-r<n>.json`
asset and its exact SHA256 in `catalog-v1.json`. Retain historical entries;
the highest reviewed revision is displayed, previous exact references remain
openable. The explicit defaultId affects catalog ordering, **not** activation
of the running desktop. A user can Edit a protected factory row and Save As
a user-owned derived Loadout; ordinary later Save remains that logical entry.
The original protected source stays unchanged. A packaged rich Loadout
contains the exact reviewed source receipt and retained omissions; it does
not manufacture unmounted or unsupported target data.
