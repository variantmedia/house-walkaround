"""The rooftop dinner: a trestle farmhouse table in weathered oak, ten chairs, a long umbrella and a lounge corner."""
from tableware import *
from layout import TABLE_SIZE, CHAIRS, MAST
M = 'weathered'; T0 = (.86, .80, .72); L_, W_, H_ = TABLE_SIZE
turn = lambda a: np.array([[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]])      # rows: where x, y and z of a prop with this yaw point
rnd = lambda w, h, r=.006: [(-w / 2 + r, -h / 2), (w / 2 - r, -h / 2), (w / 2, -h / 2 + r), (w / 2, h / 2 - r), (w / 2 - r, h / 2), (-w / 2 + r, h / 2), (-w / 2, h / 2 - r), (-w / 2, -h / 2 + r)]

def table(k):
    t = lambda s=.07, f=1.: k.tint(s, tuple(c * f for c in T0)); top = .045; n = 6; e = .13; w = W_ / n; xe = L_ / 2 - e
    for i in range(n): k.box(M, (-xe, H_ - top, -W_ / 2 + w * i + .0012), (xe, H_ + k.rng.uniform(-.0008, .0008), -W_ / 2 + w * (i + 1) - .0012), .0045, t(.11))
    for s in (-1, 1):       # breadboard ends, pegged
        k.box(M, (s * xe + s * .0012, H_ - top - .001, -W_ / 2 - .004), (s * L_ / 2, H_ + .0008, W_ / 2 + .004), .006, t(.06, .94))
        for i in range(n): k.lathe(M, [(.0075, 0), (.0072, .0016), (0, .0024)], (s * (xe + .045), H_, -W_ / 2 + w * (i + .5)), 12, t(.05, .62))
    ax, az = xe - .16, W_ / 2 - .13; y = H_ - top         # moulded apron
    ap = [(-.013, -.085), (.004, -.085), (.009, -.080), (.013, -.070), (.013, 0), (-.013, 0)]; k.sweep(M, ap, [(-ax, y, -az), (ax, y, -az), (ax, y, az), (-ax, y, az), (-ax, y, -az)][::-1], t(.04, .92), caps=False)
    for x in (-1.08, 1.08):         # trestles
        S = lambda P, z0, z1, m=M: k.prism(Frame((x, 0, 0), Z, Y), Polygon(P), z0, z1, m, m, m, t(.05, .94))
        q = [(-.42, 0), (-.30, 0), (-.27, .022), (.27, .022), (.30, 0), (.42, 0), (.42, .045), (.39, .075), (.24, .092), (.16, .115), (-.16, .115), (-.24, .092), (-.39, .075), (-.42, .045)]; S(q, -.045, .045)       # foot, relieved underneath
        S([(-.38, y - .085), (-.36, y - .11), (-.22, y - .125), (.22, y - .125), (.36, y - .11), (.38, y - .085), (.38, y), (-.38, y)], -.040, .040)
        for z in (-.125, .125): k.square(M, [(.046, .10), (.046, .165), (.040, .18), (.040, .50), (.046, .515), (.046, y - .11)], (x, 0, z), t(.05), chamfer=.012)
        for z in (-1, 1): k.beam(M, (x, .37, z * .16), (x, y - .10, z * .33), .045, .050, .006, t(.05, .95))         # knee braces
        k.beam(M, (x - (.24 if x > 0 else -.24) * 1.0, y - .07, 0), (x, .40, 0), .045, .05, .006, t(.05, .95)) if False else None
        for z in (-.125, .125): k.lathe(M, [(.007, 0), (.0065, .002), (0, .003)], (x + math.copysign(.040, x), .30, z), 10, t(.04, .6), axis=np.array([[0, 1, 0], [math.copysign(1, x), 0, 0], [0, 0, 1]]))
    for z in (-.062, .062):         # twin stretchers either side of the umbrella pole, wedged through the trestles
        k.beam(M, (-1.24, .30, z), (1.24, .30, z), .034, .095, .007, t(.05, .96))
        for x in (-1.175, 1.175): k.box(M, (x - .009, .235, z - .011), (x + .009, .372, z + .011), .003, t(.04, .7))
    for x in (-1.08, 1.08): k.box(M, (x - .036, .235, -.14), (x + .036, .368, .14), .006, t(.05, .95))
    k.colbox('wood', (0, H_ / 2, 0), np.eye(3), (L_ / 2, H_ / 2, W_ / 2))

