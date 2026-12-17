"""Cessna 208B Grand Caravan EX cockpit and cabin (original, scripted): game/aircraft/c208/models/interior.glb and
models/interior_pivots.json.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/c208_interior.py

Parts: c208_panel.py (panel, screens, standby, audio strip, annunciators, clock, labels) with c208_glare.py
(wraparound glareshield, centre post, compass) and c208_sidewall.py (pilot's side-wall breakers), c208_bezel.py (G1000
bezels and their NAV / COM / BARO / CRS / RANGE knobs), c208_controls.py (pedestal, levers, trim, fuel console),
c208_overhead.py (overhead switch console, PANEL dimmer, OAT and cabin gauges), c208_yoke.py (yokes, pedals and toe
brakes), c208_afcs.py (GFC 700 mode controller, its knobs, AP DISC and GA buttons), c208_cabin.py (inner skin, floor,
door linings, visors) and c208_seats.py; labels and rounded boxes: c208_text.py; baked AO, grime and wear atlas:
c208_interior_ao.py with c208_interior_masks.py; tiling surface-detail maps (models/detail_*.png): c208_detail_maps.py. Same
frame as the exterior (c208_shape.py). Prints the triangle count and the aircraft.json cockpit.screens / spots and the
starter hotspots.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy  # noqa: E402

import c208_afcs  # noqa: E402
import c208_bezel  # noqa: E402
import c208_cabin  # noqa: E402
import c208_controls  # noqa: E402
import c208_detail_maps  # noqa: E402
import c208_interior_ao  # noqa: E402
import c208_lib as L  # noqa: E402
import c208_overhead  # noqa: E402
import c208_panel  # noqa: E402
import c208_shape as S  # noqa: E402
import c208_yoke  # noqa: E402


def materials():
    """Double-sided, as in the C172 and A320 cockpits: CockpitSurface turns only double-sided lit materials into the
    camera-relative cockpit shader (single-sided ones stayed StandardMaterial3D, drawn from ~11 km render-space numbers).
    Colours: light grey panel and pedestal sides, black vinyl glareshield, dark overhead console, cream headliner,
    walls and trim, black leather seats with charcoal stitched inserts."""
    def m(*a, **k):
        return L.material(*a, double=True, **k)
    return {
        "panel": m("c208_ck_panel", (0.34, 0.34, 0.33), rough=0.75),          # matte light grey panel paint
        "panel_edge": m("c208_ck_panel_edge", (0.25, 0.25, 0.25), rough=0.75),
        "glare": m("c208_ck_glareshield", (0.03, 0.03, 0.032), rough=0.78),   # black anti-glare vinyl (a dull sheen)
        "bezel": m("c208_ck_bezel", (0.028, 0.029, 0.031), rough=0.4),
        "key": m("c208_ck_keys", (0.11, 0.113, 0.118), rough=0.45),
        "label": m("c208_ck_label", (0.82, 0.82, 0.8), rough=0.6),
        "screen": m("c208_ck_screen", (0.01, 0.012, 0.015), rough=0.15),
        "pedestal": m("c208_ck_pedestal", (0.33, 0.34, 0.35), rough=0.6),       # light grey sides (dark top plate)
        "black": m("c208_ck_black", (0.02, 0.02, 0.02), rough=0.6),
        "metal": m("c208_ck_metal", (0.52, 0.53, 0.55), rough=0.38, metal=0.9),    # satin, not mirror chrome
        "lever": m("c208_ck_lever", (0.035, 0.035, 0.037), rough=0.35),
        "knob_blue": m("c208_ck_knob_blue", (0.06, 0.16, 0.48), rough=0.35),
        "knob_red": m("c208_ck_knob_red", (0.55, 0.05, 0.04), rough=0.35),
        "knob_white": m("c208_ck_knob_white", (0.85, 0.85, 0.83), rough=0.35),
        "yoke": m("c208_ck_yoke", (0.025, 0.025, 0.027), rough=0.45),        # black yokes and shafts
        "pedal": m("c208_ck_pedal", (0.3, 0.3, 0.31), rough=0.4, metal=0.7),
        "wall": m("c208_ck_wall", (0.72, 0.63, 0.43), rough=0.9),              # cream headliner, pillars and side walls
        "trim": m("c208_ck_trim", (0.62, 0.55, 0.39), rough=0.8),           # beige window frames, door linings, visors
        "carpet": m("c208_ck_carpet", (0.075, 0.072, 0.07), rough=0.98),
        "seat": m("c208_ck_seat", (0.03, 0.03, 0.033), rough=0.5),            # black leather (seats, armrests, kick panels)
        "seat_insert": m("c208_ck_seat_insert", (0.07, 0.07, 0.075), rough=0.8),  # charcoal stitched inserts
    }


def main():
    L.reset()
    mats = materials()
    obs = c208_panel.panel(mats) + c208_cabin.build(mats)
    ctl, piv = c208_controls.build(mats)
    obs += ctl + c208_overhead.build(mats) + c208_yoke.build(mats) + c208_bezel.build(mats) + c208_afcs.build(mats)
    piv = dict(c208_controls.PIVOTS)  # with the switches, yokes, pedals, bezel knobs, AFCS keys and the yoke / lever buttons
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("TRIS TOTAL", L.triangles(meshes), "objects", len(meshes))
    screens = {k: c208_panel.screen_spec(k) for k in c208_panel.SCREENS}
    print("SCREENS", json.dumps(screens))
    sby = {k: [round(float(v), 4) for v in c208_panel.face(y, z, 0.0115)] for k, (y, z) in c208_panel.SBY.items()}
    print("SBY", json.dumps(sby))
    print("RADIO_SPOT", json.dumps([round(float(v), 4) for v in c208_panel.face(*c208_panel.AUDIO, 0.021)]))
    print("STARTER_HOTSPOTS", json.dumps(c208_overhead.hotspots()))
    print("EYE", S.EYE)
    out = {"_note": "generated by tools/blender/c208_interior.py; frame = model frame (x aft from the POH datum, y right, z up "
                    "from the ground, m). A pivot turns (or slides) about its own +X = axis.", "pivots": piv}
    (L.MODELS / "interior_pivots.json").write_text(json.dumps(out, indent=1) + "\n")
    if "--no-ao" not in sys.argv:
        c208_interior_ao.run()
    c208_detail_maps.write(L.MODELS)
    L.export_glb(L.MODELS / "interior.glb")
    print("EXPORTED", L.MODELS / "interior.glb")


main()
