"""Cut the cabin window openings out of the fuselage skin, so that no detail level of the skin can cover a pane."""
import numpy as np

import parts
from patch import Patch


def cut(m, N):
    """m: the smoothed skin, N: its corner normals. Returns both with the openings; normals are carried through the cut."""
    c = m.P[m.F]
    lo, hi = c.min(1), c.max(1)
    w, h, z = parts.WIN_W / 2, parts.WIN_H / 2, parts.WIN_Z
    near = np.zeros(len(m.F), bool)
    for x in parts.WIN_X:
        near |= (hi[:, 0] > x - w) & (lo[:, 0] < x + w)
    near &= (hi[:, 2] > z - h) & (lo[:, 2] < z + h) & (np.abs(c[:, :, 1]).min(1) > 1.6) & (np.abs(c[:, :, 1]).max(1) < 2.2)
    p = Patch(m, N, near)

    def over(x, s):
        out = set()
        for f in p.bm.faces:
            X, Z = [v.co.x for v in f.verts], [v.co.z for v in f.verts]
            if max(X) > x - w and min(X) < x + w and max(Z) > z - h and min(Z) < z + h and f.verts[0].co.y * s > 1.6:
                out.add(f)
        return out

    def inside(f, x, lim=1.61, e=1e-4):
        q = f.calc_center_median()
        u, v = abs(q.x - x) / w, abs(q.z - z) / h
        return u < 1 + e and v < 1 + e and u + v < lim
    for s in (-1, 1):
        for x in parts.WIN_X:
            g = over(x, s)
            for co, no in (((x - w, 0, z), (1, 0, 0)), ((x + w, 0, z), (1, 0, 0)), ((x, 0, z - h), (0, 0, 1)), ((x, 0, z + h), (0, 0, 1))):
                g = p.split(g, co, no)
            g = {f for f in g if inside(f, x, 9)}
            for a in (-1, 1):
                for b in (-1, 1):                           # u + v = 1.61 touches the pane's outline at its corners
                    k = np.array([a / w, 0, b / h])
                    g = p.split(g, (x + a * w * .805, 0, z + b * h * .805), k / np.linalg.norm(k))
            p.delete([f for f in g if inside(f, x)])
    return p.finish("OPENINGS")