def chair(k, arms=False):
    """Slatted dining chair with raked back legs and a curved, scooped back. Front at +Z."""
    t = lambda s=.06, f=1.: k.tint(s, tuple(c * f for c in T0)); w = .235 if not arms else .265; w2 = .205 if not arms else .235; yb, zb = lambda y: -.205 - max(y - .42, 0) * .235, None
    for s in (-1, 1):
        k.square(M, [(.013, 0), (.017, .03), (.0215, .36), (.0215, .455 if not arms else .665)], (s * w, 0, .20), t(.04), chamfer=.006)
        k.sweep(M, rnd(.036, .040, .006), [(s * w2, 0, -.245), (s * w2, .20, -.212), (s * w2, .42, -.205), (s * w2, .66, yb(.66)), (s * w2, .93, yb(.93) - .012)], t(.04), up=(0, 0, 1))
        k.beam(M, (s * w, .415, .20), (s * w2, .415, -.205), .024, .062, .005, t(.04, .95)); k.beam(M, (s * (w - .002), .17, .20), (s * w2, .17, -.215), .020, .028, .005, t(.04, .95))
        if arms: k.sweep(M, rnd(.058, .024, .009), [(s * (w + .004), .672, .245), (s * (w + .006), .678, .08), (s * (w - .004), .668, -.08), (s * w2, .660, yb(.66) + .01)], t(.04))
    k.beam(M, (-w, .415, .20), (w, .415, .20), .024, .062, .005, t(.04, .95)); k.beam(M, (-w2, .415, -.205), (w2, .415, -.205), .024, .062, .005, t(.04, .95)); k.beam(M, (-w + .01, .17, -.01), (w - .01, .17, -.01), .020, .026, .005, t(.04, .95))
    for i in range(7):         # seat, scooped front to back
        z = -.178 + .066 * i; ww = w2 + (w - w2) * (z + .2) / .4 + .016; k.obox(M, (0, .452 - .010 * math.sin(math.pi * (i + .5) / 7), z), [X, norm(v3(0, 1, .05 * math.cos(math.pi * (i + .5) / 7))), norm(v3(0, -.05 * math.cos(math.pi * (i + .5) / 7), 1))], [ww, .0085, .030], .004, t(.09))
    arc = lambda y, dep=.030, x1=w2: [(x, y, yb(y) - dep * (1 - (x / x1) ** 2)) for x in np.linspace(-x1, x1, 9)]
    k.sweep(M, rnd(.024, .085, .007), arc(.905, x1=w2 + .020), t(.05)); k.sweep(M, rnd(.020, .038, .006), arc(.560), t(.05))
    for i in range(6): x = (i - 2.5) * w2 * .335; a = lambda y: v3(x, y, yb(y) - .030 * (1 - (x / w2) ** 2)); k.beam(M, a(.565), a(.875), .036, .010, .0035, t(.08), up=(0, 0, 1))
    cushion(k, 'canvas', (0, .486, .015), (.42 if not arms else .47, .052, .40), (.70, .76, .66), .28, n=8)
    for s in (-1, 1): k.tube('canvas', [(s * w2 * .86, .475, -.17), (s * w2 * .96, .50, -.232), (s * w2 * .93, .44, -.243), (s * w2 * .98, .385, -.236)], .005, 5, (.62, .68, .58))
    k.colbox('wood', (0, .24, 0), np.eye(3), (.23, .24, .22)); k.colbox('wood', (0, .70, -.27), np.eye(3), (.22, .24, .045))

def cushion(k, *a, **q):
    from props import cushion as c
    c(k, *a, **q)

def dining(k):
    table(k)
    for i, (x, z, a) in enumerate(CHAIRS): q = Kit(400 + i); chair(q, i >= 8); k.merge(q, (x, 0, z), turn(math.radians(a)))

