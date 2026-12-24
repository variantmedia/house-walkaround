"""The game room bar. Run on its own, this draws the label sheet: bottle labels, tap badges, a coaster and
the chalkboard. Every name on it is made up."""
import os, sys, math
import numpy as np
S = 2048; OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../textures/bar/'
# name, what it is, small print, paper, ink, second colour, lettering, ornament
LABELS = [('Moonlit Ridge', 'Pinot Noir', 'Hillside vineyard', (240, 232, 214), (54, 26, 34), (120, 34, 46), 'playfair', 0), ('Stepping Stone', 'Garden White', 'Crisp and dry', (244, 241, 230), (44, 62, 48), (150, 160, 96), 'yeseva', 6), ('Lantern Row', 'Red Table Wine', 'For long suppers', (52, 26, 30), (232, 196, 128), (232, 196, 128), 'cinzel', 2),
    ('Crooked Chimney', 'Bourbon', 'Aged by the hearth', (228, 208, 170), (48, 28, 18), (150, 74, 34), 'slab', 3), ('Slate & Shingle', 'Single Malt', 'Twelve winters old', (34, 40, 48), (222, 206, 170), (170, 138, 84), 'cinzel', 5), ('Owl at Midnight', 'Rye Whiskey', 'Small batch', (226, 214, 188), (30, 34, 50), (166, 120, 50), 'abril', 4), ('Ember and Bramble', 'Blackberry Whisky', 'Sweet smoke', (90, 26, 34), (240, 214, 166), (240, 214, 166), 'playfair', 7),
    ('Fernwater Hollow', 'Dry Gin', 'Eleven botanicals', (222, 234, 224), (24, 66, 54), (60, 120, 92), 'josefin', 1), ('Juniper Garden Gate', 'Orange Gin', 'Bright and bitter', (246, 226, 190), (190, 84, 30), (40, 84, 74), 'yeseva', 6), ('Harbor Lamplighter', 'Dark Rum', 'Molasses and spice', (30, 24, 24), (230, 178, 90), (186, 60, 40), 'slab', 2), ('Paper Kite Bay', 'White Rum', 'Island cane', (236, 244, 244), (28, 92, 112), (232, 130, 90), 'josefin', 5),
    ('Three Lantern Agave', 'Reposado', 'Rested in oak', (240, 224, 180), (110, 56, 26), (56, 110, 92), 'abril', 2), ('Snowmelt Creek', 'Vodka', 'Cold and clear', (232, 238, 244), (38, 62, 98), (120, 150, 184), 'jost', 5), ("Mimi's Limoncello", 'Lemon Liqueur', 'Made in the kitchen', (252, 240, 170), (60, 86, 40), (214, 160, 30), 'caveat', 8), ('Night Cherry Lane', 'Cherry Liqueur', 'Dark and tart', (66, 18, 30), (244, 212, 196), (214, 90, 90), 'yeseva', 8),
    ('Hazel & Hedgerow', 'Hazelnut Liqueur', 'Toasted, not too sweet', (222, 196, 154), (72, 42, 22), (112, 80, 40), 'bitter', 6), ('Vesper Trellis', 'Sweet Vermouth', 'Wormwood and rose', (238, 220, 206), (134, 40, 40), (60, 92, 66), 'cinzel', 7), ("Dr. Fernsby's", 'Aromatic Bitters', 'Two dashes will do', (246, 238, 218), (40, 32, 28), (150, 50, 36), 'fell', 0)]
