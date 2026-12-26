"""Things for the table and the bar: plates, cutlery, glasses, bottles, bread and fruit. All stand on y = 0 at the given point."""
from kit import *

def turned(k, m, prof, at, sides=24, c=None, axes=None, uvs=1.): k.lathe(m, prof, at, sides, c, axis=axes, uvs=uvs)
def plate(k, at, r=.135, c=(.98, .97, .93), rim=None):
    turned(k, 'ceramic', [(0, .004), (r * .62, .004), (r * .66, .007), (r * .97, .020), (r, .021), (r * .985, .017), (r * .66, .001), (r * .60, 0)][::-1], at, 32, c)
    if rim: turned(k, 'ceramic', [(r * .955, .0204), (r * 1.001, .0222), (r * 1.002, .0205)][::-1], at, 32, rim)
def bowl(k, at, r=.075, h=.05, c=(.98, .97, .93), m='ceramic', sides=28):
    q = np.linspace(0, 1, 8); turned(k, m, [(0, 0), (r * .5, 0), (r * .5, .004)] + [(r * (.5 + .5 * math.sin(a * math.pi / 2)), .004 + (h - .004) * (1 - math.cos(a * math.pi / 2)) ** .8) for a in q[1:]] + [(r - .004, h)] + [((r - .005) * (math.sin(a * math.pi / 2) * .55 + .45) if a > 0 else 0, .008 + (h - .010) * (1 - math.cos(a * math.pi / 2)) ** .8) for a in q[::-1]], at, sides, c)
def wine_glass(k, at, s=1., wine=None, coupe=False, sides=20):
    """Stem, foot and a thin bowl; wine is the colour of what's in it."""
    b = [(.004, .095), (.018, .102), (.034, .122), (.040, .150), (.037, .185), (.032, .212)] if not coupe else [(.004, .105), (.020, .110), (.042, .126), (.050, .146), (.052, .160)]
    S = lambda P: [(x * s, y * s) for x, y in P]; turned(k, 'glassware', S([(.036, 0), (.036, .0015), (.010, .006), (.0042, .016), (.0036, .060)] + b), at, sides)
    k.touch('cup', np.asarray(at, float) + v3(0, .150 * s, (.040 if not coupe else .0505) * s), Z, Y, (.080 if not coupe else .101) * s)
    if wine is not None: lv = 3 if not coupe else 3; I = [(x - .0014, y + .0010) for x, y in b[:lv + 1]]; turned(k, 'liquor', S([(0, .0965 if not coupe else .1065)] + I + [(0, I[-1][1])]), at, sides, wine)
def tumbler(k, at, r=.036, h=.095, fill=None, c=None, sides=20, m='glassware'):
    turned(k, m, [(0, .0), (r * .86, 0), (r * .90, .003), (r, h), (r - .0018, h), (r * .88, .010), (0, .010)], at, sides, c)
    k.touch('cup', np.asarray(at, float) + v3(0, h * .5, r * .95), Z, Y, r * 1.9)
    if fill is not None: turned(k, 'liquor', [(0, .0105), (r * .87, .0105), (r * .93, h * .62), (0, h * .62)], at, sides, fill)
def fork(k, at, d, m='steel_brushed'):
    """Lies along d (unit vector in the plane of the table), handle first."""
    r = np.cross(Y, d); at = np.asarray(at, float) + Y * .002; q = lambda a, w, y=0.: [at + d * a - r * w / 2 + Y * y, at + d * a + r * w / 2 + Y * y]
    k.sheet(m, [q(0, .015), q(.03, .012, .002), q(.10, .006, .006), q(.125, .010, .005), q(.14, .023, .002), q(.152, .024, .001)])
    for i in range(4): o = r * (i - 1.5) * .0064; k.sheet(m, [[at + d * .152 + o - r * .0019 + Y * .001, at + d * .152 + o + r * .0019 + Y * .001], [at + d * .175 + o - r * .0017 + Y * .003, at + d * .175 + o + r * .0017 + Y * .003], [at + d * .197 + o - r * .0008 + Y * .008, at + d * .197 + o + r * .0008 + Y * .008]])
