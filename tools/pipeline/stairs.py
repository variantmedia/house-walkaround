"""The cottage staircase: a cut-string oak flight with a complete balustrade, the
attic guard rail it runs into, and the panelled cupboard underneath."""
from layout import *
from kit import *
from boards import edge_strip, uv, TREAD_ROWS

S = STAIR; RISE, RUN = S['rise'] / S['n'], S['run']; NOSE = .028; TREAD = .030
OAK, OAK_D = (.76, .79, .80), (.66, .68, .68)      # rail, newels and spindles; string and risers
SAGE = (.33, .40, .30)
XF = -3.018                                        # line of the flight's rail and spindles
XN = XF + .050; XG = XN + .050                     # landing newel, and the guard rail on its other side
ZB, ZN, ZC = S['z0'] - .045, S['z0'] + 14 * RUN + .055, ATTIC_HOLE[1] - .045      # bottom newel, landing newel, back corner newel
RAIL_H, GUARD_H = .93, .95                         # top of the rail over the nosings, and over the attic floor
RAIL = [(-.013, -.030), (.013, -.030), (.015, -.024), (.022, -.020), (.0275, -.012), (.0285, -.002), (.0255, .006), (.0275, .014), (.0265, .022), (.020, .029), (.010, .0325), (-.010, .0325), (-.020, .029), (-.0265, .022), (-.0275, .014), (-.0255, .006), (-.0285, -.002), (-.0275, -.012), (-.022, -.020), (-.015, -.024)]
def nosing(z): return FLOOR + RISE * (1 + (z - S['z0'] + NOSE) / RUN)

def along(x, pts):
    """A frame and polygon for a board that follows the pitch of the stairs, so its grain does too. Points are (-z, y)."""
    h = math.hypot(RISE, RUN); s, c = RISE / h, RUN / h; return Frame((x, 0, 0), (0, c, -s), (0, s, c)), Polygon([(y * c + m * s, y * s - m * c) for m, y in pts]).buffer(0)

def newel(k, x, z, y0, y1, h, mat='oak'):
    """Boxed newel: plinth, chamfered shaft, necking and a moulded cap."""
    t = k.tint(.03, OAK); c = (x, 0, z)
    k.square(mat, [(h + .010, y0), (h + .010, y0 + .115), (h + .004, y0 + .128), (h, y0 + .134)], c, t)
    k.square(mat, [(h, y0 + .134), (h, y1 - .085)], c, t, chamfer=.022)
    k.square(mat, [(h, y1 - .085), (h + .007, y1 - .078), (h + .007, y1 - .066), (h, y1 - .058), (h, y1 - .026), (h + .010, y1 - .012)], c, t)
    k.square(mat, [(h + .010, y1 - .012), (h + .020, y1 - .004), (h + .020, y1 + .016), (h + .012, y1 + .024), (h * .45, y1 + .044), (.0, y1 + .048)], c, k.tint(.03, OAK))
    k.colbox('wood', (x, (y0 + y1) / 2 + .02, z), np.eye(3), (h, (y1 - y0) / 2 + .02, h))

TURN = [(.0095, 0), (.0135, .008), (.0135, .016), (.0095, .024), (.0085, .034), (.0125, .058), (.0160, .100), (.0165, .130), (.0140, .185), (.0110, .290), (.0095, .420), (.0090, .500), (.0125, .510), (.0125, .520), (.0088, .530), (.0105, .550)]
def spindle(k, x, z, y0, y1, slope=0.):
    """Turned between two square blocks. The lower block and the turning are always the same height; the upper block takes up the slope."""
    t = k.tint(.05, OAK); c = (x, 0, z); a = y0 + .115 if slope else y0 + .125; r = .0155
    k.square('oak', [(r, y0), (r, a - .006), (.0095, a)], c, t, chamfer=.004); k.lathe('oak', [(q, a + h) for q, h in TURN], c, 9, t)
    k.square('oak', [(.0105, a + .550), (r, a + .557), (r, y1 + slope * r + .004)], c, t, chamfer=.004)

