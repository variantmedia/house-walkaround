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
        k.add('paving', P, F, np.broadcast_to(Y, P.shape), V, None, 'stone')
    k.prism(f, flip(DECK if DECK.geom_type == 'Polygon' else max(DECK.geoms, key=lambda a: a.area)), -.25, -.001, None, None, 'mortar')

def tub(k):
    k.node = 'HotTub'; cx, cz = TUB; R = TUB_R; H = TUB_H; r = R - .33; bot = -.42
    circ = 2 * math.pi * R; spill = 0.0   # the spillway points at +X
    def bend(rad): return lambda u, v, d: np.stack([cx + (rad + d) * np.cos(-u / rad), v, cz + (rad + d) * np.sin(-u / rad)], -1)
    notch = .34
    wall = sbox(-math.pi * R, -.05, math.pi * R, H - .02).difference(sbox(-notch, H - .13, notch, H + 1))
    k.stones(Frame((0, 0, 0), X, Y), wall, rows=(.13, .24), widths=(.2, .42), proud=(.03, .075), curve=bend(R))
    k.lathe('mortar', [(R, -.6), (R, H - .02)], (cx, 0, cz), 48); k.lathe('mortar', [(R, -.6), (R, H)], (cx, 0, cz), 32, col='stone') if False else None
    ang = np.linspace(0, 2 * np.pi, 41)
    k.lathe('pool_tile', [(r, H), (r, H - .35 + .0), (r, -.0)], (cx, 0, cz), 40) if False else None
    # Inside: wall, bench and floor, drawn facing inwards
    prof = [(r, H), (r, .08), (r - .42, .08), (r - .42, bot), (0, bot)]
    seg = 40; an = np.linspace(0, 2 * np.pi, seg + 1); P = np.array([[(cx + a * math.cos(t), b, cz + a * math.sin(t)) for t in an] for a, b in prof])
    for i in range(len(prof) - 1): 
        ln = float(np.linalg.norm(np.subtract(prof[i], prof[i + 1]))); uv = np.array([[(t * r, prof[i][0] + prof[i][1]) for t in an], [(t * r, prof[i][0] + prof[i][1] + ln) for t in an]])
        k.sheet('pool_tile', P[i:i + 2], uv=uv, flip=True, col='tile')
    # Rim slabs, leaving the spillway open
    f = Frame((0, 0, 0), X, -Z); m = 17
    for i in range(m):
        a0, a1 = .27 + (2 * math.pi - .54) * i / m, .27 + (2 * math.pi - .54) * (i + 1) / m; t = np.linspace(a0 + .008, a1 - .008, 5)
        o = [(cx + (R + .1) * math.cos(a), -cz + (R + .1) * math.sin(a)) for a in t]; n_ = [(cx + (r - .04) * math.cos(a), -cz + (r - .04) * math.sin(a)) for a in t[::-1]]
        ti = k.tint(.1, (1.0, .9, .78)); k.prism(f, Polygon(o + n_), H - .02, H + .045, 'flagstone', 'flagstone', 'flagstone', ti)
    k.box('flagstone', (cx + r - .05, H - .15, cz - notch - .06), (cx + R + .16, H - .09, cz + notch + .06), .012, (1, .9, .78))
    # Colliders: outer drum split into boxes so it is solid from both sides
    for i in range(20):
        a = (i + .5) * 2 * math.pi / 20; ax = np.array([[math.cos(a), 0, math.sin(a)], Y, [-math.sin(a), 0, math.cos(a)]]); mid = (R + r) / 2
        k.colbox('stone', (cx + mid * math.cos(a), (H + .04) / 2 - .2, cz + mid * math.sin(a)), ax, [(R - r) / 2 + .02, (H + .04) / 2 + .2, mid * math.pi / 20 + .03])

