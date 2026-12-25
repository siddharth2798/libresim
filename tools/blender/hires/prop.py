"""Propeller blades and spinner from published numbers: diameter, geometric pitch, blade count (hires/solids.py)."""
import numpy as np

import solids


def blade(centre, radius, pitch, hub, chord, thick, phi, tip=0.06, n=40, k=14, beta=None):
    """One blade standing at angle phi (0 = up, + turns toward +y) about the +x axis through centre, turning clockwise
    seen from behind. chord, thick = [(r/R, m or ratio)] tables; twist follows the geometric pitch (m per turn)."""
    s = 1 - (1 - np.linspace(0, 1, n)) ** 1.6
    r = hub + (radius - hub) * s
    f = r / radius
    c = np.interp(f, *np.transpose(chord))
    e = np.clip((radius - r) / tip, 0, 1)            # rounded tip
    c = c * np.sqrt(np.clip(1 - (1 - e) ** 2.6, 0.02, 1))
    tc = np.interp(f, *np.transpose(thick))
    b = np.arctan2(pitch, 2 * np.pi * r) if beta is None else np.radians(np.interp(f, *np.transpose(beta)))
    out = []
    for ri, ci, ti, bi in zip(r, c, tc, b):
        q = solids.foil(k, ti, 0.9)
        x, z = (0.38 - q[:, 0]) * ci, q[:, 1] * ci   # x along the chord toward the leading edge, z out of the front face
        z = np.where(z > 0, z * 1.35, z * 0.55)      # curved front, nearly flat back
        ty, tx = x * np.cos(bi) - z * np.sin(bi), -x * np.sin(bi) - z * np.cos(bi)
        out.append(np.stack([tx, ty, np.full(len(q), ri)], 1))
    R = np.array(out)
    cp, sp = np.cos(phi), np.sin(phi)
    W = np.stack([R[..., 0], R[..., 1] * cp + R[..., 2] * sp, -R[..., 1] * sp + R[..., 2] * cp], -1) + np.asarray(centre)
    return solids.outward(solids.rings(W))


def spinner(tip, base_x, r, n=64, m=26, power=0.62, back=0.012):
    """Ogive spinner from its tip (x, y, z) back to base_x, radius r, with a flat back plate."""
    x = np.linspace(0, 1, m) ** 1.7
    L = base_x - tip[0]
    prof = [(L * t, r * (1 - (1 - t) ** 2) ** power) for t in x]
    prof += [(L + back, r), (L + back, r * 0.2)]
    return solids.lathe(tip, (1, 0, 0), prof, n)
