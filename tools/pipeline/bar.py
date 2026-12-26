"""The game room bar. Run on its own, this draws the label sheet: bottle labels, tap badges, a coaster and
the chalkboard. Every name on it is made up."""
import os, sys, math
import numpy as np
S = 2048; OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../textures/bar/'
# name, what it is, small print, paper, ink, second colour, lettering, ornament
LABELS = [('Nine Moth Meadow', 'Pinot Noir', 'Hillside vineyard', (240, 232, 214), (54, 26, 34), (120, 34, 46), 'playfair', 0), ('Mossy Flagstone', 'Garden White', 'Crisp and dry', (244, 241, 230), (44, 62, 48), (150, 160, 96), 'yeseva', 6), ('Lantern Row', 'Red Table Wine', 'For long suppers', (52, 26, 30), (232, 196, 128), (232, 196, 128), 'cinzel', 2),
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


# ---------------------------------------------------------------------------------------------------------------------
# Geometry. The bar faces +Z with the walkway behind it; the back bar stands against the wall and also faces +Z.
from kit import *
from shapely.geometry import Point
import tableware as tw
RICH, DEEP = (.60, .43, .34), (.44, .31, .24)
BAR_H, HALF = 1.08, 1.10

def label(k, r, P, N, flip=False):
    """A flat piece of the label sheet on four corners: bottom left, bottom right, top right, top left."""
    x, y, w, h = r; k.add('labels', P, [(0, 1, 2), (0, 2, 3)] if not flip else [(0, 2, 1), (0, 3, 2)], np.broadcast_to(np.asarray(N, float), (4, 3)), [(x, y + h), (x + w, y + h), (x + w, y), (x, y)])
def ring(k, m, c, u, v, w, h, prof, t):
    """A moulding run round a rectangle on the plane of u and v, mitred at the corners. prof is (outwards, proud)."""
    u, v = np.asarray(u, float), np.asarray(v, float); n = np.cross(u, v); C = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; pr = np.array(prof, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]; o = k.rng.uniform(0, 5, 2)
    for i in range(4):
        a, b = C[i], C[(i + 1) % 4]; pt = lambda s, q: np.asarray(c, float) + u * s[0] * (w / 2 + q[0]) + v * s[1] * (h / 2 + q[0]) + n * q[1]; along = u if i % 2 == 0 else v
        for j in range(len(pr) - 1):
            V = np.array([pt(a, pr[j]), pt(b, pr[j]), pt(b, pr[j + 1]), pt(a, pr[j + 1])]); N = norm(np.cross(V[1] - V[0], V[2] - V[0])); F = [(0, 1, 2), (0, 2, 3)]
            if N @ n < -1e-6: N = -N; F = [(0, 2, 1), (0, 3, 2)]
            k.add(m, V, F, None, [(L[j] + o[0], (p - np.asarray(c)) @ along + o[1]) for p in V[:2]] + [(L[j + 1] + o[0], (p - np.asarray(c)) @ along + o[1]) for p in V[2:]], t)
OGEE = [(.000, .000), (-.004, .012), (-.010, .015), (-.016, .012), (-.022, .004), (-.026, .000)]
def panel(k, c, u, v, w, h, t, m='walnut'):
    """Raised and fielded panel held by an ogee bead, set in a frame that is already there."""
    u, v = np.asarray(u, float), np.asarray(v, float); n = np.cross(u, v); c = np.asarray(c, float); ring(k, m, c, u, v, w, h, [(.004, 0), (.004, .010), (0, .016), (-.006, .017), (-.012, .012), (-.016, .003), (-.020, -.006)], k.tint(.04, np.array(t) * .82))
    ring(k, m, c, u, v, w, h, [(-.018, -.007), (-.055, .007), (-.057, .010)], k.tint(.05, t)); k.obox(m, c + n * .003, [u, v, n], [w / 2 - .056, h / 2 - .056, .007], .001, k.tint(.08, t))
def corbel(k, x, y1, z0, reach, h, w, t):
    """Scrolled bracket under the overhang: an S curve cut from solid wood, with a leaf-like rib down its face."""
    q = np.linspace(0, 1, 15); face = [(reach * (1 - ease(s)) * (.98 + .02 * math.cos(s * 9)) + .012 + .010 * math.sin(s * math.pi * 2.2), -h * s) for s in q]
    for ww, sh in ((w, 0.), (w * .34, .008)):
        pr = [(z0, y1), (z0 + reach + .012 + sh, y1)] + [(z0 + a + sh, y1 + b) for a, b in face[1:]] + [(z0, y1 - h)]; f = Frame((x - ww / 2, 0, 0), -Z, Y); k.prism(f, Polygon([(-a, b) for a, b in pr]), -ww, 0, 'walnut', 'walnut', 'walnut', t)
    k.lathe('walnut', [(0, -w / 2 - .003), (.020, -w / 2 - .003), (.023, 0), (.020, w / 2 + .003), (0, w / 2 + .003)], (x, y1 - .036, z0 + reach - .020), 18, t, axis=np.array([Z, X, Y]))
ease = lambda q: q * q * (3 - 2 * q)

def counter(k):
    """The bar itself."""
    t0 = RICH; H = BAR_H - .055; b, z0, z1 = HALF - .08, -.20, .20; k.node = 'Bar'; B = lambda lo, hi, bv=.004, t=t0, s=.05: k.box('walnut', lo, hi, bv, k.tint(s, t))
    # Carcase: front and ends are framed and panelled, the back is open for the bartender
    B((-b + .012, .10, z1 - .040), (b - .012, H, z1 - .016), .001, DEEP); [B((s * b - .02 if s > 0 else -b, .10, z0), (b if s > 0 else -b + .02, H, z1 - .016), .002, DEEP) for s in (-1, 1)]
    n = 4; posts = np.linspace(-b + .035, b - .035, n + 1); yb, yt = .17, H - .085
    for a, c in ((.10, yb + .07), (yt - .06, H)): B((-b, a, z1 - .018), (b, c, z1), .002)
    for x in posts: B((x - .055, .10, z1 - .017), (x + .055, H, z1 + .001), .002)
    for x0, x1 in zip(posts, posts[1:]): panel(k, ((x0 + x1) / 2, (yb + .07 + yt - .06) / 2, z1 - .010), X, Y, x1 - x0 - .11, yt - yb - .13, RICH)
    for x in posts:      # fluted pilasters, each under a corbel
        B((x - .036, .115, z1), (x + .036, H - .20, z1 + .018), .004); [k.tube('walnut', [(x + d, .185, z1 + .0175), (x + d, H - .27, z1 + .0175)], .0065, 8, DEEP) for d in (-.018, 0, .018)]; B((x - .042, .115, z1), (x + .042, .165, z1 + .026), .006); B((x - .042, H - .225, z1), (x + .042, H - .195, z1 + .026), .005); corbel(k, x, H - .012, z1, .150, .190, .062, k.tint(.04, RICH))
    for s in (-1, 1):    # ends
        ax = -Z * s; w = z1 - z0; [B((s * b - .001 if s > 0 else -b - .016, a, z0), (b + .016 if s > 0 else -b + .001, c, z1 + .001), .002) for a, c in ((.10, .24), (H - .145, H))]; [B((s * b - .001 if s > 0 else -b - .016, .10, a), (b + .016 if s > 0 else -b + .001, H, c), .002) for a, c in ((z0, z0 + .065), (z1 - .065, z1 + .001))]; panel(k, (s * (b + .006), (.24 + H - .145) / 2, (z0 + z1) / 2), ax, Y, w - .13, H - .145 - .24, RICH)
    # Skirting and the moulding beneath the top run round three sides
    path = lambda o, y: [(-b - o, y, z0), (-b - o, y, z1 + o), (b + o, y, z1 + o), (b + o, y, z0)]
    sk = [(0, 0), (.034, 0), (.034, .085), (.030, .095), (.022, .100), (.018, .112), (.008, .122), (0, .126)]; cr = [(0, -.058), (.006, -.056), (.010, -.044), (.020, -.034), (.034, -.026), (.038, -.018), (.046, -.014), (.046, 0), (0, 0)]
    for pr, o, y in ((sk, .015, 0), (cr, .015, H)): k.sweep('walnut', [(a, c) for a, c in pr], path(o, y), k.tint(.03, DEEP), crease=40)
    B((-b + .01, 0, z0 + .06), (b - .01, .10, z1), 0, (.2, .13, .1))
    # Back: a shelf of clean glasses between two cupboards
    B((-b + .02, .10, z0 + .01), (b - .02, .125, z1 - .04), .002, DEEP); [B((x - .010, .125, z0 + .006), (x + .010, H, z1 - .04), .002, DEEP) for x in (-.36, .36)]; B((-.35, .52, z0 + .02), (.35, .54, z1 - .04), .002, DEEP); k.box('walnut', (-b + .02, H - .012, z0), (b - .02, H, z1 - .02), 0, DEEP)
    for s in (-1, 1):
        for i in range(2): xa = s * (.37 + i * .315) ; xc = xa + s * .155; B((xc - .152, .135, z0 - .012), (xc + .152, H - .02, z0 + .008), .003); panel(k, (xc, (.135 + H - .02) / 2, z0 - .013), -X, Y, .20, H - .26, RICH); k.lathe('brass', [(.005, 0), (.004, .010), (.011, .017), (.012, .022), (.008, .027), (0, .028)], (xc + s * (.128 if i == 0 else -.128), .62, z0 - .013), 14, axis=np.array([X, -Z, Y]))
    # Top: one thick plank with a rounded nose, a bead and a cove below, and a raised lip on the customer's side
    pr = [(-.270, 0), (.352, 0), (.360, .006), (.372, .010), (.380, .018), (.396, .021), (.407, .030), (.409, .042), (.402, .054), (.390, .061), (.372, .065), (.358, .063), (.347, .057), (.336, .055), (-.258, .055), (-.267, .051), (-.270, .044)]
    top(k, pr, H); k.touch('edge', [(-b, H + .065, .372), (b, H + .065, .372)], Z); k.touch('edge', [(-b, H + .055, -.250), (b, H + .055, -.250)], -Z)
    k.colbox('wood', (0, BAR_H / 2, .0), np.eye(3), (HALF - .06, BAR_H / 2, .235)); k.colbox('wood', (0, BAR_H - .035, .07), np.eye(3), (HALF, .045, .34))
    # Foot rail
    yr, zr = .185, .335; k.tube('brass', [(-b - .02, yr, zr), (b + .02, yr, zr)], .0235, 20)
    for s in (-1, 1): k.lathe('brass', [(.0235, 0), (.031, .003), (.031, .012), (.025, .016), (.030, .024), (.033, .036), (.030, .048), (.020, .057), (0, .061)], (s * (b + .02), yr, zr), 20, axis=np.array([Y, X * s, -Z * s]))
    for x in (-.86, -.29, .29, .86): k.lathe('brass', [(0, 0), (.036, 0), (.036, .005), (.026, .009), (.016, .014)][1:], (x, .115 + .07, z1 + .018), 18, axis=np.array([X, Z, -Y])) ; k.tube('brass', [(x, yr, z1 + .02), (x, yr - .004, z1 + .06), (x, yr - .016, z1 + .10), (x, yr - .012, zr)], .0105, 10); k.lathe('brass', [(.0245, -.017), (.030, -.015), (.030, .015), (.0245, .017)], (x, yr, zr), 20, axis=np.array([Y, X, -Z]))

def top(k, pr, y):
    pr = np.array(pr); n = len(pr); xs = np.array([-HALF, HALF]); C = pr.mean(0); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([pr, pr[:1]]), axis=0), axis=1))]
    # Rounded along the ends as well: the outline draws in over the last few centimetres
    rows = [(-HALF - .012 + .012 * (1 - math.cos(a)), .012 * (1 - math.sin(a))) for a in np.linspace(0, math.pi / 2, 5)]; rows += [(x, 0) for x in np.linspace(-HALF, HALF, 23)[1:-1]] + [(-x, i) for x, i in rows[::-1]]
    d = np.roll(pr, -1, 0) - np.roll(pr, 1, 0); nn = norm(np.c_[d[:, 1], -d[:, 0]]); G = np.array([[(x, y + p[1] - q[1] * i, p[0] - q[0] * i) for p, q in zip(np.vstack([pr, pr[:1]]), np.vstack([nn, nn[:1]]))] for x, i in rows]); uv = np.array([[(L[j], x) for j in range(n + 1)] for x, _ in rows])
    # Flat faces stay flat: split where the outline turns sharply
    e = norm(np.diff(np.vstack([pr, pr[:1]]), axis=0)); cut = [j for j in range(n) if e[j - 1] @ e[j] < math.cos(math.radians(38))] or [0]
    for a, b in zip(cut, cut[1:] + [cut[0] + n]): j = [q % n if q % n or q == a else n for q in range(a, b + 1)]; j = [q % (n + 1) for q in j]; k.sheet('bar_top', G[:, j], uv=uv[:, j], flip=FLIP)
    for r in (0, -1):
        P = G[r][:-1]; T = earcut.triangulate_float64(P[:, [2, 1]].copy(), np.array([n], np.uint32)).reshape(-1, 3); nx = X * (-1 if r == 0 else 1); q = P[T[0]]; T = T if np.cross(q[1] - q[0], q[2] - q[0]) @ nx > 0 else T[:, ::-1]; k.add('bar_top', P, T, np.broadcast_to(nx, P.shape), P[:, [1, 2]])
