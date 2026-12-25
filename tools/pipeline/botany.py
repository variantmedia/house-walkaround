"""Houseplants, built leaf by leaf. Every vertex says how it hangs together, for shaders/plants:
colour r = how far along its own stalk or bough it sits, g = ambient occlusion, b = which stalk, a = which leaf and how far along that."""
from kit import *
import leafpaint as LP
LEAF, SOFT = 'house_leaf', 'house_soft'
pack = leafcode
def blade(k, cell, p, d, up, L, W, twig=0., ao=1., ph=0., attach=0., bend=.6, fold=.12, n=6, m=4, wave=0., rnd=None, mat=LEAF, lift=0., twist=0.):
    """A leaf from p along d, its upper side towards up. bend: how far it droops from end to end, in radians."""
    rnd = k.rng.random() if rnd is None else rnd; d = norm(d); up = np.asarray(up, float); up = up - d * (up @ d); up = norm(up if np.linalg.norm(up) > .05 else np.cross(d, v3(.3, .2, .9))); r = norm(np.cross(d, up)); u0, u1, v0, v1 = LP.uv(cell); t = np.linspace(0, 1, n + 1); s = np.maximum(t - attach, 0) / (1 - attach); th = bend * s ** 1.25 - lift; ds = L / n; c = np.zeros((n + 1, 3)); D = d * np.cos(th)[:, None] - up * np.sin(th)[:, None]; Nn = up * np.cos(th)[:, None] + d * np.sin(th)[:, None]
    for i in range(1, n + 1): c[i] = c[i - 1] + (D[i] + D[i - 1]) / 2 * ds
    c -= np.array([np.interp(attach, t, c[:, q]) for q in range(3)]); q = np.linspace(-1, 1, m + 1); pw = k.rng.uniform(0, 6.28); V, UV, C = [], [], []
    for i in range(n + 1):
        tw = twist * s[i]; R = r * math.cos(tw) + Nn[i] * math.sin(tw); M = Nn[i] * math.cos(tw) - r * math.sin(tw)
        for j in range(m + 1): a = abs(q[j]); V.append(p + c[i] + R * q[j] * W / 2 * (1 - abs(fold) * .3) + M * (a * W / 2 * fold + wave * W * a ** 2 * math.sin(t[i] * 13 + pw + q[j] * 1.5))); UV.append((u0 + (u1 - u0) * (q[j] + 1) / 2, v0 + (v1 - v0) * t[i])); C.append((twig, ao * (.80 + .20 * a), ph, pack(rnd, s[i] * (.8 + .2 * a))))
    I = np.arange((n + 1) * (m + 1)).reshape(n + 1, m + 1); F = np.concatenate([np.stack([I[:-1, :-1], I[:-1, 1:], I[1:, 1:]], -1).reshape(-1, 3), np.stack([I[:-1, :-1], I[1:, 1:], I[1:, :-1]], -1).reshape(-1, 3)]); V = np.array(V); N = smooth_normals(V, F)
    if (N * np.repeat(Nn, m + 1, 0)).sum() < 0: F, N = F[:, ::-1], -N
    k.add(mat, V, F, N, UV, np.array(C), anchor=p); return p + c[-1]
def stalk(k, path, radius, twig=(0., 0.), ao=(.6, 1.), ph=0., cell='stem', sides=6, mat=LEAF):
    q = Kit(1); P = np.asarray(path, float); q.tube('x', P, radius, sides, cap=False); V, N, UV, _, F = q.parts[('Main', 'x')][0]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.repeat(L / L[-1], sides + 1); u0, u1, v0, v1 = LP.uv(cell); _, _, w, h = LP.CELLS[cell]
    k.add(mat, V, F, N, np.c_[u0 + (u1 - u0) * (.1 + .8 * np.abs(np.tile(np.linspace(-1, 1, sides + 1), len(P)))), v0 + (v1 - v0) * np.clip(t * L[-1] * 1.4, 0, 1)], np.c_[twig[0] + (twig[1] - twig[0]) * t ** 1.3, ao[0] + (ao[1] - ao[0]) * t, np.full(len(V), ph), np.full(len(V), pack(.5, 0))])
