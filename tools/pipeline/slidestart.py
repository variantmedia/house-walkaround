"""The start of the waterslide: a moulded tub hung off the deck, a non-slip step to get in, grab rails,
and two jets fed by a pipe from the ground. The tub fills behind a low weir and runs over it into the flume."""
from kit import *
from layout import *
ZC = -4.6; XS, XB, XL = 10.985, 11.27, float(SLIDE[SLIDE_LIP][0])        # front of the step, back wall and weir
LIP = float(SLIDE[SLIDE_LIP][1]); FLOOR_Y, LEVEL, STEP_Y = 2.925, LIP + .080, GAME + .13; R = SLIDE_R; A = 1.46
JETS = [(11.585, q) for q in (-1, 1)]                 # x and side of each nozzle
_t = norm(SLIDE[SLIDE_LIP + 1] - SLIDE[SLIDE_LIP - 1]); SLOPE = _t / _t[0]
ease = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1))
floor = lambda x: FLOOR_Y + (LIP - FLOOR_Y) * ease((x - XL + .42) / .42)
rim = lambda x: LIP + R * (1 - math.cos(A)) - .295 * (1 - ease((x - XB + .06) / .40)) + .02 * np.sin(np.clip((x - XB) / (XL - XB), 0, 1) * math.pi)
half = lambda x: .640 + (R * math.sin(A) - .640) * ease((x - XB - .12) / (XL - XB - .12))
zmid = lambda x: float(np.interp(x, SLIDE[:, 0][:30], SLIDE[:, 2][:30]))

def section(x, m=33, out=0.):
    """Across the tub at x: a soft-cornered basin that turns into the round flume at the weir."""
    t = np.linspace(-1, 1, m); w = ease((x - XB - .25) / (XL - XB - .25)); e = .40; f = t * math.pi / 2; y0, h = floor(x), rim(x) - floor(x)
    bx, by = half(x) * np.sign(f) * np.abs(np.sin(f)) ** e, y0 + h * (1 - np.abs(np.cos(f)) ** e)
    cx, cy = R * np.sin(t * A), LIP + R - R * np.cos(t * A); X_, Y_ = bx + (cx - bx) * w, by + (cy - by) * w
    if out: d = np.gradient(np.c_[X_, Y_], axis=0); n = norm(np.c_[d[:, 1], -d[:, 0]]); X_, Y_ = X_ + n[:, 0] * out, Y_ + n[:, 1] * out
    s_ = w * SLOPE; return np.c_[x - s_[1] * (Y_ - LIP) - s_[2] * X_, Y_, zmid(x) + X_]       # square to the flume where they meet

def width_at(x, y):
    """Half width of the inside at a height."""
    P = section(x, 129)[64:]; return float(np.interp(y, P[:, 1], P[:, 2] - zmid(x)))