FLIP = False

def taps(k, x, z, y):
    """A brass T with three taps. Badges face the stools and the bartender."""
    at = v3(x, y, z); k.lathe('brass', [(.062, 0), (.062, .006), (.054, .012), (.040, .018), (.034, .030), (.032, .15), (.036, .20), (.044, .215)], at, 28); c = at + Y * .245; k.tube('brass', [c - X * .165, c + X * .165], .041, 28, cap=False)
    for s in (-1, 1): k.lathe('brass', [(.041, 0), (.046, .002), (.046, .010), (.038, .018), (.022, .026), (0, .029)], c + X * s * .165, 28, axis=np.array([Y, X * s, -Z * s]))
    [k.lathe('brass', [(.0415, -.004), (.0445, 0), (.0415, .004)], c + X * q, 28, axis=np.array([Y, X, -Z])) for q in (-.055, .055)]
    for i in range(3):
        p = c + X * (i - 1) * .11 - Z * .036; k.lathe('chrome', [(.018, 0), (.018, .008), (.012, .012), (.011, .045)], p, 16, axis=np.array([X, -Z, Y])); b = p - Z * .050
        k.lathe('chrome', [(0, -.014), (.012, -.013), (.014, 0), (.013, .016), (.009, .024), (.009, .034)], b, 16); k.tube('chrome', [b, b - Z * .014 - Y * .016, b - Z * .024 - Y * .040, b - Z * .025 - Y * .082], .0075, 12)
        a = norm(v3(0, 1, .10)); h = b + a * .030; k.lathe('chrome', [(.011, 0), (.013, .004), (.011, .012)], h, 14); f = norm(np.cross(X, a)); q = h + a * .105; W_ = [(-.014, -.095), (.014, -.095), (.019, -.05), (.032, -.02), (.034, .045), (.026, .070), (.012, .083), (-.012, .083), (-.026, .070), (-.034, .045), (-.032, -.02), (-.019, -.05)]
        k.prism(Frame(q, X, a), Polygon(W_), -.009, .009, 'walnut', 'walnut', 'walnut', DEEP); r = np.array(tap(i)); hh = .068; ww = hh * r[2] / r[3]
        for s, uu in ((1, X), (-1, -X)): g = q + a * .014 + f * s * .0098 * np.sign(f @ Z); nr = f * s * np.sign(f @ Z); label(k, r, [g - uu * ww / 2 - a * hh / 2, g + uu * ww / 2 - a * hh / 2, g + uu * ww / 2 + a * hh / 2, g - uu * ww / 2 + a * hh / 2], nr)
    d = at - Z * .115; k.box('steel_brushed', d + v3(-.17, .001, -.060), d + v3(.17, .014, .050), .004); [k.box('steel_brushed', d + v3(-.158, .013, zz), d + v3(.158, .0165, zz + .005), .001) for zz in np.arange(-.050, .040, .0105)]