def knife(k, at, d, m='steel_brushed'): r = np.cross(Y, d); at = np.asarray(at, float) + Y * .004; k.obox(m, at + d * .045, [r, Y, d], [.0065, .0035, .045], .002); k.obox(m, at + d * .155 + r * .002, [r, Y, d], [.0085, .0009, .066], .0008)
def spoon(k, at, d, m='steel_brushed'):
    r = np.cross(Y, d); at = np.asarray(at, float) + Y * .002; q = lambda a, w, y=0.: [at + d * a - r * w / 2 + Y * y, at + d * a + Y * (y - w * .16), at + d * a + r * w / 2 + Y * y]
    k.sheet(m, [q(0, .014), q(.03, .011, .002), q(.10, .006, .005), q(.13, .012, .005), q(.145, .031, .006), q(.165, .038, .007), q(.185, .028, .007), q(.193, .008, .006)])
def napkin(k, at, d, c=(.62, .70, .58), size=(.075, .20)):
    """Folded linen, slightly soft, long side along d."""
    r = np.cross(Y, d); at = np.asarray(at, float); w, l = size
    for i in range(3): n = 6; G = [[at + r * (u - .5) * w * (1 - .02 * i) + d * (v * l + .002 * i) + Y * (.0025 + .0045 * i + .0022 * math.sin(v * 5 + i + u * 2) * (1 if 0 < v < 1 else .2)) for u in np.linspace(0, 1, 4)] for v in np.linspace(0, 1, n)]; k.sheet('linen', G, k.tint(.03, c)); E = [[p, p - Y * .004] for p in ([g[0] for g in G])]; k.sheet('linen', E, c, flip=True); E = [[g[-1], g[-1] - Y * .004] for g in G]; k.sheet('linen', E, c); k.sheet('linen', [[p, p - Y * .004] for p in G[0]], c)
def candle(k, at, r=.03, h=.10, lit=True):
    turned(k, 'wax', [(0, 0), (r, 0), (r, h - .004), (r - .003, h), (r * .7, h - .003), (0, h - .006)], at, 18); p = np.asarray(at, float) + Y * h; k.tube('iron', [p - Y * .006, p + Y * .007], .0011, 5)
    if lit: turned(k, 'flame', [(0, .004), (.0045, .011), (.0052, .017), (.0028, .027), (0, .037)], p, 8)
def citrus(k, at, r=.034, c=(1.30, .98, .16), long=1.18, axes=None):
    """Lemon, lime or orange, lying down."""
    P = [(0, -long - .10), (.10, -long - .06), (.16, -long + .03)] if long > 1.05 else [(0, -long)]
    P += [(math.sin(a), -long * math.cos(a)) for a in np.linspace(.32, math.pi - .32 if long > 1.05 else math.pi - .1, 10)] + ([(.16, long - .03), (.10, long + .05), (0, long + .08)] if long > 1.05 else [(0, long)])
    A = np.eye(3) if axes is None else np.asarray(axes); k.lathe('peel', [(x * r, y * r) for x, y in P], np.asarray(at, float) + Y * r, 18, c, axis=A)
def wedge(k, at, r=.030, c=(1.30, .98, .16)):
    """A cut half, face up."""
    turned(k, 'peel', [(0, 0), (r * .5, r * .12), (r * .86, r * .5), (r, r), (r * .90, r * 1.01)], at, 18, c); turned(k, 'peel', [(r * .90, r * 1.01), (0, r * 1.0)], at, 18, (1.5, 1.45, 1.1)); p = np.asarray(at, float) + Y * (r * 1.012)
    for i in range(9): a, b = i * 2 * math.pi / 9 + .06, (i + 1) * 2 * math.pi / 9 - .06; e = lambda t, q: p + v3(math.cos(t), 0, math.sin(t)) * q * r; k.add('peel', [e((a + b) / 2, .10), e(a, .78), e((a + b) / 2, .84), e(b, .78)], [(0, 2, 1), (0, 3, 2)], None, None, np.array(c) * 1.05)