def arc(p, d, L, sag, n=8, late=1.2):
    """A stalk that leaves p along d and droops by sag radians over its length."""
    p, d = np.asarray(p, float), norm(d); out = [p]; side = np.cross(d, Y); side = norm(side) if np.linalg.norm(side) > .02 else X; down = norm(np.cross(side, d) * -1) if np.cross(side, d)[1] > 0 else norm(np.cross(side, d))
    for i in range(1, n + 1): a = sag * ((i - .5) / n) ** late; out.append(out[-1] + (d * math.cos(a) + down * math.sin(a)) * L / n)
    return np.array(out)
def polar(a, e): return v3(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e))

# --- pots -----------------------------------------------------------------------
def earth(k, y, r): k.lathe('soil', [(r, y - .012), (r * .75, y + .002), (r * .4, y + .008), (0, y + .012)], sides=20, tint=(.62, .55, .5))
def clay(k, r, h, at=(0, 0, 0), sides=32, saucer=True, tint=None):
    """Thrown terracotta: tapered wall, thick rolled rim, bloom of lime near the foot."""
    o = v3(*at); T = k.tint(.08, (1.05, 1., .95)) if tint is None else tint; y = .014 if saucer else 0
    if saucer: k.lathe('terracotta', [(0, 0), (r * .80, 0), (r * .92, .008), (r * .95, .026), (r * .90, .026), (r * .86, .014), (0, .013)], o, sides, T * .92)
    for a, b, q in ((0, .35, 1.12), (.35, .80, 1.)): k.lathe('terracotta', [(r * (.66 + .24 * t), y + h * t) for t in np.linspace(a, b, 5)], o, sides, T * q)
    k.lathe('terracotta', [(r * .90, y + h * .80), (r * .99, y + h * .805), (r * 1.01, y + h * .83), (r, y + h * .97), (r * .97, y + h), (r * .90, y + h), (r * .88, y + h * .97), (r * .87, y + h * .84)], o, sides, T); return y + h * .88
def glazed(k, r, h, tint, feet=False, at=(0, 0, 0), sides=36):
    o = v3(*at); y = .10 if feet else 0
    k.lathe('ceramic', [(0, y), (r * .62, y), (r * .78, y + h * .05), (r * .95, y + h * .28), (r, y + h * .60), (r * .97, y + h * .94), (r * .955, y + h), (r * .90, y + h), (r * .89, y + h * .82)], o, sides, tint)
    if feet:
        for i in range(4): a = math.pi / 4 + i * math.pi / 2; q = v3(math.cos(a), 0, math.sin(a)); k.beam('walnut', o + q * r * .92, o + q * r * .80 + Y * (y + h * .45), .022, .022, .004)
        for i in range(2): a = math.pi / 4 + i * math.pi / 2; q = v3(math.cos(a), 0, math.sin(a)) * r * .84; k.beam('walnut', o - q + Y * (y - .012), o + q + Y * (y - .012), .02, .022, .004)
    return y + h * .88
def basket(k, r, h, sides=28):
    """Coiled seagrass: each turn is its own rope."""
    n = int(h / .021)
    for i in range(n): t = i / (n - 1); R = r * (.80 + .20 * math.sin(min(t * 1.25, 1) * math.pi / 2)); a = np.linspace(0, 2 * np.pi, sides + 1); k.tube('linen', np.c_[np.cos(a) * R, .012 + h * t + .0015 * np.sin(a * 14 + i * 3.1), np.sin(a) * R], .0125, 5, k.tint(.12, (.86, .64, .38) if i % 6 != 4 else (.42, .30, .20)), cap=False)
    k.lathe('linen', [(0, .004), (r * .80, .004)], sides=sides, tint=(.6, .45, .3))
    for s in (-1, 1): q = np.linspace(-.42, .42, 9); k.tube('linen', np.c_[s * (r + .012 + .012 * np.cos(q * 3.6)), h + .055 * np.cos(q * 3.74) - .01, q * r * .75], .008, 6, (.62, .44, .26))
    k.lathe('linen', [(r * .93, h * .55), (r * .95, h * .92)][::-1], sides=sides, tint=(.55, .40, .25)); return h * .90
def stand(k, r, h):
    """A turned plant stand on three splayed legs."""
    T = (1, .92, .8); k.lathe('walnut', [(0, h - .024), (r * .96, h - .024), (r, h - .016), (r, h - .006), (r * .97, h), (0, h)], sides=32, tint=T); k.lathe('walnut', [(0, h - .16), (.020, h - .15), (.034, h - .12), (.022, h - .09), (.026, h - .055), (.045, h - .024)], sides=16, tint=T)
    for i in range(3): a = i * 2 * math.pi / 3 + .5; q = v3(math.cos(a), 0, math.sin(a)); k.tube('walnut', [q * .012 + Y * (h - .10), q * r * .55 + Y * h * .45, q * r * .92 + Y * .004], [.015, .013, .010], 8, T)
    return h
