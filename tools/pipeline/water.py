"""Pool shell, paving, hot tub, waterslide and the water surfaces themselves."""
import json
from layout import *
from kit import *
from shapely.ops import triangulate

def grid_poly(poly, step, inset=0):
    """Triangulated interior grid of a polygon, conforming at the edge. Returns 2D points and faces."""
    x0, y0, x1, y1 = poly.bounds; V, F, idx = [], [], {}
    def vid(p):
        q = (round(p[0], 4), round(p[1], 4))
        if q not in idx: idx[q] = len(V); V.append(q)
        return idx[q]
    for x in np.arange(x0, x1, step):
        for y in np.arange(y0, y1, step):
            c = sbox(x, y, x + step, y + step)
            if poly.contains(c): i = [vid(p) for p in ((x, y), (x + step, y), (x + step, y + step), (x, y + step))]; F += [[i[0], i[1], i[2]], [i[0], i[2], i[3]]]
            elif poly.intersects(c):
                g = poly.intersection(c)
                for pg in (g.geoms if hasattr(g, 'geoms') else [g]):
                    if pg.geom_type != 'Polygon' or pg.area < 1e-5: continue
                    r = np.array(pg.exterior.coords)[:-1]; t = earcut.triangulate_float64(r, np.array([len(r)], np.uint32)).reshape(-1, 3); ids = [vid(p) for p in r]
                    F += [[ids[a] for a in f] for f in t]
    V, F = np.array(V), np.array(F); a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    cr = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0]); F = F[np.abs(cr) > 1e-9]; cr = cr[np.abs(cr) > 1e-9]
    return V, np.where((cr > 0)[:, None], F[:, ::-1], F)   # winding for +Y up in (x, z)

def pool(k):
    ring = np.array(POOL.exterior.coords)[:-1]
    if not POOL.exterior.is_ccw: ring = ring[::-1]
    k.node = 'PoolShell'
    V, F = grid_poly(POOL, .1); D = pool_depth(V[:, 0], V[:, 1]); P = np.c_[V[:, 0], WATER_Y - D, V[:, 1]]
    k.add('pool_tile', P, F, None, V, None, 'tile')
    # Walls face into the water
    n = len(ring); L = np.r_[0, np.cumsum(np.linalg.norm(np.roll(ring, -1, 0) - ring, axis=1))]
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]; da, db = pool_depth(*a), pool_depth(*b); d = norm(b - a); nn = np.array([-d[1], 0, d[0]])
        V = [(a[0], WATER_Y - max(da, db) - .1, a[1]), (b[0], WATER_Y - max(da, db) - .1, b[1]), (b[0], .02, b[1]), (a[0], .02, a[1])]
        V = np.array(V); f = np.array([0, 1, 2, 0, 2, 3]).reshape(-1, 3)
        if np.cross(V[1] - V[0], V[2] - V[0]) @ nn < 0: f = f[:, ::-1]
        k.add('pool_tile', V, f, np.broadcast_to(nn, (4, 3)), [(L[i], V[0][1]), (L[i + 1], V[1][1]), (L[i + 1], .02), (L[i], .02)], None, 'tile')
    # Coping stones: a ring of individual rounded slabs
    k.node = 'Coping'; s = 0; line = POOL.exterior; total = line.length; m = int(total / .48)
    for i in range(m):
        w = total / m; pts = [np.array(line.interpolate((i + t) * w).coords[0]) for t in (.02, .5, .98)]
        inn, out = [], []
        for t in (.02, .5, .98):
            p = np.array(line.interpolate((i + t) * w).coords[0]); q = np.array(line.interpolate((i + t) * w + .01).coords[0]); d = norm(q - p); o = np.array([d[1], -d[0]])
            if POOL.contains(Point(p + o * .02)): o = -o
            inn.append(p - o * .045); out.append(p + o * (.33 + k.rng.uniform(-.015, .015)))
        pg = Polygon(inn + out[::-1]); f = Frame((0, 0, 0), X, -Z); pf = Polygon([(x, -z) for x, z in pg.exterior.coords])
        if Point(TUB).buffer(TUB_R - .05).intersects(pg): continue
        ti = k.tint(.13, (1.0, .92, .80)); h = .055 + k.rng.uniform(0, .008)
        k.prism(f, pf.buffer(-.012), h - .012, h, 'flagstone', None, 'flagstone', ti, uvo=k.rng.uniform(0, 5, 2)); k.prism(f, pf, -.05, h - .012, 'flagstone', None, 'flagstone', ti * .9)
        k.collide('stone', f.p(*np.array(pf.exterior.coords)[:-1].T, h), earcut.triangulate_float64(np.array(pf.exterior.coords)[:-1], np.array([len(pf.exterior.coords) - 1], np.uint32)).reshape(-1, 3)[:, ::1])
    # Underwater light niches
    k.node = 'PoolLights'; pts = []
    for (x, z) in ((5.0, 7.2), (8.2, 7.0), (12.5, 5.0), (15.8, 4.4), (16.8, 1.3), (13.6, 0), (9.6, .2)):
        t = line.project(Point(x, z)); p = np.array(line.interpolate(t).coords[0]); q = np.array(line.interpolate(t + .02).coords[0]); d = norm(q - p); o = np.array([-d[1], d[0]])
        if not POOL.contains(Point(p + o * .05)): o = -o
        y = WATER_Y - min(.55, float(pool_depth(*(p + o * .3))) - .12); ax = np.array([[o[1], 0, -o[0]], [0, 1, 0], [o[0], 0, o[1]]]); R = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]]) @ ax if False else None
        A = np.array([[-o[1], 0, o[0]], [o[0], 0, o[1]], [0, -1, 0]]).astype(float); A[1] = [o[0], 0, o[1]]; A[2] = np.cross(A[0], A[1])
        k.lathe('chrome', [(.13, 0), (.13, .02), (.1, .025), (.1, .015)], (p[0], y, p[1]), 20, axis=A); k.lathe('lamp_pool', [(.1, .015), (.05, .03), (0, .034)], (p[0], y, p[1]), 20, axis=A)
        pts.append([float(p[0] + o[0] * .35), y, float(p[1] + o[1] * .35)])
    return pts

