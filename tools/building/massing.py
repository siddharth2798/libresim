"""Building massing for 10_buildings.py (docs/BUILDINGS-PLAN.md B3): podium + tower setbacks, a top step on tall
towers, courtyards (inner rings) and building:part volumes, built with building_geom.add_building.

build(acc, ring, ...) returns (rise, col) where col lists (ring, z_bottom, z_top) collision volumes, so .col
footprints follow the silhouette (podium and tower separately). A setback is only made when the inset ring is valid
(building_geom.inset_ring keeps the vertex order); otherwise the building stays one prism (never an error).
Podium + tower: towers, and apartment / commercial blocks of 1,200 m2+ and 24 m+: a 2-4 floor podium over the
footprint, the tower on a ring inset by 12 % of the footprint's size (3-8 m). Towers of 45 m+ get a top step of
2-3 floors on a further 1.5-2.5 m inset. Heights never exceed the building's height. Concave L / U / T blocks
without a setback are split into wings of different heights (building/wings.py).
"""
import math

import numpy as np

from building import geom as bg
from building import wings as bw

FLOOR = 3.0
PODIUM_CLASSES = ("apartment", "commercial")
PODIUM_MIN_AREA, PODIUM_MIN_H = 1200.0, 24.0
STEP_MIN_H = 45.0


def setback_plan(cls_name, ring, area, h, rnd):
    """[(ring, z_from, z_to)] sections bottom to top (z relative to the base), or None for a plain prism."""
    if not (cls_name == "tower" or (cls_name in PODIUM_CLASSES and area >= PODIUM_MIN_AREA and h >= PODIUM_MIN_H)):
        return None
    podium = (2 + int(rnd(40) * 3)) * FLOOR + 1.0
    if h < podium + 3 * FLOOR:
        return None
    d = min(max(math.sqrt(area) * 0.12, 3.0), 8.0)
    tower = bg.inset_ring(ring, d)
    if tower is None or abs(_area(tower)) < 0.3 * area:
        return None
    plan = [(ring, 0.0, podium), (tower, podium, h)]
    if h >= STEP_MIN_H:
        top = bg.inset_ring(tower, 1.5 + rnd(41))
        step = (2 + int(rnd(42) * 2)) * FLOOR
        if top is not None and abs(_area(top)) >= 0.5 * abs(_area(tower)) and h - step > podium + 3 * FLOOR:
            plan = [(ring, 0.0, podium), (tower, podium, h - step), (top, h - step, h)]
    return plan


def _area(p):
    return 0.5 * float(np.dot(p[:, 0], np.roll(p[:, 1], -1)) - np.dot(p[:, 1], np.roll(p[:, 0], -1)))


def build(acc, ring, x0, y0, base, h, rgb, pid, rnd, roof, area, term, cls, cls_name, holes=(), roof_rgb=None,
          wall_rgb=None):
    """One building with its massing; returns (rise above base + h, [(ring, z_bottom, z_top)] collision volumes).
    The last volume is the one rooftop clutter belongs on (the tower top, or the full-height wing)."""
    simple = term is not None or holes or roof is not None
    plan = None if simple else setback_plan(cls_name, ring, area, h, rnd)
    tagged = {"roof_rgb": roof_rgb, "wall_rgb": wall_rgb}
    if plan is None:
        wings = None if simple else bw.wings_plan(cls_name, ring, area, h, rnd)
        if wings:  # L / U / T block: one volume per wing, the smaller wings lower (B3)
            for i, (r, hw) in enumerate(wings):
                bg.add_building(acc, r, x0, y0, base, hw, rgb, pid, rnd, None, abs(_area(r)), None, cls,
                                clutter=i == len(wings) - 1, **tagged)
            return 0.0, [(r, base, base + hw) for r, hw in wings]
        rise = bg.add_building(acc, ring, x0, y0, base, h, rgb, pid, rnd, roof, area, term, cls, holes=holes,
                               **tagged)
        return rise, [(ring, base, base + h + rise)]
    col = []
    for i, (r, z_a, z_b) in enumerate(plan):
        last = i == len(plan) - 1
        bg.add_building(acc, r, x0, y0, base + z_a, z_b - z_a, rgb, pid, rnd, None, abs(_area(r)), None, cls,
                        z0=base, clutter=last, **tagged)
        col.append((r, base, base + z_b))
    return 0.0, col