def hanger(k, r, h, drop, tint):
    """A pot in a knotted cord hanger. The hook is at the origin; everything swings with the plant."""
    M = 'house_hang'; y = -drop; k.lathe(M, [(0, y - h), (r * .55, y - h), (r * .84, y - h * .82), (r, y - h * .40), (r * .97, y - .01), (r * .955, y), (r * .90, y), (r * .89, y - h * .2)], sides=32, tint=tint); k.lathe(M, [(r * .9, y - h * .16), (r * .5, y - h * .1), (0, y - h * .08)], sides=20, tint=(.050, .036, .026)); c = (.72, .60, .44)
    a = np.linspace(0, 2 * np.pi, 13); k.tube(M, np.c_[.016 * np.cos(a), -.016 + .016 * np.sin(a), 0 * a], .0032, 6, (.55, .38, .16), cap=False)
    for i in range(4):
        q = i * math.pi / 2 + .4; w = v3(math.cos(q), 0, math.sin(q)); e = v3(math.cos(q + .785), 0, math.sin(q + .785)); f = v3(math.cos(q - .785), 0, math.sin(q - .785)); top = [-Y * .035, w * r * .30 - Y * drop * .42, w * r * .99 + Y * (y + .012), w * r * 1.035 + Y * (y - h * .38)]
        k.tube(M, catmull(top, 5), .0036, 5, c); knot = top[-1]; k.lathe(M, [(0, -.011), (.009, -.004), (.009, .004), (0, .011)], knot, 8, c)
        for s in (e, f): k.tube(M, catmull([knot, s * r * .90 + Y * (y - h * .80), Y * (y - h - .022)], 4), .0032, 5, c)
    k.lathe(M, [(0, -.045), (.010, -.040), (.012, -.030), (0, -.022)], (0, 0, 0), 10, c); b = v3(0, y - h - .022, 0); k.lathe(M, [(0, -.018), (.014, -.010), (.014, .006), (0, .014)], b, 10, c)
    for i in range(16): q = i * 2.4; w = v3(math.cos(q), 0, math.sin(q)); k.tube(M, [b - Y * .012, b + w * .010 - Y * .07, b + w * .016 - Y * (.13 + .02 * k.rng.random())], .0022, 4, c, cap=False)
    return y - h * .12

# --- species ----------------------------------------------------------------------
def palm(k, H=1.55, r=.17, fronds=12):
    """Parlour palm: arching fronds of narrow leaflets."""
    y = basket(k, r, .30); earth(k, y, r * .92); g = k.rng
    for i in range(fronds):
        a = i * 2.4 + g.uniform(-.2, .2); t = i / (fronds - 1); ph = g.random(); e = 1.50 - .26 * (1 - t) - .06 * g.random(); L = (H - y) * (1.16 - .44 * (1 - t)) * g.uniform(.90, 1.08); b = v3(.035 * math.cos(a), y - .01, .035 * math.sin(a)); P = arc(b, polar(a, e), L, 1.35 + .45 * (1 - t) + g.uniform(-.2, .2), 14, 2.1); stalk(k, P, np.linspace(.0085, .0022, 15), (0, 1), (.45, 1), ph); s = np.linspace(0, 1, 15); m = 19
        for j in range(m):
            q = .34 + .655 * j / (m - 1); c = np.array([np.interp(q, s, P[:, z]) for z in range(3)]); T = norm(np.array([np.interp(min(q + .04, 1), s, P[:, z]) - np.interp(q - .04, s, P[:, z]) for z in range(3)])); S = norm(np.cross(T, Y)); U = np.cross(S, T); l = .235 * (math.sin((.16 + .84 * j / m) * math.pi) ** .6 * .85 + .15) * H / 1.55
            for sg in (-1, 1): d = norm(T * (.55 + .6 * q) + S * sg + U * .10); blade(k, 'palm', c, d, U, l * g.uniform(.92, 1.06), .030 + .008 * math.sin(q * 3), q ** 1.3, .55 + .45 * q, ph, bend=.75, fold=.35, n=3, m=2)