def slide(k):
    """Flume swept along the same control points the ride uses."""
    P = catmull(SLIDE, 14); T = norm(np.gradient(P, axis=0)); n = len(P); R = SLIDE_R
    side = norm(np.cross(T, Y)); yaw = np.unwrap(np.arctan2(T[:, 0], T[:, 2])); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    curv = np.gradient(yaw, L); curv = np.convolve(np.pad(curv, 6, 'edge'), np.ones(13) / 13, 'valid')
    bank = np.clip(-curv * .75, -.5, .5); bank *= np.clip(L / 1.2, 0, 1) * np.clip((L[-1] - L) / 1.0, 0, 1)
    b = bank[:, None]; r_ = side * np.cos(b) + np.cross(T, side) * np.sin(b); u_ = np.cross(r_, T)
    k.node = 'Flume'
    def shell(rad, a0, a1, m, lift=0): 
        t = np.linspace(a0, a1, m); return np.stack([P + u_ * (R + lift) + (r_ * math.sin(a) - u_ * math.cos(a)) * rad for a in t], 1), t
    lo, hi = -1.75, 1.75
    I, t = shell(R, lo, hi, 17); O, _ = shell(R + .045, lo, hi, 17)
    uv = np.stack([np.broadcast_to(t * R, (n, 17)), np.broadcast_to(L[:, None], (n, 17))], -1)
    k.sheet('flume', I, uv=uv); k.sheet('flume', O, uv=uv, flip=True)
    k.collide('slide', I.reshape(-1, 3), np.concatenate([np.stack([np.arange(17 * n).reshape(n, 17)[:-1, :-1], np.arange(17 * n).reshape(n, 17)[1:, 1:], np.arange(17 * n).reshape(n, 17)[1:, :-1]], -1).reshape(-1, 3), np.stack([np.arange(17 * n).reshape(n, 17)[:-1, :-1], np.arange(17 * n).reshape(n, 17)[:-1, 1:], np.arange(17 * n).reshape(n, 17)[1:, 1:]], -1).reshape(-1, 3)])) if False else None
    for a in (lo, hi):   # rolled lips
        k.tube('flume', P + u_ * R + (r_ * math.sin(a) - u_ * math.cos(a)) * (R + .022), .042, 8)
    for i in (0, n - 1):  # end rims
        k.tube('flume', [P[i] + u_[i] * R + (r_[i] * math.sin(a) - u_[i] * math.cos(a)) * (R + .022) for a in np.linspace(lo, hi, 17)], .034, 6)
    s = 2.4
    while s < L[-1] - .8:  # joint flanges
        i = int(np.searchsorted(L, s)); k.tube('flume', [P[i] + u_[i] * R + (r_[i] * math.sin(a) - u_[i] * math.cos(a)) * (R + .05) for a in np.linspace(lo, hi, 13)], .022, 6); s += 2.4
    k.node = 'FlumeWater'; W, tw = shell(R - .018, -.80, .80, 11); uw = np.stack([np.broadcast_to(np.linspace(0, 1, 11), (n, 11)), np.broadcast_to(L[:, None], (n, 11))], -1); k.sheet('slide_water', W, uv=uw)
    # Supports: steel posts with a saddle
    k.node = 'Supports'
    for s in (2.6, 5.2, 7.6, 9.9, 11.6):
        if s > L[-1] - 1: continue
        i = int(np.searchsorted(L, s)); p = P[i] - u_[i] * .06; g = min(float(height(p[0], p[2])), 0)
        k.tube('steel', [(p[0], g - .3, p[2]), (p[0], p[1] - .08, p[2])], .06, 12, col='stone'); k.lathe('steel', [(.15, 0), (.15, .03), (.06, .05)], (p[0], g, p[2]), 14)
        k.tube('steel', [P[i] + u_[i] * R + (r_[i] * math.sin(a) - u_[i] * math.cos(a)) * (R + .075) for a in np.linspace(-.7, .7, 7)], .03, 6)
    q = np.linspace(0, L[-1], 32)
    return dict(points=P.tolist(), banking=np.interp(q, L, bank).tolist(), length=float(L[-1]))

def surfaces(k):
    k.node = 'PoolSurface'; V, F = grid_poly(POOL.buffer(.02), .25); P = np.c_[V[:, 0], np.full(len(V), WATER_Y), V[:, 1]]
    # Depth in metres rides in the vertex colour for renderers without a depth texture
    dep = pool_depth(V[:, 0], V[:, 1]); edge = np.array([POOL.exterior.distance(Point(p)) for p in V])
    k.add('pool_water', P, F, np.broadcast_to(Y, P.shape), V, np.c_[dep / 3, np.clip(edge / 2, 0, 1), np.zeros(len(V))])
    k.node = 'TubSurface'; T_ = Point(TUB).buffer(TUB_R - .325, 24); V, F = grid_poly(T_, .12); P = np.c_[V[:, 0], np.full(len(V), TUB_H - .07), V[:, 1]]
    k.add('tub_water', P, F, np.broadcast_to(Y, P.shape), V, np.c_[np.full(len(V), .25), np.clip(np.array([T_.exterior.distance(Point(p)) for p in V]) / 1, 0, 1), np.zeros(len(V))])
    # Waterfall sheet from the spillway into the pool
    k.node = 'Waterfall'; x0 = TUB[0] + TUB_R - .28; y0 = TUB_H - .075; pr = []
    for t in np.linspace(0, 1, 16):
        if t < .25: pr.append((x0 + t / .25 * .43, y0 - .006 * t))
        else: q = (t - .25) / .75; pr.append((x0 + .43 + .34 * q ** .7, y0 - .01 - (y0 - WATER_Y + .06) * q ** 1.7))
    zz = np.linspace(-.33, .33, 13); P = np.array([[(x, y, TUB[1] + z * (1 - .12 * i / 15)) for z in zz] for i, (x, y) in enumerate(pr)])
    k.sheet('waterfall', P, uv=np.array([[(j / 12, i / 15) for j in range(13)] for i in range(16)]), two_sided=False)
    return dict(fall=[x0 + .77, WATER_Y, TUB[1]])

if __name__ == '__main__':
    k = Kit(5); lights = pool(k); deck(k); tub(k); k.split('Paving', 5.0); k.split('Coping', 5.0); k.write('../../models/pool.glb')
    k = Kit(6); sl = slide(k); k.write('../../models/slide.glb'); print('slide length', sl['length'])
    k = Kit(6); sf = surfaces(k); k.write('../../models/water_surfaces.glb')
    json.dump(dict(pool_lights=lights, slide=sl, **sf, outline=np.array(POOL.exterior.coords)[:-1].round(3).tolist(), tub=TUB, tub_r=TUB_R, tub_h=TUB_H, water_y=WATER_Y), open('build_water.json', 'w'))
