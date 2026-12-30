"""The stone cottage: shell, roofs, joinery, stairs and fitted interior."""
from layout import *
from kit import *

T_DARK, T_MID, T_INT = (.62, .52, .44), (.85, .70, .56), (1.0, .86, .70)
STONE_REVEAL = (.86, .76, .62)

def window(k, f, uc, y0, w, h, cols=3, rows=3, casements=2, t=0.06, tint=T_DARK, glass='glass', depth=-.12, sill=True, timber='timber'):
    """Multi-pane window; f.n faces outdoors. Frame, casements, muntins, glass, sill."""
    b = lambda a0, b0, a1, b1, d0, d1, bv=.006: _fb(k, f, timber, a0, b0, a1, b1, d0, d1, bv, tint)
    u0, u1, y1 = uc - w / 2, uc + w / 2, y0 + h
    b(u0 - .02, y0 - .02, u0 + t, y1 + .02, depth - .08, .03); b(u1 - t, y0 - .02, u1 + .02, y1 + .02, depth - .08, .03)
    b(u0 + t, y1 - t, u1 - t, y1 + .02, depth - .08, .03); b(u0 + t, y0 - .02, u1 - t, y0 + t, depth - .08, .03)
    cw = (w - 2 * t) / casements
    for c in range(casements):
        a, e = u0 + t + c * cw, u0 + t + (c + 1) * cw; s = .045; lo, hi = y0 + t, y1 - t
        b(a, lo, a + s, hi, depth - .02, depth + .035); b(e - s, lo, e, hi, depth - .02, depth + .035)
        b(a + s, hi - s, e - s, hi, depth - .02, depth + .035); b(a + s, lo, e - s, lo + s, depth - .02, depth + .035)
        for i in range(1, cols): x = a + s + (cw - 2 * s) * i / cols; b(x - .009, lo + s, x + .009, hi - s, depth - .008, depth + .022, .003)
        for i in range(1, rows): y = lo + s + (hi - lo - 2 * s) * i / rows; b(a + s, y - .009, e - s, y + .009, depth - .008, depth + .022, .003)
        q = f.p([a + s, e - s, e - s, a + s], [lo + s, lo + s, hi - s, hi - s], depth + .006)
        k.add(glass, q, [0, 1, 2, 0, 2, 3], np.broadcast_to(f.n, (4, 3)), [(0, 0), (1, 0), (1, 1), (0, 1)])
    if sill: b(u0 - .1, y0 - .09, u1 + .1, y0 - .02, -.1, .1, .012)

def _fb(k, f, mat, u0, y0, u1, y1, d0, d1, bv, tint, col=None):
    k.obox(mat, f.p((u0 + u1) / 2, (y0 + y1) / 2, (d0 + d1) / 2), [f.u, f.v, f.n], [(u1 - u0) / 2, (y1 - y0) / 2, (d1 - d0) / 2], bv, k.tint(.08, tint), col)

def curtain(k, x0, x1, y0, y1, z):
    """Linen panel on rings, from its outer edge x0 to its inner edge x1, drawn back to a tieback and falling to the floor."""
    m, n = 26, 72; H = y1 - y0; sd = np.sign(x1 - x0); u = np.linspace(0, 1, n); G, U, C = [], [], []; pl = 6; tie = .56
    for v in np.linspace(0, 1, m):
        g = np.exp(-((v - tie) / .13) ** 2) if v < tie else np.exp(-((v - tie) / .20) ** 2); w = 1 - .50 * g - .10 * (v > tie) * min(1, (v - tie) * 4); a = .021 * (.55 + .45 * min(1, v * 9)) * (1 - .25 * g)
        t = u * pl * 2 * np.pi; fold = np.sin(t + .25 * np.sin(v * 4)) + .30 * np.sin(2 * t + v * 3) * (1 - g) + .12 * np.sin(3 * t - v * 7); d = z + a * fold + .004 * math.sin(v * 9)
        G.append(np.stack([x0 + (x1 - x0) * u * w, np.full(n, y1 - H * v), d], -1)); U.append(np.stack([u * abs(x1 - x0) * 2.2, np.full(n, v)], -1)); C.append(np.clip(.72 + .28 * fold, .25, 1.))
    k.sheet('curtain', np.array(G), None, np.array(U), two_sided=False); L = k.parts[(k.node, 'curtain')]; V, N, UV, _, F = L.pop(); c = np.array(C).reshape(-1, 1); L.append((V, N, UV, np.repeat(c, 3, 1) if len(V) == len(c) else np.ones((len(V), 3)), F))
    yt = y1 - H * tie; xe = x0 + (x1 - x0) * .50; q = np.linspace(0, 2 * np.pi, 25); xm, hw = (x0 + xe) / 2, abs(xe - x0) / 2 + .006; k.sheet('linen', [[(xm + hw * math.cos(a), yt + h + .030 * (math.cos(a) * -sd), z + .030 * math.sin(a)) for a in q] for h in (-.022, .022)], (.27, .34, .21), two_sided=True)
    for i in range(pl + 1): a = x0 + (x1 - x0) * i / pl * .99; k.lathe('brass', [(.0165 + .0024 * math.cos(b), .0024 * math.sin(b)) for b in np.linspace(0, 2 * math.pi, 7)], (a, y1 + .022, z), 14, axis=np.array([Y, X, -Z]))