def monstera(k, H=.98, r=.165, n=14):
    y = glazed(k, r, .27, (.40, .50, .44), feet=True); earth(k, y, r * .90); g = k.rng; stalk(k, catmull([(0, y - .02, 0), (.02, y + .07, .01), (-.01, y + .15, 0)], 4), np.linspace(.020, .013, 9), cell='stem', sides=8)
    for i in range(n):
        t = i / (n - 1); a = i * 2.4 + g.uniform(-.25, .25); ph = g.random(); e = .55 + .78 * t + g.uniform(-.06, .06); L = (H - y) * (.62 + .36 * t) * g.uniform(.88, 1.08); b = v3(0, y + .02 + .13 * t, 0); P = arc(b, polar(a, e), L, .55, 8); w = .55 + .45 * t; stalk(k, P, np.linspace(.0075, .0045, 9), (0, w), (.45, .95), ph); S = (.21 + .13 * math.sin(t * 2.6)) * g.uniform(.9, 1.1); out = v3(math.cos(a), 0, math.sin(a)); d = norm(out * .80 - Y * (.38 - .25 * t) + g.normal(0, .12, 3)); blade(k, 'monstera', P[-1], d, norm(Y * .85 + out * .55), S * 1.04, S, w, .72 + .28 * t, ph, .15, .65, -.16, 8, 6, .022)
def fiddle(k, H=1.75, r=.18, n=30):
    y = basket(k, r, .32); earth(k, y, r * .92); g = k.rng; trunk = catmull([(0, y - .02, 0), (.025, y + (H - y) * .3, .015), (-.015, y + (H - y) * .62, -.02), (.02, H - .10, 0)], 6); s = np.linspace(0, 1, len(trunk)); stalk(k, trunk, np.linspace(.014, .006, len(trunk)), (0, 0), (.6, 1), cell='wood', sides=9)
    for i in range(n):
        t = i / (n - 1); q = .26 + .74 * t ** .9; b = np.array([np.interp(q, s, trunk[:, z]) for z in range(3)]); a = i * 2.4 + g.uniform(-.2, .2); ph = g.random(); e = .05 + 1.05 * t ** 1.4 + g.uniform(-.24, .2); d = polar(a, e); P = arc(b, norm(d + Y * .5), .055, .5, 3); stalk(k, P, np.linspace(.0045, .0035, 4), (0, .25), (.6, .8), ph); S = (.31 - .10 * abs(t - .45)) * g.uniform(.85, 1.1) * (1 if t < .93 else .7); blade(k, 'fiddle', P[-1], d, norm(Y + d * .2 + g.normal(0, .30, 3)), S, S * .70, .25, .55 + .45 * min(1, t + .35), ph, 0, .95 * (1 - .4 * t), -.14, 7, 4, .032)
def fern(k, r=.13, n=54, L=.50, top=0.):
    """Boston fern: a fountain of fronds. top lifts it onto a stand."""
    y = top + clay(k, r, .19, (0, top, 0)); earth(k, y, r * .88); _fronds(k, y, n, L)
def _fronds(k, y, n, L):
    g = k.rng
    for i in range(n): t = i / (n - 1); a = i * 2.4 + g.uniform(-.2, .2); e = .30 + 1.15 * t ** .8; l = L * (1.05 - .35 * t) * g.uniform(.85, 1.12); d = polar(a, e); blade(k, 'fern', v3(.03 * math.cos(a), y - .005, .03 * math.sin(a)), d, norm(Y - d * d[1] + v3(0, .02, 0)), l, l * .27, 0, .50 + .50 * t ** .5, g.random(), 0, 1.55 + .45 * (1 - t) - .5 * t, -.22, 9, 2, .012, mat=SOFT, twist=g.normal(0, .35))
def snake(k, H=.78, r=.125, n=13):
    y = glazed(k, r, .22, (.86, .84, .78)); earth(k, y, r * .89); g = k.rng
    for i in range(n): t = i / (n - 1); a = i * 2.4; q = .070 * math.sqrt(1 - t) * r / .125; l = (H - y) * (.55 + .45 * t) * g.uniform(.88, 1.05); d = norm(v3(math.cos(a) * (.05 + .30 * (1 - t)), 1, math.sin(a) * (.05 + .30 * (1 - t)))); blade(k, 'snake_a' if i % 3 else 'snake_b', v3(q * math.cos(a), y - .01, q * math.sin(a)), d, v3(-math.cos(a + .6), 0, -math.sin(a + .6)), l, .062 * g.uniform(.85, 1.1), 0, .60 + .40 * t, g.random(), 0, -.16, .38, 8, 4, .05, twist=g.normal(0, .55))
