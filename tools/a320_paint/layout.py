"""What is painted on the A320 fuselage atlas, as curves (4096 px atlas pixels; read off the old sheet by measurement).
Left side y 250..690, right side the same art turned over: y -> MIRROR - y. Text, static ports and door signs are not
here: they are decals on the model (tools/blender/a320_hires/decals.py)."""
import numpy as np
import vec
from sheet import MIRROR, WING_STEP  # noqa: F401

BELLY = 1772.0         # belly sheet: top half <-> bottom half (its centre line is y 886)
GREY = (178, 179, 179)
SEAM = (150, 152, 154)
SLATE = (66, 82, 104)
BAND = (150, 151, 153)
GAP = (84, 86, 89)
RED = (226, 26, 22)
BLACK = (22, 22, 22)

CHEAT_L = [(128, 548), (3401.5, 548), (3301, 566), (128, 566)]
CHEAT_R = [(128, 1222), (3399, 1222), (3478, 1240), (128, 1240)]
# wing-body fairing: the edge from its nose over the top to the tail point; the same edge under the belly
FAIR_TOP = [(1183, 643), (1173, 632), (1165, 619), (1158, 594), (1157.5, 577), (1161, 562), (1171, 547), (1184, 534), (1211, 519),
            (1251, 509.5), (1291, 504), (1331, 500.5), (1371, 497.5), (1411, 494.8), (1451, 492.7), (1491, 492.4), (1531, 493.4), (1571, 494.6),
            (1611, 496), (1651, 498.3), (1691, 501.6), (1731, 505.4), (1771, 509.3), (1811, 512.9), (1851, 516.2), (1891, 519.6), (1931, 523),
            (1971, 526.6), (2011, 530), (2051, 533.7), (2091, 537.6), (2131, 542.6), (2171, 549.8), (2211, 560.3), (2240, 569.5), (2280, 584), (2310, 597),
            (2340, 611), (2360, 625), (2374, 638), (2386, 650.5)]
FAIR_BELLY_FWD = [(1172, 741), (1180, 750), (1196, 767), (1212, 782.5), (1228, 796), (1244, 807.5), (1256, 816)]
FAIR_BELLY_NOSE = [(1256, 816), (1278, 834), (1294, 852), (1302, 869), (1304, 886), (1302, 903), (1294, 920), (1278, 938), (1256, 956)]
FAIR_BELLY_AFT = [(2385.5, 757), (2385, 770), (2376, 781), (2364, 791), (2352, 802.5), (2340, 809), (2328, 815.5), (2316, 822),
                  (2304, 828), (2292, 835.5), (2280, 843.5), (2268, 852), (2256, 863), (2247, 876), (2245, 886)]
ROOT = [(1415, 578), (1424, 587), (1440, 598), (1464, 606.5), (1488, 611.3), (1512, 614.6), (1536, 617.6), (1560, 620.4), (1584, 622.6), (1608, 624.6),
        (1632, 626.3), (1656, 627.4), (1680, 627.7), (1704, 627.2), (1728, 625.7), (1752, 623.6), (1776, 621.3), (1800, 618.7), (1824, 616.2),
        (1848, 613.7), (1872, 611.8), (1903, 610.6)]  # the old sheet ends the line in a 7 px blot
OLD_DOORS = [(507.5, 275.5, 617, 505, 15), (3163, 265.5, 3264, 494.5, 15)]  # what the old sheet drew: bigger than the door, erased
DOORS = [(513, 305, 610, 504, 13), (3164, 295.5, 3261, 495.5, 13)]           # the real openings, cut into the model (blender/a320_hires/doors.py)
RIGHT_DX = 2.0                                                               # the right doors sit 2 cm further aft
DOOR_PORT = [(579, 390, 7), (3239, 368, 7)]                                   # round viewing window
EXITS = [(1546, 351.5, 1601, 458.5, 12), (1637.5, 351.5, 1692.5, 458.5, 12)]
SILLS = [(494, 498, 628, 532), (3150, 488, 3276, 520)]                       # old shading under the doors, removed
SEAMS = [(1343, 500, 1272), (1458.5, 493, 1280), (1790, 511, 1261), (2150, 546, 1226)]  # vertical joints x, y0, y1
HATCHES = [(3103.5, 810.5, 3151.5, 838.5, 7), (3093.5, 934.5, 3162.5, 962.5, 7)]
WING_LINES = [[(1774, 4048), (690.5, 1948), (635, 1948), (1284.5, 3690), (1333, 3844), (1360, 3930)]]  # walkway, left wing sheet
_A = np.linspace(0, np.pi / 2, 24)
EVAC = [(1093.5, 4079), (1088.3, 3930.4)] + [(1604 + 72.5 * np.sin(t), 4002.9 - 72.5 * np.cos(t)) for t in _A] + [(1676.5, 4056)]
EVAC_ARROWS = [(1178, 0), (1304, 0), (1416, 1), (1536, 1)]                    # tip x, curved


def mirror(p, s=MIRROR):
    q = np.array(p, float)
    q[:, 1] = s - q[:, 1]
    return q


def both(p):
    return [np.asarray(p, float), mirror(p)]


def door(d, grow=0.0):
    """Both sides of a cabin door."""
    x0, y0, x1, y1, r = d
    return [rr(d, grow), mirror(rr((x0 + RIGHT_DX, y0, x1 + RIGHT_DX, y1, r), grow))]


def rr(d, grow=0.0):
    x0, y0, x1, y1, r = d
    return vec.rrect(x0 - grow, y0 - grow, x1 + grow, y1 + grow, max(r + grow, 1))
