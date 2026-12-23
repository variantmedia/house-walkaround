"""Hard landscaping: cut-stone terrace, setts, stepping stones, the fire terrace and the kitchen garden."""
from terrain import *
from shapely.affinity import rotate as srot
UP = Frame((0, 0, 0), X, -Z)
flip = lambda g: Polygon([(x, -z) for x, z in g.exterior.coords], [[(x, -z) for x, z in r.coords] for r in g.interiors])
parts = lambda g: [q for q in getattr(g, 'geoms', [g]) if q.geom_type == 'Polygon' and q.area > .004]
G = lambda x, z: float(height(x, z))
STONES = [(1.0, .94, .84), (.90, .84, .75), (1.06, .98, .86), (.82, .78, .72), (.96, .86, .72)]
def slab(k, poly, y0, y1, mat='ashlar', tint=None):
    for g in parts(poly): k.prism(UP, flip(g), y0, y1, mat, None, mat, k.tint(.10, STONES[k.rng.integers(len(STONES))]) if tint is None else tint, None, tuple(k.rng.uniform(0, 9, 2)))

def ashlar(k, area, u=.38, gap=.009):
    """Random-coursed rectangular slabs on a shared module, clipped to the terrace outline."""
    from shapely.prepared import prep
    x0, z0, x1, z1 = area.bounds; nx, nz = int((x1 - x0) / u) + 1, int((z1 - z0) / u) + 1; used = np.zeros((nz, nx), bool); r = k.rng; pa = prep(area); sizes = [(3, 2), (2, 3), (2, 2), (2, 1), (1, 2), (1, 1)]; w = np.array([.2, .2, .28, .14, .14, .04])
    for j in range(nz):
        for i in range(nx):
            if used[j, i]: continue
            for q in r.choice(6, 6, False, w):
                a, b = sizes[q]
                if i + a <= nx and j + b <= nz and not used[j:j + b, i:i + a].any(): break
            else: a = b = 1
            used[j:j + b, i:i + a] = True; s = sbox(x0 + i * u + gap, z0 + j * u + gap, x0 + (i + a) * u - gap, z0 + (j + b) * u - gap)
            if not pa.intersects(s): continue
            slab(k, s if pa.contains(s) else s.intersection(area), -.004, .012 + r.uniform(-.0025, .0025))

def setts(k, line, off=0., size=(.21, .105), lift=.022, closed=False, keep=None, ground=G):
    """A row of dressed setts along a line; keep(x, z) can leave gaps."""
    P = np.asarray(line, float); S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; n = max(1, int(S[-1] / (size[0] + .008))); r = k.rng
    for i in range(n):
        a = S[-1] * (i + .5) / n; p = np.array([np.interp(a, S, P[:, 0]), np.interp(a, S, P[:, 1])]); e = np.array([np.interp(min(a + .1, S[-1]), S, P[:, 0]) - np.interp(max(a - .1, 0), S, P[:, 0]), np.interp(min(a + .1, S[-1]), S, P[:, 1]) - np.interp(max(a - .1, 0), S, P[:, 1])]); d = norm(v3(e[0], 0, e[1])); m = v3(-d[2], 0, d[0]); c = v3(p[0], 0, p[1]) + m * off
        if keep is not None and not keep(c[0], c[2]): continue
        y = ground(c[0], c[2]) + lift + r.uniform(-.004, .004); k.obox('stone', (c[0], y - .05, c[2]), [d, Y, np.cross(d, Y)], [size[0] / 2 - r.uniform(0, .008), .05, size[1] / 2], .009, k.tint(.14, (.92, .86, .78)), skip=((1, -1),))