def _vine(k, P, cell, size, step, r=.0018, ph=None, start=.0, face=None, mat=LEAF):
    """A trailing stem with leaves on alternate sides."""
    g = k.rng; ph = g.random() if ph is None else ph; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; stalk(k, P, np.linspace(r * 1.5, r * .8, len(P)), (0, 1), (.7, 1), ph, sides=4); c = P[:, [0, 2]].mean(0); s = start; i = 0
    while s < L[-1]:
        t = s / L[-1]; p = np.array([np.interp(s, L, P[:, z]) for z in range(3)]); T = norm(np.array([np.interp(min(s + .02, L[-1]), L, P[:, z]) - np.interp(max(s - .02, 0), L, P[:, z]) for z in range(3)])); o = face if face is not None else norm(v3(p[0], 0, p[2])) if np.hypot(p[0], p[2]) > .02 else X; S = np.cross(T, o); S = norm(S) if np.linalg.norm(S) > .05 else X; sg = -1 if i % 2 else 1; d = norm(S * sg * .75 + o * .55 - Y * .30 * (abs(T[1]) > .5) + Y * .3 * (abs(T[1]) <= .5) + g.normal(0, .16, 3)); q = p + d * size * .42; w = t ** 1.3; stalk(k, [p, (p + q) / 2 + Y * size * .08, q], .0011, (w, w), (.8, .9), ph, sides=3); z = size * g.uniform(.62, 1.18) * (1.10 - .45 * t); blade(k, cell, q, norm(d * .75 - Y * .65), norm(o + Y * .5 + g.normal(0, .15, 3)), z, z * (.86 if cell != 'ivy' else 1.), w, .72 + .28 * g.random(), ph, .15 if cell != 'ivy' else .22, .45, -.10, 4, 2, .02, mat=mat); s += step * g.uniform(.6, 1.55) * (1 - .25 * t); i += 1
def _crown(k, y, r, cell, n, size, mat=LEAF):
    g = k.rng
    for i in range(n): a = i * 2.4; t = i / n; e = .25 + 1. * t; ph = g.random(); P = arc(v3(.02 * math.cos(a), y, .02 * math.sin(a)), polar(a, e), r * g.uniform(.7, 1.15), .6, 4); stalk(k, P, .0016, (0, .5), (.5, .9), ph, sides=4); z = size * g.uniform(.8, 1.2); out = v3(math.cos(a), 0, math.sin(a)); blade(k, cell, P[-1], norm(out - Y * .25 + g.normal(0, .15, 3)), norm(Y + out * .4), z, z * (.86 if cell != 'ivy' else 1.), .5, .65 + .35 * t, ph, .15 if cell != 'ivy' else .22, .5, -.10, 4, 2, .02, mat=mat)
def pothos_hanging(k, drop=.52, r=.115, vines=9):
    y = hanger(k, r, .15, drop, (.82, .76, .66)); g = k.rng; _crown(k, y, r * 1.15, 'pothos', 16, .105)
    for i in range(vines): a = i * 2.4; o = v3(math.cos(a), 0, math.sin(a)); L = .30 + .72 * g.random() ** 1.6; rim = -drop + .012; _vine(k, catmull([o * .03 + Y * y, o * r * .75 + Y * (rim + .015), o * (r + .022) + Y * (rim - .02), o * (r + .035 + .02 * g.random()) + Y * (rim - L * .45), o * (r + .02) + v3(g.normal(0, .02), rim - L, g.normal(0, .02))], 6), 'pothos', .092, .060, start=r * .9)
def _trail(k, cell, size, step, y, r, vines, edge, fall, spread, mat=LEAF):
    """Vines that run out over the shelf, forward to its edge and down."""
    g = k.rng
    for i in range(vines): u = (i + .5) / vines * 2 - 1; x = u * spread + g.normal(0, .02); L = fall * (.25 + .80 * g.random() ** 1.3); a = u * 1.0; _vine(k, catmull([(math.sin(a) * .03, y, math.cos(a) * .03), (math.sin(a) * r * .8, y + .025, math.cos(a) * r * .8), (math.sin(a) * (r + .03) * .9 + x * .2, y * .55, math.cos(a) * (r + .02)), (x * .8, .022, edge * .85), (x, .008, edge + .020), (x + g.normal(0, .02), -L * .5, edge + .030), (x + g.normal(0, .035), -L, edge + .022)], 5), cell, size, step, start=r * .8, face=Z, mat=mat)
