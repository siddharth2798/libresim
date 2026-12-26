"""World Magnetic Model 2025 -> game/core/mag_grid.gd: variation and dip on a 2 degree grid over India, which core/mag_field.gd
interpolates. Run by hand (python3 tools/mag_grid.py) when the epoch or the grid changes; --check compares the calculation with
NOAA's published test values (WMM2025_TestValues.txt) and prints the worst difference.

Coefficients: tools/ref/WMM2025.COF (NOAA NCEI and the British Geological Survey, public domain, valid 2025.0 to 2030.0).
Method: the WMM technical report (spherical harmonics to degree 12 in geocentric coordinates, rotated to the WGS84 ellipsoid).
"""
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
COF, OUT = ROOT / "tools/ref/WMM2025.COF", ROOT / "game/core/mag_grid.gd"
EPOCH = 2026.97
LAT0, LAT1, LON0, LON1, STEP = 6, 38, 66, 98, 2
A, F, RE, N = 6378137.0, 1 / 298.257223563, 6371200.0, 12


def load():
    lines = COF.read_text().splitlines()
    out = {}
    for ln in lines[1:]:
        p = ln.split()
        if len(p) == 6:
            out[int(p[0]), int(p[1])] = tuple(map(float, p[2:]))
    return float(lines[0].split()[0]), out


def field(lat, lon, alt_m, year, model=None):
    """(declination, inclination) in degrees; lat, lon geodetic degrees, altitude above the ellipsoid."""
    base, cof = model or load()
    phi, lam, dt = math.radians(lat), math.radians(lon), year - base
    e2 = F * (2 - F)
    rc = A / math.sqrt(1 - e2 * math.sin(phi) ** 2)
    p, z = (rc + alt_m) * math.cos(phi), (rc * (1 - e2) + alt_m) * math.sin(phi)
    r = math.hypot(p, z)
    gc = math.asin(z / r)
    ct, st = math.sin(gc), math.cos(gc)  # colatitude
    P, D = {(0, 0): 1.0}, {(0, 0): 0.0}  # Schmidt semi-normalised functions and d/dtheta
    for n in range(1, N + 1):
        for m in range(n + 1):
            if n == m:
                k = 1.0 if n == 1 else math.sqrt((2 * n - 1) / (2 * n))
                P[n, m], D[n, m] = k * st * P[n - 1, m - 1], k * (st * D[n - 1, m - 1] + ct * P[n - 1, m - 1])
            else:
                q = math.sqrt(n * n - m * m)
                b = math.sqrt((n - 1) ** 2 - m * m) if n - 1 > m else 0.0
                P[n, m] = ((2 * n - 1) * ct * P[n - 1, m] - b * P.get((n - 2, m), 0.0)) / q
                D[n, m] = ((2 * n - 1) * (ct * D[n - 1, m] - st * P[n - 1, m]) - b * D.get((n - 2, m), 0.0)) / q
    x = y = zz = 0.0
    for (n, m), (g, h, gd, hd) in cof.items():
        g, h, k = g + gd * dt, h + hd * dt, (RE / r) ** (n + 2)
        c, s = math.cos(m * lam), math.sin(m * lam)
        x += k * (g * c + h * s) * D[n, m]
        y += k * m * (g * s - h * c) * P[n, m] / st
        zz -= k * (n + 1) * (g * c + h * s) * P[n, m]
    psi = gc - phi
    xe, ze = x * math.cos(psi) - zz * math.sin(psi), x * math.sin(psi) + zz * math.cos(psi)
    return math.degrees(math.atan2(y, xe)), math.degrees(math.atan2(ze, math.hypot(xe, y)))


def check(path):
    model, worst, n = load(), 0.0, 0
    for ln in Path(path).read_text().splitlines():
        p = ln.split()
        if ln.startswith("#") or len(p) < 6:
            continue
        year, km, lat, lon, d, i = map(float, p[:6])
        got = field(lat, lon, km * 1000, year, model)
        worst, n = max(worst, abs((got[0] - d + 180) % 360 - 180), abs(got[1] - i)), n + 1
    print(f"{n} published values, worst difference {worst:.4f} deg")
    return worst < 0.011


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--check":
        return 0 if check(sys.argv[2]) else 1
    model = load()
    rows = {0: [], 1: []}
    for lat in range(LAT0, LAT1 + 1, STEP):
        vals = [field(lat, lon, 0.0, EPOCH, model) for lon in range(LON0, LON1 + 1, STEP)]
        for k in rows:
            rows[k].append("\t" + ", ".join(f"{v[k]:.2f}" for v in vals) + ",")
    n = (LON1 - LON0) // STEP + 1
    OUT.write_text(f'''class_name MagGrid
## Variation (east +) and dip in degrees over India at {EPOCH}, World Magnetic Model 2025. Written by tools/mag_grid.py: do not
## edit. Rows run from {LAT0} N to {LAT1} N, each from {LON0} E to {LON1} E, every {STEP} degrees. Read through core/mag_field.gd.

const LAT0 := {LAT0:.1f}
const LON0 := {LON0:.1f}
const STEP := {STEP:.1f}
const COLS := {n}
const ROWS := {(LAT1 - LAT0) // STEP + 1}
const VARIATION: Array[float] = [
{chr(10).join(rows[0])}
]
const DIP: Array[float] = [
{chr(10).join(rows[1])}
]
''')
    print(f"wrote {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