def stepping(k, line, step=.72):
    P = np.asarray(line, float); S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; r = k.rng; n = int(S[-1] / step); court = sbox(*COURT)
    for i in range(n + 1):
        a = S[-1] * i / n; x, z = np.interp(a, S, P[:, 0]), np.interp(a, S, P[:, 1]); j = min(a + .1, S[-1]); d = norm(v3(np.interp(j, S, P[:, 0]) - np.interp(j - .2, S, P[:, 0]), 0, np.interp(j, S, P[:, 1]) - np.interp(j - .2, S, P[:, 1]))); q = .07 * (1 if i % 2 else -1); x -= d[2] * q; z += d[0] * q
        if court.contains(Point(x, z)) or DECK.contains(Point(x, z)) or path_line.distance(Point(x, z)) < PATH_W - .05: continue
        m = r.integers(7, 10); t = np.sort(np.linspace(0, 2 * np.pi, m, False) + r.uniform(-.22, .22, m)); R = r.uniform(.24, .31, m); y = G(x, z); slab(k, Polygon([(x + b * math.cos(c), z + b * math.sin(c)) for b, c in zip(R, t)]).buffer(.03, 2).buffer(-.02), y - .05, y + .030 + r.uniform(0, .008), 'flagstone', k.tint(.10, (.74, .70, .63)))

def fire_terrace(k):
    cx, cz = FIREPIT; r = k.rng; R = .78; ring = 0
    while R < FIRE_R - .16:      # rings of wedge-cut setts round the pit
        w = .235; n = int(2 * np.pi * (R + w / 2) / .36); o = r.uniform(0, 1)
        for i in range(n):
            a, b = 2 * np.pi * (i + o) / n + .008 / R, 2 * np.pi * (i + 1 + o) / n - .008 / R; t = np.linspace(a, b, 3); g = Polygon([(cx + (R + .006) * math.cos(q), cz + (R + .006) * math.sin(q)) for q in t] + [(cx + (R + w - .006) * math.cos(q), cz + (R + w - .006) * math.sin(q)) for q in t[::-1]]); slab(k, g, -.004, .013 + r.uniform(-.002, .002), 'ashlar', k.tint(.12, STONES[(ring * 2 + i) % 5]))
        R += w; ring += 1
    def course(R0, d, y0, y1, a0, a1, L, mat='stone', bev=.014, tint=(1., .90, .74)):
        n = max(3, int(R0 * (a1 - a0) / L)); o = r.uniform(0, .5) if a1 - a0 > 6 else 0
        for i in range(n): a = a0 + (a1 - a0) * (i + .5 + o) / n; u = v3(math.cos(a), 0, math.sin(a)); v = v3(-math.sin(a), 0, math.cos(a)); k.obox(mat, v3(cx, (y0 + y1) / 2, cz) + u * (R0 + r.uniform(-.008, .008)), [u, Y, np.cross(u, Y)], [d / 2, (y1 - y0) / 2 - .004, R0 * (a1 - a0) / n / 2 + d * .10 - .004], bev, k.tint(.12, tint))
    k.node = 'FirePit'
    for i in range(3): course(.60, .24, i * .13, (i + 1) * .13, 0, 2 * np.pi, .30)
    
    for i in range(10): t = 2 * np.pi * (np.linspace(i, i + 1, 5) + .5) / 10 + np.linspace(.012, -.012, 5); slab(k, Polygon([(cx + .455 * math.cos(q), cz + .455 * math.sin(q)) for q in t] + [(cx + .765 * math.cos(q), cz + .765 * math.sin(q)) for q in t[::-1]]), .39, .445, 'flagstone', k.tint(.10, (.92, .86, .76)))
    k.lathe('mortar', [(.66, 0), (.66, .40)], (cx, 0, cz), 40); k.lathe('soot', [(.56, .02), (.50, .40)][::-1], (cx, 0, cz), 32); k.lathe('soot', [(.52, .235), (0, .25)], (cx, 0, cz), 32)
    for i in range(70): a, q = r.uniform(0, 6.28), .44 * math.sqrt(r.random()); s = r.uniform(.022, .05); A = np.linalg.qr(r.normal(size=(3, 3)))[0]; k.obox('ember_bed' if r.random() < .6 else 'soot', (cx + q * math.cos(a), .255 + (.44 - q) * .10, cz + q * math.sin(a)), A, [s, s * .8, s * .9], .008)
    for a, y in ((.3, .33), (1.45, .37), (2.5, .41), (3.6, .35)): d = v3(math.cos(a), .16, math.sin(a)); k.tube('bark', [v3(cx, y, cz) - d * .30, v3(cx, y + .02, cz) + d * .32], [.052, .046], 9, (.30, .24, .22))
    for a in range(8): q = a * math.pi / 4; k.colbox('stone', (cx + .6 * math.cos(q), .22, cz + .6 * math.sin(q)), [[math.cos(q), 0, math.sin(q)], Y, [-math.sin(q), 0, math.cos(q)]], [.14, .225, .27])
    k.colbox('stone', (cx, .3, cz), np.eye(3), (.42, .5, .42))
    # Curved seat wall along the edge of the drop
    k.node = 'SeatWall'; a0, a1 = math.radians(-78), math.radians(78)
    for i in range(3): course(FIRE_R - .22, .36, -.12 + i * .16, -.12 + (i + 1) * .16, a0, a1, r.uniform(.34, .44))
    course(FIRE_R - .22, .44, .36, .425, a0 - .01, a1 + .01, .56, 'flagstone', .014, (.98, .90, .78))
    for i in range(12): q = a0 + (a1 - a0) * (i + .5) / 12; k.colbox('stone', (cx + (FIRE_R - .22) * math.cos(q), .15, cz + (FIRE_R - .22) * math.sin(q)), [[math.cos(q), 0, math.sin(q)], Y, [-math.sin(q), 0, math.cos(q)]], [.21, .275, .36])