def pothos_shelf(k): y = glazed(k, .085, .125, (.36, .44, .48)); earth(k, y, .075); _crown(k, y, .11, 'pothos', 14, .092); _trail(k, 'pothos', .080, .055, y, .085, 7, .15, .85, .24)
def ivy_shelf(k): y = clay(k, .068, .105); earth(k, y, .058); _crown(k, y, .085, 'ivy', 16, .052, SOFT); _trail(k, 'ivy', .048, .034, y, .068, 9, .115, .55, .20, SOFT)
def heart_shelf(k): y = clay(k, .078, .12, tint=v3(.95, .88, .84)); earth(k, y, .068); _crown(k, y, .11, 'heart', 15, .085); _trail(k, 'heart', .070, .050, y, .078, 6, .14, .62, .22)
def spider_hanging(k, drop=.55, r=.11):
    y = hanger(k, r, .14, drop, (.50, .60, .58)); g = k.rng
    def tuft(p, n, L, w, ph0, twig):
        for i in range(n): t = i / n; a = i * 2.4 + ph0; e = .35 + 1.0 * t; blade(k, 'spider', p + v3(.012 * math.cos(a), 0, .012 * math.sin(a)), polar(a, e), Y, L * g.uniform(.75, 1.1), w, twig, .55 + .45 * t, ph0 if twig else g.random(), 0, 1.75 - .5 * t, .30, 7, 2, twist=g.normal(0, .3))
    tuft(v3(0, y, 0), 44, .40, .017, 0., 0.)
    for i in range(5): a = i * 2.4 + .6; ph = g.random(); P = arc(v3(0, y, 0), polar(a, .75), g.uniform(.42, .72), 2.5, 9); stalk(k, P, .0014, (0, 1), (.6, 1), ph, sides=4); tuft(P[-1], 11, .115, .008, ph, 1.)
def calathea(k, H=.50, r=.10, n=19):
    y = glazed(k, r, .165, (.78, .46, .32)); earth(k, y, r * .89); g = k.rng
    for i in range(n): t = i / (n - 1); a = i * 2.4 + g.uniform(-.2, .2); ph = g.random(); e = .55 + .85 * t; L = (H - y) * (.55 + .35 * t) * g.uniform(.85, 1.1); P = arc(v3(.02 * math.cos(a), y, .02 * math.sin(a)), polar(a, e), L, .35, 6); w = .8; stalk(k, P, np.linspace(.0032, .0022, 7), (0, w), (.45, .95), ph, sides=5); S = .155 * g.uniform(.8, 1.15); o = v3(math.cos(a), 0, math.sin(a)); blade(k, 'calathea', P[-1], norm(o * .9 + Y * (.35 * t - .05) + g.normal(0, .1, 3)), norm(Y + o * .35), S, S * .60, w, .62 + .38 * t, ph, 0, .75, -.14, 6, 4, .035)
def violet(k):
    y = clay(k, .058, .082); earth(k, y, .05); g = k.rng
    for i in range(20): t = i / 19; a = i * 2.4; ph = g.random(); P = arc(v3(.008 * math.cos(a), y, .008 * math.sin(a)), polar(a, .22 + .75 * t), .058 * (1.15 - .55 * t), .5, 4); stalk(k, P, .0022, (0, .5), (.5, .9), ph, sides=4, mat=SOFT); z = .056 * (1.1 - .45 * t); o = v3(math.cos(a), 0, math.sin(a)); blade(k, 'violet', P[-1], norm(o + Y * (.5 * t - .12)), norm(Y + o * .2), z, z * .92, .5, .65 + .35 * t, ph, .08, .5, -.18, 4, 2, .02, mat=SOFT)
    for i in range(13):
        a = i * 2.4; ph = g.random(); P = arc(v3(0, y, 0), polar(a, 1.25 - .035 * i), .070 + .012 * (i % 3), .3, 4); stalk(k, P, .0011, (0, 1), (.6, 1), ph, sides=3, mat=SOFT); c = P[-1]; n = norm(polar(a, .85)); s1 = norm(np.cross(n, v3(.2, .1, .9))); s2 = np.cross(n, s1)
        for j in range(5): q = j * 1.2566 + ph * 6; d = s1 * math.cos(q) + s2 * math.sin(q); blade(k, 'bloom', c, norm(d + n * .35), n, .0155, .0145, 1., 1., ph, 0, .5, .1, 2, 2, mat=SOFT)
        k.lathe(SOFT, [(.0026, 0), (.0022, .003), (0, .004)], c + n * .001, 6, axis=[s1, n, s2]); part = k.parts[(k.node, SOFT)][-1]; u0, u1, v0, v1 = LP.uv('rind'); k.parts[(k.node, SOFT)][-1] = (part[0], part[1], np.full((len(part[0]), 2), ((u0 + u1) / 2, (v0 + v1) / 2)), np.tile((1., 1., ph, pack(.5, .2)), (len(part[0]), 1)), part[4])