def tub(k):
    k.node = 'StartTub'; xs = np.r_[np.linspace(XB - .04, XB + .40, 14), np.linspace(XB + .44, XL, 15)]; I = np.array([section(x) for x in xs]); O = np.array([section(x, 33, .045) for x in xs])
    k.sheet('flume', I); k.sheet('flume', O, flip=True)
    for j in (0, -1): k.tube('flume', (I[:, j] + O[:, j]) / 2, .047, 12, cap=False); c = (I[0, j] + O[0, j]) / 2; k.lathe('flume', [(.047 * math.cos(q), .047 * math.sin(q)) for q in np.linspace(-1.55, 1.55, 9)], tuple(c), 12)
    c = section(XL, 33, .048); k.tube('flume', c, .020, 8); k.tube('flume', c + X * .045, .020, 8)     # bolted flange where the tub meets the flume
    for i in range(3, 30, 3): p = section(XL, 33, .070)[i]; k.lathe('steel_brushed', [(0, -.012), (.010, -.012), (.010, -.004), (.013, -.004), (.013, 0)], p, 6, axis=np.array([Y, -X, Z]))
    for j in (0, -1): k.lathe('steel_brushed', [(.049, -.030), (.056, -.028), (.056, .028), (.049, .030)], (I[-1, j] + O[-1, j]) / 2, 22, axis=frame_of(_t))
    # Entry step: a hollow moulding with rounded edges that also dams the back of the tub
    a = lambda x, y, r, q0, q1: [(x + r * math.cos(q), y + r * math.sin(q)) for q in np.linspace(q0, q1, 6)]; zh = .672
    pr = [(XS, GAME - .20), (XB, FLOOR_Y - .04)] + [(XB, FLOOR_Y + .05)] + a(XB - .035, STEP_Y - .035, .035, 0, math.pi / 2) + a(XS + .03, STEP_Y - .03, .03, math.pi / 2, math.pi); pr = np.array(pr)
    step(k, pr, zh)
    q = np.linspace(0, math.pi / 2, 7); rr = .055; k.sheet('flume', [[(XB + rr * (1 - math.cos(b)), FLOOR_Y + rr * (1 - math.sin(b)), z) for z in np.linspace(ZC - .60, ZC + .60, 6)] for b in q], flip=False, two_sided=True)
    for i in range(7): x = XS + .050 + .027 * i; k.box('rubber', (x, STEP_Y - .002, ZC - .56), (x + .017, STEP_Y + .0045, ZC + .56), .003, (.10, .30, .32))
    for i in range(6): x = XB + .10 + .055 * i; w = width_at(x, FLOOR_Y + .03) - .20; k.box('rubber', (x, FLOOR_Y - .002, ZC - w), (x + .022, FLOOR_Y + .004, ZC + w), .003, (.10, .30, .32))
    # Threshold: a brushed angle over the edge of the boards, sealed with rubber
    k.box('steel_brushed', (XS - .032, GAME - .002, ZC - .688), (XS + .004, GAME + .0045, ZC + .688), .002); k.box('steel_brushed', (XS - .004, GAME, ZC - .688), (XS + .001, GAME + .040, ZC + .688), .001); k.box('rubber', (XS - .006, GAME + .040, ZC - .676), (XS + .003, GAME + .047, ZC + .676), .002, (.03, .03, .03))
    for z in np.linspace(-.60, .60, 7): k.lathe('steel_brushed', [(.0065, 0), (.0055, .0016), (0, .0018)], (XS - .017, GAME + .0045, ZC + z), 10)
    k.collide('stone', *wedge(XS - .16, GAME, XS + .02, STEP_Y, zh)); k.colbox('stone', ((XS + XB) / 2 + .01, STEP_Y - .1, ZC), np.eye(3), ((XB - XS) / 2, .1, zh)); k.colbox('stone', ((XB + XL) / 2, FLOOR_Y - .05, ZC), np.eye(3), ((XL - XB) / 2, .05, .64))
    grate(k); rails(k); plumbing(k); frame(k)

def wedge(x0, y0, x1, y1, h):
    """A low ramp for the feet up to the step."""
    V = [(x, y, ZC + z) for x, y in ((x0, y0), (x1, y0), (x1, y1)) for z in (-h, h)]; return V, [0, 1, 3, 0, 3, 2, 2, 3, 5, 2, 5, 4, 4, 5, 1, 4, 1, 0, 0, 2, 4, 1, 5, 3]
def step(k, pr, zh):
    """The step's outline drawn across the mouth, with smooth corners and closed ends."""
    d = np.roll(pr, -1, 0) - pr; n = len(pr)
    for i in range(n):
        j = (i + 1) % n; e = norm(d[i]); nn = lambda q: norm(norm(d[q - 1]) + norm(d[q])) if norm(d[q - 1]) @ norm(d[q]) > .8 else None; na, nb = nn(i), nn(j); f = lambda v: np.array([v[1], -v[0], 0]); a, b = f(e if na is None else na), f(e if nb is None else nb); V = [(*pr[i], ZC - zh), (*pr[i], ZC + zh), (*pr[j], ZC + zh), (*pr[j], ZC - zh)]; F = [(0, 1, 2), (0, 2, 3)]; V = np.array(V)
        if np.cross(V[1] - V[0], V[2] - V[0]) @ f(e) < 0: F = [(0, 2, 1), (0, 3, 2)]
        k.add('flume', V, F, [a, a, b, b], [(0, 0), (1.3, 0), (1.3, .1), (0, .1)])
    t = earcut.triangulate_float64(pr, np.array([n], np.uint32)).reshape(-1, 3)
    for sg in (-1, 1): v = np.c_[pr, np.full(n, ZC + sg * zh)]; w = v[t[0]]; g = t if np.cross(w[1] - w[0], w[2] - w[0])[2] * sg > 0 else t[:, ::-1]; k.add('flume', v, g, np.broadcast_to(Z * sg, v.shape), pr)

