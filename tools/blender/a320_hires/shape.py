"""Shape corrections to the drawings, on the coarse mesh (model frame: x aft, y right, z up, metres).

Sources: Airbus A320 Aircraft Characteristics (Jul 2026) figures 2-2, 2-11, 2-12 and EASA TCDS A.064 issue 63.
"""
import numpy as np

ENGINE_Y0, ENGINE_Y = 5.631, 5.755        # was; EASA: 11.51 m between the engine axes
DIHEDRAL = np.radians(5.1)
TAIL_HALF0, TAIL_HALF = 6.315, 6.225      # was; Airbus: tailplane span 12.45 m
TAIL_SWEEP = np.array([0.351, 1.0, 0.158])  # direction of the elevator hinge line
SHARK_Y0 = 16.2
# mid-surface of the sharklet in front view: as modelled, and with the tighter bend and steeper blade Airbus draws
SHARK_OLD = np.array([(16.2, .305), (16.5, .325), (16.8, .37), (17.0, .47), (17.2, .72), (17.4, 1.05), (17.54, 1.51), (17.69, 2.01), (17.84, 2.55)])
SHARK_NEW = np.array([(16.2, .305), (16.7, .335), (17.05, .39), (17.35, .53), (17.55, .745), (17.655, 1.02), (17.72, 1.48), (17.785, 1.98), (17.855, 2.53)])


def curve(pts, n=600):
    """Catmull-Rom through the points, resampled evenly: positions, unit tangents, arc length."""
    p = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    out = []
    for i in range(1, len(p) - 2):
        t = np.linspace(0, 1, 200, endpoint=False)[:, None]
        a, b, c, d = p[i - 1:i + 3]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    q = np.vstack(out + [pts[-1:]])
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    u = np.linspace(0, s[-1], n)
    q = np.stack([np.interp(u, s, q[:, k]) for k in (0, 1)], 1)
    t = np.gradient(q, axis=0)
    return q, t / np.linalg.norm(t, axis=1, keepdims=True), u


_OLD, _NEW = curve(SHARK_OLD), curve(SHARK_NEW)


def sharklet(P):
    """Re-bend the wing tips: arc-length map of the old mid-surface on the new one, thickness kept."""
    P = P.copy()
    i = np.flatnonzero(np.abs(P[:, 1]) > SHARK_Y0)
    if not len(i):
        return P
    sg = np.sign(P[i, 1])
    q = np.stack([np.abs(P[i, 1]), P[i, 2]], 1)
    c, t, u = _OLD
    k = np.argmin(((q[:, None] - c[None]) ** 2).sum(2), axis=1)
    d = q - c[k]
    along, off = (d * t[k]).sum(1), d[:, 0] * -t[k][:, 1] + d[:, 1] * t[k][:, 0]
    s = (u[k] + along) / u[-1]
    c2, t2, u2 = _NEW
    j = np.clip(s, 0, 1) * (len(c2) - 1)
    a = np.floor(j).astype(int).clip(0, len(c2) - 2)
    f = (j - a)[:, None]
    pos, tan = c2[a] * (1 - f) + c2[a + 1] * f, t2[a] * (1 - f) + t2[a + 1] * f
    pos = pos + tan * ((s - np.clip(s, 0, 1)) * u2[-1])[:, None]
    new = pos + np.stack([-tan[:, 1], tan[:, 0]], 1) * off[:, None]
    P[i, 1], P[i, 2] = new[:, 0] * sg, new[:, 1]
    return P


def tailplane(P):
    y = np.abs(P[:, 1])
    k = np.clip((y - 1.0) / (TAIL_HALF0 - 1.0), 0, None) * (TAIL_HALF - TAIL_HALF0)
    d = k[:, None] * TAIL_SWEEP
    d[:, 1] *= np.sign(P[:, 1])
    return P + d


def engine_shift(side):
    dy = ENGINE_Y - ENGINE_Y0
    return np.array([0, side * dy, dy * np.tan(DIHEDRAL)])


def components(F, n):
    lab = np.arange(n)
    while True:
        lo = lab[F].min(1)
        new = lab.copy()
        for k in range(3):
            np.minimum.at(new, F[:, k], lo)
        new = new[new]
        if (new == lab).all():
            return lab
        lab = new


def body_parts(m):
    """{label: (face mask, lo, hi)} of the loose parts of the body."""
    lab = components(m.F, len(m.P))[m.F[:, 0]]
    for l in np.unique(lab):
        f = lab == l
        p = m.P[m.F[f]].reshape(-1, 3)
        yield f, p.min(0), p.max(0)


def fix_body(m):
    """Engine groups to 5.755 m, crown domes and coarse blade antennas out. Returns the kept faces and blade boxes."""
    keep = np.ones(len(m.F), bool)
    blades = []
    moved = np.zeros(len(m.P), bool)
    for f, lo, hi in body_parts(m):
        yy = sorted((abs(lo[1]), abs(hi[1])))
        eng = lo[1] * hi[1] > 0 and yy[0] > 4.5 and yy[1] < 6.75 and hi[0] < -0.5 and hi[2] < -0.75
        flap = lo[0] > -2.75 and yy[1] < 5.1            # flap track fairing 1: already where Airbus draws it
        under = lo[2] > -0.95                             # fuel panels on the lower wing skin
        if eng and not flap and not under:
            p = np.unique(m.F[f])
            m.P[p] += engine_shift(np.sign(lo[1]))
            moved[p] = True
        size = hi - lo
        if lo[2] > 1.8 and size[0] > 1.5 and 0.7 < size[1] < 1.0:
            keep &= ~f
        if f.sum() == 20 and abs(size[0] - 0.4) < 0.03 and size[1] < 0.07 and 0.2 < size[2] < 0.42 and yy[1] < 0.1:
            blades.append((lo, hi, m.A[f][0, 0]))
            keep &= ~f
    m.F, m.A, m.M = m.F[keep], m.A[keep], m.M[keep]
    return blades


def cap(p, L):
    """Most a midpoint may leave its chord: free on the round fuselage, tight on wing and tail skins (their
    panels meet without shared points, so a bulge would open a slit)."""
    y = np.abs(p[:, 1])
    nac = (y > 4.4) & (y < 7.0) & (p[:, 0] < -0.5) & (p[:, 0] > -7.8) & (p[:, 2] < -0.9)
    wing = (y > 2.35) & ~nac
    fin = (p[:, 0] > 10) & (p[:, 2] > 1.75)
    tip = y > 16.1
    out = np.full(len(p), 0.045)
    out[wing | fin] = np.where(L < 0.15, 0.045, 0.003)[wing | fin]
    out[tip] = np.where(L < 0.45, 0.018, 0.002)[tip]
    return out


def cap_panel(p, L):
    return np.where(L < 0.15, 0.045, 0.003)