CW, CH = 341, 400
def rect(name): i = [l[0] for l in LABELS].index(name); return ((i % 6 * CW + 4) / S, (i // 6 * CH + 4) / S, (CW - 8) / S, (CH - 8) / S)
CHALK = (4 / S, 1204 / S, 1180 / S, 836 / S)
TAPS = [('Cottage', 'Ale', (120, 40, 30)), ('Rooftop', 'Lager', (30, 74, 66)), ('Hearthside', 'Stout', (34, 28, 30))]
def tap(i): return ((1196 + i * 280) / S, 1208 / S, 268 / S, 340 / S)
COASTER = (1196 / S, 1560 / S, 400 / S, 400 / S); CARD = (1608 / S, 1560 / S, 300 / S, 440 / S)

def ornament(d, k, x, y, s, c, w=3):
    L = lambda *p: d.line([(x + a * s, y + b * s) for a, b in p], fill=c, width=w, joint='curve'); E = lambda a, b, r, f=None: d.ellipse((x + (a - r) * s, y + (b - r) * s, x + (a + r) * s, y + (b + r) * s), outline=c, width=w, fill=f)
    if k == 0: E(0, -.2, .55); L((-1.2, .6), (-.5, 0), (0, .5), (.4, .1), (1.2, .6)); L((-1.2, .75), (1.2, .75))
    elif k == 1: L((0, 1), (0, -.9)); [L((0, .8 - i * .28), (q * (.75 - i * .1), .45 - i * .28)) for i in range(6) for q in (-1, 1)]
    elif k == 2: L((-.4, .8), (-.5, -.3), (.5, -.3), (.4, .8), (-.4, .8)); L((-.62, -.3), (0, -.75), (.62, -.3)); E(0, -.9, .15); E(0, .25, .16, c); L((-.6, .85), (.6, .85))
    elif k == 3: L((-1, .8), (-1, .1), (-.3, -.5), (.4, .1), (.4, .8), (-1, .8)); L((.05, -.2), (.05, -.8), (.35, -.8), (.35, .05)); L((.2, -.9), (.35, -1.1), (.15, -1.25)); L((-.45, .8), (-.45, .35), (-.15, .35), (-.15, .8))
    elif k == 4: E(-.33, -.2, .30); E(.33, -.2, .30); E(-.33, -.2, .09, c); E(.33, -.2, .09, c); L((-.7, -.6), (-.4, -.45)); L((.7, -.6), (.4, -.45)); L((-.08, .05), (0, .22), (.08, .05)); L((-.62, .1), (-.5, .8), (.5, .8), (.62, .1))
    elif k == 5: L((-1.2, .7), (-.4, -.6), (.1, .15), (.45, -.3), (1.2, .7)); L((-.62, -.2), (-.4, 0), (-.2, -.2)); L((-1.2, .7), (1.2, .7))
    elif k == 6: [E(.62 * math.cos(a), .62 * math.sin(a), .30) for a in np.linspace(0, 2 * math.pi, 7)[:-1]]; E(0, 0, .26, c)
    elif k == 7: L((-1, .7), (-.4, 0), (.2, .2), (1, -.7)); [E(a, b, .17, c) for a, b in ((-.4, 0), (.2, .2), (.62, -.25), (-.72, .38))]; [L((a, b), (a + .3, b - .35)) for a, b in ((-.4, 0), (.2, .2))]
    else: E(-.35, .35, .36, c); E(.42, .45, .36, c); L((-.35, .1), (.1, -.8), (.42, .15)); L((.1, -.8), (.6, -.75), (.75, -.5))

def chalkboard(w, h):
    from PIL import Image, ImageDraw, ImageFilter
    from library import FACES, font
    r = np.random.default_rng(6); im = Image.new('L', (w, h)); d = ImageDraw.Draw(im); f = lambda n, s, i=0: font(FACES[n][i], s); T = lambda t, x, y, n, s, a='mm', i=0, c=235: d.text((x, y), t, c, f(n, s, i), anchor=a)
    d.rounded_rectangle((26, 26, w - 26, h - 26), 26, outline=205, width=5); d.rounded_rectangle((40, 40, w - 40, h - 40), 18, outline=140, width=2)
    T("Mimi's House", w / 2, 128, 'caveat', 150); T('GAME ROOM BAR', w / 2, 226, 'josefin', 40); [d.line((w / 2 + a, 226, w / 2 + b, 226), fill=190, width=3) for a, b in ((-430, -200), (200, 430))]
    rows = [('Moonlight Lemonade', 'gin, lemon, elderflower'), ('Rooftop Old Fashioned', 'bourbon, orange, bitters'), ('Garden Gate Spritz', 'orange gin, soda, rosemary'), ('Hot Tub Cocoa', 'with or without the rum')]
    for i, (a, b) in enumerate(rows): T(a, 92, 322 + i * 104, 'caveat', 74, 'lm'); T(b, 96, 372 + i * 104, 'josefin', 27, 'lm', 1, 190)
    T('On tap', 952, 318, 'caveat', 72); [T(f'{a} {b}', 952, 384 + 46 * i, 'josefin', 31, i=1, c=205) for i, (a, b, _) in enumerate(TAPS)]; ornament(d, 0, 952, 590, 62, 210, 5); d.line((770, 300, 770, 690), fill=120, width=3)
    T('House rule: loser racks the balls', w / 2, h - 72, 'caveat', 54, c=215)
    a = np.asarray(im, float) / 255; n = r.random((h, w)); from scipy.ndimage import gaussian_filter as g
    dust = g(r.random((h, w)), 18); dust = (dust - dust.min()) / np.ptp(dust); wipe = g(r.random((h, w)), (3, 60)); wipe = (wipe - wipe.min()) / np.ptp(wipe); a = np.clip(a * (.62 + .62 * n), 0, 1) + g(a, 5) * .10 + .055 * dust + .06 * wipe; return np.clip(np.array([.060, .066, .062]) + a[..., None] * np.array([.86, .85, .80]), 0, 1)

def sheet():
    import cv2
    from PIL import Image, ImageDraw
    from library import FACES, font, fit, covers
    im = Image.new('RGB', (S, S), (200, 196, 186)); r = np.random.default_rng(3)
    for i, (name, kind, note, paper, ink, alt, face, orn) in enumerate(LABELS):
        K = 2; W, H = CW * K, CH * K; L = Image.new('RGB', (W, H), paper); d = ImageDraw.Draw(L); pt, pa = FACES[face]; a = 18 * K; style = i % 3
        if style == 0: d.rectangle((a, a, W - a, H - a), outline=alt, width=3 * K); d.rectangle((a + 7 * K, a + 7 * K, W - a - 7 * K, H - a - 7 * K), outline=alt, width=K)
        elif style == 1: d.rectangle((0, 0, W, 26 * K), fill=alt); d.rectangle((0, H - 26 * K, W, H), fill=alt); d.line((a, 34 * K, W - a, 34 * K), fill=ink, width=K)
        else: d.rounded_rectangle((a * .8, a * .8, W - a * .8, H - a * .8), 26 * K, outline=ink, width=2 * K)
        ornament(d, orn, W / 2, H * .245, 43 * K, alt if style != 2 else ink, 3 * K)
        def put(t, p, y, w, h, c, n):
            q, z, ls = fit(t, p, W * w, H * h, n, .5); f = font(p, int(z)); [d.text((W / 2, H * y + (j - (len(ls) - 1) / 2) * q * 1.5 + q / 2), l, c, f, anchor='ms') for j, l in enumerate(ls)]
        put(name, pt, .53, .80, .27, ink, 3); d.line((W * .30, H * .705, W * .70, H * .705), fill=alt, width=2 * K); put(kind.upper(), FACES['josefin'][0], .775, .74, .10, ink, 1); put(note, FACES['garamond'][1], .855, .66, .085, ink, 1)
        im.paste(L.resize((CW, CH), Image.Resampling.LANCZOS), (i % 6 * CW, i // 6 * CH))
    d = ImageDraw.Draw(im)
    for i, (a, b, c) in enumerate(TAPS):
        x, y = 1196 + i * 280, 1208; d.rectangle((x - 6, y - 4, x + 274, y + 344), fill=c); g = (236, 206, 140); d.ellipse((x + 12, y + 48, x + 256, y + 292), outline=g, width=6); ornament(d, (3, 5, 2)[i], x + 134, y + 128, 34, g, 4); s_ = 44 if len(a) < 9 else 38; d.text((x + 134, y + 204), a, g, font(FACES['abril'][0], s_), anchor='mm'); d.text((x + 134, y + 244), b.upper(), g, font(FACES['josefin'][0], 26), anchor='mm')
    x, y = 1196, 1560; d.rectangle((x - 4, y - 4, x + 404, y + 404), fill=(222, 204, 172)); d.ellipse((x + 14, y + 14, x + 386, y + 386), outline=(96, 48, 30), width=7); d.ellipse((x + 28, y + 28, x + 372, y + 372), outline=(96, 48, 30), width=2); ornament(d, 3, x + 200, y + 150, 58, (96, 48, 30), 5); d.text((x + 200, y + 262), "Mimi's House", (96, 48, 30), font(FACES['playfair'][0], 48), anchor='mm'); d.text((x + 200, y + 308), 'STAY A WHILE', (96, 48, 30), font(FACES['josefin'][0], 22), anchor='mm')
    a = np.asarray(im, np.float32) / 255; a = a * (1 + r.normal(0, .012, a.shape[:2]))[..., None]; x, y, w, h = [round(v * S) for v in CHALK]; a[y - 4:y + h + 4, x - 4:x + w + 4] = chalkboard(w + 8, h + 8)
    os.makedirs(OUT, exist_ok=True); cv2.imwrite(OUT + 'labels_diff.jpg', (np.clip(a, 0, 1) * 255).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 93])

if __name__ == '__main__': sheet()