def herbs(k):
    """Basil, rosemary and chives in clay pots on a slate tray."""
    g = k.rng; k.box('slate_top', (-.225, 0, -.07), (.225, .012, .07), .003)
    for x, sort in ((-.145, 0), (0, 1), (.145, 2)):
        o = v3(x, .012, 0); y = .012 + clay(k, .056, .088, o, 28, False); k.lathe('soil', [(.049, y - .01), (.02, y + .003), (0, y + .004)], (x, 0, 0), 16, (.62, .55, .5)); base = v3(x, y, 0)
        if sort == 0:
            for i in range(11):
                a = i * 2.4; t = i / 10; ph = g.random(); H = .125 * g.uniform(.75, 1.15); P = arc(base + v3(.014 * math.cos(a), 0, .014 * math.sin(a)), polar(a, 1.05 + .4 * t), H, .12, 5); stalk(k, P, .0017, (0, .8), (.5, 1), ph, sides=5, mat=SOFT)
                for j in range(4):
                    q = .40 + .20 * j; c = np.array([np.interp(q * 5, range(6), P[:, z]) for z in range(3)])
                    for s in (0, math.pi): b = a + j * 1.571 + s; d = polar(b, .25 + .22 * j); z = .044 * g.uniform(.8, 1.15) * (1 - .10 * j); blade(k, 'basil', c, d, norm(Y + d * .1), z, z * .68, .8 * q, .6 + .13 * j, ph, 0, .85, -.32, 4, 2, .03, mat=SOFT)
        elif sort == 1:
            for i in range(15): a = i * 2.4; t = i / 14; blade(k, 'rosemary', base + v3(.02 * math.cos(a), -.004, .02 * math.sin(a)) * [1, 1, 1], polar(a, .85 + .7 * t), polar(a + 1.57, .2), g.uniform(.13, .20), .038, 0, .6 + .4 * t, g.random(), 0, -.25, .5, 5, 2, mat=SOFT); blade(k, 'rosemary', base + v3(.02 * math.cos(a), -.004, .02 * math.sin(a)), polar(a, .85 + .7 * t), polar(a, -.3), g.uniform(.13, .20), .038, 0, .6 + .4 * t, g.random(), 0, .2, .5, 5, 2, mat=SOFT)
        else:
            for i in range(60): a = i * 2.4; q = .030 * math.sqrt(i / 60); blade(k, 'chive', base + v3(q * math.cos(a), -.004, q * math.sin(a)), polar(a, 1.05 + .45 * g.random()), polar(a, -.2), g.uniform(.12, .21), .0036, 0, .55 + .45 * g.random(), g.random(), 0, .55 * g.random(), .5, 5, 1, mat=SOFT)