def loaf(k, at, l=.30, w=.12, h=.085, d=X, c=(.60, .34, .15)):
    r = np.cross(Y, d); at = np.asarray(at, float); G = []
    for u in np.linspace(0, 1, 26):
        e = max(math.sin(math.pi * np.clip(u, .012, .988)), 0) ** .42; s_ = 1 + .03 * math.sin(u * 40); G.append([at + d * (u - .5) * l + r * math.cos(a) * w / 2 * e * s_ + Y * (h * .30 + max(math.sin(a), -.42) * h * .70 * e * s_ * (1 + .10 * (abs(math.sin(u * math.pi * 5)) < .28))) for a in np.linspace(0, 2 * math.pi, 19)])
    n = k.rng.uniform(.85, 1.1, (26, 19, 1)); top = np.clip(np.sin(np.linspace(0, 2 * math.pi, 19)), 0, 1)[None, :, None]; cut = (np.abs(np.sin(np.linspace(0, 1, 26) * math.pi * 5)) < .28)[:, None, None]; C = np.array(c) * (.75 + .55 * top) * n; C = np.where(cut & (top > .55), np.array([1.05, .82, .52]) * n, C); G = np.array(G); I = np.arange(26 * 19).reshape(26, 19); F = np.concatenate([np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:]], -1).reshape(-1, 3), np.stack([I[:-1, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 3)])
    V = G.reshape(-1, 3); N = smooth_normals(V, F); ok = ((V - V.mean(0)) * N).sum() > 0; k.add('crust', V, F if ok else F[:, ::-1], N if ok else -N, V[:, [0, 2]] * 4, C.reshape(-1, 3))
def leaves(k, at, r, h, n=60, c=(.16, .30, .08), m='paint'):
    """A heap of salad leaves."""
    for i in range(n):
        a, q = k.rng.uniform(0, 2 * math.pi), math.sqrt(k.rng.uniform(0, 1)); p = np.asarray(at, float) + v3(math.cos(a) * r * q * .8, h * (1 - q ** 2) * k.rng.uniform(.6, 1.), math.sin(a) * r * q * .8); b = k.rng.uniform(0, 6.3); d = norm(v3(math.cos(b), k.rng.uniform(-.1, .5), math.sin(b))); e = norm(np.cross(d, Y)); up = np.cross(e, d); s_ = k.rng.uniform(.018, .034)
        G = [[p + d * u * s_ * 1.7 + e * w * s_ * .55 * math.sin(math.pi * min(u * .8 + .12, 1)) + up * s_ * (.30 * w * w + .12 * math.sin(u * 7 + i)) for w in (-1, 0, 1)] for u in np.linspace(0, 1, 5)]; k.sheet(m, G, k.tint(.25, c) * (1.35 if i % 4 == 0 else 1), two_sided=True)

# --- Bottles: outline as (radius, height) in fractions of the body radius and full height ---------------------------
SHAPES = dict(wine=[(.0, .0), (.94, .0), (1., .015), (1., .60), (.93, .66), (.62, .72), (.40, .77), (.36, .82), (.355, .955), (.41, .957), (.41, .985), (.36, 1.), (.0, 1.)], round=[(0, 0), (.92, 0), (1., .02), (1., .58), (.96, .64), (.70, .71), (.40, .75), (.34, .79), (.33, .93), (.40, .935), (.40, .975), (0, .98)],
    tall=[(0, 0), (.95, 0), (1., .012), (1., .68), (.90, .73), (.50, .78), (.38, .81), (.36, .94), (.42, .945), (.42, .98), (0, .985)], squat=[(0, 0), (.90, 0), (1., .03), (1.02, .30), (.98, .52), (.80, .62), (.44, .69), (.30, .74), (.29, .92), (.38, .925), (.38, .97), (0, .975)], flask=[(0, 0), (.80, 0), (.96, .05), (1., .25), (.94, .48), (.70, .62), (.38, .70), (.30, .76), (.30, .93), (.40, .935), (.40, .98), (0, .985)])