def ice(k, at, r, h, n=22):
    for i in range(n): a, q = k.rng.uniform(0, 6.28), math.sqrt(k.rng.uniform(0, 1)) * (r - .016); A = np.linalg.qr(k.rng.normal(size=(3, 3)))[0]; k.obox('ice', np.asarray(at) + v3(math.cos(a) * q, h * k.rng.uniform(.0, 1.) * (1 - .5 * (q / r) ** 2), math.sin(a) * q), A, [.0125, .0125, .0115], .003)
def bucket(k, at):
    at = np.asarray(at, float); k.lathe('steel_brushed', [(0, 0), (.066, 0), (.070, .004), (.074, .02), (.086, .150), (.090, .156), (.088, .160), (.083, .156), (.071, .02), (0, .012)], at, 32); ice(k, at + Y * .105, .078, .055, 34)
    for y in (.045, .128): k.lathe('brass', [(.0745 + .012 * y / .15, y - .005), (.0785 + .012 * y / .15, y), (.0755 + .012 * y / .15, y + .005)], at, 32)
    for s in (-1, 1): k.tube('brass', [at + v3(s * .083, .118, 0), at + v3(s * .104, .118, 0), at + v3(s * .108, .10, 0), at + v3(s * .104, .082, 0), at + v3(s * .080, .082, 0)], .0045, 8)
    for s in (-1, 1): k.tube('steel_brushed', [at + v3(.02 + s * .006, .125, .02 + s * .010), at + v3(.045 + s * .008, .19, .045 + s * .012), at + v3(.072, .262, .068)], .0032, 8)     # tongs