def setting(k):
    """Dinner for ten: places, a runner, candles, wine, bread and salad."""
    r = k.rng; G = [[(x, H_ + .0022 + .0008 * math.sin(x * 9 + z * 20), z) for z in np.linspace(-.155, .155, 5)] for x in np.linspace(-1.56, 1.56, 40)]; k.sheet('linen', G, (.98, .93, .82), flip=True)
    for z in (-.146, .146): k.sheet('linen', [[(x, H_ + .0036, z - .004), (x, H_ + .0036, z + .004)] for x in np.linspace(-1.56, 1.56, 24)], (.34, .42, .32), flip=True)
    wine = (.16, .004, .012); gold = (.95, .70, .26)
    for i, (x, z, _) in enumerate(CHAIRS):
        d = norm(v3(-1 if x > 1.3 else 1 if x < -1.3 else 0, 0, 0 if abs(x) > 1.3 else -math.copysign(1, z))); s = np.cross(d, Y); c = v3(math.copysign(L_ / 2 - .20, x), H_, 0) if abs(x) > 1.3 else v3(x, H_, math.copysign(W_ / 2 - .185, z)); c = c + v3(r.normal(0, .004), 0, r.normal(0, .004)); at = lambda a, b, y=0.: c + s * a + d * b + Y * y
        plate(k, at(0, 0), .134, (.90, .90, .86), (.40, .50, .44)); plate(k, at(.002, .001, .0075), .100, (.99, .97, .92), (.40, .50, .44)); napkin(k, at(.0, -.085, .0135), norm(d + s * r.normal(0, .06)), (.60, .68, .56) if i % 2 else (.86, .62, .42), (.062, .17))
        fork(k, at(-.165, -.095), d); fork(k, at(-.192, -.095), d); knife(k, at(.162, -.095), d); spoon(k, at(.188, -.092), d)
        wine_glass(k, at(.135, .165), .98, (wine if i % 3 else gold) if i % 5 else None, sides=16); tumbler(k, at(.205, .125), .032, .092, (.80, .90, .92) if False else None, sides=16)
    for x, h in ((-1.02, .13), (-.93, .085), (-.72, .10), (.74, .09), (.95, .13), (1.03, .08)): z = r.uniform(-.05, .05); turned(k, 'ceramic', [(0, 0), (.044, 0), (.050, .010), (.046, .010), (.036, .004), (0, .004)], (x, H_ + .003, z), 20, (.52, .48, .42)); candle(k, (x, H_ + .007, z), .026, h)
    k.box('oak', (.23, H_ + .003, -.115), (.65, H_ + .025, .105), .008, (.95, .74, .54)); loaf(k, (.46, H_ + .024, -.012), .30, .115, .085, norm(v3(1, 0, .14)))
    for i in range(3): a = .25 * i; q = np.eye(3); k.obox('crust', (.275 - .012 * i, H_ + .031 + .013 * i, .035 - .01 * i), [norm(v3(.95, 0, .3 + a)), norm(v3(-.06, 1, 0)), norm(np.cross(norm(v3(.95, 0, .3 + a)), norm(v3(-.06, 1, 0))))], [.042, .0065, .034], .005, (1.15, .92, .62))
    bowl(k, (-.40, H_ + .003, .005), .145, .085, (.80, .56, .38), 'oak', 32); leaves(k, (-.40, H_ + .045, .005), .155, .055, 90)
    for i in range(9): a, q = r.uniform(0, 6.28), r.uniform(.02, .10); k.lathe('peel', [(.013 * math.sin(b), -.013 * math.cos(b)) for b in np.linspace(0, math.pi, 7)], (-.40 + q * math.cos(a), H_ + .110 - q * .25, .005 + q * math.sin(a)), 10, (.95, .10, .05))
    from bar import rect
    bottle(k, (-.135, H_ + .003, .075), 'wine', .037, .305, (.10, .17, .09), (.10, .01, .012), .50, cap=(.42, .06, .07), rect=rect('Nine Moth Meadow'), turn=.5); bottle(k, (.155, H_ + .003, -.105), 'wine', .037, .300, (.42, .50, .24), (.70, .52, .16), .52, cap=(.70, .56, .28), rect=rect('Mossy Flagstone'), turn=2.6)
    jug(k, (1.32, H_ + .003, .03), .056, .20, None, None, 2.); jug(k, (-1.30, H_ + .003, -.02), .056, .20, None, None, .6)