def grate(k):
    """A slot drain let into the boards in front of the step."""
    x0, x1, z0, z1 = XS - .205, XS - .045, ZC - .66, ZC + .66; y = GAME; k.box('plastic', (x0 + .01, y - .02, z0 + .01), (x1 - .01, y + .0015, z1 - .01), 0)
    for a, b in (((x0, z0), (x1, z0 + .016)), ((x0, z1 - .016), (x1, z1)), ((x0, z0), (x0 + .016, z1)), ((x1 - .016, z0), (x1, z1))): k.box('steel_brushed', (a[0], y - .01, a[1]), (b[0], y + .0065, b[1]), .002)
    for z in np.arange(z0 + .026, z1 - .02, .0185): k.box('steel_brushed', (x0 + .012, y - .004, z), (x1 - .012, y + .0055, z + .0085), .0015)
    for x in (x0 + .055, x1 - .062): k.box('steel_brushed', (x, y - .008, z0 + .01), (x + .007, y + .003, z1 - .01), 0)
    G = [[(x, y + .0042, z) for z in np.linspace(ZC - .80, ZC + .80, 9)] for x in np.linspace(x0 - .42, XS - .034, 7)]; k.node = 'Damp'; k.sheet('damp', G, uv=[[(u, v) for u in np.linspace(-1, 1, 9)] for v in np.linspace(0, 1, 7)], flip=True); k.node = 'StartTub'

def rails(k):
    from scipy.interpolate import CubicSpline
    for s in (-1, 1):
        c = np.array([(XS + .055, STEP_Y - .01, .628), (XS + .050, STEP_Y + .42, .630), (XS + .085, STEP_Y + .74, .632), (XS + .22, STEP_Y + .86, .640), (XS + .40, STEP_Y + .80, .652), (XS + .60, STEP_Y + .56, half(XS + .62) + .035), (XS + .65, rim(XS + .65) + .042, half(XS + .65) + .022)]); t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; P = CubicSpline(t, c)(np.linspace(0, t[-1], 44)); P[:, 2] = ZC + s * P[:, 2]
        k.tube('steel_brushed', P, .0185, 14); k.lathe('steel_brushed', [(.044, 0), (.044, .006), (.038, .010), (.022, .012), (.019, .024)], (P[0][0], STEP_Y, P[0][2]), 20); d = norm(P[-1] - P[-2]); k.lathe('steel_brushed', [(.027, -.016), (.027, .010), (.024, .014), (.019, .016)], P[-1] - d * .020, 18, axis=np.array([norm(np.cross(d, Z)), -d, Z]))
        k.touch('bar', [P[i] + (o := norm(-X + (q := norm(P[i + 1] - P[i - 1])) * q[0])) * .0215 for i in range(10, 18)], -X, size=.043); k.tube('rubber', P[9:19], .0215, 14, (.06, .20, .22))         # a soft grip where the hand goes

def nozzle(i): x, s = JETS[i]; y = LEVEL + .155; return np.array([x, y, zmid(x) + s * width_at(x, y)]), norm(v3(.62, -.10, -s))
def jet_path(i, n=16):
    """Where the water from a nozzle goes: a short throw that dives into the tub."""
    p, d = nozzle(i); v = d * 1.75; g = 9.81; t1 = (v[1] + math.sqrt(v[1] ** 2 + 2 * g * (p[1] - LEVEL + .035))) / g; t = np.linspace(-.012, t1, n); return p + v * t[:, None] - Y * 4.905 * (t ** 2)[:, None], t