def shell(k):
    F = Frame((0, 0, 0), X, Y); B = Frame((CX, 0, -CZ), -X, Y); R = Frame((CX, 0, 0), -Z, Y); L = Frame((-CX, 0, -CZ), Z, Y)
    xb = (GPEAK - .12 - EAVE) / GPITCH
    front = Polygon([(-CX, -.3), (CX, -.3), (CX, EAVE - .02), (xb, EAVE - .02), (0, GPEAK - .12), (-xb, EAVE - .02), (-CX, EAVE - .02)])
    side = Polygon([(0, -.3), (CZ, -.3), (CZ, EAVE - .1), (3.5, RIDGE - .12), (0, EAVE - .1)])
    back = sbox(0, -.3, 2 * CX, EAVE - .1)
    wo = lambda x: sbox(x - WIN_W / 2, WIN_Y0, x + WIN_W / 2, WIN_Y1)
    attic = Polygon([(-.95, 4.32), (.95, 4.32), (.95, 5.5), (0, 6.78), (-.95, 5.5)])
    holes_f = [wo(-WIN_X), wo(WIN_X), sbox(-DOOR_W / 2 - .09, FLOOR - .02, DOOR_W / 2 + .09, FLOOR + DOOR_H + .09), attic]
    hl = [sbox(5.0, 1.45, 6.2, 2.75), sbox(3.0, 4.6, 4.0, 5.8)]                 # left wall: dining window, attic window
    hr = [sbox(-SIDE_DOOR_Z - .5, FLOOR - .02, -SIDE_DOOR_Z + .5, FLOOR + 2.05)]
    hb = [sbox(CX + .5, 1.65, CX + 1.8, 2.75)]                                  # over the sink (world x -1.8..-0.5)
    for f, p, h, pr in ((F, front, holes_f, True), (B, back, hb, True), (R, side, hr, True), (L, side, hl, True)):
        q = p.difference(unary_union(h)); k.node = 'Walls'
        k.prism(f, q, -WALL, 0, 'mortar', 'plaster', 'reveal', None, 'stone')
        k.node = 'Stones'
        if f is R: q = q.difference(sbox(-AZ1 + .02, -1, 9, TERR - .2)).union(sbox(-AZ1 + .02, -1, 9, TERR - .2).intersection(q))
        k.stones(f, q.buffer(-.005))
    # Dressed corners
    k.node = 'Stones'
    for cx, cz, sx, sz in ((-CX, 0, -1, 1), (CX, 0, 1, 1), (-CX, -CZ, -1, -1), (CX, -CZ, 1, -1)):
        y, i = -.25, 0
        while y < EAVE - .25:
            h = k.rng.uniform(.22, .32); a, b = (.44, .26) if i % 2 else (.26, .44)
            a, b = a + k.rng.uniform(-.05, .05), b + k.rng.uniform(-.05, .05); o = .055
            k.box('stone', (cx + sx * o, y + .006, cz + sz * o), (cx - sx * a, min(y + h, EAVE - .2) - .006, cz - sz * b), .022, k.tint(.1, (.95, .84, .68)))
            y += h; i += 1
    # Lintels over the front openings
    k.node = 'Trim'
    for x, w, y in ((-WIN_X, WIN_W, WIN_Y1), (WIN_X, WIN_W, WIN_Y1)):
        k.box('timber', (x - w / 2 - .16, y + .02, -.1), (x + w / 2 + .16, y + .2, .085), .015, T_DARK)
    for x in (-WIN_X, WIN_X):
        window(k, F, x, WIN_Y0, WIN_W, WIN_Y1 - WIN_Y0)
        for sd in (-1, 1): curtain(k, x + sd * .81, x + sd * .42, FLOOR + .015, WIN_Y1 + .125, -WALL - .082)
        # Cloth stops nobody, but the view must not end up behind it: solid to the camera alone (see post_import.gd)
        for sd in (-1, 1): k.colbox('view', (x + sd * .615, (FLOOR + WIN_Y1) / 2, -WALL - .070), np.eye(3), (.22, (WIN_Y1 - FLOOR) / 2 + .1, .060))
        k.tube('brass', [(x - .93, WIN_Y1 + .16, -WALL - .082), (x + .93, WIN_Y1 + .16, -WALL - .082)], .0095, 12); [k.lathe('brass', [(.0095, 0), (.014, .004), (.010, .010), (.019, .024), (.019, .034), (.008, .047), (0, .049)], (x + sd * .93, WIN_Y1 + .16, -WALL - .082), 16, axis=np.array([Y, X * sd, -Z * sd])) for sd in (-1, 1)]; [k.tube('brass', [(x + sd * .86, WIN_Y1 + .16, -WALL), (x + sd * .86, WIN_Y1 + .16, -WALL - .082)], .006, 8) for sd in (-1, 1)]
    window(k, L, 5.6, 1.45, 1.2, 1.3); window(k, L, 3.5, 4.6, 1.0, 1.2, 2, 3); window(k, B, CX + 1.15, 1.65, 1.3, 1.1, 2, 3)
    # Attic gable window: posts, mullions and a small triangular light
    G = lambda a, b, w=.13, d=.16, z=.02: k.beam('timber', (a[0], a[1], z - d / 2 + .06), (b[0], b[1], z - d / 2 + .06), w, d, .012, k.tint(.08, T_DARK), up=(0, 0, 1))
    G((-1.02, 4.36), (1.02, 4.36), .16); G((-.93, 4.36), (-.93, 5.62)); G((.93, 4.36), (.93, 5.62)); G((-.93, 5.5), (.93, 5.5), .12)
    G((-1.0, 5.48), (0, 6.86)); G((1.0, 5.48), (0, 6.86)); G((0, 5.5), (0, 6.7), .07); 
    for s_ in (-1, 1): G((0, 5.95), (s_ * .5, 6.08), .05, .1)
    for x in (-.31, .31): G((x, 4.42), (x, 5.45), .05, .08, -.04)
    for y in (4.78, 5.12): 
        for a, b in ((-.88, -.33), (.33, .88)): G((a, y), (b, y), .025, .05, -.04)
    P = np.array([(-.9, 4.4), (.9, 4.4), (.9, 5.5), (0, 6.75), (-.9, 5.5)])
    k.add('glass', F.p(P[:, 0], P[:, 1], -.09), [0, 1, 2, 0, 2, 4, 2, 3, 4], np.broadcast_to(Z, (5, 3)))
    k.collide('stone', F.p(P[:, 0], P[:, 1], -.09), [0, 1, 2, 0, 2, 4, 2, 3, 4, 2, 1, 0, 4, 2, 0, 4, 3, 2])
    for f, u, y0, w, h in ((F, -WIN_X, WIN_Y0, WIN_W, 1.4), (F, WIN_X, WIN_Y0, WIN_W, 1.4), (L, 5.6, 1.45, 1.2, 1.3), (L, 3.5, 4.6, 1, 1.2), (B, CX + 1.15, 1.65, 1.3, 1.1)):
        k.colbox('stone', f.p(u, y0 + h / 2, -.12), [f.u, f.v, f.n], [w / 2, h / 2, .05])
    # Timber band under the gable window, with bracketed ends
    k.box('timber', (-2.35, 4.02, -.02), (2.35, 4.22, .16), .02, T_DARK)
    for x in np.linspace(-2.1, 2.1, 8): k.box('timber', (x - .05, 3.92, -.02), (x + .05, 4.02, .13), .012, T_DARK)