def deck(k):
    k.node = 'Paving'; f = Frame((0, 0, 0), X, -Z)
    flip = lambda g: Polygon([(x, -z) for x, z in g.exterior.coords], [[(x, -z) for x, z in r.coords] for r in g.interiors])
    d = DECK.difference(DECK_HOLES)
    for g in (d.geoms if hasattr(d, 'geoms') else [d]):
        V, F = grid_poly(g, .8); P = np.c_[V[:, 0], np.zeros(len(V)), V[:, 1]]
        k.add('mortar', P, F, np.broadcast_to(Y, P.shape), V, None, 'stone')
    k.prism(f, flip(DECK if DECK.geom_type == 'Polygon' else max(DECK.geoms, key=lambda a: a.area)), -.25, -.001, None, None, 'mortar')

def tub(k):
    k.node = 'HotTub'; cx, cz = TUB; R = TUB_R; H = TUB_H; r = R - .33; bot = -.42
    circ = 2 * math.pi * R; spill = 0.0   # the spillway points at +X
    def bend(rad): return lambda u, v, d: np.stack([cx + (rad + d) * np.cos(-u / rad), v, cz + (rad + d) * np.sin(-u / rad)], -1)
    notch = SPILL_W + .02
    wall = sbox(-math.pi * R, -.05, math.pi * R, H - .02).difference(sbox(-notch, H - .13, notch, H + 1))
    k.stones(Frame((0, 0, 0), X, Y), wall, rows=(.13, .24), widths=(.2, .42), proud=(.03, .075), curve=bend(R))
    def ring(mat, prof, a0, a1, seg, uvs=False, flip=True):
        """Lathe over part of a turn. Profile is (radius, height) from the top inside down."""
        an = np.linspace(a0, a1, seg + 1); P = np.array([[(cx + a * math.cos(t), b, cz + a * math.sin(t)) for t in an] for a, b in prof])
        for i in range(len(prof) - 1):
            ln = float(np.linalg.norm(np.subtract(prof[i], prof[i + 1]))); s_ = prof[i][0] + prof[i][1]; k.sheet(mat, P[i:i + 2], uv=np.array([[(t * r, s_ + q) for t in an] for q in (0, ln)]), flip=flip, col='tile' if mat == 'pool_tile' else 'stone')
    sill = H - .10; go, gi = math.asin(notch / R), math.asin(notch / r)
    k.lathe('mortar', [(R, -.6), (R, sill)], (cx, 0, cz), 48)
    for side in (True, False): ring('mortar', [(r - .036, H - .02), (r - .036, H + .030), (R + .08, H + .030), (R + .01, sill)], gi + .06, 2 * math.pi - gi - .06, 60, flip=side)   # pointing between the rim slabs
    # Inside: wall, bench and floor, drawn facing inwards
    ring('pool_tile', [(r, sill), (r, .08), (r - .42, .08), (r - .42, bot), (0, bot)], 0, 2 * math.pi, 48); ring('pool_tile', [(r, H), (r, sill)], gi, 2 * math.pi - gi, 40)
    for s_ in (-1, 1): k.box('flagstone', (cx + r * math.cos(gi) - .02, sill - .02, cz + s_ * (notch + .035) - .04), (cx + R + .10, H - .015, cz + s_ * (notch + .035) + .04), .008, (1, .9, .78))
    # Rim slabs, leaving the spillway open
    f = Frame((0, 0, 0), X, -Z); m = 17; ga = math.asin((SPILL_W + .05) / R)
    for i in range(m):
        a0, a1 = ga + 2 * (math.pi - ga) * i / m, ga + 2 * (math.pi - ga) * (i + 1) / m; t = np.linspace(a0 + .008, a1 - .008, 5)
        o = [(cx + (R + .1) * math.cos(a), -cz + (R + .1) * math.sin(a)) for a in t]; n_ = [(cx + (r - .04) * math.cos(a), -cz + (r - .04) * math.sin(a)) for a in t[::-1]]
        ti = k.tint(.1, (1.0, .9, .78)); k.prism(f, Polygon(o + n_), H - .02, H + .045, 'flagstone', 'flagstone', 'flagstone', ti)
    k.box('flagstone', (cx + r * math.cos(gi) - .05, H - .15, cz - notch - .08), (cx + R + .16, H - .088, cz + notch + .08), .012, (.36, .35, .32))
    # Colliders: outer drum split into boxes so it is solid from both sides
    for i in range(20):
        a = (i + .5) * 2 * math.pi / 20; ax = np.array([[math.cos(a), 0, math.sin(a)], Y, [-math.sin(a), 0, math.cos(a)]]); mid = (R + r) / 2
        k.colbox('stone', (cx + mid * math.cos(a), (H + .04) / 2 - .2, cz + mid * math.sin(a)), ax, [(R - r) / 2 + .02, (H + .04) / 2 + .2, mid * math.pi / 20 + .03])