def kitchen_garden(k):
    x0, z0, x1, z1 = COURT; oak = (.74, .60, .46); r = k.rng; k.node = 'Garden'
    k.add('gravel', [(x0, .006, z0), (x0, .006, z1), (x1, .006, z1), (x1, .006, z0)], [0, 1, 2, 0, 2, 3], np.broadcast_to(Y, (4, 3)), [(x0, z0), (x0, z1), (x1, z1), (x1, z0)], None, 'gravel'); k.colbox('stone', ((x0 + x1) / 2, -.1, (z0 + z1) / 2), np.eye(3), ((x1 - x0) / 2, .105, (z1 - z0) / 2))
    hw, hl, h = GARDEN_BED
    for x, z in GARDEN_BEDS:     # sleeper-built raised beds
        for i in range(2):
            y0, y1 = i * h / 2 + .004, (i + 1) * h / 2 - .003
            for q in (-1, 1): k.box('timber', (x + q * hw - .04, y0, z - hl), (x + q * hw + .04, y1, z + hl), .01, k.tint(.08, oak)); k.box('timber', (x - hw + .04, y0, z + q * hl - .04), (x + hw - .04, y1, z + q * hl + .04), .01, k.tint(.08, oak))
        for q in (-1, 1): k.box('timber', (x + q * hw - .07, h, z - hl - .05), (x + q * hw + .07, h + .035, z + hl + .05), .008, k.tint(.05, oak)); k.box('timber', (x - hw + .07, h, z + q * hl - .07), (x + hw - .07, h + .035, z + q * hl + .07), .008, k.tint(.05, oak))
        k.box('soil', (x - hw, h - .06, z - hl), (x + hw, h - .035, z + hl), 0); k.colbox('wood', (x, h / 2, z), np.eye(3), (hw + .04, h / 2 + .01, hl + .04))
    # Bean tripods and tomatoes on canes
    for x, z in ((-9.38, -3.35), (-9.38, -2.45)):
        for a in range(4): q = a * math.pi / 2 + .4; k.tube('timber', [(x + .30 * math.cos(q), .36, z + .30 * math.sin(q)), (x - .03 * math.cos(q), 2.0, z - .03 * math.sin(q))], .012, 6, oak)
        k.lathe('wool', [(.045, 1.80), (.05, 1.83), (.045, 1.86)], (x, 0, z), 10, (.7, .55, .35))
    for z in (-.55, .05, .65):
        for x in (-6.92 - .32, -6.92 + .32):
            k.tube('timber', [(x, .36, z), (x, 1.32, z)], .011, 6, oak)
            for i in range(7): a, y = r.uniform(0, 6.28), r.uniform(.62, 1.12); R = r.uniform(.026, .04); k.lathe('ceramic', [(R * math.sin(t), -R * .92 * math.cos(t)) for t in np.linspace(0, math.pi, 7)], (x + .19 * math.cos(a), y, z + .19 * math.sin(a)), 9, [(.85, .06, .02), (.9, .16, .03), (.75, .30, .04)][r.integers(3)])
    # Picket fence, open at the two ends of the aisle
    k.node = 'Fence'; gap = .98; runs = [((x0, z1), (GATE_X - gap, z1)), ((GATE_X + gap, z1), (x1, z1)), ((x0, z0), (GATE_X - .7, z0)), ((GATE_X + .7, z0), (x1, z0)), ((x0, z0), (x0, z1)), ((x1, z0), (x1, z1))]
    for a, b in runs:
        a, b = v3(a[0], 0, a[1]), v3(b[0], 0, b[1]); L = np.linalg.norm(b - a); d = (b - a) / L; m = int(L / .125); n = np.cross(d, Y)
        for y in (.24, .72): k.beam('timber', a + Y * y, b + Y * y, .035, .07, 0, oak)
        for i in range(m + 1): c = a + d * L * i / m; t = k.tint(.07, oak); k.obox('timber', c + Y * .47 + n * .028, [d, Y, n], [.036, .43, .009], 0, t, skip=((1, -1),)); k.obox('timber', c + Y * .90 + n * .028, [(d + Y) / math.sqrt(2), (Y - d) / math.sqrt(2), n], [.0255, .0255, .009], 0, t)
        for i in range(max(2, round(L / 1.9) + 1)): c = a + d * L * i / max(1, round(L / 1.9)); k.box('timber', c - v3(.045, 0, .045), c + v3(.045, 1.04, .045), .01, oak); k.lathe('timber', [(.03, 1.04), (.05, 1.07), (.035, 1.12), (0, 1.135)], c, 10, oak)
        k.colbox('wood', (a + b) / 2 + Y * .5, [d, Y, n], [L / 2 + .04, .5, .05])

