# FlightGear Cessna 172P: corresponding source (GPL-2.0-or-later)

This directory holds the **unmodified original files** from the FlightGear c172p project that free-sim converts into `game/aircraft/c172/models/exterior.glb` and `interior.glb`. Shipping them here satisfies the GPL requirement to provide the corresponding source alongside the converted (object) form.

- **Upstream:** https://github.com/c172p-team/c172p
- **Tag:** `version/2024.1.3`, commit `ee9bc21137cc2f96c5f86886fe908f337923389a`
- **Licence:** GPL-2.0-or-later (see `LICENSE`; per-file attributions in `Thanks`)
- **Authors:** originally by David Megginson; maintained by the c172p team: Gilberto Agostinho, Wayne Bragg, Juan Vera del Campo, onox, Fernando Barbosa (thevirtualfer), Daniel Dubreuil, Jonathan Redpath, Jonathan Schellhase, Tuomas Kuosmanen, Anders Gidenstam, Waldo Kitty, algefaen, Horacio, D-ECHO, Jarl Arntzen, Benedikt Hallinger, Sascha Reißner, Josh Davidson and other contributors.
- **Propeller blade model:** adapted by the c172p team from a model by Syd Adams and Heiko Schulz (c182s project, https://github.com/HHS81/c182s/), GPL-2.0.

## Modifications made by free-sim
The modifications are scripted, so they can be reproduced:
- `tools/blender/convert_c172p.py`:
  - Imports the `.ac` file and removes FlightGear-only objects (click hotspots, light halos, the fast-propeller disc, view blockers).
  - Adds hinge pivots taken from `c172p.xml`, adds normal maps and adjusts roughness.
  - Exports glTF, then recomputes the rudder's vertex normals (`tools/blender/crease_normals_glb.py`).
- `tools/blender/convert_c172p_interior.py`:
  - Imports the interior, yoke and pedals, removes dome lights and the glass panel, and adds pivots for the yokes, throttle and mixture.
  - Exports glTF.
- In-game glass materials are replaced at runtime (`C172Model.fix_glass`).

## Rebuilding
To regenerate the `.glb` files:
1. Point `data/raw/fg/c172p` at the upstream checkout.
2. Run `blender -b --factory-startup --python tools/blender/convert_c172p.py` (and the `_interior` script).

## Change log (derived data)
- 2026-12-26 (wing angle): `exterior.glb` built again with one more step, `tools/blender/c172_hires/incidence.py`: every wing section is turned nose-down about its leading edge to the 172's incidence and washout (+1.5° inboard, 3°37′ less at the tip rib), with the parts and hinge lines on the wing, and the cabin roof above the doors is lifted by up to 8.3 cm to meet it. Textures and UVs are unchanged. `planform_cast.png` and `planform_ao.png` were made again from it. Same licence. The painted parts keep their UVs, and the images, materials and mesh names are the same as before, so the livery masks still fit (`game/tests/test_livery_uv.gd`).
- 2026-12-26 (attitude, span, panel): `exterior.glb` built again with the wing outboard of the struts squeezed to the published 11.00 m span (`tools/blender/c172_hires/span.py`) and the propeller and spinner turned onto the thrust line; the game turns both glbs 5.2° nose-down (`aircraft.json` `model.pitch_deg`). `interior.glb`: pivots added for the 16 circuit breakers, and two blanking plates and a compass case added (`tools/blender/c172_interior_pivots.py`). Textures are unchanged; the result stays GPL-2.0-or-later. `planform*` and `hull.json` were made again.
- 2026-12-25 (finer exterior): `tools/blender/c172_hires/` and `tools/blender/hires/` rebuilt `game/aircraft/c172/models/exterior.glb` from the converted model: curved skins subdivided and smoothed; wheels, fairings, gear legs, propeller, spinner, lamps, wingtip lights, beacon, tail light, wicks, aerials and other small parts replaced with new geometry made from published dimensions (`docs/knowledge/aircraft/c172_exterior.md`). Paint textures are unchanged. The original files here are unmodified, and the result stays GPL-2.0-or-later. `planform*`, `hull.json`, `preview.jpg` and the livery thumbnails were made again from it.
- 2026-11-04 (livery masks): `tools/37_livery_masks.py` derives 8-bit grey region masks (`game/aircraft/c172/livery/*.png`: body paint, blue accent, grey pin stripe per atlas) from the unchanged `exterior_fuselage.png`, `exterior_wing.png` and `exterior_tail.png` by colour thresholds. The masks are derived from GPL-2.0-or-later art and are distributed under the same licence. At run time the game recolours a copy of an atlas in memory (`aircraft/common/livery_paint.gd`); no repository texture is changed.
- 2026-11-04 (livery struts mask): `tools/37_livery_masks.py` also derives `game/aircraft/c172/livery/fuselage_struts.png` (8-bit grey, the wing struts and the main gear legs on the unchanged `exterior_fuselage.png`, found from the UV layout of `exterior.glb`) and a corrected `fuselage_body.png` that no longer covers them. Derived from GPL-2.0-or-later art, same licence; no repository texture is changed, the game recolours a copy in memory.
- 2026-12-15 (rudder normals): `tools/blender/crease_normals_glb.py` recomputed the vertex normals of `rudder_1` in `exterior.glb` from its own faces with the source's 65° crease angle. The conversion had smoothed them across the rudder's sharp edges, and 0.48 m² of it was lit from the wrong side (a jagged black mark on the left of the tail). Positions, UVs, faces and every other part are unchanged; 15 vertices were split. Derived file, same licence.