def plumbing(k):
    c = (.52, .66, .66); r = .044; xr, zr = 11.27, ZC - 1.14; g = float(height(xr, zr)); y0 = 2.735; x = JETS[0][0]; PV = 'pipe'
    bend = lambda P, q=.09: np.concatenate([[P[0]]] + [[(1 - t) ** 2 * (b + norm(a - b) * q) + 2 * t * (1 - t) * b + t * t * (b + norm(e - b) * q) for t in np.linspace(0, 1, 7)] for a, b, e in zip(P, P[1:], P[2:])] + [[P[-1]]])
    T = lambda P, rad=r, q=.09: k.tube(PV, bend([np.asarray(p, float) for p in P], q), rad, 16, c)
    coll = lambda p, d, rad=r: k.lathe(PV, [(rad, -.032), (rad + .009, -.030), (rad + .009, .030), (rad, .032)], p, 18, tuple(.9 * v for v in c), axis=frame_of(d))
    T([(xr, g - .1, zr), (xr, y0, zr), (x, y0, ZC - .72)], r, .10); T([(x, y0, ZC - .74), (x, y0, ZC + .74)])      # riser, then a manifold under the tub
    for i, (jx, s) in enumerate(JETS):
        p, d = nozzle(i); o = np.array([jx, p[1], ZC + s * .80]); T([(jx, y0, ZC + s * .60), (jx, y0, ZC + s * .80), (jx, p[1] - .012, ZC + s * .80), (jx, p[1] - .004, ZC + s * .60)], .034, .07)
        a = p - v3(0, 0, -s) * .004; ax = frame_of(v3(0, 0, -s)); k.lathe('steel_brushed', [(.034, -.012), (.066, -.006), (.066, .002), (.056, .008), (.040, .010)], a, 24, axis=ax); k.lathe('chrome', [(.040, .004), (.036, .016), (.029, .024), (.025, .026), (.024, .010)], a, 20, axis=frame_of(norm(d + v3(0, 0, -s) * .8))); k.lathe('plastic', [(.025, .012), (0, .010)], a, 16, axis=frame_of(norm(d + v3(0, 0, -s) * .8)))
        for q in range(4): b = q * math.pi / 2 + .7; k.lathe('steel', [(.0055, .002), (.0055, .006), (0, .0075)], a + v3(math.cos(b), math.sin(b), 0) * .056, 8, axis=ax)
        coll((jx, y0 + .16, ZC + s * .80), Y, .034); k.lathe('flume', [(.075, -.035), (.072, .004), (.060, .012), (.036, .016)], (jx, p[1] - .004, zmid(jx) + s * (width_at(jx, p[1]) + .045)), 22, axis=frame_of(Z * s))
    for y in (g + .55, 1.95): coll((xr, y, zr), Y)
    k.lathe('steel', [(.10, 0), (.10, .014), (.052, .020)], (xr, g + .002, zr), 20)       # ground plate, gate valve and gauge
    y = g + 1.05; k.lathe('brass', [(.044, -.075), (.060, -.070), (.060, -.045), (.052, -.040), (.056, 0), (.052, .040), (.060, .045), (.060, .070), (.044, .075)], (xr, y, zr), 20); k.lathe('brass', [(.024, .03), (.020, .085), (.010, .09), (.010, .13)], (xr, y, zr), 14, axis=frame_of(X))
    w = np.array([xr + .13, y, zr]); k.tube('paint', [w + v3(0, math.cos(b), math.sin(b)) * .055 for b in np.linspace(0, 2 * math.pi, 25)], .008, 8, (.62, .10, .07), cap=False); [k.tube('paint', [w, w + v3(0, math.cos(b), math.sin(b)) * .055], .005, 6, (.62, .10, .07)) for b in np.arange(5) * 2 * math.pi / 5]
    k.lathe('brass', [(.030, 0), (.030, .020), (.026, .022)], (xr + .055, y + .30, zr), 18, axis=frame_of(X)); k.lathe('ceramic', [(.026, .021), (0, .021)], (xr + .055, y + .30, zr), 18, axis=frame_of(X)); k.beam('paint', (xr + .0775, y + .30, zr), (xr + .0775, y + .318, zr + .008), .002, .003, 0, (.5, .05, .04)); k.tube('brass', [(xr + .02, y + .30, zr), (xr + .06, y + .30, zr)], .008, 8)
    for yy in (.9, 2.2): k.box('steel', (AX1 + .0, yy - .012, zr - .018), (xr - .02, yy + .012, zr + .018), .004) if zr < -5.6 else None