def roofs(k):
    k.node = 'Roof'
    ov, ev, gv = .38, .5, .62       # rake overhang, eave overhang, front gable overhang
    ex = CX + ov; sl = math.hypot(1, PITCH); gs = math.hypot(1, GPITCH)
    xe = (GPEAK - EAVE + ev * PITCH) / GPITCH; za = -(GPEAK - EAVE) / PITCH
    fr = Frame((0, EAVE, 0), X, (0, PITCH, -1)); bk = Frame((0, EAVE, -CZ), -X, (0, PITCH, 1))
    v = lambda z: -z * sl            # slope distance from the wall line
    top = 3.5 * sl
    fp = [Polygon([(-ex, v(ev)), (-xe, v(ev)), (0, v(za)), (0, top), (-ex, top)]), Polygon([(ex, v(ev)), (ex, top), (0, top), (0, v(za)), (xe, v(ev))])]
    bp = sbox(-ex, v(ev), ex, top)
    hole = lambda f: sbox(min(f * CHIM[0], f * CHIM[2]), 0, max(f * CHIM[0], f * CHIM[2]), 9)
    ch_b = sbox(-CHIM[2], (CZ + CHIM[1]) * sl, -CHIM[0], (CZ + CHIM[3]) * sl)
    gl = Frame((0, GPEAK, 0), Z, (1, GPITCH, 0)); gr = Frame((0, GPEAK, 0), -Z, (-1, GPITCH, 0))   # left and right gable slopes
    pl = Polygon([(gv, 0), (gv, -xe * gs), (ev, -xe * gs), (za, 0)]); pr = Polygon([(-gv, 0), (-za, 0), (-ev, -xe * gs), (-gv, -xe * gs)])
    for f, p in [(fr, fp[0]), (fr, fp[1]), (bk, bp.difference(ch_b)), (gl, pl), (gr, pr)]:
        inner = p.buffer(0)
        k.prism(f, inner, .02, .10, 'roofdeck', 'boards', 'timber', T_MID, 'wood')
        k.shingles(Frame(f.o + f.n * .10, f.u, f.v), p, base=(.62, .64, .70))
        # plaster ceiling between the rafters, inside the walls only
    # Ridge and valley caps
    for a, b in (((-ex, RIDGE + .13, -3.5), (ex, RIDGE + .13, -3.5)), ((0, GPEAK + .14, gv), (0, GPEAK + .14, za + .1))):
        a, b = v3(*a), v3(*b); L = np.linalg.norm(b - a); d = (b - a) / L; n = int(L / .2); sd = np.cross(d, Y); pt = PITCH if abs(d[0]) > .5 else GPITCH
        for i in range(n):
            c = a + d * (i + .5) * L / n
            for s_ in (-1, 1):
                ax = norm(sd * s_ - Y * pt); k.obox('shingle', c + ax * .1 + Y * (.012 + .004 * (i % 2)), [ax, np.cross(d, ax), d], [.11, .012, .12], .003, k.tint(.25, (.55, .57, .62)))
    for s_ in (-1, 1): k.beam('lead', (s_ * xe, EAVE - ev * PITCH + .135, ev), (0, GPEAK + .125, za), .16, .015, .004)
    # Bargeboards, fascias, exposed rafter tails
    k.node = 'Trim'
    for s_ in (-1, 1):
        k.beam('timber', (s_ * (xe + .05), GPEAK - GPITCH * (xe + .05) - .06, gv - .03), (0, GPEAK - .06, gv - .03), .09, .30, .015, T_DARK)
        k.beam('timber', (s_ * xe * .98, GPEAK - GPITCH * xe * .98 - .10, .1), (0, GPEAK - .12, .1), .12, .2, .012, T_DARK)
        for z0, z1 in ((ev + .02, -3.5), (-CZ - ev - .02, -3.5)):
            k.beam('timber', (s_ * (ex + .01), main_roof(z0) - .04, z0), (s_ * (ex + .01), RIDGE - .04, z1), .07, .24, .012, T_DARK)
    ye = EAVE - ev * PITCH
    for a, b in ((-ex, -xe - .02), (xe + .02, ex)): k.box('timber', (a, ye - .1, ev - .01), (b, ye + .06, ev + .04), .01, T_DARK)
    k.box('timber', (-ex, ye - .1, -CZ - ev - .04), (ex, ye + .06, -CZ - ev + .01), .01, T_DARK)
    for x in np.r_[np.arange(-ex + .2, -xe, .42), np.arange(xe + .2, ex, .42)]: k.beam('timber', (x, ye + .0, ev - .03), (x, EAVE - .05, .0), .07, .1, .008, T_DARK)
    for x in np.arange(-ex + .2, ex, .45): k.beam('timber', (x, ye, -CZ - ev + .03), (x, EAVE - .05, -CZ), .07, .1, .008, T_DARK)
    # Gable king post, collar and finial
    k.lathe('timber', [(0, 0), (.045, 0), (.045, .12), (.07, .15), (.035, .2), (.085, .27), (.095, .33), (.07, .4), (.02, .44), (0, .45)], (0, GPEAK + .12, gv - .05), 14, T_DARK)
    # Gutters and downpipes
    for a, b in ((-ex, -xe), (xe, ex)):
        P = [[(x, ye - .02 - .06 * math.sin(t), ev + .10 - .06 * math.cos(t)) for t in np.linspace(0, math.pi, 7)] for x in (a, b)]
        k.sheet('copper', np.array(P), two_sided=True)
    for x in (-CX + .02, CX - .12): k.tube('copper', [(x, ye - .06, ev + .08), (x, ye - .2, ev + .06), (x, ye - .45, .14), (x, .1, .12)], .035, 8)