def staircase(k):
    k.node = 'Stairs'; n = S['n']; xw, xs = S['x0'], S['x1']; xe = xs + .030; r = k.rng; zl = S['z0'] + 14 * RUN
    # Treads: one wide board each, a rounded nosing in front, and the nosing returned round the open end
    for i in range(n - 1):
        z, y = S['z0'] + i * RUN, FLOOR + (i + 1) * RISE; row = TREAD_ROWS[int(r.integers(8))]; a = r.uniform(.05, .7); f = bool(r.random() < .5); t = k.tint(.07, (1.0, .985, .96)); zf, zb = z - NOSE + .012, z + RUN + .010
        V = np.array([(xw, y, zf), (xe - .014, y, zf), (xe - .014, y, zb), (xw, y, zb)]); k.add('floor_oak', V, [(0, 2, 1), (0, 3, 2)], np.broadcast_to(Y, (4, 3)), uv(row, a + V[:, 0] - xw, .02 + (V[:, 2] - zf) / .2125 * .94, f), t)
        edge_strip(k, (xw, z - NOSE + TREAD / 2), (xe, z - NOSE + TREAD / 2), (0, -1), y - .0002, .004, TREAD, tone=t, row=row, ends=True)
        edge_strip(k, (xe - .014, z - NOSE + .012), (xe - .014, z + RUN - .001), (1, 0), y - .0002, .004, TREAD, tone=t * .97, row=row, ends=True)
        k.box('oak', (xw, y - TREAD, zf), (xe - .014, y - .004, zb), 0, OAK_D, skip=((1, 1),))
        k.box('oak', (xw, y - RISE, z), (xs - .001, y - TREAD, z + .018), 0, k.tint(.04, OAK_D))
        # Scotia under the nosing, carried round the end as well
        sc = [(0, 0), (0, -.016), (.004, -.014), (.010, -.007), (.012, 0)]; k.sweep('oak', sc[::-1], [(xs, y - TREAD, z + RUN), (xs, y - TREAD, z), (xw, y - TREAD, z)], OAK_D)
    y = ATTIC; k.box('oak', (xw, y - RISE, zl), (ATTIC_HOLE[2], y - .028, zl + .018), 0, OAK_D)
    # Landing nosing: the last step up is the edge of the attic floor
    t = (1.0, .985, .96); edge_strip(k, (xw, zl - NOSE + .014), (ATTIC_HOLE[2] + .02, zl - NOSE + .014), (0, -1), y + .0006, .062, .028, tone=t, row=11)
    k.sweep('oak', [(.012, 0), (.010, -.007), (.004, -.014), (0, -.016), (0, 0)], [(ATTIC_HOLE[2], y - .028, zl), (xw, y - .028, zl)], OAK_D)
    # Cut string on the open side, carved to the steps
    low = lambda z: nosing(z) - RISE - .205; ze = S['z0'] + n * RUN - .02; pts = [(-S['z0'], FLOOR)]
    for i in range(n - 1): z, y = S['z0'] + i * RUN, FLOOR + (i + 1) * RISE; pts += [(-z, y - TREAD), (-z - RUN, y - TREAD)]
    zt = next(z for z in np.arange(S['z0'], 0, .001) if low(z) >= FLOOR); st, string = along(xs, pts + [(-zl, ATTIC - .03), (-ze, ATTIC - .03), (-ze, low(ze)), (-zt, FLOOR)])
    k.prism(st, string, -.032, 0, 'oak', 'oak', 'oak', k.tint(.02, OAK), uvo=(.3, 0)); d = norm(v3(0, RISE, RUN))
    a, b = v3(xs, low(zt + .02), zt + .02), v3(xs, low(ze), ze); k.sweep('oak', [(0, -.012), (.010, -.010), (.014, 0), (.010, .010), (0, .012)], [a, b], OAK_D)       # bead along its lower edge
    # Panelling below it, and a cupboard in the tall end
    top = lambda z: min(low(z) + .02, CEIL); w = (ze - zt) / 26
    for i in range(26): z0, z1 = zt + w * i, zt + w * (i + 1); k.prism(Frame((xs - .008, 0, 0), -Z, Y), Polygon([(-z1 + .0015, FLOOR + .10), (-z0 - .0015, FLOOR + .10), (-z0 - .0015, max(top(z0), FLOOR + .101)), (-z1 + .0015, max(top(z1), FLOOR + .101))]), -.014, 0, 'paint', None, 'paint', k.tint(.025, SAGE))
    k.box('paint', (xs - .02, FLOOR, zt + .03), (xs + .006, FLOOR + .125, ze + .006), .004, SAGE); k.box('paint', (xs - .012, FLOOR, zt), (xs - .010, FLOOR + .12, ze), 0, (.2, .25, .18)); k.box('oak', (xs - .014, FLOOR, ze - .045), (xs + .010, CEIL, ze + .012), .006, OAK)
    q = lambda m, x0, y0, x1, y1, d0, d1, bv=.004, tn=SAGE: k.box(m, (xw + x0, FLOOR + y0, ze + d0), (xw + x1, FLOOR + y1, ze + d1), bv, tn); h, D = CEIL - FLOOR, xs - xw - .014
    q('paint', 0, 0, D, h, -.03, -.012, 0, (.20, .25, .18)); q('paint', 0, 0, .12, h, -.012, .004); q('paint', D - .12, 0, D, h, -.012, .004); q('paint', .12, 2.02, D - .12, h, -.012, .004); q('paint', 0, 0, D, .10, .0, .012)
    x0, x1 = .125, D - .125; q('paint', x0, .105, x1, 2.015, -.012, .002, 0, SAGE)
    for y0, y1 in ((.17, .92), (1.02, 1.93)): q('paint', x0 + .07, y0, x1 - .07, y1, .002, .004, 0, (.24, .30, .22)); q('paint', x0 + .095, y0 + .025, x1 - .095, y1 - .025, .002, .009, .004)
    k.lathe('brass', [(0, 0), (.020, 0), (.020, .003), (.008, .010), (.008, .024), (.019, .032), (.021, .043), (.014, .052), (0, .054)], (xw + x1 - .035, FLOOR + .97, ze + .002), 18, axis=np.array([X, Z, -Y])); [q('iron', x0 - .004, y, x0 + .010, y + .07, .0, .006, .002, None) for y in (.30, 1.72)]
    # Skirting string against the wall, joining the skirting boards at both ends
    f = Frame((xw, 0, 0), -Z, Y); u = lambda z: nosing(z) + .075; z0, z1 = S['z0'] - .16, -.97; za = S['z0'] - NOSE - (nosing(S['z0'] - NOSE) + .075 - FLOOR - .13) / RISE * RUN; zd = next(z for z in np.arange(-3.2, 0, .001) if u(z) >= ATTIC + .13)
    q, w = along(xw, [(-zd, ATTIC - .3), (-zl - .02, ATTIC - .3), (-S['z0'] - RUN, FLOOR), (-za, FLOOR), (-za, FLOOR + .13), (-zd, ATTIC + .13)]); k.prism(q, w, 0, .022, 'oak', None, 'oak', k.tint(.02, OAK), uvo=(.7, 0)); k.box('oak', (xw, FLOOR, z0), (xw + .022, FLOOR + .13, za), 0, OAK); k.box('oak', (xw, ATTIC, zd), (xw + .022, ATTIC + .13, z1), 0, OAK)
    cap = [(0, .0), (.030, .0), (.026, .010), (.012, .014), (0, .016)]; k.sweep('oak', cap, [v3(xw, u(zd) + .001, zd), v3(xw, u(za), za)], OAK)
    k.sweep('oak', cap, [v3(xw, ATTIC + .13, z1), v3(xw, ATTIC + .13, zd)], OAK); k.sweep('oak', cap, [v3(xw, FLOOR + .13, za), v3(xw, FLOOR + .13, z0)], OAK)
    k.box('oak', (xw, ATTIC, -6.03), (xw + .022, ATTIC + .13, ATTIC_HOLE[1] - .10), 0, OAK); k.sweep('oak', cap, [v3(xw, ATTIC + .13, ATTIC_HOLE[1] - .10), v3(xw, ATTIC + .13, -6.03)], OAK)
    # The well: trimmer beams under the ceiling, a lined edge and a nosing for the spindles to stand on
    hx, hz = ATTIC_HOLE[2], ATTIC_HOLE[1]; tm = (.85, .70, .56)
    k.box('timber', (hx, CEIL - .15, hz - .12), (hx + .11, CEIL, zl + .10), .012, tm); k.box('timber', (-CX + WALL, CEIL - .15, hz - .12), (hx, CEIL, hz), .012, tm)
    k.box('oak', (hx - .012, CEIL - .15, hz), (hx, ATTIC - .012, zl + .03), .003, OAK); k.box('oak', (xw, CEIL - .15, hz), (hx, ATTIC - .012, hz + .012), .003, OAK)
    edge_strip(k, (hx - .006, hz + .006), (hx - .006, zl - .02), (-1, 0), ATTIC + .010, .098, .024, tone=t, row=5); edge_strip(k, (hx, hz + .006), (xw, hz + .006), (0, 1), ATTIC + .010, .108, .024, tone=t, row=7)
    edge_strip(k, (hx + .088, hz - .102), (hx + .088, zl - .02), (1, 0), ATTIC + .0098, .004, .016, tone=t, row=5); edge_strip(k, (hx + .088, hz - .102), (xw, hz - .102), (0, -1), ATTIC + .0098, .004, .016, tone=t, row=7)
    # Newels and rails
    top_n = ATTIC + GUARD_H + .16; newel(k, XF, ZB, FLOOR, nosing(ZB) + RAIL_H + .15, .052); newel(k, XN, ZN, ATTIC, top_n, .080); newel(k, XG, ZC, ATTIC + .008, top_n, .052)
    ra, rb = v3(XF, nosing(ZB + .05) + RAIL_H - .0325, ZB + .05), v3(XF, nosing(ZN - .078) + RAIL_H - .0325, ZN - .078); k.sweep('oak', RAIL, [ra, rb], OAK, uvo=(1.3, .2))
    yg = ATTIC + GUARD_H - .0325; k.sweep('oak', RAIL, [(XG, yg, ZN - .078), (XG, yg, ZC + .05)], OAK, uvo=(2.1, .7)); k.sweep('oak', RAIL, [(XG - .05, yg, ZC), (xw + .02, yg, ZC)], OAK, uvo=(3.3, .1))
    k.lathe('oak', [(0, 0), (.056, 0), (.056, .010), (.046, .018), (.040, .022), (0, .022)], (xw, yg, ZC), 24, OAK, axis=np.array([Y, X, -Z]))      # rosette where the rail meets the wall
    k.touch('flight', [((xw + xs) / 2, FLOOR + (i + 1) * RISE, S['z0'] + i * RUN - NOSE + .03) for i in range(n)], Y, size=xs - xw)
    up = norm(v3(0, RUN, -RISE)); k.touch('rail', [ra + up * .0325, rb + up * .0325], up, size=.057)
    k.touch('rail', [(XG, yg + .0325, ZN - .078), (XG, yg + .0325, ZC + .05)], Y, size=.057); k.touch('rail', [(XG - .05, yg + .0325, ZC), (xw + .02, yg + .0325, ZC)], Y, size=.057)
    slope = RISE / RUN
    for i in range(n - 1):
        for g in (.0275, .1325):
            z = S['z0'] + i * RUN + g
            if ZB + .11 < z < ZN - .11: spindle(k, XF, z, FLOOR + (i + 1) * RISE, nosing(z) + RAIL_H - .062, slope)
    for a, b, fix, ax in ((ZC + .052, ZN - .080, XG, 'z'), (xw + .02, XG - .052, ZC, 'x')):
        m = round((b - a) / .105)
        for i in range(1, m): c = a + (b - a) * i / m; spindle(k, *((fix, c) if ax == 'z' else (c, fix)), ATTIC + .010, ATTIC + GUARD_H - .062)
    # Colliders: one smooth ramp to walk on, the panelling, and thin walls along both rails
    a, b, zr = v3(0, FLOOR, S['z0'] - RUN), v3(0, ATTIC, zl - .001), S['z0'] + n * RUN
    V = [(x, y, z) for x in (xw, xs) for y, z in ((a[1], a[2]), (b[1], b[2]), (b[1], zr + .02), (b[1] - .4, zr + .02), (a[1] - .05, a[2] + .2))]; F = []; m = 5
    for i in range(m): j = (i + 1) % m; F += [i, j, j + m, i, j + m, i + m]
    k.collide('wood', V, F + [0, 2, 1, 0, 3, 2, 0, 4, 3, 5, 6, 7, 5, 7, 8, 5, 8, 9]); side = Frame((XF, 0, 0), -Z, Y)
    k.prism(Frame((xs, 0, 0), -Z, Y), Polygon([(-S['z0'], FLOOR), (-S['z0'], FLOOR + .15), (-zl, ATTIC - .05), (-ze, ATTIC - .05), (-ze, FLOOR)]), -.05, 0, None, col='wood'); k.colbox('wood', ((xw + xs) / 2, (FLOOR + CEIL) / 2, ze - .02), np.eye(3), ((xs - xw) / 2, (CEIL - FLOOR) / 2, .025))
    zs, zq = ZB, ZN - .05; k.prism(side, Polygon([(-zs, FLOOR), (-zs, nosing(zs) + RAIL_H), (-zq, nosing(zq) + RAIL_H), (-zq, nosing(zq) - .3)]), -.026, .026, None, col='wood')
    k.colbox('wood', (XG, ATTIC + GUARD_H / 2, (ZC + ZN) / 2), np.eye(3), (.028, GUARD_H / 2, (ZN - ZC) / 2)); k.colbox('wood', ((xw + XG) / 2, ATTIC + GUARD_H / 2, ZC), np.eye(3), ((XG - xw) / 2, GUARD_H / 2, .028))