def urns(k):
    k.node = 'Urns'
    for x, z, s in URNS: y = max(G(x, z), 0) + .012; k.lathe('terracotta', [(0, 0), (.15, 0), (.155, .03), (.24, .30), (.265, .42), (.29, .44), (.29, .50), (.255, .50), (.24, .44)], (x, y, z), 28, k.tint(.08), axis=np.eye(3) * s); k.lathe('soil', [(.25, .455), (0, .47)], (x, y, z), 20, axis=np.eye(3) * s); k.colbox('stone', (x, y + .25 * s, z), np.eye(3), (.21 * s, .25 * s, .21 * s))

if __name__ == '__main__':
    k = Kit(51); k.node = 'Terrace'; inner = DECK.difference(unary_union([POOL.buffer(.30), Point(TUB).buffer(TUB_R - .1)])); pit = Point(FIREPIT).buffer(FIRE_R - .1, 48); edge = DECK.exterior if DECK.geom_type == 'Polygon' else max(DECK.geoms, key=lambda g: g.area).exterior
    ashlar(k, inner.buffer(-.135).difference(pit)); k.split('Terrace', 9.) if hasattr(k, 'split') else None
    k.node = 'Setts'; E = np.array(edge.coords); setts(k, E, 0, (.23, .115), .016, keep=lambda x, z: not (abs(x - CX) < .12 and z < .1) and DECK.buffer(-.02).distance(Point(x, z)) < .3, ground=lambda x, z: 0.)
    i = (PATH[:, 1] > 1.95) & (PATH[:, 1] < 34); clear = unary_union([DECK.buffer(-.02), WALKS.buffer(-.1)])
    for o in (-1, 1): setts(k, PATH[i], o * (PATH_W + .04), lift=.03, keep=lambda x, z: not clear.contains(Point(x, z)))
    k.node = 'Steps'; stepping(k, LOOP); stepping(k, SPUR); stepping(k, SLIDE_WALK); k.node = 'FireFloor'; fire_terrace(k); kitchen_garden(k); urns(k); k.write('../../models/grounds.glb')
