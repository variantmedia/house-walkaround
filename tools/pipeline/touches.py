"""The lived-in layer: the small things that make each room look used. They are all in the node 'Fine', which casts no
shadow and fades out with distance, and none of them has a collider except the library ladder."""
from kit import *
import tableware as tw

N_ = (.62, .47, .36)
HALL_MIRROR = (-1.18, 2.28, -.40)
# To retake the hall mirror's picture:
#   godot --path . --resolution 1600x900 -- --shots out=DIR preset=1 --no-intro only=none cam=mirror:-1.18,2.28,-.40:-1.18,2.28,-4:100
# then save it as textures/patterns/hall_mirror.jpg, 1024 wide.

def ball(k, m, at, r, c, squash=1., sides=16): a = np.linspace(-math.pi / 2, math.pi / 2, 9); k.lathe(m, [(r * math.cos(q), r * squash * (1 + math.sin(q))) for q in a], at, sides, c)
def hook(k, x, y, z, drop=.05, m='brass'): k.tube(m, [(x, y + .010, z - .006), (x, y + .014, z + .004), (x, y + .004, z + .012), (x, y - drop * .5, z + .009), (x, y - drop, z + .010), (x, y - drop - .010, z + .018), (x, y - drop, z + .026)], .0022, 6)
def cloth(k, m, path, x, w, c, stripes=(), wave=.006, uv=1., n=15, off=None):
    """A folded cloth hanging along a path of (z, y) points, w wide around x, with woven stripes."""
    P = np.array(path, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; q = L / L[-1]; u = np.linspace(0, 1, n); d = norm(np.gradient(P, axis=0)); nn = np.c_[d[:, 1], -d[:, 0]]
    G = np.array([[(x + (a - .5) * w * (1 + .02 * math.sin(t * 5)), p[1] + b[1] * h, p[0] + b[0] * h) for a in u for h in [wave * math.sin(a * 13 + t * 2) * min(1, t * 3)]] for p, b, t in zip(P, nn, q)]); U = np.stack(np.meshgrid(u * w, L), -1) * uv
    k.sheet(m, G, c, U, two_sided=True)
    for a, sw, sc in stripes:
        i = [(a - sw / 2), (a + sw / 2)]; S = np.array([[(x + (e - .5) * w, p[1] + b[1] * (h + o), p[0] + b[0] * (h + o)) for e in i for h in [wave * math.sin(e * 13 + t * 2) * min(1, t * 3)]] for p, b, t in zip(P, nn, q) for o in [.0012]]); k.sheet(m, S, sc, two_sided=True)
        S = np.array([[(x + (e - .5) * w, p[1] + b[1] * (h - .0012), p[0] + b[0] * (h - .0012)) for e in i for h in [wave * math.sin(e * 13 + t * 2) * min(1, t * 3)]] for p, b, t in zip(P, nn, q)]); k.sheet(m, S, sc, two_sided=True)

def saucepan(k, x, y, z, r=.075, h=.07, l=.16):
    """Copper pan hanging by its handle, base to the room."""
    A = np.array([X, Z, -Y]); c = (x, y - l - r, z)
    k.lathe('copper', [(0, 0), (r * .96, 0), (r, .004), (r, h), (r + .003, h + .001), (r + .003, h + .003), (r - .002, h + .003), (r - .002, .006), (0, .006)][::-1], (c[0], c[1], z + h), 28, (1.15, .92, .80), axis=np.array([X, -Z, Y])); k.lathe('steel_brushed', [(r - .0025, h), (r - .0025, .007), (0, .007)], (c[0], c[1], z + h), 28, (1, 1, 1), axis=np.array([X, -Z, Y]))
    k.tube('brass', [(x, y - l + .004, z + .012), (x, y - l * .5, z + .009), (x, y - .012, z + .010)], [.0050, .0042, .0050], 8); k.lathe('brass', [(.004, -.002), (.0095, -.002), (.0095, .002), (.004, .002)], (x, y - .008, z + .010), 14, axis=A)
def ladle(k, x, y, z, kind, m='steel_brushed'):
    k.tube(m, [(x, y, z + .004), (x, y - .012, z + .010), (x, y - .10, z + .010), (x, y - .235, z + .012)], [.0024, .0028, .0036, .0030], 8)
    if kind == 'ladle': q = np.linspace(0, math.pi / 2, 7); k.lathe(m, [(.036 * math.sin(a), -.036 * math.cos(a)) for a in q] + [(.034 * math.sin(a), -.034 * math.cos(a)) for a in q[::-1]], (x, y - .262, z + .040), 18, axis=np.array([X, norm(v3(0, .5, .9)), norm(v3(0, -.9, .5))]))
    elif kind == 'turner': k.obox(m, (x, y - .275, z + .014), [X, Y, Z], (.034, .045, .0012), .001); [k.obox('soot', (x + i * .017, y - .275, z + .0154), [X, Y, Z], (.0028, .032, .0002)) for i in (-1, 0, 1)]
    else:
        for i in range(6): a = i * math.pi / 6; k.tube(m, [(x + math.cos(a) * .026 * math.sin(t), y - .235 - .105 * (1 - math.cos(t)) / 2, z + .012 + math.sin(a) * .026 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 17)], .0011, 5, cap=False)

def kitchen(k):
    """Laid out in the kitchen run's own space: x along the wall, z = 0 at the wall, worktop at .9."""
    H = .902; k.node = 'Fine'; r = k.rng
    # A brass rail under the open shelves with pans and tools
    y = 1.425; k.tube('brass', [(2.90, y, .045), (3.98, y, .045)], .0075, 12); [k.lathe('brass', [(0, 0), (.0135, .002), (.0135, .012), (.006, .018), (0, .019)], (x, y, .045), 14, axis=np.array([Y, X * s, -Z * s])) for x, s in ((2.90, -1), (3.98, 1))]
    for x in (3.02, 3.86): k.tube('brass', [(x, y, .012), (x, y, .046)], .005, 8); k.lathe('brass', [(.016, 0), (.016, .004), (.006, .007), (0, .007)], (x, y, .012), 16, axis=np.array([X, Z, -Y]))
    for x, kind in ((3.09, 'ladle'), (3.19, 'turner'), (3.29, 'whisk')): hook(k, x, y, .045, .022); ladle(k, x, y - .028, .058, kind)
    for x, s in ((3.45, .085), (3.65, .070), (3.80, .055)): hook(k, x, y, .045, .022); saucepan(k, x, y - .020, .052, s, s * .85, s * 1.9)
    # Warm strip under the lower shelf
    k.box('shelf_strip', (3.02, 1.592, .018), (3.93, 1.599, .030), 0)
    # Crock of wooden spoons beside the stove
    c = (2.88, H, .17); k.lathe('ceramic', [(0, 0), (.052, 0), (.058, .006), (.060, .13), (.064, .14), (.056, .14), (.052, .02), (0, .02)], c, 28, (.92, .86, .74)); k.lathe('ceramic', [(.0592, .085), (.0606, .087), (.0610, .100), (.0598, .102)], c, 28, (.30, .40, .42))
    for i, (a, t, s_) in enumerate(((.3, .22, 1.), (1.9, .18, .9), (3.4, .24, 1.05), (4.8, .16, .95), (5.6, .26, .85))):
        d = norm(v3(math.cos(a) * t, 1, math.sin(a) * t)); p = np.array(c) + Y * .03 + v3(math.cos(a), 0, math.sin(a)) * .012; L = .24 * s_; w = norm(np.cross(d, Z)); n = np.cross(w, d); tone = k.tint(.12, (.86, .64, .42)); k.tube('oak', [p, p + d * L], [.0052, .0060], 7, tone)
        g = np.linspace(0, 1, 9); hw = .024 * np.sin(np.pi * np.clip(g * .86 + .06, 0, 1)) ** .7; k.sheet('oak', [[p + d * (L - .004 + .075 * q) + w * h * e + n * (.004 - .007 * e * e) * -1 for e in np.linspace(-1, 1, 7)] for q, h in zip(g, hw)], tone, two_sided=True)
    # Oil, salt and the bread that belongs in the basket
    tw.bottle(k, (2.98, H, .115), 'tall', .030, .27, (.70, .80, .40), (.72, .62, .10), .62); k.lathe('ceramic', [(0, 0), (.036, 0), (.040, .01), (.034, .06), (.020, .078), (0, .080)], (3.07, H, .20), 22, (.96, .94, .88))
    for (dx, dz), a, l, w in (((-.010, .062), .44, .29, .078), ((.0, -.005), .40, .30, .074), ((.012, -.068), .47, .28, .076), ((.02, .03), .62, .27, .080)): tw.loaf(k, (3.72 + dx, H + (.022 if l != .27 else .078), .25 + dz), l, w, .066, v3(math.cos(a), 0, -math.sin(a)), k.tint(.10, (.42, .20, .075)))
    # Tea towel over the front of the sink, and soap by the taps
    F = .652; cloth(k, 'linen', [(F - .10, H - .085), (F - .046, H - .02), (F - .034, H + .013), (F - .018, H + .017), (F + .004, H + .010)] + [(F + .007 + .004 * math.sin(q * 4), H - .02 - .27 * q) for q in np.linspace(0, 1, 9)], 1.24, .21, (.94, .90, .80), [(.10, .05, (.34, .42, .33)), (.18, .02, (.34, .42, .33)), (.82, .02, (.34, .42, .33)), (.90, .05, (.34, .42, .33))])
    k.lathe('bottle_glass', [(0, 0), (.029, 0), (.030, .004), (.030, .10), (.024, .118), (.011, .126), (.011, .138)], (.88, H, .075), 20, (.62, .34, .12)); k.tube('brass', [(.88, H + .138, .075), (.88, H + .166, .075), (.88, H + .170, .105), (.88, H + .164, .112)], .0036, 7)

def hall(k):
    """What hangs on the hall bench, in the bench's own space."""
    k.node = 'Fine'; hx = lambda i: -.42 + .21 * i
    # Straw hat on the second hook, tilted against the panelling
    t = .16; A = np.array([X, norm(v3(0, math.sin(t), math.cos(t))), norm(v3(0, -math.cos(t), math.sin(t)))]); c = (hx(1), 1.40, .052)
    prof = [(.185, .012), (.170, .004), (.135, .000), (.098, .006), (.094, .030), (.088, .082), (.070, .102), (.030, .108), (0, .107)]; k.lathe('jute', prof, c, 40, (1.55, 1.42, 1.12), axis=A, uvs=.8); k.lathe('jute', [(r, h - .003) for r, h in prof[::-1]], c, 40, (.9, .8, .6), axis=A, uvs=.8); k.lathe('linen', [(.0985, .009), (.0965, .034)], c, 40, (.30, .13, .09), axis=A)
    for part in range(len(k.parts[('Fine', 'jute')])):      # the plait runs round in one spiral from the crown to the brim
        V, N, UV, C, F = k.parts[('Fine', 'jute')][part]; q = (V - np.array(c)) @ A.T; a = np.arctan2(q[:, 2], q[:, 0]); R = np.clip((np.hypot(q[:, 0], q[:, 2]) + .10 - np.clip(q[:, 1], 0, .1)) / .29, .02, .98); k.parts[('Fine', 'jute')][part] = (V, N, .5 + .40 * np.c_[R * np.cos(a), R * np.sin(a)], C, F)
    # Knitted scarf looped over the third hook, fringed ends hanging unevenly
    x = hx(2)
    for q, (dx, l, z) in enumerate(((-.030, .62, .060), (.030, .50, .082))):
        n = 13; G = np.array([[(x + dx * min(1, .3 + t_ * 2) + (u - .5) * .115 * (.55 + .45 * min(1, t_ * 3)) + .010 * math.sin(t_ * 5 + q), 1.497 - l * t_, z + .012 * math.sin(u * 9 + q) + .006 * math.sin(t_ * 7)) for u in np.linspace(0, 1, n)] for t_ in np.linspace(0, 1, 15)])
        for i in range(14): band = (.98, .92, .80) if i in (10, 12) else (.36, .43, .33); k.sheet('wool', G[i:i + 2], band, np.stack(np.meshgrid(np.linspace(0, .12, n), [l * i / 14, l * (i + 1) / 14]), -1) * 3, two_sided=True)
        for p in G[-1][::1]: k.tube('wool', [p, p + v3(k.rng.uniform(-.004, .004), -.022, 0), p + v3(k.rng.uniform(-.006, .006), -.048, 0)], .0022, 4, (.36, .43, .33))
    k.sheet('wool', [[(x - .034 + .068 * u, 1.500 + .012 * math.sin(math.pi * u) - .006 * abs(v), .072 + .018 * v) for u in np.linspace(0, 1, 9)] for v in (-1, 0, 1)], (.36, .43, .33), two_sided=True)
    # Canvas bag on the fifth
    x = hx(4) - .05; w, h, y1 = .25, .31, 1.27
    G = lambda z0, b: np.array([[(x + (u - .5) * w * (1 - .05 * math.cos(v * 3)), y1 - h * v, z0 + b * math.sin(math.pi * u) * (.35 + .65 * math.sin(math.pi * min(1, v * .9 + .1))) + .004 * math.sin(u * 14 + v * 5)) for u in np.linspace(0, 1, 13)] for v in np.linspace(0, 1, 9)])
    for z0, b in ((.036, .004), (.046, .055)): P_ = G(z0, b); k.sheet('canvas', P_, (.86, .72, .50), P_[..., [0, 1]] * 2, two_sided=True); [k.sheet('canvas', P_[i:j] + Z * .0012, (.24, .34, .26), P_[i:j][..., [0, 1]] * 2, two_sided=True) for i, j in ((5, 7),)]
    for z0 in (.040, .078): k.tube('leather', [(x - .075, y1 - .04, z0), (x - .070, y1 + .02, z0), (x - .03, y1 + .17, .072), (x, y1 + .205, .088), (x + .03, y1 + .17, .072), (x + .070, y1 + .02, z0), (x + .075, y1 - .04, z0)], .0055, 7, (1.1, .72, .46))
    for i in range(7): a = i * .9; q = v3(x - .085 + .028 * i, y1 + .0, .062 + .008 * math.sin(a)); d = norm(v3(.18 * math.sin(a * 2), 1, .16 + .1 * math.cos(a))); k.tube('rose_stem', [q - Y * .05, q + d * (.10 + .02 * math.cos(a))], .0022, 5, (.30, .36, .20)); [k.lathe('paint', [(0, 0), (.007, .006), (.0075, .014), (0, .024)], q + d * (.05 + .014 * j) + v3(math.sin(j * 2.4), 0, math.cos(j * 2.4)) * .006, 6, k.tint(.18, (.36, .28, .52))) for j in range(6)]
    # Wellingtons in the left cubby
    for s, x in ((-1, -.405), (1, -.275)):
        for i, (zc, rx, rz, y) in enumerate(()): pass
        ring = lambda y, cz, rx, rz: [(x + rx * math.cos(a), y, cz + rz * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 21)]
        S_ = [ring(.080, .20, .040, .108), ring(.100, .20, .043, .112), ring(.122, .192, .042, .100), ring(.142, .168, .041, .072), ring(.162, .150, .040, .052), ring(.200, .143, .041, .046), ring(.290, .140, .047, .052), ring(.340, .140, .050, .055)]
        k.sheet('rubber', S_, (.09, .17, .12), flip=True, two_sided=True); k.sheet('rubber', [ring(.062, .20, .043, .113), ring(.082, .20, .044, .114)], (.30, .24, .17), flip=True, two_sided=True); k.sheet('soot', [ring(.300, .140, .046, .051), ring(.300, .140, .001, .001)], two_sided=True); k.tube('rubber', ring(.340, .140, .050, .055), .0030, 6, (.13, .23, .17), cap=False)

def place_setting(k, a, r, tint, d=.36):
    """One place at a round table, a radians round from +z."""
    o = v3(math.sin(a), 0, math.cos(a)); s = np.cross(Y, o); c = o * d; y = .003
    k.lathe('linen', [(.150, 0), (.150, .003), (0, .0032)], c, 40, tint); [k.lathe('linen', [(.140 - .001, .0031), (.140, .0036), (.136, .0036)][::-1][::-1], c, 40, (.96, .92, .82)) for _ in (0,)]
    tw.plate(k, c + Y * y, .118, (.96, .94, .87), (.36, .44, .40)); tw.bowl(k, c + Y * (y + .008), .068, .042, (.40, .50, .46)); tw.napkin(k, c - s * .150 + o * .01 + Y * .001, -o, (.62, .24, .14), (.050, .15)); tw.spoon(k, c + s * .142 + o * .07 + Y * y, -o)
def dining(k):
    """A quiet supper laid for four on the round table, with candles round the vase."""
    k.node = 'Fine'
    for i, a in enumerate((50, 140, 230, 320)): place_setting(k, math.radians(a), .4, (.74, .66, .50))
    for a, r, h in ((95, .150, .085), (185, .135, .060), (275, .150, .105), (5, .14, .05)): q = math.radians(a); p = (r * math.sin(q), 0, r * math.cos(q)); k.lathe('brass', [(0, .001), (.040, .001), (.046, .006), (.044, .008), (.038, .004), (0, .004)], p, 24); tw.candle(k, np.array(p) + Y * .004, .022, h)

def mug(k, at, c, fill, turn=0., r=.041, h=.088):
    at = np.asarray(at, float); k.touch('cup', at + Y * h * .5 - v3(math.sin(turn), 0, math.cos(turn)) * r, -v3(math.sin(turn), 0, math.cos(turn)), Y, r * 2); k.lathe('ceramic', [(0, 0), (r * .86, 0), (r * .97, .006), (r, .03), (r, h - .002), (r - .0015, h), (r - .0035, h - .002), (r - .004, .01), (0, .008)], at, 28, c); d = v3(math.sin(turn), 0, math.cos(turn)); k.tube('ceramic', [at + d * (r * a) + Y * h * b for a, b in ((.93, .82), (1.35, .86), (1.72, .66), (1.62, .36), (1.22, .20), (.95, .22))], .0052, 9, c); k.lathe('paint', [(r - .0036, h - .014), (0, h - .0135)], at, 24, fill)
def cocoa(k):
    """Two mugs of cocoa with marshmallows, on a slate each."""
    k.node = 'Fine'
    for i, (x, z, t, c) in enumerate(((0, 0, .8, (.52, .16, .10)), (.02, -.17, 2.4, (.30, .40, .34)))):
        k.lathe('slate_top', [(0, 0), (.050, 0), (.052, .002), (.052, .005), (0, .0055)][::1], (x, 0, z), 8); mug(k, (x, .0055, z), c, (.30, .15, .08), t)
        for j in range(4): a = j * 1.7 + i; k.lathe('wax', [(0, 0), (.0075, .0008), (.0082, .006), (.0070, .011), (0, .0118)], (x + .016 * math.cos(a), .074, z + .016 * math.sin(a)), 10, (1, .97, .92), axis=np.array([X, norm(v3(.3 * math.sin(a), 1, .3)), norm(v3(0, -.3, 1))]))

def yarn(k):
    """Balls of wool, a pair of needles and a started piece of knitting, sized for the wicker basket."""
    k.node = 'Fine'
    for x, y, z, r, c in ((-.075, .035, -.03, .055, (.46, .15, .08)), (.045, .035, -.045, .050, (1.05, .96, .80)), (-.015, .045, .055, .056, (.32, .40, .30)), (.095, .045, .040, .046, (.60, .44, .20)), (.015, .100, -.005, .050, (.34, .42, .50))):
        ball(k, 'wool', (x, y, z), r, c)
        for i in range(9): n = norm(k.rng.normal(size=3)); u = norm(np.cross(n, v3(.3, 1, .2))); w = np.cross(n, u); o = k.rng.uniform(-.35, .35); q = math.sqrt(1 - o * o); k.tube('wool', [np.array((x, y + r, z)) + (n * o + (u * math.cos(t) + w * math.sin(t)) * q) * r * 1.012 for t in np.linspace(0, 2 * math.pi, 19)], .0022, 4, np.array(c) * k.rng.uniform(.8, 1.15), cap=False)
    for a, b in (((-.03, .12, .05), (.16, .27, -.05)), ((.05, .11, .06), (-.10, .28, -.03))): k.tube('oak', [a, b], [.0026, .0030], 6, (1, .8, .55)); ball(k, 'oak', np.array(b) - Y * .004, .0065, (.8, .5, .3), sides=8)

def fairy_lights(k):
    """A string of tiny bulbs swagged between the attic's collar ties, once over the bed and once towards the window. World positions."""
    k.node = 'Lights'; r = k.rng
    for z, sag in ((-4.92, .22), (-2.02, .17)):
        P = [(-3.05, 5.60, z), (-2.55, 5.845, z), (-.95, 5.845, z), (.95, 5.845, z), (2.55, 5.845, z), (3.05, 5.60, z)]; W = []
        for a, b in zip(P[:-1], P[1:]): a, b = np.array(a), np.array(b); L = np.linalg.norm(b - a); n = max(4, int(L / .11)); q = np.linspace(0, 1, n, endpoint=False); W += [a + (b - a) * t - Y * sag * 4 * t * (1 - t) * min(1, L / 1.6) + Z * .012 * math.sin(t * 21) for t in q]
        W.append(np.array(P[-1])); k.tube('iron', W, .0016, 4, (.8, .62, .4)); [k.lathe('brass', [(.004, 0), (.007, .003), (.004, .010)], np.array(p) + v3(0, 0, .0), 6) for p in P[1:-1]]
        for p in W[1:-1]: d = norm(v3(r.uniform(-.5, .5), -1, r.uniform(-.5, .5))); u = norm(np.cross(d, X)); k.lathe('fairy', [(.0030, .004), (.0078, .012), (.0082, .020), (.0048, .029), (0, .032)], p, 7, (r.uniform(0, 1.6), 1, 1), axis=np.array([np.cross(d, u), d, u]))

def slippers(k):
    k.node = 'Fine'
    for x, t in ((-.065, .10), (.070, -.06)):
        c, s = math.cos(t), math.sin(t); A = np.array([(c, 0, -s), Y, (s, 0, c)]); q = Kit(3); q.node = 'Fine'; out = lambda g: [((.043 + .006 * math.sin(v * 2.2)) * math.cos(a) * 1.0, .0, .125 * math.sin(a)) for a in g for v in (a,)]
        g = np.linspace(0, 2 * math.pi, 25); R = np.array(out(g)); q.sheet('leather', [R, R + Y * .012], (.62, .42, .30), flip=True, two_sided=True); q.sheet('wool', [R * [.98, 1, .98] + Y * .0122, R * [.02, 1, .02] + Y * .010], (1.05, .97, .82), two_sided=True)
        q.sheet('wool', [[(.0475 * math.cos(a) * math.sqrt(max(1 - .92 * v ** 3, 0)), .010 + .046 * math.sin(a) * math.sqrt(max(1 - v ** 2.4, 0)), .005 + .121 * v) for a in np.linspace(0, math.pi, 13)] for v in np.linspace(0, 1, 10)], (.62, .24, .14), two_sided=True); q.tube('wool', [(.047 * math.cos(a), .012 + .047 * math.sin(a), .004) for a in np.linspace(0, math.pi, 13)], .008, 7, (1.05, .97, .82)); k.merge(q, (x, 0, 0), A, 'Fine')

def ladder(k):
    """Rolling library ladder on a brass rail, in the space of the library shelves: it leans on the left-hand case."""
    k.node = 'Mesh'; W_ = (.66, .47, .34); yr, zr = 2.235, .405
    k.tube('brass', [(-.02, yr, zr), (2.02, yr, zr)], .0105, 14); [k.lathe('brass', [(0, 0), (.016, .002), (.016, .014), (0, .020)], (x, yr, zr), 14, axis=np.array([Y, X * s, -Z * s])) for x, s in ((-.02, -1), (2.02, 1))]
    for x in (.10, 1.0, 1.90): k.tube('brass', [(x, yr, .36), (x, yr, zr)], .0075, 10); k.lathe('brass', [(.024, 0), (.024, .006), (.010, .012), (0, .012)], (x, yr, .335), 16, axis=np.array([X, Z, -Y]))
    x0, hw = .52, .205; top, foot = np.array((0, 2.30, .435)), np.array((0, .075, .90)); d = norm(foot - top); n = norm(np.cross(X, d)); n = n if n[2] > 0 else -n
    for s in (-1, 1):
        o = X * (x0 + s * hw); k.beam('oak', foot + o, top + o - d * .10, .030, .075, .006, k.tint(.03, W_), up=n)
        k.tube('brass', [top + o - d * .015 + n * -.030, top + o - d * .055 - n * .032, np.array((x0 + s * hw, yr + .022, zr + .004)), np.array((x0 + s * hw, yr + .012, zr - .016)), np.array((x0 + s * hw, yr - .008, zr - .014))], .0062, 9)
        k.lathe('rubber', [(0, -.013), (.036, -.013), (.040, -.008), (.040, .008), (.036, .013), (0, .013)], foot + o + v3(s * .036, -.034, .012), 22, (.07, .065, .06), axis=np.array([Y, X, -Z])); k.lathe('brass', [(0, -.0145), (.020, -.0145), (.020, .0145), (0, .0145)], foot + o + v3(s * .036, -.034, .012), 16, axis=np.array([Y, X, -Z])); k.obox('brass', foot + o + v3(s * .018, -.010, .008), [X, d, n], (.004, .050, .018), .002)
    for i in range(7): t = (i + .75) / 7.4; p = foot + (top - foot) * t; k.obox('oak', p + X * x0 + Z * .002, [X, Y, Z], (hw - .012, .011, .047), .004, k.tint(.05, W_)); k.obox('brass', p + X * x0 + v3(0, .0115, .044), [X, Y, Z], (hw - .016, .0015, .005), .001)
    m = (top + foot) / 2 + X * x0; k.colbox('wood', m, np.array([X, d, n]), (hw + .02, np.linalg.norm(top - foot) / 2, .035))

def games(k):
    """Chalk on the rail of the pool table, and darts in the board. The origin is the middle of the table's floor."""
    k.node = 'Fine'
    for x, z, c, t in ((.42, .660, (.10, .30, .52), .3), (-.62, -.655, (.10, .30, .52), 1.0)): q = Kit(2); q.box('paint', (-.011, 0, -.011), (.011, .021, .011), .001, c); q.lathe('paint', [(.0072, .0212), (0, .0195)], sides=12, tint=(.22, .46, .70)); a = np.array([(math.cos(t), 0, -math.sin(t)), Y, (math.sin(t), 0, math.cos(t))]); k.merge(q, (x, .8152, z), a, 'Fine')
def darts(k):
    """A cork surround for the dartboard, three darts and a brass picture lamp. Centre of the board at the origin, wall on z = 0."""
    k.node = 'Mesh'; a = np.linspace(0, 2 * math.pi, 49); k.lathe('cork', [(.32, .002), (.325, .006), (.325, .018), (.320, .022), (0, .022)], (0, 0, 0), 56, (.62, .56, .48), axis=np.array([X, Z, -Y])); k.tube('walnut', [(.328 * math.cos(t), .328 * math.sin(t), .014) for t in a], .015, 10, (.72, .5, .36), cap=False)
    k.node = 'Fine'
    for x, y, u, v, c in ((.012, .020, .10, -.08, (.55, .10, .07)), (-.055, .105, -.06, -.12, (.55, .10, .07)), (.090, -.045, .14, -.05, (.55, .10, .07))):
        p = v3(x, y, .046); d = norm(v3(u, v, 1.)); k.tube('steel_brushed', [p - d * .004, p + d * .028], [.0006, .0014], 6); k.tube('brass', [p + d * .028, p + d * .034, p + d * .070, p + d * .078], [.0016, .0036, .0036, .0022], 9); k.tube('plastic', [p + d * .078, p + d * .122], .0018, 7)
        s = norm(np.cross(d, Y)); w = np.cross(s, d)
        for e in (s, w): k.sheet('paint', [[p + d * q + e * h * f for f in (-1, 0, 1)] for q, h in ((.108, .002), (.120, .017), (.142, .017), (.150, .010))], c, two_sided=True)
    k.node = 'Mesh'; k.lathe('brass', [(.030, 0), (.030, .006), (.012, .012), (0, .012)], (0, .47, 0), 18, axis=np.array([X, Z, -Y])); k.tube('brass', [(0, .47, .010), (0, .49, .06), (0, .54, .13), (0, .545, .19)], .0065, 10); g = np.linspace(-.25, math.pi + .25, 13); k.sheet('brass', [[(x, .535 + .026 * math.sin(t), .205 + .026 * math.cos(t)) for t in g] for x in np.linspace(-.16, .16, 3)], two_sided=True); [k.lathe('brass', [(0, 0), (.026, 0), (.026, .003), (0, .003)], (x, .535, .205), 18, axis=np.array([Y, X, -Z])) for x in (-.162, .159)]; k.tube('shelf_strip', [(-.145, .533, .205), (.145, .533, .205)], .008, 8)

def frame(k, i, w, h, m='walnut', t=(.70, .50, .38)):
    """A print from the second sheet, in a moulded frame with a bevelled mount."""
    k.node = 'Fine'; q = .020
    for x0, y0, x1, y1 in ((-w / 2, 0, w / 2, q), (-w / 2, h - q, w / 2, h), (-w / 2, q, -w / 2 + q, h - q), (w / 2 - q, q, w / 2, h - q)): k.box(m, (x0, y0, .002), (x1, y1, .026), .006, t)
    k.box('wax', (-w / 2 + q, q, .004), (w / 2 - q, h - q, .012), 0, (1.0, .97, .90)); mm = min(w, h) * .15; x, y0, y1 = w / 2 - mm, mm * 1.05, h - mm * .95; a = min(1, 2 * x / (y1 - y0)) / 2; b = min(1, (y1 - y0) / (2 * x)) / 2
    k.add('prints_b', [(-x, y0, .0128), (x, y0, .0128), (x, y1, .0128), (-x, y1, .0128)], [0, 1, 2, 0, 2, 3], np.broadcast_to(Z, (4, 3)), [((i + .5 + .98 * s * a) / 6, .5 - e * b) for s, e in ((-1, -1), (1, -1), (1, 1), (-1, 1))])

# --- Air: dust and steam -------------------------------------------------------------------------------------------
ROOMS = dict(  # name: (low corner, high corner, how many, lamps as (x, y, z, strength))
    living=((-3.5, .9, -6.4), (3.4, 3.1, -.6), 260, [(-.86, 1.77, -4.72, 1.5), (1.1, 2.6, -3.3, 1.2), (-.6, 2.6, -5.6, 1.2), (-2.45, 2.5, -1.62, 1.3), (-1.18, 1.79, -.58, 1.), (2.2, 1.2, -4.3, 1.8)]),
    attic=((-2.8, 3.8, -5.9), (3.4, 5.9, -.6), 220, [(-.42, 4.8, -1.45, 2.4), (0, 5.8, -1.0, 1.4), (-1.5, 4.5, -5.7, 1.1), (2.85, 4.9, -3.55, 1.2)]),
    library=((4.8, .3, -8.4), (10.4, 2.7, -3.2), 240, [(8.15, 2.1, -5.5, 2.), (9.25, .95, -8.0, 1.), (8.15, 1.05, -8.6, .8), (6.9, 2.2, -8.0, .8)]),
    game=((4.8, 3.3, -8.4), (10.4, 5.6, -3.2), 240, [(8.35, 5.1, -4.45, 2.2), (7.4, 5.3, -7.2, 1.4), (5.45, 5.2, -5.1, .9), (7.27, 4.0, -6.1, .9)]))
def motes(k, room):
    lo, hi, n, lamps = ROOMS[room]; k.node = 'Motes'; lo, hi = np.array(lo), np.array(hi); r = k.rng; P = []
    while len(P) < n:
        p = r.uniform(lo, hi); g = sum(s * .16 / (np.sum((p - np.array(l)) ** 2) + .10) for *l, s in lamps)
        if g > r.uniform(.02, .35): P.append((p, min(g, 1.)))
    V = np.array([p + v3(a, b, 0) * .004 for p, _ in P for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); F = np.array([(4 * i + a, 4 * i + b, 4 * i + c) for i in range(n) for a, b, c in ((0, 1, 2), (0, 2, 3))]); C = np.array([q for _, g in P for q in [(g, r.uniform(0, 1), r.uniform(0, 1))] for _ in range(4)])
    k.add('motes', V, F, np.broadcast_to(Z, V.shape), np.tile([(0, 0), (1, 0), (1, 1), (0, 1)], (n, 1)), C)
def wisp(k, w=.10, h=.27): k.node = 'Fine'; k.add('wisp', [(-w / 2, 0, 0), (w / 2, 0, 0), (w / 2, h, 0), (-w / 2, h, 0)], [0, 1, 2, 0, 2, 3], np.broadcast_to(Z, (4, 3)), [(0, 1), (1, 1), (1, 0), (0, 0)])