def water_sheet(k, mat, P, uv, tone):
    """Grid of points (rows run downstream) with smooth normals facing up or out."""
    n, m = P.shape[:2]; i = np.arange(n * m).reshape(n, m); F = np.concatenate([np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 3)])
    N = norm(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))); N = N * np.sign(N[n // 3, m // 2, 1]); V = P.reshape(-1, 3); a, b, c = (V[F[:, j]] for j in range(3))
    if (np.cross(b - a, c - a) * N.reshape(-1, 3)[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    k.add(mat, V, F, N.reshape(-1, 3), uv.reshape(-1, 2), tone.reshape(-1, 3))

def slide(k):
    """Flume swept along the same control points the ride uses."""
    P = SLIDE; T = norm(np.gradient(P, axis=0)); n = len(P); R = SLIDE_R
    side = norm(np.cross(T, Y)); yaw = np.unwrap(np.arctan2(T[:, 0], T[:, 2])); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    curv = np.gradient(yaw, L); curv = np.convolve(np.pad(curv, 6, 'edge'), np.ones(13) / 13, 'valid')
    bank = .48 * np.tanh(-curv * 1.15); bank *= np.clip((L - L[SLIDE_LIP]) / 1.2, 0, 1) * np.clip((L[-1] - L) / 1.0, 0, 1)
    b = bank[:, None]; r_ = side * np.cos(b) + np.cross(T, side) * np.sin(b); u_ = np.cross(r_, T)
    import slidestart
    slidestart.tub(k); whole, bank_all, length = P, bank, L; c0 = SLIDE_LIP; P, T, L, r_, u_, bank = P[c0:], T[c0:], L[c0:] - L[c0], r_[c0:], u_[c0:], bank[c0:]; n = len(P)
    k.node = 'Flume'
    def shell(rad, a0, a1, m, lift=0): 
        t = np.stack([a0 + (a1 - a0) * f for f in np.linspace(0, 1, m)], 1); return np.stack([P + u_ * (R + lift) + (r_ * np.sin(a)[:, None] - u_ * np.cos(a)[:, None]) * rad for a in t.T], 1), t
    # The wall stands taller on the outside of a bend and lower on the inside, and tapers to an open lip at the pool
    ease = lambda q: np.clip(q, 0, 1) ** 2 * (3 - 2 * np.clip(q, 0, 1)); o = bank / .48; open_ = 1 - .22 * (1 - ease((L[-1] - L) / 2.2)); hi, lo = (1.46 + .20 * o) * open_, -(1.46 - .20 * o) * open_
    edge = lambda a, rad: P + u_ * R + (r_ * np.sin(a)[:, None] - u_ * np.cos(a)[:, None]) * rad
    I, t = shell(R, lo, hi, 25); O, _ = shell(R + .045, lo, hi, 25)
    uv = np.stack([t * R, np.broadcast_to(L[:, None], (n, 25))], -1)
    k.sheet('flume', I, uv=uv); k.sheet('flume', O, uv=uv, flip=True)
    for a in (lo, hi):   # rolled lips
        k.tube('flume', edge(a, R + .024), .048, 12)
    for a in (lo, hi):   # rounded ends
        for i in (n - 1,): c = edge(a, R + .024)[i]; k.lathe('flume', [(.049 * math.cos(q), .049 * math.sin(q)) for q in np.linspace(-1.55, 1.55, 9)], tuple(c), 12)
    for i in (n - 1,):  # end rim
        k.tube('flume', [P[i] + u_[i] * R + (r_[i] * math.sin(a) - u_[i] * math.cos(a)) * (R + .022) for a in np.linspace(lo[i], hi[i], 25)], .034, 8)
    s = 2.4 - .8
    while s < L[-1] - .8:  # joint flanges
        i = int(np.searchsorted(L, s)); k.tube('flume', [P[i] + u_[i] * R + (r_[i] * math.sin(a) - u_[i] * math.cos(a)) * (R + .05) for a in np.linspace(lo[i], hi[i], 25)], .018, 6); s += 2.4
    # Where it comes down among people it is solid, or they would walk through it. Higher up they walk under it.
    q = np.r_[np.arange(int(np.argmax(P[:, 1] < 1.9)), n - 1, 4), n - 1]; C = O[q][:, ::4]; m = C.shape[1]; i = np.arange(len(q) * m).reshape(-1, m); j = np.roll(i, -1, 1)
    F = np.concatenate([np.stack([i[:-1], j[:-1], j[1:]], -1).reshape(-1, 3), np.stack([i[:-1], j[1:], i[1:]], -1).reshape(-1, 3), [(i[0, 0], i[0, c + 1], i[0, c]) for c in range(1, m - 1)], [(i[-1, 0], i[-1, c], i[-1, c + 1]) for c in range(1, m - 1)]])
    V = C.reshape(-1, 3); out = np.einsum('ij,ij->', V[F[:, 0]] - V.mean(0), np.cross(V[F[:, 1]] - V.mean(0), V[F[:, 2]] - V.mean(0))) > 0; k.collide('tile', V, F if out else F[:, ::-1])
    # Running water. Its speed comes from slope against friction, and it settles where
    # gravity and the push of the bend balance, so it climbs the outside of each curve.
    k.node = 'FlumeWater'; v = np.empty(n); v[0] = .95; ds = np.diff(L)
    for i in range(1, n): v[i] = math.sqrt(max(v[i - 1] ** 2 + 2 * ds[i - 1] * (-9.81 * T[i, 1] - .36 * v[i - 1] ** 2), .8))
    tau = np.r_[0, np.cumsum(ds / ((v[1:] + v[:-1]) / 2))]; K = np.gradient(T, axis=0) / np.gradient(L)[:, None]; acc = -9.81 * Y - v[:, None] ** 2 * K
    low = np.arctan2((acc * r_).sum(1), -(acc * u_).sum(1)); low = np.convolve(np.pad(low, 5, 'edge'), np.ones(11) / 11, 'valid'); m = 25; dl = np.linspace(-.84, .84, m); film = .006; deep = (.062 + .012 * np.exp(-L / .5))[:, None]      # thickest at the weir
    dist = np.minimum(R - film, (R - deep) / np.cos(dl)[None]); a = low[:, None] + dl; W = (P + u_ * R)[:, None] + (r_[:, None] * np.sin(a)[..., None] - u_[:, None] * np.cos(a)[..., None]) * dist[..., None]
    uw = np.stack([np.broadcast_to(dl * R, (n, m)), np.broadcast_to(tau[:, None], (n, m))], -1); tone = np.stack([np.broadcast_to((R - dist) / .062, (n, m)), np.broadcast_to(1 - np.abs(dl) / .84, (n, m)), np.broadcast_to(v[:, None] / 5, (n, m))], -1)
    # It begins inside the tub, just over the pool there, and the shader fades it in towards the weir
    up = np.linspace(.34, .034, 10)[:, None]; wide = 1 + .25 * (up / .34); back = np.stack([W[0, :, 0] - up, np.maximum(W[0, :, 1] + .010 * (up / .34), slidestart.LEVEL - .014 + .016 * (up / .34)), W[0, m // 2, 2] + (W[0, :, 2] - W[0, m // 2, 2]) * wide], -1); W = np.concatenate([back, W]); uw = np.concatenate([np.stack([uw[0, :, 0] * wide, np.broadcast_to(-up / .95, (10, m))], -1), uw]); tone = np.concatenate([np.broadcast_to(tone[0], (10, m, 3)), tone])
    water_sheet(k, 'slide_water', W, uw, tone); slidestart.water(k, water_sheet)
    # Off the lip it is simply thrown, and lands where that throw takes it
    k.node = 'SlideFall'; q = slice(3, m - 3); rows, uv, tone = [], [], []; drop = W[-1, m // 2, 1] - WATER_Y; vx, vy = v[-1] * T[-1], v[-1] * T[-1, 1]; end = (vy + math.sqrt(vy * vy + 2 * 9.81 * (drop + .03))) / 9.81
    for s_ in (0, 1):
        for tt in np.linspace(0, end, 22): c = W[-1, m // 2]; row = c + (W[-1, q] - c) * (1 + .10 * tt / end) + vx * tt - Y * 4.905 * tt ** 2 - Y * .03 * s_ * (.4 + tt / end); rows.append(row); uv.append(np.c_[dl[q] * R + s_ * .37, np.full(m - 6, tau[-1] + tt)]); tone.append(np.c_[np.abs(np.linspace(-1, 1, m - 6)), np.full(m - 6, .35 + .65 * tt / end), np.full(m - 6, s_ * .5)])
    for s_ in (0, 1): w = slice(22 * s_, 22 * s_ + 22); water_sheet(k, 'slide_fall', np.array(rows)[w], np.array(uv)[w], np.array(tone)[w])
    lands = np.array(rows)[20].mean(0); print('slide water %.1f m/s at the lip, lands at %s' % (v[-1], lands.round(2)))
    # Supports: steel posts with a saddle
    k.node = 'Supports'
    for s in np.array((2.8, 5.4, 7.7, 9.9, 11.9)) - length[c0]:
        if s > L[-1] - 1: continue
        i = int(np.searchsorted(L, s)); p = P[i] - u_[i] * .06; g = min(float(height(p[0], p[2])), 0)
        k.tube('steel', [(p[0], g - .3, p[2]), (p[0], p[1] - .08, p[2])], .06, 12, col='stone'); k.lathe('steel', [(.15, 0), (.15, .03), (.06, .05)], (p[0], g, p[2]), 14)
        k.tube('steel', [P[i] + u_[i] * R + (r_[i] * math.sin(a) - u_[i] * math.cos(a)) * (R + .075) for a in np.linspace(-.7, .7, 7)], .03, 6)
    q = np.linspace(0, length[-1], 32)
    return dict(lands=lands.tolist(), points=whole.tolist(), banking=np.interp(q, length, bank_all).tolist(), length=float(length[-1]))

def surfaces(k):
    k.node = 'PoolSurface'; V, F = grid_poly(POOL.buffer(.02), .085); P = np.c_[V[:, 0], np.full(len(V), WATER_Y), V[:, 1]]
    # Depth in metres rides in the vertex colour for renderers without a depth texture
    dep = pool_depth(V[:, 0], V[:, 1]); edge = np.array([POOL.exterior.distance(Point(p)) for p in V])
    k.add('pool_water', P, F, np.broadcast_to(Y, P.shape), V, np.c_[dep / 3, np.clip(edge / 2, 0, 1), np.zeros(len(V))])
    k.node = 'TubSurface'; T_ = Point(TUB).buffer(TUB_R - .325, 24); V, F = grid_poly(T_, .05); P = np.c_[V[:, 0], np.full(len(V), TUB_H - .07), V[:, 1]]
    k.add('tub_water', P, F, np.broadcast_to(Y, P.shape), V, np.c_[np.full(len(V), .25), np.clip(np.array([T_.exterior.distance(Point(p)) for p in V]) / 1, 0, 1), np.zeros(len(V))])
    # Waterfall: over the lip at a steady speed, then a free throw. UV.y is travel
    # time in seconds, so any pattern moving evenly in UV speeds up and stretches as it drops.
    k.node = 'Waterfall'; vx = 1.2; x0, xl, y0 = TUB[0] + TUB_R - .50, TUB[0] + TUB_R + .15, TUB_H - .072; t0 = -(xl - x0) / vx; end = math.sqrt(2 * (y0 - WATER_Y + .03) / 9.81); T_ = np.r_[np.linspace(t0, 0, 12)[:-1], np.linspace(0, end, 34)]; m = 45; c = np.linspace(-1, 1, m)
    for layer in (0, 1):
        P, uv, tone = [], [], []
        for q in T_:
            f = max(q, 0); w = SPILL_W * (1 - .13 * (f / end) ** 1.5); x = xl + vx * q - layer * .05 * (f / end); y = y0 - 4.905 * f * f - .012 * np.clip((q - t0) / -t0, 0, 1) - layer * .012
            P.append(np.c_[np.full(m, x) - .05 * (f / end) * c ** 2, np.full(m, y), TUB[1] + c * w]); uv.append(np.c_[c * SPILL_W + layer * .41, np.full(m, q - t0)]); tone.append(np.c_[np.abs(c), np.full(m, f / end), np.full(m, layer * .5)])
        water_sheet(k, 'waterfall', np.array(P), np.array(uv), np.array(tone))
    return dict(fall=[xl + vx * end, WATER_Y, TUB[1]])

if __name__ == '__main__':
    k = Kit(5); lights = pool(k); deck(k); tub(k); k.split('Paving', 5.0); k.split('Coping', 5.0); k.write('../../models/pool.glb')
    k = Kit(6); sl = slide(k); k.write('../../models/slide.glb'); print('slide length', sl['length'])
    k = Kit(6); sf = surfaces(k); k.write('../../models/water_surfaces.glb')
    json.dump(dict(pool_lights=lights, slide=sl, **sf, outline=np.array(POOL.exterior.coords)[:-1].round(3).tolist(), tub=TUB, tub_r=TUB_R, tub_h=TUB_H, water_y=WATER_Y), open('build_water.json', 'w'))