def frame_of(d): d = norm(np.asarray(d, float)); a = norm(np.cross(d, X if abs(d[0]) < .9 else Z)); return np.array([a, d, np.cross(a, d)])
def frame(k):
    """Galvanised cradle: two arms out from the deck beam, saddles and one post."""
    y = FLOOR_Y - .115
    for s in (-1, 1): k.box('steel', (AX1 - .05, y - .05, ZC + s * .36 - .025), (XL - .02, y, ZC + s * .36 + .025), .004); k.beam('steel', (AX1 + .10, 2.50, ZC + s * .36), (XB + .42, y - .05, ZC + s * .36), .04, .04, .004); k.box('steel', (AX1 + .115, 2.42, ZC + s * .36 - .06), (AX1 + .130, y + .02, ZC + s * .36 + .06), .003)
    for x in (XB + .12, XL - .10): S = section(x, 33, .062)[7:26]; k.tube('steel', S, .016, 8); k.box('steel', (x - .025, y - .008, ZC - .44), (x + .025, y + .035, ZC + .44), .004)
    px, pz = XL - .08, zmid(XL); g = float(height(px, pz)); k.tube('steel', [(px, g - .3, pz), (px, y, pz)], .055, 14, col='stone'); k.lathe('steel', [(.15, 0), (.15, .03), (.06, .05)], (px, g, pz), 16); k.box('steel', (px - .05, y - .075, ZC - .40), (px + .05, y - .045, ZC + .40), .005)

def water(k, sheet):
    """The pool in the tub and the two jets. The flume's own water starts inside the tub and fades in over the weir."""
    k.node = 'StartWater'; xs = np.linspace(XB + .001, XL + .20, 34); m = 27; P, U, C = [], [], []; t = np.linspace(-1, 1, m); drop = lambda x: LEVEL - .018 * ease((x - XL + .30) / .32) - np.interp(x, SLIDE[:, 0][:30], LIP - SLIDE[:, 1][:30]) * (x > XL)
    for x in xs:
        y = drop(x); w = width_at(min(x, XL), y - (0 if x < XL else y - (LEVEL - .018))) + .004; w *= 1 if x < XL else 1 - .35 * (x - XL) / .2; P.append(np.c_[np.full(m, x), np.full(m, y), zmid(x) + t * w]); U.append(np.c_[np.full(m, x), zmid(x) + t * w]); C.append(np.c_[np.full(m, ease((x - XL + .45) / .45)), 1 - np.abs(t), np.full(m, 1 - ease((x - XL + .02) / .20))])
    sheet(k, 'start_water', np.array(P), np.array(U), np.array(C))
    k.node = 'StartJets'
    for i in range(2):
        J, tt = jet_path(i); d = norm(np.gradient(J, axis=0)); a = norm(np.cross(d, Y)); b = np.cross(a, d); q = np.linspace(0, 2 * math.pi, 15); rad = .025 + .024 * (tt / tt[-1]).clip(0) ** 1.3; G = J[:, None] + rad[:, None, None] * (a[:, None] * np.cos(q)[None, :, None] + b[:, None] * np.sin(q)[None, :, None]); N = norm(G - J[:, None])
        n, w = G.shape[:2]; I = np.arange(n * w).reshape(n, w); F = np.concatenate([np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:]], -1).reshape(-1, 3), np.stack([I[:-1, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 3)]); u = np.stack(np.broadcast_arrays((q / math.pi * .10)[None], tt[:, None] + i * .37), -1); c = np.stack(np.broadcast_arrays(0. * q[None], (.30 + .55 * tt / tt[-1])[:, None], np.array(.2 * i)), -1); v = G.reshape(-1, 3); f0 = F[0]; F = F if np.cross(v[f0[1]] - v[f0[0]], v[f0[2]] - v[f0[0]]) @ N.reshape(-1, 3)[f0[0]] > 0 else F[:, ::-1]; k.add('slide_fall', v, F, N.reshape(-1, 3), u.reshape(-1, 2), c.reshape(-1, 3))
LANDS = [jet_path(i)[0][-1] for i in range(2)]