def chimney(k):
    k.node = 'Stones'; x0, z0, x1, z1 = CHIM; top = 9.05
    k.box('mortar', (x0, FLOOR, z0), (x1, top, z1), 0, col='stone')
    # Below the roof the stones belong to the attic, so that its lamps light them
    for o, u, w in (((x0, 0, z1), X, x1 - x0), ((x1, 0, z0), -X, x1 - x0), ((x1, 0, z1), -Z, z1 - z0), ((x0, 0, z0), Z, z1 - z0)):
        a, b = (main_roof(o[2] + u[2] * q) - .12 for q in (0, w)); f = Frame(o, u, Y)
        k.stones(f, Polygon([(0, a), (w, b), (w, top), (0, top)]), proud=(.02, .05), widths=(.2, .45))
        k.node = 'Interior'; k.stones(f, Polygon([(0, 3.5), (w, 3.5), (w, b), (0, a)]), proud=(.02, .05), widths=(.2, .45)); k.node = 'Stones'
    k.box('stone', (x0 - .1, top - .02, z0 - .1), (x1 + .1, top + .12, z1 + .1), .02, (.8, .72, .6))
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    k.lathe('iron', [(.17, 0), (.17, .42), (.19, .42), (.19, .45), (0, .45)], (cx, top + .12, cz), 18)
    k.lathe('iron', [(0, 0), (.33, .0), (.33, .02), (.05, .2), (0, .21)], (cx, top + .66, cz), 18)
    for a in range(4): k.tube('iron', [(cx + .16 * math.cos(a * math.pi / 2), top + .5, cz + .16 * math.sin(a * math.pi / 2)), (cx + .18 * math.cos(a * math.pi / 2), top + .7, cz + .18 * math.sin(a * math.pi / 2))], .01, 5)

SLAB = .15       # how high each outside step is
def slope(k, col, lo, hi, a, b, top, up):
    """A smooth way up a few outside steps, in place of their edges: lo and hi are the fronts of the lowest and highest tread as (along, y),
    a to b is how wide it is, top how far the floor above goes on, and up the frame its along and height are measured in."""
    m = (hi[1] - lo[1]) / (hi[0] - lo[0]); r = SLAB / 2; foot = lo[0] - (lo[1] - r + .06) / m; head = hi[0] + r / m
    over = [(head, hi[1]), (top, hi[1])] if head < top else [(top, hi[1] - (head - top) * m)]      # a slope that is still climbing at the wall stops there: past it the outline would cross itself, and be solid from below
    k.prism(up, Polygon([(foot, -.06), *over, (top, -.5), (foot, -.5)]), a, b, None, col=col)

def porch(k):
    k.node = 'Stones'
    # Landing and steps of thick slabs on rubble
    for i, (d, w) in enumerate(((.95, 1.25), (1.27, 1.4), (1.59, 1.55), (1.9, 1.7))):
        y = FLOOR - i * .15
        k.box('flagstone', (-w, y - .06, 0), (w, y, d + .03), .012, k.tint(.05, (1.0, .92, .8)))
        k.box('mortar', (-w + .02, y - .16, 0), (w - .02, y - .05, d), 0)
        k.stones(Frame((-w + .02, 0, d - .03), X, Y), sbox(0, y - .16, 2 * w - .04, y - .06), rows=(.1, .1), widths=(.25, .5), proud=(.0, .02))
        for sg in (-1, 1): k.stones(Frame((sg * (w - .03), 0, d if sg > 0 else 0), -Z * sg, Y), sbox(0, y - .16, d, y - .06), rows=(.1, .1), proud=(0, .02))
        # Up the middle she walks on a slope. The slabs are solid only where they stick out beyond it.
        if i: [k.colbox('stone', (sg * (w + 1.25) / 2, y - .3, d / 2), np.eye(3), ((w - 1.25) / 2, .3, d / 2)) for sg in (-1, 1)]
    front = [(d + .015, FLOOR - i * SLAB) for i, d in ((3, 1.9), (2, 1.59), (1, 1.27), (0, .95))]
    slope(k, 'stone', (-front[0][0], front[0][1]), (-front[-1][0], FLOOR), -1.25, 1.25, 0, Frame((0, 0, 0), -Z, Y)); k.touch('flight', [(0, y, z) for z, y in front], Y, size=2.5)
    # Awning: hipped shingle roof on curved brackets
    k.node = 'Roof'; w, d, yt, yb = 1.55, 1.2, 3.78, 3.18; r = .55
    A = [v3(-r - .35, yt, .02), v3(r + .35, yt, .02), v3(w, yb, d), v3(-w, yb, d), v3(-w, yb, .02), v3(w, yb, .02)]
    for ids in ((3, 2, 1, 0), (2, 5, 1), (4, 3, 0)):
        q = np.array([A[i] for i in ids]); u = norm(q[1] - q[0]); n = norm(np.cross(q[1] - q[0], q[2] - q[0])); f = Frame(q[0], u, np.cross(n, u))
        p2 = Polygon([((p - q[0]) @ f.u, (p - q[0]) @ f.v) for p in q])
        k.prism(f, p2, -.05, .0, 'roofdeck', 'boards', 'timber', T_MID); k.shingles(f, p2, expose=.15, base=(.62, .56, .52))
    k.node = 'Trim'
    for a, b in ((3, 2), (2, 5), (4, 3)): k.beam('timber', A[a] - Y * .06, A[b] - Y * .06, .07, .13, .012, T_DARK)
    for sg in (-1, 1):
        x = sg * 1.22
        k.beam('timber', (x, 1.95, .1), (x, 3.12, .1), .13, .13, .015, T_DARK); k.beam('timber', (x, 3.08, .04), (x, 3.08, 1.12), .11, .13, .015, T_DARK)
        arc = [(x, 2.05 + 1.0 * math.sin(t), .16 + .82 * (1 - math.cos(t))) for t in np.linspace(.0, math.pi / 2, 7)]
        for a, b in zip(arc[:-1], arc[1:]): k.beam('timber', a, b, .09, .1, .01, T_DARK, up=(0, .5, -1))
    k.box('boards', (-1.3, 3.1, .0), (1.3, 3.13, 1.1), 0, T_MID)