def shaker(k, at): k.lathe('steel_brushed', [(0, 0), (.030, 0), (.033, .003), (.043, .125), (.0445, .130), (.044, .135), (.041, .145), (.030, .172), (.024, .176), (.024, .192), (.0225, .194), (.021, .214), (.017, .220), (0, .221)], at, 32)
def jigger(k, at): k.lathe('brass', [(.017, 0), (.0215, 0), (.0205, .004), (.008, .036), (.0085, .040), (.024, .084), (.0235, .0845), (.007, .044), (0, .043)], at, 24)
def bar_spoon(k, at, d): at = np.asarray(at, float); k.tube('steel_brushed', [at + Y * .004, at + d * .22 + Y * .004], .0022, 8); tw.spoon(k, at + d * .10, d)
def strainer(k, at, d):
    at = np.asarray(at, float) + Y * .006; r = np.cross(Y, d); k.lathe('steel_brushed', [(.040, 0), (.040, .0015), (0, .002)], at, 26); [k.lathe('iron', [(.0021, 0), (0, .0002)], at + Y * .0021 + d * (o * math.cos(q)) + r * (o * math.sin(q)), 6) for o, m in ((.009, 5), (.018, 10), (.027, 15)) for q in np.arange(m) * math.tau / m]; th = np.linspace(0, 2 * math.pi * 26, 520); k.tube('steel_brushed', [at + (math.cos(a / 26) * d + math.sin(a / 26) * r) * (.040 + .0035 * math.cos(a)) + Y * .0035 * math.sin(a) for a in th], .0007, 4); k.tube('steel_brushed', [at + d * .036, at + d * .13], .0045, 8)
def coaster(k, at, turn=0.):
    at = np.asarray(at, float); k.lathe('cork', [(.047, 0), (.047, .0042), (0, .0042)], at, 32); x, y, w, h = COASTER; t = np.linspace(0, 2 * math.pi, 33)[:-1]; P = np.vstack([at + Y * .0046, [at + v3(math.cos(a), 0, math.sin(a)) * .0462 + Y * .0046 for a in t]]); U = np.vstack([(x + w / 2, y + h / 2), [(x + w / 2 + math.cos(a + turn) * w * .47, y + h / 2 + math.sin(a + turn) * h * .47) for a in t]]); j = np.arange(32); k.add('labels', P, np.stack([np.zeros(32, int), 1 + (j + 1) % 32, 1 + j], 1), np.broadcast_to(Y, P.shape), U)
def old_fashioned(k, at): at = np.asarray(at, float); tw.tumbler(k, at, .040, .085, (.60, .28, .08), sides=28); A = np.linalg.qr(np.array([[1, .2, .1], [0, 1, .15], [.1, 0, 1]]))[0]; k.obox('ice', at + v3(-.004, .040, .003), A, [.0185, .0185, .0185], .003); k.sheet('peel', [[at + v3(.018 + .010 * math.cos(u * 3), .052 + .026 * u + v * .007, .012 + .016 * math.sin(u * 3)) for v in (-1, 0, 1)] for u in np.linspace(0, 1, 9)], (1.35, .58, .08), two_sided=True)
def pint(k, at, c, foam=(1.5, 1.42, 1.2), h=.145): at = np.asarray(at, float); k.touch('cup', at + v3(0, h * .5, .0345), Z, Y, .069); q = lambda r, y: (r, y * h); k.lathe('glassware', [(0, 0), (.030, 0), q(.0315, .02), q(.038, .70), q(.042, .80), q(.041, 1.), q(.0392, 1.), q(.040, .80), q(.036, .70), q(.0295, .06), (0, h * .06)], at, 28); k.lathe('liquor', [q(0, .062), q(.0293, .062), q(.0358, .70), q(.0395, .79), q(.0393, .84), q(0, .84)], at, 28, c); k.lathe('foam', [q(.0393, .84), q(.0390, .955), q(.034, .985), q(0, .99)], at, 28, foam)
def towel(k, x, y, z, w=.24, drop=.30, c=(.86, .82, .72)):
    """Striped tea towel folded over the back edge of the bar."""
    n = 15; path = [(z + .10, y + .003), (z + .05, y + .004), (z + .012, y + .005), (z + .002, y + .002), (z - .004, y - .010)] + [(z - .006 - .010 * math.sin(q * 3), y - .010 - drop * q) for q in np.linspace(.1, 1, 9)]
    for lay, o in ((0, 0.), (1, .006)):
        G = [[(x + (u - .5) * w * (1 - .05 * lay) + lay * .012, b + (.0035 if j < 4 else 0) * lay + (.0015 * math.sin(u * 14 + j) if j < 4 else 0), a - (0 if j < 4 else o) - (.007 * math.sin(u * 11 + lay * 2) * max(j - 4, 0) / 9)) for u in np.linspace(0, 1, n)] for j, (a, b) in enumerate(path[: len(path) - lay * 2])]
        C = np.array([[np.array(c) * (1 if 2 < i < n - 3 or i in (0, n - 1) else np.array([.30, .42, .50])) for i in range(n)] for _ in G]); G = np.array(G); k.sheet('linen', G, tuple(c), uv=G[..., [0, 1]] * 1.0, two_sided=True)
    for i in (2, 3, n - 4, n - 3): u = i / (n - 1); k.sheet('linen', [[(x + (u - .5) * w + d, b + .0012 + (.0055 if j < 4 else 0), a - (0 if j < 4 else .0075) - .007 * math.sin(u * 11 + 2) * max(j - 4, 0) / 9 - (.0014 if j >= 4 else 0)) for d in (-.0035, .0035)] for j, (a, b) in enumerate(path[:-2])], (.16, .27, .34), two_sided=True)

