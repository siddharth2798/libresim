"""A wind direction indicator for every airport whose OSM data maps none (A14 5.1.1.1: at least one per aerodrome;
VOSH, VAAV, VA1M): beside its longest runway, near one end, on the side farther from its taxiways.

The runway comes from the airport's taxi graph (edges of kind "runway", tools/13_airport_ops.py); the windsock stands
IN_M past that end along the runway and OFF_M off its centreline (OFF_SHORT_M on runways under 1200 m), inside the
strip where A14 allows frangible aids; entries get src "fill"."""
import math

IN_M = 300.0
OFF_M = 120.0
OFF_SHORT_M = 50.0


def _longest_runway(A):
    """(a, b) end points [x, y] of the longest runway way in A's taxi graph, else None."""
    nodes = A["taxi"]["nodes"]
    by_ref = {}
    for na, nb, ref, _w, kind in A["taxi"]["edges"]:
        if kind == "runway" and na in nodes and nb in nodes:
            by_ref.setdefault(ref, set()).update((na, nb))
    best, best_len = None, 0.0
    for ids in by_ref.values():
        pts = sorted(nodes[i] for i in ids)
        for p in pts:
            for q in pts:
                d = math.hypot(q[0] - p[0], q[1] - p[1])
                if d > best_len:
                    best, best_len = (p, q), d
    return best


def site(A):
    """The fallback windsock {x, y, src} of airport A, or None without a runway."""
    ends = _longest_runway(A)
    if ends is None:
        return None
    (ax, ay), (bx, by) = ends
    L = math.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / L, (by - ay) / L
    off = OFF_M if L >= 1200.0 else OFF_SHORT_M
    along = min(IN_M, L * 0.25)
    runway_ids = {i for e in A["taxi"]["edges"] if e[4] == "runway" for i in e[:2]}
    taxi = [p for i, p in A["taxi"]["nodes"].items() if i not in runway_ids]
    best = None
    for sg in (1.0, -1.0):
        x, y = ax + ux * along - uy * off * sg, ay + uy * along + ux * off * sg
        clear = min((math.hypot(p[0] - x, p[1] - y) for p in taxi), default=1e9)
        if best is None or clear > best[0]:
            best = (clear, x, y)
    return {"x": round(best[1], 1), "y": round(best[2], 1), "src": "fill"}


def add_missing(out):
    """Give each airport of out (13's per-airport dict) without a windsock the fallback one; returns their ids."""
    added = []
    for apt, A in out.items():
        if A["windsocks"]:
            continue
        s = site(A)
        if s:
            A["windsocks"].append(s)
            added.append(apt)
    return added