def door_frame(k):
    k.node = 'Trim'; w, h = DOOR_W / 2, DOOR_H; y = FLOOR
    for s_ in (-1, 1): k.box('timber', (s_ * w, y - .02, -WALL - .02), (s_ * (w + .1), y + h + .1, .05), .012, T_DARK)
    k.box('timber', (-w - .1, y + h, -WALL - .02), (w + .1, y + h + .1, .05), .012, T_DARK)
    k.box('timber', (-w - .2, y + h + .1, -.02), (w + .2, y + h + .26, .09), .02, T_DARK)
    k.box('flagstone', (-w, y - .03, -WALL), (w, y + .012, .04), .006)
    for s_ in (-1, 1): [k.touch('jamb', [(s_ * (w + .05), y, z), (s_ * (w + .05), y + h, z)], v3(0, 0, o), size=.1) for z, o in ((.05, 1), (-WALL - .02, -1))]

def door_leaf(path, w, glazed=True, tint=(.78, .55, .38)):
    """A plank door with a glazed upper half. Origin on the hinge; opens about +Y."""
    k = Kit(7); h = DOOR_H - .02; t = .055; f = Frame((0, 0, 0), X, Y)
    def b(a0, b0, a1, b1, d=0): k.box('door_wood', (a0, b0, -t / 2 - d), (a1, b1, t / 2 + d), .008, k.tint(.06, tint))
    g0, g1 = 1.12, 1.94
    b(0, 0, .13, h); b(w - .13, 0, w, h); b(.13, 0, w - .13, .2); b(.13, h - .13, w - .13, h)
    b(.13, g0 - .14, w - .13, g0)
    n = 5
    for i in range(n): a = .13 + (w - .26) * i / n; b(a + .002, .2, a + (w - .26) / n - .002, g0 - .14, -.012)
    if glazed:
        for i in (1, 2): x = .13 + (w - .26) * i / 3; b(x - .012, g0, x + .012, g1, -.008)
        for i in (1, 2): y = g0 + (g1 - g0) * i / 3; b(.13, y - .012, w - .13, y + .012, -.008)
        for s_ in (1, -1): k.add('glass', f.p([.13, w - .13, w - .13, .13], [g0, g0, g1, g1], .002 * s_), [0, 1, 2, 0, 2, 3][::s_], np.broadcast_to(Z * s_, (4, 3)))
    b(.13, g1, w - .13, h - .13)
    for s_ in (-1, 1):
        k.lathe('brass', [(0, 0), (.03, 0), (.03, .008), (.011, .014), (.011, .045), (.027, .055), (.03, .07), (.02, .085), (0, .088)], (w - .065, 1.0, s_ * t / 2), 14, axis=np.array([[1, 0, 0], [0, 0, s_], [0, -s_, 0]], float))
        k.touch('knob', (w - .065, 1.0, s_ * (t / 2 + .088)), v3(0, 0, s_), X, .06)
        for y in (.32, 1.72): k.box('iron', (.01, y - .02, s_ * (t / 2)), (.42, y + .02, s_ * (t / 2 + .006)), .003)
    k.write(path)

def _slab(x0, y0, z0, x1, y1, z1):
    q = Kit(1); q.colbox('c', ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), np.eye(3), ((x1 - x0) / 2, (y1 - y0) / 2, (z1 - z0) / 2)); return q.cols['c'][0]