def umbrella(k, a=1.98, b=1.42):
    """Rectangular market umbrella, its pole running down through the table. The top ring holds the string lights."""
    y0, drop = 2.80, .60; c = (1.05, .97, .82); st = (.62, .68, .56); fy = lambda q: y0 - drop * q ** 1.18
    k.box('iron', (-.33, 0, -.33), (.33, .03, .33), .008); k.box('iron', (-.27, .03, -.27), (.27, .055, .27), .008); k.lathe('iron', [(.05, .055), (.05, .075), (.036, .085), (.036, .22), (.031, .225)], sides=20)
    k.tube('oak', [(0, .05, 0), (0, y0 + .02, 0)], .0255, 16, (.80, .62, .46)); k.lathe('brass', [(.0265, 1.16), (.030, 1.162), (.030, 1.21), (.0265, 1.212)], sides=18); k.lathe('brass', [(.032, H_ + .001), (.046, H_ + .001), (.046, H_ + .006), (.032, H_ + .010)], sides=20)
    ring = [(a, 0), (a, b), (0, b), (-a, b), (-a, 0), (-a, -b), (0, -b), (a, -b)]; Q = np.linspace(0, 1, 11)
    for i in range(8):
        p, q = np.array(ring[i]), np.array(ring[(i + 1) % 8]); S = np.linspace(0, 1, 9); G = []
        for t in Q[1:] if False else Q:
            G.append([(lambda e: (e[0] * t, fy(t) - .045 * math.sin(math.pi * u) * t ** 1.4, e[1] * t))(p + (q - p) * u) for u in S])
        G = np.array(G); k.sheet('awning', G, c, two_sided=True)
        val = [G[-1], G[-1] - np.array([0, .10, 0]) - np.array([[0, .035 * abs(math.sin(math.pi * u * 2)), 0] for u in S])]; k.sheet('awning', np.array(val), c, two_sided=True); k.sheet('awning', np.array([val[1] + np.array([0, .010, 0]), val[1] - np.array([0, .004, 0])]) * [1.0008, 1, 1.0008], st, two_sided=True)
        rib = [(p[0] * t, fy(t) - .014, p[1] * t) for t in Q]; k.tube('oak', rib, .0085, 6, (.70, .52, .38)); m = rib[5]; k.tube('oak', [(0, 1.98, 0), m], .0075, 6, (.70, .52, .38)); k.lathe('brass', [(.0, -.012), (.012, -.008), (.012, .008), (0, .012)], m, 8)
        k.sheet('awning', [[(e[0] * t, fy(t) + .030 + .020 * (1 - t / .2), e[1] * t) for e in (p + (q - p) * u for u in (0, .5, 1))] for t in (0, .1, .2)], st, two_sided=True)      # wind vent on top
    k.lathe('oak', [(.030, 1.93), (.048, 1.94), (.048, 2.02), (.030, 2.03)], sides=16, tint=(.70, .52, .38)); k.lathe('brass', [(.034, y0 + .045), (.020, y0 + .06), (.012, y0 + .08), (.012, MAST - .045), (.022, MAST - .035), (.022, MAST - .015), (.012, MAST - .005), (.020, MAST + .02), (.012, MAST + .045), (0, MAST + .05)], sides=16)
    k.colbox('wood', (0, 1.0, 0), np.eye(3), (.05, 1.0, .05))