def bottle(k, at, shape='round', r=.038, h=.30, glass=(.8, .85, .82), liquor=(.60, .26, .06), level=.55, label=None, cap='cork', turn=0., rect=None, sides=22, lr=(.16, .50), square=False):
    """Glass outside, liquid inside, a wrapped paper label and a stopper. rect is the label's place on the label sheet."""
    pr = np.array(SHAPES[shape]) * [r, h]; at = np.asarray(at, float); a = math.pi / 4; ax = None
    turned(k, 'bottle_glass', pr, at, 4 if square else sides, glass, ax)
    if liquor is not None:
        q = np.array([p for p in pr if p[1] <= h * level] + [(np.interp(h * level, pr[:, 1], pr[:, 0]), h * level)]); q[:, 0] = np.maximum(q[:, 0] - .0028, 0); q[0, 1] = q[1, 1] = .006; q = np.vstack([q, (0, h * level)]); turned(k, 'liquor', q, at, sides, liquor)
    top = pr[-1, 1]; nr = np.interp(h * .95, pr[:, 1], pr[:, 0])
    if cap == 'cork': turned(k, 'cork', [(0, top - .004), (nr * .86, top - .004), (nr * .92, top + .012), (nr * .80, top + .015), (0, top + .015)], at, 14)
    elif cap == 'stopper': turned(k, 'walnut', [(0, top - .002), (nr * 1.25, top - .002), (nr * 1.35, top + .004), (nr * 1.30, top + .018), (nr * .9, top + .022), (0, top + .023)], at, 16, (.7, .5, .36))
    elif cap == 'spout': turned(k, 'steel_brushed', [(nr * .8, top - .004), (nr * .95, top), (nr * .55, top + .010), (.0035, top + .016)], at, 12); k.tube('steel_brushed', [at + Y * (top + .014), at + Y * (top + .030), at + v3(math.sin(turn) * .012, top + .050, math.cos(turn) * .012)], .0033, 8)
    else: c = cap if isinstance(cap, tuple) else (.5, .08, .06); turned(k, 'foil', [(nr * 1.04, h * .84 if shape == 'wine' else h * .94), (nr * 1.06, top - .006), (nr * 1.12, top - .002), (nr * 1.05, top + .002), (0, top + .003)], at, 16, c)
    if rect:
        x, y, w, hh = rect; y0, y1 = h * lr[0], h * lr[1]; rr = max(np.interp(np.linspace(y0, y1, 5), pr[:, 1], pr[:, 0])) + .0006; arc = min((y1 - y0) * (w * LABEL[0]) / (hh * LABEL[1]) / rr, 3.0); n = 12; t = np.linspace(-arc / 2, arc / 2, n + 1); V = [at + v3(math.sin(q + turn) * rr, yy, math.cos(q + turn) * rr) for yy in (y0, y1) for q in t]; N = [v3(math.sin(q + turn), 0, math.cos(q + turn)) for _ in (0, 1) for q in t]; U = [(x + w * i / n, y + hh * (1 - v)) for v in (0, 1) for i in range(n + 1)]; j = np.arange(n); k.add('labels', V, np.concatenate([np.stack([j, j + 1, j + n + 2], 1), np.stack([j, j + n + 2, j + n + 1], 1)]), N, U)
LABEL = (2048, 2048)
def jug(k, at, r=.062, h=.20, c=None, fill=None, turn=0.):
    at = np.asarray(at, float); m = 'glassware' if c is None else 'ceramic'; P = [(0, 0), (r * .88, 0), (r, h * .10), (r * 1.02, h * .35), (r * .80, h * .70), (r * .70, h * .86), (r * .80, h)]; turned(k, m, P + [(r * .77, h), (r * .67, h * .86), (r * .77, h * .70), (r * .98, h * .35), (0, h * .03)], at, 26, c); d = v3(math.sin(turn), 0, math.cos(turn)); k.tube(m, [at + d * r * q + Y * h * y for q, y in ((.72, .90), (1.15, .93), (1.50, .78), (1.48, .52), (1.20, .34), (.98, .30))], .0065, 10, c)
    if fill is not None: turned(k, 'liquor', [(0, h * .035), (r * .86, h * .04), (r * .97, h * .35), (r * .80, h * .62), (0, h * .62)], at, 24, fill)
