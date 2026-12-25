"""The A320's decal sheet: tools/.venv/bin/python -I tools/a320_decals.py  -> models/exterior_decals.png

R = ink (red or dark, the colour is on the mesh and swaps to stay readable: common/decals.gdshader), G = bare metal plate,
B = holes. Drawn four times larger and reduced. Lettering: Fira Sans (OFL, game/ui/fonts). Signs and places: a320_paint/signs.py."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "a320_paint"))
import signs  # noqa: E402

OUT = HERE.parent / "game/aircraft/a320/models/exterior_decals.png"
FONT = str(HERE.parent / "game/ui/fonts/FiraSansCondensed-SemiBold.ttf")
SS = 4


class Cell:
    """One sign, in metres from its top left corner."""

    def __init__(self, w, h, k):
        self.k = k * SS
        self.w, self.h = w, h
        self.im = [Image.new("L", (round(w * k) * SS, round(h * k) * SS), 0) for _ in range(3)]
        self.d = [ImageDraw.Draw(i) for i in self.im]

    def px(self, *v):
        return [x * self.k for x in v]

    def text(self, s, y, size, x=None, ch=0, v=255):
        f = ImageFont.truetype(FONT, round(size * self.k / .69))  # size = height of a capital
        x = self.w / 2 if x is None else x
        if f.getlength(s) > self.w * .98 * self.k:
            f = ImageFont.truetype(FONT, int(f.size * self.w * .98 * self.k / f.getlength(s)))
        self.d[ch].text(self.px(x, y), s, font=f, fill=v, anchor="mm")

    def box(self, x0, y0, x1, y1, r, w, ch=0):
        self.d[ch].rounded_rectangle(self.px(x0, y0, x1, y1), r * self.k, outline=255, width=round(w * self.k))

    def disc(self, x, y, r, ch=1, v=255):
        self.d[ch].ellipse(self.px(x - r, y - r, x + r, y + r), fill=v)

    def ring(self, x, y, r, w, ch=0):
        self.d[ch].ellipse(self.px(x - r, y - r, x + r, y + r), outline=255, width=round(w * self.k))

    def port(self, x, y, r, n):
        self.disc(x, y, r)
        for i in range(n):
            a = 2 * np.pi * i / n
            self.disc(x + r * .5 * np.cos(a), y + r * .5 * np.sin(a), .0042, 2)
        self.disc(x, y, .0042, 2)
        for i in range(4):
            a = np.pi * (.25 + .5 * i)
            self.disc(x + r * .84 * np.cos(a), y + r * .84 * np.sin(a), .0032, 2)


def static_square(c):
    c.text("STATIC PORTS  -  KEEP CLEAN", .016, .016)
    c.text("DO NOT PLUG OR DEFORM HOLES", .045, .016)
    c.text("AREA INSIDE FRAME MUST BE SMOOTH", .073, .013)
    c.box(.01, .11, .35, .45, .03, .010)
    c.ring(.18, .28, .105, .010)
    c.port(.18, .28, .085, 8)


def static_ring(c):
    c.ring(.125, .125, .118, .010)
    c.port(.125, .125, .075, 6)


def wing_light(c):
    """The housing of the wing inspection light; the lamp is aircraft.json lights.lamps "wing"."""
    c.disc(.08, .08, .078)
    c.disc(.08, .08, .058, 2)
    for i in range(6):
        c.disc(.08 + .068 * np.cos(np.pi * i / 3), .08 + .068 * np.sin(np.pi * i / 3), .004, 2)


def vent_box(c):
    c.box(.01, .01, .45, .33, .03, .010)
    c.d[1].rounded_rectangle(c.px(.07, .11, .39, .23), .06 * c.k, fill=255)
    c.box(.07, .11, .39, .23, .06, .009)
    for i in range(3):
        c.disc(.15 + .08 * i, .17, .013, 2)
    c.text("DO NOT COVER OR PAINT", .357, .018)


def door_exit(c):
    c.text("EXIT", .0375, .062)


def door_handle(c):
    c.d[0].arc(c.px(-.06, .05, .20, .31), 285, 15, fill=255, width=round(.013 * c.k))
    c.d[0].polygon(c.px(.176, .215, .218, .200, .199, .252), fill=255)
    c.text("TO OPEN", .022, .024, .085)
    c.text("PUSH FLAP IN", .150, .012, .075)
    c.text("LIFT HANDLE", .172, .012, .075)
    c.text("FULLY UP", .194, .012, .075)
    c.d[0].line(c.px(.03, .262, .20, .262), fill=255, width=round(.005 * c.k))
    c.text("PULL DOOR OUT AND FORWARD", .282, .012)


def door_window(c):
    c.d[0].polygon(c.px(.135, .002, .120, .022, .150, .022), fill=255)
    c.text("LOOK FOR RED LIGHT", .040, .015)
    c.text("IF IT FLASHES THE CABIN IS UNDER", .064, .011)
    c.text("PRESSURE: DO NOT OPEN", .084, .011)


def exit_push(c):
    c.d[0].rounded_rectangle(c.px(.004, .004, .176, .081), .008 * c.k, fill=255)
    c.text("PUSH", .043, .046, v=0)


def exit_text(c):
    c.text("EMERGENCY EXIT", .014, .019)
    c.text("PUSH PLATE IN, THEN PUSH HATCH", .038, .011)


def exit_lower(c):
    c.text("NO STEP HERE", .022, .020)


def walk(c):
    c.text("DO NOT WALK OUTSIDE THIS LINE", .0375, .055)


def fuel(c):
    c.text("REFUEL / DEFUEL", .035, .046)
    c.text("JET FUEL ONLY", .095, .034)
    c.text("MAX PRESSURE  50 PSI", .152, .030)
    c.text("MAX SUCTION  -11 PSI", .202, .030)
    c.d[0].line(c.px(.04, .236, .58, .236), fill=255, width=round(.005 * c.k))
    c.text("BOND AIRCRAFT AND HOSE FIRST", .270, .022)


def intake(c):
    p = [(.28, .015), (.425, .265), (.135, .265)]
    c.d[0].polygon([v for q in p for v in c.px(*q)], fill=255)
    c.d[0].polygon([v for q in [(.28, .062), (.385, .243), (.175, .243)] for v in c.px(*q)], fill=0)
    c.text("!", .175, .105)
    c.text("DANGER", .315, .052)
    c.text("ENGINE INTAKE", .382, .036)
    c.text("STAND CLEAR WHILE RUNNING", .432, .022)
    c.text("SEE GROUND MANUAL FOR DISTANCES", .468, .016)


def exhaust(c):
    c.box(.006, .006, .614, .194, .02, .008)
    c.text("DANGER  -  HOT EXHAUST", .062, .038)
    c.text("NO ENTRY BEHIND THIS LINE", .114, .030)
    c.text("WHILE ENGINE RUNS", .156, .024)


def power(c):
    c.text("EXTERNAL POWER", .035, .036)
    c.text("115 V  400 HZ  AC", .078, .020)


def drain(c):
    c.text("WATER DRAIN", .035, .028)


def main():
    a = np.zeros((signs.ATLAS[1], signs.ATLAS[0], 3), np.uint8)
    for name, (x, y, w, h) in signs.cells().items():
        sw, sh, k, _ = signs.SIGNS[name]
        c = Cell(sw, sh, k * signs.FINER)
        globals()[name](c)
        for i, im in enumerate(c.im):
            a[y:y + h, x:x + w, i] = np.asarray(im.resize((w, h), Image.BOX))
    Image.fromarray(a, "RGB").save(OUT, optimize=True)
    print("decal sheet", OUT.stat().st_size // 1024, "KB,", len(signs.placed()) + len(signs.placed_3d()), "signs")


if __name__ == "__main__":
    main()