def loveseat(k):
    """Low slatted sofa for two in the same weathered oak, front at +Z."""
    t = lambda s=.06, f=1.: k.tint(s, tuple(c * f for c in T0)); w = .76
    for s in (-1, 1):
        for z, h in ((.33, .60), (-.33, .70)): k.square(M, [(.030, 0), (.030, h)], (s * w, 0, z), t(.04), chamfer=.008)
        k.box(M, (s * w - .055, .60, -.36), (s * w + .055, .626, .39), .008, t(.05)); k.box(M, (s * w - .016, .27, -.33), (s * w + .016, .35, .33), .005, t(.05, .95)); [k.box(M, (s * w - .010, .35, z - .022), (s * w + .010, .60, z + .022), .004, t(.08)) for z in np.linspace(-.23, .23, 5)]
    for z in (-.33, .33): k.box(M, (-w, .27, z - .016), (w, .35, z + .016), .005, t(.05, .95))
    for i in range(8): z = -.29 + .083 * i; k.box(M, (-w + .02, .335, z - .035), (w - .02, .353, z + .035), .004, t(.09))
    A = [X, norm(v3(0, 1, -.22)), norm(v3(0, .22, 1))]
    for i in range(4): k.obox(M, v3(0, .42 + .095 * i, -.325 - .021 * i), A, [w - .03, .040, .010], .004, t(.09))
    for s in (-1, 1): cushion(k, 'canvas', (s * .355, .425, .035), (.70, .135, .68), (.95, .90, .78), .26, n=12); cushion(k, 'canvas', (s * .355, .660, -.245), (.68, .42, .15), (.95, .90, .78), .34, axes=A, n=12)
    cushion(k, 'canvas', (-.52, .60, -.09), (.40, .38, .13), (.44, .54, .40), .5, axes=[norm(v3(1, 0, -.35)), norm(v3(.1, 1, -.35)), norm(np.cross(norm(v3(1, 0, -.35)), norm(v3(.1, 1, -.35))))], n=12); cushion(k, 'canvas', (.50, .59, -.10), (.38, .36, .12), (.86, .48, .26), .5, axes=[norm(v3(1, 0, .3)), norm(v3(-.1, 1, -.35)), norm(np.cross(norm(v3(1, 0, .3)), norm(v3(-.1, 1, -.35))))], n=12)
    k.colbox('wood', (0, .24, .02), np.eye(3), (.80, .24, .37)); k.colbox('wood', (0, .55, -.34), np.eye(3), (.80, .30, .07))

def planting(k):
    """Lavender, trailing leaves and a little rosemary for a 1.2 m planter box."""
    r = k.rng; k.box('soil', (-.56, .36, -.17), (.56, .40, .17), 0)
    for i in range(46):
        x, z = r.uniform(-.52, .52), r.uniform(-.13, .13); a = r.uniform(0, 6.28); ln = r.uniform(.22, .40); q = np.array([(x + math.cos(a) * .10 * u ** 1.5, .39 + ln * u, z + math.sin(a) * .07 * u ** 1.5) for u in np.linspace(0, 1, 5)]); k.tube('rose_stem', q, .0022, 4, (.22, .30, .16), cap=False); d = norm(q[-1] - q[-2])
        for j in range(4): k.lathe('rose_stem', [(0, -.010), (.0085, -.003), (.0075, .006), (0, .012)], q[-1] + d * (.013 * j - .02), 6, k.tint(.15, (.34, .24, .62)))
    for i in range(330):
        x, z = r.uniform(-.55, .55), r.uniform(-.17, .20); hang = z > .12; p = v3(x, .40 + r.uniform(0, .15) * (not hang) - (r.uniform(0, .24) if hang else 0), z if not hang else .225 + r.uniform(0, .035)); a = r.uniform(0, 6.28); d = norm(v3(math.cos(a), r.uniform(.1, 1.) if not hang else r.uniform(-.8, .2), math.sin(a) if not hang else abs(math.sin(a)))); e = norm(np.cross(d, Y)); s = r.uniform(.022, .042); n = np.cross(e, d); g = k.tint(.25, (.15, .25, .11) if i % 3 else (.26, .33, .22))
        k.sheet('rose_stem', [[p - e * .001, p + e * .001], [p + d * s * .5 - e * s * .30, p + d * s * .5 + e * s * .30], [p + d * s + n * s * .15 - e * .001, p + d * s + n * s * .15 + e * .001]], g, two_sided=True)