def interior(k):
    from boards import lay, edge_strip
    from stairs import staircase, OAK_D
    # Low reading platform, so the nook shows through the gable window
    k.node = 'Interior'
    for x0, z0, x1, z1, h, row in ((-1.18, -2.25, 1.22, -WALL, .34, 3), (-1.0, -2.52, 1.04, -2.24, .17, 6)):
        k.box('oak', (x0 + .02, ATTIC, z0 + .02), (x1 - .02, ATTIC + h - .004, z1), 0, OAK_D, 'wood'); k.node = 'BoardsAttic'; lay(k, sbox(x0 + .013, z0 + .013, x1 - .013, z1), ATTIC + h, 'x'); t = (1.0, .985, .96)
        edge_strip(k, (x0, z0 + .014), (x1, z0 + .014), (0, -1), ATTIC + h, .004, .028, tone=t, row=row, ends=True); [edge_strip(k, (a, z0 + .014), (a, z1), (o, 0), ATTIC + h, .004, .028, tone=t, row=row + 1) for a, o in ((x0 + .014, -1), (x1 - .014, 1))]; k.node = 'Interior'
    k.node = 'Interior'; xi, zf, zb = CX - WALL, -WALL, -CZ + WALL
    k.collide('wood', *_slab(-xi, FLOOR - .1, zb, xi, FLOOR, zf)); k.box('timber', (-xi, FLOOR - .1, zb), (xi, FLOOR - .004, zf), 0, (.3, .25, .2))
    k.node = 'BoardsGround'; lay(k, sbox(-xi, zb, xi, zf), FLOOR, 'z'); k.node = 'Interior'
    # Attic floor slab with a stair opening; painted boards below, floorboards above
    slab = sbox(-xi, -zf, xi, -zb).difference(sbox(ATTIC_HOLE[0], -ATTIC_HOLE[3], ATTIC_HOLE[2], -ATTIC_HOLE[1])).difference(sbox(CHIM[0], -CHIM[3], CHIM[2], -CHIM[1]))
    up = Frame((0, 0, 0), X, -Z)
    k.prism(up, slab, CEIL, ATTIC, None, 'plaster', 'timber', None, 'wood')
    k.node = 'BoardsAttic'; lay(k, Polygon([(x, -z) for x, z in slab.exterior.coords], [[(x, -z) for x, z in q.coords] for q in slab.interiors]).difference(sbox(-1.1, -2.2, 1.14, 0)).difference(sbox(-.94, -2.46, .98, -2.1)), ATTIC, 'z', tone=(1.04, 1.04, 1.03)); k.node = 'Interior'
    for z in np.arange(-6.2, -.4, .95):     # ceiling beams
        x0 = -xi if not (ATTIC_HOLE[1] - .1 < z < ATTIC_HOLE[3] + .1) else ATTIC_HOLE[2] + .10      # these die into the trimmer round the stairwell
        if abs(z - ATTIC_HOLE[1]) < .1: x0, z = ATTIC_HOLE[2] + .10, ATTIC_HOLE[1] - .05
        k.box('timber', (x0, CEIL - .15, z - .07), (xi, CEIL, z + .07), .012, k.tint(.08, T_MID))
    # Skirting and picture rail
    for a, b in (((-xi, zf - .02), (-.65, zf)), ((.65, zf - .02), (xi, zf)), ((-1.0, zb), (xi, zb + .02)), ((-xi, zb), (-xi + .02, zf)), ((xi - .02, -5.35), (xi, zf)), ((xi - .02, zb), (xi, -6.45))):
        k.box('timber', (a[0], FLOOR, a[1]), (b[0], FLOOR + .13, b[1]), .006, T_INT)
    # Attic ceiling: boards under rafters
    s_ = Frame((0, EAVE - .02, 0), X, (0, PITCH, -1)); b_ = Frame((0, EAVE - .02, -CZ), -X, (0, PITCH, 1))
    for z in np.arange(-xi + .35, xi, .8):
        if abs(z) > 1.75: k.beam('timber', (z, main_roof(-WALL) - .1, -WALL), (z, RIDGE - .1, -3.5), .1, .14, .012, k.tint(.08, T_MID))
        k.beam('timber', (z, main_roof(-WALL) - .1, -CZ + WALL), (z, RIDGE - .1, -3.5), .1, .14, .012, k.tint(.08, T_MID))
    k.box('timber', (-xi, RIDGE - .26, -3.6), (xi, RIDGE - .06, -3.4), .015, T_MID)
    for x in (-2.55, -.95, .95, 2.55): k.box('timber', (x - .06, 5.86, -5.45), (x + .06, 6.02, -1.55), .012, T_MID)   # collar ties
    k.box('timber', (-.06, GPEAK - .24, -3.3), (.06, GPEAK - .06, -.36), .012, T_MID)
    # Gable rafters stop at the valleys, where the gable runs into the main roof
    valley = lambda z: (GPEAK - EAVE + PITCH * z) / GPITCH; ze = -(GPEAK - EAVE) / PITCH
    for q in (-1, 1): k.beam('timber', (q * valley(-.36), gable_roof(valley(-.36)) - .13, -.36), (0, GPEAK - .13, ze), .11, .14, .012, k.tint(.08, T_MID))
    for z in (-.8, -1.6, -2.4):
        for q in (-1, 1): k.beam('timber', (q * valley(z), gable_roof(valley(z)) - .12, z), (0, GPEAK - .12, z), .09, .13, .012, k.tint(.08, T_MID), up=(0, 1, .01))
    # Low knee walls close off the unusable eaves
    for x0, x1, z in ((-xi, -2.3, -.95), (2.3, xi, -.95), (-xi, CHIM[0], -6.05), (CHIM[0], xi, -6.05)):
        k.box('boards', (x0, ATTIC, z - .02), (x1, main_roof(z) - .1, z + .02), 0, T_INT, col='wood')
    for q in (-1, 1): k.box('boards', (q * 2.3 - .02, ATTIC, -.95), (q * 2.3 + .02, 4.1, -WALL), 0, T_INT, col='wood')
    staircase(k)
    # The fireplace is its own model: see hearth.py
    # Interior side door frame to the library
    z = SIDE_DOOR_Z
    for q in (-1, 1): k.box('timber', (xi - .02, FLOOR, z + q * .5), (CX + .04, FLOOR + 2.12, z + q * .42), .01, T_INT)
    for q in (-1, 1): [k.touch('jamb', [(x, FLOOR, z + q * .46), (x, FLOOR + 2.0, z + q * .46)], v3(o, 0, 0), size=.08) for x, o in ((xi - .02, -1), (CX + .04, 1))]
    k.box('timber', (xi - .02, FLOOR + 2.05, z - .52), (CX + .04, FLOOR + 2.15, z + .52), .01, T_INT)

