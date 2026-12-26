"""Self-check for tools/runway_picture.py on a small picture of its own; no data/ files.
Run: tools/.venv/bin/python tools/test_runway_picture.py"""
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import runway_picture as P  # noqa: E402


def test_the_window_is_a_square_round_every_end():
    w = P.window([(0, 0), (3000, 1000)], 900)
    assert w == (-900.0, -1900.0, 3900.0, 2900.0), w
    assert P.pixel((-900, 2900), w, 100) == (0.0, 0.0)
    assert P.pixel((3900, -1900), w, 100) == (100.0, 100.0)


def test_the_rings_stand_on_the_ends_also_past_the_edge_of_the_picture():
    from osgeo import gdal
    from PIL import Image
    gdal.UseExceptions()
    with tempfile.TemporaryDirectory() as d:
        src, out = Path(d) / "s.tif", Path(d) / "o" / "p.png"
        ds = gdal.GetDriverByName("GTiff").Create(str(src), 100, 100, 3, gdal.GDT_Byte)
        ds.SetGeoTransform((0, 20, 0, 2000, 0, -20))
        for b in range(3):
            ds.GetRasterBand(b + 1).WriteArray(np.full((100, 100), 90, "uint8"))
        ds = None
        win = (-500.0, -500.0, 2500.0, 2500.0)
        P.draw(src, win, [(200, 1800)], [(1800, 200)], out, 300)
        a = np.asarray(Image.open(out).convert("RGB")).astype(int)
    for (x, y), rgb in (((200, 1800), (255, 0, 0)), ((1800, 200), (0, 200, 255))):
        ys, xs = np.nonzero((a == rgb).all(axis=2))
        px, py = P.pixel((x, y), win, 300)
        assert len(xs) and abs(xs.mean() - px) < 1.5 and abs(ys.mean() - py) < 1.5, (x, y, len(xs))


if __name__ == "__main__":
    for k, f in list(globals().items()):
        if k.startswith("test_"):
            f()
            print("ok", k)