def peanuts(k, at, n=44):
    """Shelled peanuts: small two-lobed kernels heaped in the bowl."""
    P = [(0, -.0088), (.0032, -.0078), (.0046, -.0050), (.0040, -.0012), (.0038, .0006), (.0047, .0044), (.0036, .0076), (0, .0088)]
    for i in range(n):
        r, a = .036 * math.sqrt(k.rng.uniform()), k.rng.uniform(0, math.tau); up = .012 + .30 * r + (.016 * (1 - r / .036) + .003) * k.rng.uniform()
        d = k.rng.normal(size=3) * [1, .35, 1]; d /= np.linalg.norm(d); u = np.cross(d, X if abs(d[0]) < .8 else Z); u /= np.linalg.norm(u)
        k.lathe('crust', P, v3(at) + v3(r * math.cos(a), up, r * math.sin(a)), 8, k.tint(.12, (.50, .31, .15)), np.array([u, d, np.cross(u, d)]))

def dressing(k):
    """What stands on the bar."""
    y = BAR_H + .0005; k.node = 'Fine'; taps(k, .40, -.075, y); bucket(k, (-.42, y, -.12))
    k.box('rubber', (-.235, y, -.215), (.085, y + .007, -.035), .003, (.035, .035, .038)); m = y + .007; [k.box('rubber', (-.225 + .0155 * i, m - .001, -.205), (-.225 + .0155 * i + .006, m + .002, -.045), 0, (.05, .05, .055)) for i in range(20)]; m += .002
    shaker(k, (-.175, m, -.125)); jigger(k, (-.095, m, -.155)); strainer(k, (-.045, m, -.090), norm(v3(1, 0, -.15))); bar_spoon(k, (-.13, m, -.060), norm(v3(1, 0, .06)))
    b = v3(-.78, y, -.04); k.lathe('ceramic', [(0, .004), (.050, 0), (.055, 0), (.055, .006), (.075, .014), (.118, .052), (.130, .078), (.127, .080), (.114, .056), (.070, .020), (0, .014)], b, 36, (.34, .48, .50))
    for i, (a, q, h, c, r, lg) in enumerate(((.3, .055, .020, 0, .031, 1.18), (1.7, .058, .020, 1, .037, 1.), (2.9, .056, .020, 2, .026, 1.1), (4.0, .058, .020, 0, .031, 1.18), (5.2, .056, .020, 1, .037, 1.), (.9, .022, .062, 0, .031, 1.18), (3.3, .030, .066, 1, .036, 1.), (5.4, .034, .056, 2, .026, 1.1), (2.0, .062, .052, 2, .026, 1.1))): A = np.linalg.qr(k.rng.normal(size=(3, 3)))[0]; A = np.array([A[0], np.cross(A[2], A[0]), A[2]]); tw.citrus(k, b + v3(math.cos(a) * q, h, math.sin(a) * q), r, ((1.30, .98, .16), (1.40, .56, .08), (.40, .72, .12))[c], lg, A)
    k.box('oak', (-1.02, y, -.235), (-.86, y + .014, -.11), .004, (.9, .72, .5)); tw.wedge(k, (-.955, y + .014, -.16), .028, (1.30, .98, .16)); tw.wedge(k, (-.90, y + .014, -.19), .024, (.40, .72, .12)); tw.knife(k, (-1.0, y + .014, -.215), norm(v3(1, 0, .12)))
    for x, z, t in ((-.62, .20, .3), (0.0, .19, 1.1), (.62, .21, 2.)): coaster(k, (x, y, z), t)
    for i in range(5): coaster(k, (.13 + .002 * i, y + .0046 * i, .06 - .0015 * i), .7 * i)
    old_fashioned(k, (-.62, y + .0046, .20)); pint(k, (.62, y + .0046, .21), (.07, .028, .012), (1.25, 1.02, .74)); pint(k, (.33, y + .0165, -.19), (.86, .56, .16)); towel(k, .88, y, -.27)
    # Under the counter: clean pints, folded towels and a crate of tonic
    for i in range(9): q = (-.27 + .088 * (i % 5) + (.044 if i > 4 else 0), .5405, -.10 + .10 * (i // 5)); k.lathe('glassware', [(0, 0), (.030, 0), (.0315, .003), (.038, .100), (.042, .116), (.041, .145), (.0392, .145), (.040, .116), (.036, .100), (.0295, .009), (0, .009)], q, 20)
    for i in range(4): tw.napkin(k, (.24, .541 + .0145 * i, -.05), X, ((.86, .82, .72), (.30, .42, .50), (.62, .70, .58), (.86, .82, .72))[i], (.17, .15))
    for a, c in (((-.27, .126, -.17), (.20, .136, .09)), ((-.27, .126, -.17), (.20, .250, -.158)), ((-.27, .126, .078), (.20, .250, .09)), ((-.27, .126, -.17), (-.258, .270, .09)), ((.188, .126, -.17), (.20, .270, .09))): k.box('oak', a, c, .002, k.tint(.08, (.85, .66, .46)))
    for i in range(10): tw.bottle(k, (-.215 + .085 * (i % 5), .137, -.105 + .105 * (i // 5)), 'round', .031, .205, G_['green'] if i % 3 else G_['clear'], (.9, .95, .95), .60, None, (.75, .72, .62), 0, None, 14)
    tw.bowl(k, (.24, y, .19), .062, .040, (.62, .40, .30)); peanuts(k, (.24, y, .19))

BACK_D, CNT = .34, .93
# Where the mirror's picture is taken: just in front of the shelves, facing the room with a 100 degree view. To retake it:
#   godot --path . --resolution 1600x900 -- --shots out=DIR preset=1 --no-intro only=none cam=mirror:4.52,4.48,-4.98:8.52,4.48,-4.98:100
# then save it as textures/bar/mirror.jpg, 1024 wide.
MIRROR = (4.52, 4.48, -4.98)
def back_bar(k):
    """Cupboards and counter with a mirrored centre between two open bays that let the stone wall show. The right side steps
    down under the roof timber that runs past it."""
    k.node = 'BackBar'; t0 = RICH; B = lambda lo, hi, bv=.004, t=t0, s=.05: k.box('walnut', lo, hi, bv, k.tint(s, t)); w = 1.10; D = BACK_D; H = CNT - .04
    B((-w + .01, .09, 0), (w - .01, .76, D - .022), .001, DEEP); [B((min(s * (w - .01), s * (w - .03)), .76, 0), (max(s * (w - .01), s * (w - .03)), H, D - .022), .001, DEEP) for s in (-1, 1)]; B((-w + .02, .76, D - .034), (w - .02, H, D - .022), 0, DEEP); B((-w + .03, 0, .01), (w - .03, .09, D - .06), 0, (.2, .13, .1))
    xs = np.linspace(-w, w, 7)
    for a, c in ((.09, .125), (H - .185, H - .165), (H - .025, H)): B((-w, a, D - .024), (w, c, D), .002)
    for x in xs: q = np.clip(x, -w + .018, w - .018); B((q - .018, .09, D - .024), (q + .018, H, D + .001), .002)
    for i, (a, c) in enumerate(zip(xs, xs[1:])):
        m = (a + c) / 2; h = c - a - .044; B((m - h / 2, .130, D - .020), (m + h / 2, H - .190, D + .004), .003); panel(k, (m, (.130 + H - .190) / 2, D + .003), X, Y, h - .10, H - .32 - .10, RICH); s = 1 if i % 2 == 0 else -1
        knob = [(.005, 0), (.004, .010), (.011, .017), (.012, .022), (.008, .027), (0, .028)]; ax = np.array([X, Z, -Y]); k.lathe('brass', knob, (m + s * (h / 2 - .024), H - .24, D + .004), 14, axis=ax); B((m - h / 2, H - .162, D - .020), (m + h / 2, H - .028, D + .004), .004); ring(k, 'walnut', (m, H - .095, D + .004), X, Y, h - .03, .105, [(0, 0), (-.003, .005), (-.008, .006), (-.012, .000)], k.tint(.04, DEEP)); k.lathe('brass', knob, (m, H - .095, D + .004), 14, axis=ax)
    # Counter with a round copper sink let into it
    sx, sz, sr = .72, .185, .125; hole = Point(sx, sz).buffer(sr, 32); F = Frame((0, CNT - .038, 0), X, -Z); po = sbox(-w - .015, -.030 - D, w + .015, 0) .difference(Point(sx, -sz).buffer(sr, 32)); k.prism(F, po, 0, .038, 'slate_top', 'slate_top', 'slate_top')
    a = np.linspace(0, math.pi / 2, 9); k.lathe('copper', ([(0, -.108)] + [(sr * .98 * math.sin(q) ** .8 if q else 0, -.110 * math.cos(q) ** .7 if q < math.pi / 2 - 1e-6 else 0) for q in a[1:]] + [(sr + .002, .002), (sr + .010, .003), (sr + .012, 0)])[::-1], (sx, CNT, sz), 40); k.lathe('brass', [(.018, 0), (.018, .002), (0, .003)], (sx, CNT - .108, sz), 18)
    f = v3(sx, CNT, .040); k.lathe('brass', [(.026, 0), (.026, .005), (.017, .012), (.0125, .020), (.0125, .05)], f, 22); k.tube('brass', [f + Y * .045] + [f + v3(0, .20 + .055 * math.sin(q), .055 - .055 * math.cos(q)) for q in np.linspace(0, math.pi, 13)] + [f + v3(0, .150, .110)], .0085, 14); k.lathe('brass', [(.010, 0), (.0115, .004), (.0115, .016), (.0095, .018)], f + v3(0, .134, .110), 14)
    for s in (-1, 1): q = f + X * s * .075; k.lathe('brass', [(.020, 0), (.020, .005), (.012, .010), (.010, .035), (.013, .040), (.012, .048), (0, .050)], q, 18); k.tube('brass', [q + v3(-.026, .046, 0), q + v3(.026, .046, 0)], .0042, 8); k.tube('brass', [q + v3(0, .046, -.026), q + v3(0, .046, .026)], .0042, 8)
    # Uprights, shelves and crown
    c, d, hs, hc = .43, .205, 1.585, 2.165
    for x, h in ((-w + .012, hs), (-c, hc), (c, hc), (w - .012 - .06, hs)): B((x - .016, CNT, 0), (x + .016, h, d), .003); B((x - .024, CNT, d - .004), (x + .024, CNT + .05, d + .010), .004); B((x - .022, h - .05, d - .004), (x + .022, h, d + .008), .003); [k.tube('walnut', [(x + q, CNT + .07, d - .001), (x + q, h - .07, d - .001)], .0035, 6, DEEP) for q in (-.007, .007)]
    wr = w - .06; shelf = lambda x0, x1, y, dd=d: (B((x0, y - .022, .004), (x1, y, dd - .012), .002), k.sweep('walnut', [(0, -.028), (.008, -.026), (.012, -.012), (.010, 0), (0, .002)], [(x0, y, dd - .012), (x1, y, dd - .012)], k.tint(.04, t0), up=(0, 1, 0)))
    for y in (1.27, 1.62): shelf(-c + .016, c - .016, y); k.tube('brass', [(-c + .016, y + .030, d - .008), (c - .016, y + .030, d - .008)], .0032, 8); [k.lathe('brass', [(.006, 0), (.004, .004), (.003, .026)], (x, y, d - .008), 10) for x in np.linspace(-c + .07, c - .07, 5)]
    for s, e in ((-1, -w + .028), (1, wr - .004)): a, b = sorted((s * (c + .016), e)); shelf(a, b, 1.262); shelf(a, b, hs + .022); stem_rack(k, a, b, hs - .001, d)
    mir = Frame((0, 0, .018), X, Y); y0, y1 = CNT + .03, 2.02; arch = [(-c + .045, y0), (c - .045, y0), (c - .045, y1 - .10)] + [((c - .045) * math.cos(q), y1 - .10 + .10 * math.sin(q)) for q in np.linspace(0, math.pi, 19)[1:-1]] + [(-c + .045, y1 - .10)]; back = sbox(-c + .01, CNT, c - .01, hc)
    k.prism(mir, Polygon(arch), -.004, 0, 'bar_mirror', 'bar_mirror', 'bar_mirror'); k.prism(mir, back.difference(Polygon(arch)), -.010, .016, 'walnut', 'walnut', 'walnut', k.tint(.03, RICH)); A = np.array(arch + arch[:1]); k.tube('brass', np.c_[A, np.full(len(A), .035)], .004, 8, cap=False)
    # Crown: a deep moulded cornice returned to the wall, with a carved name board
    B((-c - .02, hc, 0), (c + .02, hc + .028, d + .012), .003); cr = [(0, 0), (.006, 0), (.010, .010), (.026, .024), (.040, .034), (.044, .046), (.052, .050), (.052, .064), (0, .064)]; k.sweep('walnut', cr, [(-c - .02, hc + .026, 0), (-c - .02, hc + .026, d + .010), (c + .02, hc + .026, d + .010), (c + .02, hc + .026, 0)], k.tint(.03, DEEP), crease=40); B((-c - .02, hc + .026, 0), (c + .02, hc + .088, d + .010), 0, DEEP)
    # Warm strips tucked behind the front edge of each shelf
    for x0, x1, y in ((-c + .03, c - .03, 1.246), (-c + .03, c - .03, 1.596), (-c + .03, c - .03, hc - .002), (-w + .05, -c - .03, 1.238), (c + .03, wr - .03, 1.238)): k.box('steel_brushed', (x0, y - .006, d - .040), (x1, y, d - .022), .001); k.box('shelf_strip', (x0 + .004, y - .0085, d - .037), (x1 - .004, y - .005, d - .025), .001)
    board(k, -.765, 1.945); k.colbox('wood', (0, CNT / 2, D / 2), np.eye(3), (w, CNT / 2, D / 2)); k.colbox('wood', (0, 1.55, d / 2), np.eye(3), (w - .03, .62, d / 2)); stock(k, c, d, w, wr, hs, sx)

def board(k, x, y, w=.60):
    """The chalkboard, in an oak frame hung on the wall."""
    h = w * CHALK[3] / CHALK[2]; z = .022; k.box('oak', (x - w / 2 - .01, y - h / 2 - .01, .002), (x + w / 2 + .01, y + h / 2 + .01, z - .004), 0, (.5, .36, .24)); label(k, CHALK, [(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)], Z); ring(k, 'oak', (x, y, .004), X, Y, w, h, [(.034, 0), (.034, .020), (.026, .030), (.010, .030), (.004, .024), (0, .024), (0, .010)], (.80, .60, .42)); k.box('oak', (x - .12, y - h / 2 - .036, .02), (x + .12, y - h / 2 - .026, .062), .002, (.8, .6, .42)); k.tube('ceramic', [(x - .05, y - h / 2 - .021, .045), (x + .012, y - h / 2 - .021, .041)], .0045, 8, (1.2, 1.2, 1.15))

def stem_rack(k, x0, x1, y, d):
    """Brass rails with wine glasses hanging by the foot."""
    n = int((x1 - x0 - .05) / .098); xs = (x0 + x1) / 2 + (np.arange(n) - (n - 1) / 2) * .098
    for x in np.r_[xs - .049, xs[-1] + .049]: k.box('brass', (x - .0085, y - .017, .012), (x + .0085, y - .014, d - .022), .001); k.box('brass', (x - .0025, y - .015, .012), (x + .0025, y, d - .022), 0)
    k.node = 'Fine'
    for i, x in enumerate(xs): q = Kit(1); q.node = 'Fine'; tw.wine_glass(q, (0, 0, 0), .98, None, i % 3 == 2 and x1 < 0, 18); k.merge(q, (x, y - .0125, d * .50), np.array([X, -Y, -Z]), 'Fine')
    k.node = 'BackBar'

G_ = dict(clear=(.86, .90, .88), green=(.10, .26, .12), olive=(.24, .30, .10), amber=(.50, .20, .05), blue=(.18, .34, .55), smoke=(.30, .30, .32))
S_ = {'Pinot Noir': ('wine', .0375, .300, 'green', (.20, .015, .03), .60, (.36, .05, .08)), 'Garden White': ('wine', .0375, .300, 'olive', (.86, .74, .30), .62, (.66, .60, .34)), 'Gin': ('squat', .046, .235, 'clear', (.82, .90, .90), .56, 'stopper')}
def style(i):
    """Glass, drink and stopper to suit what the label says."""
    n, kind = LABELS[i][0], LABELS[i][1].lower(); has = lambda *w: any(q in kind for q in w)
    if has('noir', 'red', 'port'): return 'wine', .0375, .300, 'green', (.20, .012, .03), .60, (.34, .05, .08)
    if has('white', 'sparkl', 'cider', 'riesling', 'chardonnay'): return 'wine', .0375, .300, 'olive', (.92, .76, .30), .60, (.60, .50, .24)
    if has('orange'): return 'round', .040, .275, 'clear', (.95, .40, .10), .52, 'spout'
    if has('gin'): return 'squat', .045, .245, 'blue', (.80, .90, .95), .50, 'stopper'
    if has('vodka'): return 'tall', .037, .290, 'clear', (.92, .96, 1.), .66, (.34, .40, .50)
    if has('rum'): return 'squat', .046, .240, 'amber', (.52, .16, .03), .46, 'cork'
    if has('lemon'): return 'tall', .035, .280, 'clear', (1.40, 1.05, .12), .60, 'stopper'
    if has('repos', 'agave', 'tequila'): return 'flask', .046, .230, 'clear', (.80, .52, .20), .50, 'cork'
    if has('malt', 'rye', 'bourbon', 'whisk'): return ('round', 'flask', 'squat')[i % 3], (.041, .045, .045)[i % 3], (.270, .245, .240)[i % 3], 'clear', (.60 - .07 * (i % 3), .29, .085), .50, ('cork', 'stopper', 'spout')[i % 3]
    if has('vermouth', 'bitter', 'amaro'): return 'round', .037, .285, 'green', (.42, .06, .03), .50, (.5, .10, .06)
    return 'round', .038, .265, 'clear', (.52, .24, .08), .52, 'cork'
def put(k, i, x, y, z, turn=0.): s, r, h, g, l, lv, c = style(i); tw.bottle(k, (x, y, z), s, r, h, G_[g], tuple(l), lv - .08 * k.rng.uniform(), None, c, turn + k.rng.uniform(-.22, .22), rect(LABELS[i][0]), 26, dict(wine=(.14, .50), tall=(.16, .54), round=(.14, .50), squat=(.13, .50), flask=(.13, .46))[s])

def stock(k, c, d, w, wr, hs, sx):
    """Bottles, glasses and small things on the shelves."""
    k.node = 'Fine'; r = k.rng; wine = [i for i in range(18) if style(i)[0] == 'wine']; hard = [i for i in range(18) if i not in wine]
    rows = [(hard[:7], 1.622), (hard[7:14], 1.272), ((wine + hard)[:7] if len(wine) >= 5 else (wine + hard[-3:])[:7], CNT)]
    for ids, y in rows:
        n = len(ids); xs = np.linspace(-c + .085, c - .085, n)
        for i, x in zip(ids, xs): put(k, i, x + r.uniform(-.006, .006), y, d * .52 + r.uniform(-.012, .018))
    # Left bay: tall bottles below, tumblers above. Right bay: tea things by the sink, coupes above.
    for i, x in zip((wine[0], hard[2], wine[-1], hard[9 % len(hard)]), (-1.00, -.88, -.76, -.63)): put(k, i, x, CNT, d * .52)
    tw.jug(k, (-.52, CNT, d * .55), .042, .17, (.80, .78, .70), None, .9); [tw.tumbler(k, (x, 1.262, z), .033, .078, sides=20) for x in np.linspace(-1.02, -.52, 7) for z in (.055, .130)]
    [tw.tumbler(k, (x, 1.262, z), .030, .070, sides=18) for x in np.linspace(.53, .96, 6) for z in (.055, .130)]; tw.candle(k, (.52, CNT, .10), .026, .085); q = v3(.955, CNT, .10); k.lathe('ceramic', [(0, 0), (.040, 0), (.046, .01), (.040, .085), (.043, .092), (.040, .094), (.036, .085), (0, .02)], q, 24, (.62, .66, .60))
    for i in range(16): a, g = r.uniform(0, 6.28), r.uniform(.25, .8); p = q + v3(math.cos(a) * .015, .08, math.sin(a) * .015); e = p + v3(math.cos(a) * .05 * g, .10 + .05 * r.uniform(), math.sin(a) * .035 * g); k.tube('paint', [p, (p + e) / 2 + Y * .02, e], .0016, 5, (.16, .26, .10)); [k.sheet('paint', [[p + (e - p) * u, p + (e - p) * u + v3(math.cos(b), .35, math.sin(b)) * .013, p + (e - p) * u + v3(math.cos(b), .45, math.sin(b)) * .026 + Y * .003], [p + (e - p) * u + Y * .001, p + (e - p) * u + v3(math.cos(b), .35, math.sin(b)) * .013 + Y * .007, p + (e - p) * u + v3(math.cos(b), .45, math.sin(b)) * .026 + Y * .0035]], k.tint(.3, (.18, .30, .10)), two_sided=True) for u, b in zip(np.linspace(.3, 1, 6), r.uniform(0, 6.28, 6))]
    k.lathe('ceramic', [(0, 0), (.026, 0), (.028, .006), (.028, .10), (.024, .112), (.010, .116), (.010, .135), (0, .136)], (.565, CNT, .235), 20, (.90, .86, .76)); tw.napkin(k, (.90, CNT + .001, .27), X, (.62, .70, .58), (.07, .16))
    # On top of the low side: a stoneware demijohn and a little stack of plates; both clear the roof timber
    k.lathe('ceramic', [(0, 0), (.050, 0), (.056, .006), (.058, .07), (.046, .105), (.022, .122), (.019, .150), (.023, .154), (.018, .156), (0, .150)], (.53, hs + .022, .105), 26, (.52, .34, .20)); k.node = 'BackBar'

if __name__ == '__main__': sheet()