def joinery(k):
    """Built-ins that carry the wall out to the face of the fireplace: a cased passage
    to the library on one side, a log store and a window-side daybed on the other."""
    from props import shelf, cushion, SAGE, N_
    from library import Pool, fill, placed
    k.node = 'Mesh'; f = FLOOR; xi, xf_ = CX - WALL, 2.93; oak = (.62, .47, .36); up = CEIL - f
    b = lambda m, x0, y0, z0, x1, y1, z1, bv=.004, t=None, col=None: k.box(m, (x0, f + y0, z0), (x1, f + y1, z1), bv, t, col)
    # Library passage: the wall above it is as deep as the chimney breast
    zl, zr = -CZ + WALL, -5.425
    b('plaster', xf_, 2.17, zl, xi, up, -5.08, 0, None, 'wood'); b('plaster', xf_, 1.64, -5.415, xi, 2.17, -5.08, 0); b('oak', xf_ + .09, 1.62, zr - .012, xi, 1.655, zr + .05, .005, N_)
    b('boards', xf_ - .01, 2.155, zl, xi, 2.172, zr, 0, T_INT)
    b('timber', xf_ - .05, 0, zl, xf_ + .09, 2.14, zl + .11, .01, oak, 'wood'); b('timber', xf_ - .05, 0, zr - .075, xf_ + .09, 2.14, zr + .06, .01, oak); b('timber', xf_ - .07, 2.12, zl, xf_ + .10, 2.32, zr + .08, .014, oak)
    b('paint', xf_ + .05, 0, zr + .006, xi, 1.63, zr + .05, 0, (.20, .25, .18))
    for i in range(6): a = xf_ + .09 + (xi - xf_ - .09) * i / 6; e = a + (xi - xf_ - .09) / 6 - .004; b('paint', a, 0, zr, e, 1.63, zr + .05, .004, k.tint(.03, SAGE)); b('paint', a, 0, zl, e, 1.05, zl + .018, .004, k.tint(.03, SAGE))
    b('oak', xf_ + .09, 1.05, zl, xi, 1.085, zl + .045, .006, N_)
    # Log store beside the fire, with shelves over it
    z0, z1 = -3.175, -2.60; xb = 3.46
    b('paint', xf_, 1.64, -3.47, xi, up, z0, 0, SAGE); b('paint', xf_ + .02, 0, -3.215, xi, 1.66, z0, .004, SAGE); b('paint', xf_, 0, z1, xi, up, z1 + .045, .004, SAGE); b('paint', xb, 0, z0, xb + .02, up, z1, 0, (.20, .25, .18))
    b('paint', xf_, 0, z0, xb, .09, z1, .004, SAGE); [b('oak', xf_, y, z0, xb, y + .035, z1, .005, N_) for y in (.09, 1.42, 1.80, 2.14)]; b('paint', xf_ - .03, 2.52, -3.47, xi, up, z1 + .075, .012, SAGE); b('paint', xf_ - .012, 0, -3.33, xf_, 2.52, z0 + .012, .004, SAGE); b('paint', xf_ - .012, 0, z1 - .012, xf_, 2.52, z1 + .055, .004, SAGE)
    r = k.rng; y = .127; row = 0; A = np.array([Z, -X, -Y])
    while y < 1.30:
        z = z0 + .012 + (.035 if row % 2 else 0); hi = 0
        while z < z1 - .085:
            R = r.uniform(.044, .066); R = min(R, (z1 - z - .012) / 2); L = r.uniform(.42, .47); c = (xb - .01, f + y + R - .008 * (row > 0), z + R); T = k.tint(.2, (1, .92, .8))
            k.lathe('bark', [(R, 0), (R * r.uniform(.94, 1.04), L * .5), (R, L)], c, 11, T, axis=A); k.lathe('oak', [(R, L), (R * .55, L + .002), (0, L + .003)], c, 11, k.tint(.16, (1.15, .92, .66)), axis=A, uvs=2.); z += 2 * R + .003; hi = max(hi, R)
        y += 2 * hi * .93; row += 1
    k.colbox('wood', (3.2, f + .75, (z0 + z1) / 2), np.eye(3), (.27, .75, .3))
    p = Pool('living', 'fire'); [fill(k, Frame((xb, f + yy, n0), Z, Y), 0, n1 - n0, 0, .22, .30, p) for yy, n0, n1 in ((1.455, z0 + .02, z0 + .40), (1.835, z0 + .18, z1 - .02))]; placed('joinery_fire', p.used)
    k.lathe('ceramic', [(0, 0), (.05, 0), (.075, .07), (.06, .15), (.03, .19), (.036, .21)], (3.2, f + 1.455, z1 - .11), 24, (.60, .44, .32)); k.lathe('ceramic', [(0, 0), (.05, 0), (.07, .10), (.04, .17), (.045, .18)], (3.2, f + 1.835, z0 + .1), 24, (.95, .92, .84)); k.lathe('ceramic', [(0, 0), (.09, 0), (.14, .07), (.135, .072), (.08, .012)], (3.2, f + 2.175, (z0 + z1) / 2), 28, (.42, .48, .42))
    # Daybed under the bookshelves, long enough to lie down and read by the fire
    za, zb_, x0 = z1 + .045, -.50, 3.07
    b('paint', x0 + .05, 0, za, xi, .07, zb_, 0, (.20, .25, .18)); b('paint', x0 + .015, .07, za, xi, .39, zb_, 0, SAGE); b('oak', x0 - .015, .39, za, xi, .42, zb_ + .012, .008, N_); n = 3; w = (zb_ - za) / n
    for i in range(n):
        a = za + w * i; b('paint', x0, .085, a + .006, x0 + .016, .38, a + w - .006, .005, SAGE); b('paint', x0 - .004, .13, a + .05, x0 + .002, .335, a + w - .05, .003, (.37, .44, .34))
        k.lathe('brass', [(0, 0), (.007, 0), (.007, .014), (.015, .022), (0, .03)], (x0 - .003, f + .235, a + w / 2), 12, axis=A)
    cushion(k, 'canvas', (3.49, f + .485, (za + zb_) / 2), (.80, .13, zb_ - za - .02), (1.02, .95, .82), .10, n=18); k.colbox('wood', (3.49, f + .26, (za + zb_) / 2), np.eye(3), (.41, .26, (zb_ - za) / 2))
    for i in range(16): z = za + (zb_ - za) * i / 16; b('paint', xi - .016, .5, z, xi, 1.29, z + (zb_ - za) / 16 - .003, .003, k.tint(.03, SAGE))
    tilt = lambda a: [Z, (-math.sin(-a), math.cos(a), 0), (-math.cos(a), math.sin(a), 0)]
    for z, w_, h, c, m in ((-2.24, .56, .50, (.98, .90, .76), 'linen'), (-1.66, .56, .50, (.27, .34, .21), 'linen'), (-1.08, .56, .50, (.98, .90, .76), 'linen'), (-1.98, .42, .36, (.50, .15, .07), 'linen'), (-1.36, .42, .34, (1.05, .98, .88), 'wool')): d = .15 if w_ > .5 else .30; cushion(k, m, (xi - d, f + .55 + h / 2, z), (w_, h, .17), c, .66, axes=tilt(.22))
    for i in range(2): cushion(k, 'wool', (3.42, f + .572 + .04 * i, -.76), (.42, .046, .34), (.46, .14, .07) if i else (1.05, .98, .88), .3, n=10)
    p = Pool('living', 'daybed'); shelf(k, Frame((xi, f, za), Z, Y), zb_ - za, 2.47, .28, 3, 3, base=1.29, tint=SAGE, mat='paint', skip_books=((1, 1),), pool=p); placed('joinery', p.used); b('paint', xi - .30, 2.52, za, xi, up, zb_ + .02, .012, SAGE)
    b('lamp_small', xi - .22, 1.284, za + .1, xi - .20, 1.291, zb_ - .1, 0); k.lathe('ceramic', [(0, 0), (.05, 0), (.08, .08), (.05, .17), (.03, .2), (.036, .22)], (xi - .14, f + 1.76, (za + zb_) / 2 - .14), 24, (.55, .62, .58)); k.lathe('ceramic', [(0, 0), (.06, 0), (.10, .05), (.096, .052), (.05, .012)], (xi - .14, f + 1.76, (za + zb_) / 2 + .14), 24, (.95, .9, .8))