def lemon(k, H=1.72):
    """A standard lemon tree in a big clay pot, for the terrace."""
    r = .25; y = clay(k, r, .42, sides=40); earth(k, y, r * .88); g = k.rng; c = v3(0, H - .42, 0); T = catmull([(0, y - .02, 0), (.02, y + .22, .01), (-.01, H - .72, -.01), (0, H - .56, 0)], 5); stalk(k, T, np.linspace(.022, .015, len(T)), (0, 0), (.6, .9), cell='wood', sides=10)
    for i in range(17):
        a = i * 2.4; t = i / 16; e = -.05 + 1.35 * t; ph = g.random(); L = .40 * g.uniform(.85, 1.1); P = arc(T[-1] - Y * .04 * (1 - t), polar(a, e), L, -.25 + .5 * (1 - t), 7); stalk(k, P, np.linspace(.0085, .0026, 8), (0, 1), (.5, .9), ph, cell='wood', sides=5)
        for j in range(24):
            q = g.uniform(.30, 1.) ** .8; p = np.array([np.interp(q * 7, range(8), P[:, z]) for z in range(3)]); d = norm(g.normal(0, 1, 3) + (p - c) * 3.5 + Y * .2); s = .040 * g.random(); b = p + d * s; stalk(k, [p, b], .0012, (q ** 1.3,) * 2, (.7, .8), ph, sides=3) if s > .015 else None; z = .088 * g.uniform(.75, 1.15); blade(k, 'lemon', b, norm(d - Y * .15), norm(Y + d * .5 + g.normal(0, .3, 3)), z, z * .56, q ** 1.3, float(np.clip(.35 + 1.5 * np.linalg.norm(b - c), .4, 1)), ph, 0, .5, -.18, 4, 2, .015)
        if i % 5 != 4:
            q = g.uniform(.75, .95); p = np.array([np.interp(q * 7, range(8), P[:, z]) for z in range(3)]); s = .030 * g.uniform(.9, 1.15); n0 = len(k.parts[(k.node, LEAF)]); u0, u1, v0, v1 = LP.uv('rind'); f = p - Y * (s * 1.9 + .012); stalk(k, [p, f + Y * s * 1.2], .0014, (q ** 1.3,) * 2, (.8, .8), ph, sides=3); k.lathe(LEAF, [(0, -1.32 * s), (.18 * s, -1.24 * s), (.52 * s, -.98 * s), (.90 * s, -.45 * s), (s, 0), (.88 * s, .50 * s), (.52 * s, .95 * s), (.16 * s, 1.15 * s), (0, 1.18 * s)], f, 14); V, N_, U, _, F = k.parts[(k.node, LEAF)][-1]; U = np.c_[u0 + (u1 - u0) * (.5 + .48 * np.sin(U[:, 0] / s)), v0 + (v1 - v0) * np.clip(U[:, 1] / (2.9 * s), .02, .98)]; k.parts[(k.node, LEAF)][-1] = (V, N_, U, np.tile((q ** 1.3, .95, ph, pack(.99, .15)), (len(V), 1)), F)

# name: (builder, how it is rooted, height that bends, stiffness in Hz, damping, pot radius and height for the collider, how far the leaves reach)
HOUSE = dict(palm=(palm, 'pot', .30, 1.55, .9, .16, (.17, .32), .58), palm_tall=(lambda k: palm(k, 1.85, .19, 14), 'pot', .30, 1.85, .8, .15, (.19, .32), .66), monstera=(monstera, 'pot', .34, .98, 1.3, .20, (.17, .36), .50), fiddle=(fiddle, 'pot', .30, 1.75, 1.0, .13, (.18, .34), .38), fiddle_small=(lambda k: fiddle(k, 1.45, .16, 25), 'pot', .30, 1.45, 1.15, .14, (.16, .34), .36),
    fern_stand=(lambda k: fern(k, .125, 54, .48, stand(k, .15, .62)), 'pot', .79, 1.12, 1.5, .13, (.15, .80), .44), fern_pot=(lambda k: fern(k, .115, 46, .40), 'pot', .17, .46, 1.6, .13, None, .36), snake_plant=(snake, 'pot', .20, .78, 2.6, .10, (.13, .22), .18), snake_low=(lambda k: snake(k, .46, .085, 9), 'pot', .18, .46, 3.2, .10, None, .13),
    pothos_hanging=(pothos_hanging, 'hook', 0., 1.5, .62, .035, None, .26), spider_hanging=(spider_hanging, 'hook', 0., 1.15, .68, .035, None, .34), pothos_shelf=(pothos_shelf, 'trail', .12, .9, 1.1, .12, None, .28), ivy_shelf=(ivy_shelf, 'trail', .10, .6, 1.5, .12, None, .22), heart_shelf=(heart_shelf, 'trail', .11, .7, 1.2, .12, None, .26),
    calathea=(calathea, 'pot', .15, .50, 1.9, .16, None, .22), violet=(violet, 'pot', .08, .16, 3.2, .18, None, .10), herbs=(herbs, 'pot', .10, .28, 2.6, .15, None, .22), lemon_tree=(lemon, 'pot', .40, 1.72, 1.1, .12, (.26, .44), .46))
if __name__ == '__main__':
    import os, sys; os.chdir(os.path.dirname(os.path.abspath(__file__))); out = '../../models/houseplants/'; os.makedirs(out, exist_ok=True)
    for i, (n, spec) in enumerate(HOUSE.items()):
        if len(sys.argv) > 1 and n not in sys.argv[1:]: continue
        k = Kit(700 + i); k.node = 'Mesh'; spec[0](k); k.write(out + n + '.glb')