def railing(k, pts, mat='timber', tint=T_DARK, h=1.02, simple=False, posts=True, baluster='timber', gap=.115):
    """Posts, rails and balusters along a horizontal polyline, with one thin collider per run."""
    for a, b in zip(pts[:-1], pts[1:]):
        a, b = v3(*a), v3(*b); L = np.linalg.norm(b - a); d = (b - a) / L; n = max(1, round(L / 1.9)) if not simple else 1
        k.beam(mat, a + Y * (h - .03), b + Y * (h - .03), .1 if not simple else .06, .055, .012, tint)
        k.beam(mat, a + Y * .12, b + Y * .12, .055, .05, .008, tint)
        if not simple: k.beam(mat, a + Y * (h - .16), b + Y * (h - .16), .045, .05, .008, tint)
        for i in range(n + 1):
            c = a + d * L * i / n; r = .055 if not simple else .035
            if posts: k.box(mat, c - v3(r, .0, r), c + v3(r, h + .1, r), .012, tint)
        m = int(L / gap)
        for i in range(1, m): c = a + d * L * i / m; k.box(baluster, c + v3(-.011, .12, -.011), c + v3(.011, h - .04, .011), .003, tint if baluster == mat else None)
        k.colbox('wood', (a + b) / 2 + Y * h / 2, [d, Y, np.cross(d, Y)], [L / 2 + .03, h / 2, .04])
        if L > .5: k.touch('rail', [a + Y * (h - .0025), b + Y * (h - .0025)], Y, size=.1 if not simple else .06)

def flower_boxes(k):
    k.node = 'Trim'
    for x in (-WIN_X, WIN_X):
        k.box('timber', (x - .95, 1.02, .06), (x + .95, 1.3, .40), .015, T_MID); k.box('soil', (x - .9, 1.27, .1), (x + .9, 1.305, .36), 0)
        for q in (-.7, .7): k.beam('timber', (x + q, .78, .06), (x + q, 1.04, .32), .07, .07, .01, T_DARK)

if __name__ == '__main__':
    k = Kit(11); shell(k); roofs(k); chimney(k); porch(k); door_frame(k); interior(k); flower_boxes(k); k.split('Stones', 4.0, (2.94, 5.94), True); k.split('BoardsGround', 4.0); k.split('BoardsAttic', 4.0); [k.split(n, 4.0, 3.42, True) for n in ('Interior', 'Walls')]; k.split('Stairs', 20., 3.42); k.write('../../models/cottage.glb')
    k = Kit(12); joinery(k); [k.split(q, 2.0) for q in ('BooksNear', 'BooksFar')]; k.write('../../models/joinery.glb')
    door_leaf('../../models/door_front.glb', DOOR_W); door_leaf('../../models/door_side.glb', .84, False, (.95, .72, .5))
