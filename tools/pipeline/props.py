"""Hand-built furniture, lanterns and fittings. Each prop is its own GLB, origin on the floor, front towards +Z."""
import sys
from kit import *
from layout import *
from library import Pool, fill, pile, placed
OUT = '../../models/props/'
W, D_, N_ = (.80, .62, .48), (.55, .42, .34), (1.0, .84, .66)

def shelf(k, f, w, h, d=.3, n=5, cols=2, base=.0, tint=W, cupboard=0., mat='walnut', skip_books=(), pool=None):
    """Bookcase whose back sits on the frame plane; f.n faces the room."""
    b = lambda a0, b0, a1, b1, d0, d1, bv=.005, m=mat: k.obox(m, f.p((a0 + a1) / 2, (b0 + b1) / 2, (d0 + d1) / 2), [f.u, f.v, f.n], [(a1 - a0) / 2, (b1 - b0) / 2, (d1 - d0) / 2], bv, k.tint(.06, tint))
    b(0, base, w, h, 0, .015, 0); t = .032
    for i in range(cols + 1): x = (w - t) * i / cols; b(x, base, x + t, h, .015, d)
    b(-.03, h, w + .03, h + .05, 0, d + .03, .012); b(-.02, base, w + .02, base + .08, 0, d + .012, .006)
    if cupboard:
        b(-.02, cupboard - .035, w + .02, cupboard, 0, d + .1, .01)
        for i in range(cols):
            a, c = (w - t) * i / cols + t, (w - t) * (i + 1) / cols
            b(a, base + .08, c, cupboard - .04, .02, d + .06, 0)
            for q in range(2):
                x0, x1 = a + (c - a) * q / 2 + .006, a + (c - a) * (q + 1) / 2 - .006; b(x0, base + .1, x1, cupboard - .05, d + .06, d + .078); b(x0 + .05, base + .15, x1 - .05, cupboard - .1, d + .078, d + .086)
                k.lathe('brass', [(0, 0), (.012, .004), (.014, .014), (0, .022)], f.p(x1 - .03 if q == 0 else x0 + .03, (base + cupboard) / 2, d + .078), 10, axis=[f.u, f.n, -f.v])
    lo = cupboard or base + .08; g = (h - lo) / n
    for i in range(n):
        y = lo + g * i
        if i: b(t * .5, y - .012, w - t * .5, y + .012, .015, d - .01)
        for c in range(cols):
            if (i, c) in skip_books: continue
            fill(k, f, (w - t) * c / cols + t, (w - t) * (c + 1) / cols, y + (.012 if i else .0), d - .028, g - (.026 if i < n - 1 else .012), pool, d - .05)
    k.colbox('wood', f.p(w / 2, (h + base) / 2, d / 2), [f.u, f.v, f.n], [w / 2, (h - base) / 2, d / 2])

def cushion(k, mat, c, size, tint=None, puff=.35, axes=None, piping=None, uv=1.0, n=14):
    """Upholstered block: a rounded superellipsoid with soft crowned faces."""
    sx, sy, sz = np.asarray(size) / 2; th = np.linspace(-np.pi / 2, np.pi / 2, n + 1); ph = np.linspace(-np.pi, np.pi, 2 * n + 1)
    e = lambda w, m: np.sign(w) * np.abs(w) ** m
    e1, e2 = puff, puff * .7
    P = np.stack([np.outer(e(np.cos(th), e1), e(np.sin(ph), e2)) * sx, np.repeat(e(np.sin(th), e1)[:, None], len(ph), 1) * sy, np.outer(e(np.cos(th), e1), e(np.cos(ph), e2)) * sz], -1)
    A = np.eye(3) if axes is None else np.asarray(axes); uvm = np.stack([P[..., 0] + P[..., 1] * .6, P[..., 2] + P[..., 1] * .8], -1) * uv
    k.sheet(mat, P @ A + np.asarray(c), tint, uvm, flip=True)

def lantern_body(k, y, r=.075, h=.17, glass='lantern_glass', iron='iron', scale=1.0, candle=True):
    """Tapered four-sided lantern with a pitched cap."""
    s_ = scale; r, h = r * s_, h * s_; rt = r * 1.28
    k.box(iron, (-r * 1.15, y, -r * 1.15), (r * 1.15, y + .014 * s_, r * 1.15), .003)
    for sx in (-1, 1):
        for sz in (-1, 1): k.beam(iron, (sx * r, y + .01, sz * r), (sx * rt, y + h, sz * rt), .011 * s_, .011 * s_, .002)
    for a in range(4):
        c, q = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2); R = np.array([[c, 0, q], [0, 1, 0], [-q, 0, c]])
        V = np.array([(-r, y + .012, r), (r, y + .012, r), (rt, y + h, rt), (-rt, y + h, rt)]) * [.98, 1, .97] @ R; n = np.array([0, -.1, 1]) @ R
        k.add(glass, V, [0, 1, 2, 0, 2, 3], np.broadcast_to(n, (4, 3)), [(0, 0), (1, 0), (1, 1), (0, 1)])
        k.beam(iron, np.array([0, y + .012, r * .99]) @ R, np.array([0, y + h, rt * .99]) @ R, .006 * s_, .006 * s_, 0)
    for z0, r0, z1, r1 in ((h, 1.62, h + .012 * s_, 1.62), (h + .012 * s_, 1.6, h + .075 * s_, .45), (h + .075 * s_, .45, h + .1 * s_, .4)):
        k.lathe(iron, [(rt * r0 * .88, y + z0), (rt * r1 * .88, y + z1)] + ([(0, y + z1)] if r1 < .42 else []), (0, 0, 0), 4, axis=np.array([[math.cos(math.pi / 4), 0, math.sin(math.pi / 4)], [0, 1, 0], [-math.sin(math.pi / 4), 0, math.cos(math.pi / 4)]]))
    if candle:
        k.lathe('wax', [(0, y + .012), (.028 * s_, y + .012), (.028 * s_, y + .075 * s_), (0, y + .08 * s_)], (0, 0, 0), 12); k.lathe('flame', [(0, y + .08 * s_), (.011 * s_, y + .094 * s_), (.008 * s_, y + .112 * s_), (0, y + .135 * s_)], (0, 0, 0), 8)
    return y + h + .1 * s_

def lettering(text, font, height):
    """Outlines of a line of text as shapely polygons, centred on x, with the baseline at y = 0."""
    import cv2
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype(font, 600); cap = -f.getbbox('H', anchor='ls')[1]; x0, y0, x1, y1 = f.getbbox(text, anchor='ls'); im = Image.new('L', (x1 - x0 + 40, y1 - y0 + 40)); ImageDraw.Draw(im).text((20 - x0, 20 - y0), text, 255, f, anchor='ls')
    cs, tree = cv2.findContours((np.array(im) > 127).astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE); s = height / cap; W_ = im.width
    ring = lambda c: [((p[0][0] - W_ / 2) * s, (20 - y0 - p[0][1]) * s) for p in cv2.approxPolyDP(c, 1.6, True)]
    return [Polygon(ring(c), [ring(cs[j]) for j in range(len(cs)) if tree[0][j][3] == i and len(cs[j]) > 20]).buffer(0) for i, c in enumerate(cs) if tree[0][i][3] < 0 and len(c) > 20]

P = {}
def prop(fn): P[fn.__name__] = fn; return fn

@prop
def path_lantern(k):
    k.lathe('iron', [(0, .0), (.075, 0), (.075, .02), (.03, .035), (.022, .05), (.022, .52), (.03, .53), (.075, .56), (0, .56)], sides=12); lantern_body(k, .56, .078, .19); k.colbox('stone', (0, .4, 0), np.eye(3), (.06, .4, .06))
@prop
def floor_lantern(k): t = lantern_body(k, 0, .1, .26); k.tube('iron', [(.05 * math.cos(a), t - .01 + .06 * math.sin(a), 0) for a in np.linspace(0, math.pi, 9)], .005, 6); k.colbox('stone', (0, .2, 0), np.eye(3), (.13, .2, .13))
@prop
def table_lantern(k): t = lantern_body(k, 0, .06, .16); k.tube('iron', [(.035 * math.cos(a), t - .01 + .04 * math.sin(a), 0) for a in np.linspace(0, math.pi, 9)], .004, 6)
@prop
def hanging_lantern(k):
    """Origin at the hook."""
    t = lantern_body(k, -.52, .085, .22, scale=1.15); 
    for i in range(6): y = -i * .038; k.tube('iron', [(.009 * math.cos(a) * (i % 2), y - .02 + .022 * math.sin(a), .009 * math.cos(a) * ((i + 1) % 2)) for a in np.linspace(0, 2 * math.pi, 9)], .0028, 4, cap=False)
HOUSE_NAME = "Mimi's House"      # each house in the neighbourhood gets its own
@prop
def house_sign(k):
    """Carved name board on two posts set in the ground, with a lamp over each face of the lettering."""
    w, y0, y1 = .62, .58, .98; F = Frame((0, 0, 0), X, Y)
    for s_ in (-1, 1):
        x = s_ * (w + .07); k.box('timber', (x - .05, -.45, -.05), (x + .05, 1.20, .05), .010, (.62, .50, .40), col='wood'); k.box('timber', (x - .065, 1.20, -.065), (x + .065, 1.225, .065), .008, (.55, .44, .35))
        k.lathe('iron', [(0, 1.30), (.022, 1.282), (.030, 1.262), (.018, 1.236), (.028, 1.225)][::-1], (x, 0, 0), 14)
        k.lathe('stone', [(.15, -.10), (.145, .02), (.115, .045), (.05, .05)], (x, 0, 0), 11, (.9, .82, .7))
        for y in (y0 + .07, y1 - .07): k.box('iron', (x - s_ * .055 - .03, y - .016, -.034), (x - s_ * .055 + .03, y + .016, .034), .003)
    t = np.linspace(-1, 1, 25); top = [(q * w, y1 + .085 * math.cos(q * math.pi / 2) ** 1.4 + .012) for q in t]; board = Polygon([(-w, y0), (w, y0), *top[::-1]])
    k.prism(F, board, -.026, .020, 'oak', 'oak', 'oak', (.62, .47, .34), col='wood'); rim = board.difference(board.buffer(-.028)); k.prism(F, rim, .020, .031, 'timber', None, 'timber', (.60, .47, .37)); k.prism(Frame((0, 0, 0), -X, Y), rim, .026, .037, 'timber', None, 'timber', (.60, .47, .37))
    font = '/usr/share/fonts/truetype/crosextra/Caladea-BoldItalic.ttf'
    for f, d in ((F, .020), (Frame((0, 0, 0), -X, Y), .026)):   # readable from the path and from the door
        for g in lettering(HOUSE_NAME, font, .135): k.prism(Frame(f.p(0, y0 + .175, 0), f.u, f.v), g, d, d + .013, 'sign_gilt', None, 'sign_gilt')
        k.prism(f, sbox(-.27, y0 + .098, .27, y0 + .104), d, d + .006, 'sign_gilt', None, 'sign_gilt'); k.prism(f, Polygon([(-.022, y0 + .101), (0, y0 + .083), (.022, y0 + .101), (0, y0 + .119)]), d, d + .009, 'sign_gilt', None, 'sign_gilt')
        # Small hooded lamp on a bracket
        n = f.n; k.tube('iron', [np.array([0, y1 + .09, 0]), np.array([0, y1 + .19, 0]) + n * .02, np.array([0, y1 + .215, 0]) + n * .10, np.array([0, y1 + .18, 0]) + n * .17], .008, 8)
        k.lathe('iron', [(.056, -.047), (.054, -.045), (.032, .0), (.012, .014), (0, .016)], np.array([0, y1 + .18, 0]) + n * .17, 16); k.lathe('bulb', [(0, -.045), (.018, -.036), (.016, -.012), (0, -.006)], np.array([0, y1 + .18, 0]) + n * .17, 10)
@prop
def post_lantern(k): lantern_body(k, 0, .075, .19)
@prop
def pool_table(k):
    L, Wd, H = 2.24, 1.27, .8; m = 'walnut'; t = (.75, .5, .36)
    k.box('felt', (-L / 2 + .06, H - .06, -Wd / 2 + .06), (L / 2 - .06, H - .03, Wd / 2 - .06), 0)
    k.box(m, (-L / 2, H - .28, -Wd / 2), (L / 2, H - .07, Wd / 2), .02, t); k.box(m, (-L / 2 - .03, H - .3, -Wd / 2 - .03), (L / 2 + .03, H - .26, Wd / 2 + .03), .012, t)
    for q in (-1, 1):
        for a, b in ((-L / 2 + .1, -.09), (.09, L / 2 - .1)):
            k.box(m, (a, H - .07, q * (Wd / 2 + .03)), (b, H + .015, q * (Wd / 2 - .075)), .014, t); k.prism(Frame((a, 0, 0), Z * q, Y), Polygon([(Wd / 2 - .076, H - .03), (Wd / 2 - .125, H - .012), (Wd / 2 - .125, H + .002), (Wd / 2 - .076, H + .013)]), min(0, -q * (b - a)), max(0, -q * (b - a)), 'felt', 'felt', 'felt')
        k.box(m, (q * (L / 2 + .03), H - .07, -Wd / 2 + .1), (q * (L / 2 - .075), H + .015, Wd / 2 - .1), .014, t); k.prism(Frame((0, 0, Wd / 2 - .1), X * q, Y), Polygon([(L / 2 - .076, H - .03), (L / 2 - .125, H - .012), (L / 2 - .125, H + .002), (L / 2 - .076, H + .013)]), min(0, -q * -(Wd - .2)) if False else (0 if q > 0 else -(0)), (-(Wd - .2)) if q > 0 else (Wd - .2) * -1, 'felt', 'felt', 'felt') if False else k.box('felt', (q * (L / 2 - .076), H - .03, -Wd / 2 + .1), (q * (L / 2 - .12), H + .008, Wd / 2 - .1), .008)
    for x in (-L / 2 + .06, 0, L / 2 - .06):
        for q in (-1, 1): z = q * (Wd / 2 - (.06 if x else .03)); k.lathe('soot', [(0, H - .02), (.055, H - .02)][::-1], (x, .012 if x else .006, z), 16); k.lathe('leather', [(.055, H - .02), (.07, H + .018), (.05, H + .02)], (x, 0, z), 16); k.lathe('leather', [(0, H - .24), (.05, H - .2), (.06, H - .1)], (x * 1.06, 0, z * 1.07), 12)
    for x in (-1, 1):
        for z in (-1, 1):
            k.lathe(m, [(0, 0), (.06, 0), (.07, .04), (.045, .08), (.05, .12), (.085, .22), (.09, .34), (.06, .42), (.085, .46), (.085, .54)], (x * (L / 2 - .2), 0, z * (Wd / 2 - .18)), 18, t)
    cols = [(.9, .7, .1), (.05, .12, .5), (.7, .05, .05), (.25, .06, .35), (.9, .35, .05), (.05, .35, .15), (.35, .05, .08), (.02, .02, .02)]
    ball = lambda x, z, c: k.lathe('ball', [(.0286 * math.cos(a), .0286 * math.sin(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 9)], (x, H - .0014, z), 14, c)
    for i, (x, z) in enumerate([(.55, .1), (.72, -.22), (.4, .3), (-.2, .25), (.1, -.35), (.85, .15), (-.55, -.1), (.3, -.05)]): ball(x, z, cols[i])
    ball(-.7, .22, (1.3, 1.25, 1.1)); k.tube('oak', [(-.95, H + .035, .5), (.45, H + .035, .22)], [.014, .006], 8, (1, .8, .55)); k.colbox('wood', (0, .41, 0), np.eye(3), (L / 2 + .02, .41, Wd / 2 + .02))
@prop
def cue_rack(k):
    k.box('walnut', (-.35, 1.45, 0), (.35, 1.55, .05), .01, W); k.box('walnut', (-.35, .5, 0), (.35, .56, .09), .01, W); k.box('walnut', (-.38, .5, 0), (.38, 1.6, .015), .004, D_)
    for i in range(5): x = -.26 + .13 * i; k.tube('oak', [(x, .56, .06), (x, 1.95, .05)], [.015, .006], 8, [(1, .8, .55), (.7, .45, .3), (1, .85, .6), (.5, .3, .2), (.95, .75, .5)][i])
@prop
def beanbag(k):
    """Slouchy bean bag chair: seat and back lobes blended into one skin, front at +Z."""
    n, m = 34, 52; c = v3(0, .24, -.06); th = np.linspace(-np.pi / 2, np.pi / 2, n); ph = np.linspace(-np.pi, np.pi, m); T, H = np.meshgrid(th, ph, indexing='ij')
    d = np.stack([np.cos(T) * np.sin(H), np.sin(T), np.cos(T) * np.cos(H)], -1)
    def exit_(q, r):
        o = (c - v3(*q)) / v3(*r); e = d / v3(*r); A, B, C_ = (e * e).sum(-1), (e * o).sum(-1), (o * o).sum() - 1; return (-B + np.sqrt(np.maximum(B * B - A * C_, 0))) / A
    r1, r2 = exit_((0, .20, .03), (.49, .23, .52)), exit_((0, .40, -.24), (.40, .38, .23)); R = .055 * np.log(np.exp(r1 / .055) + np.exp(r2 / .055)) - .018
    R = R * (1 + .012 * np.sin(H * 7 + T * 5) + .010 * np.sin(H * 13 - T * 9) * np.cos(T * 3)) - .010 * np.exp(-(np.abs(np.sin(H * 2 + .8)) / .05) ** 2) * np.cos(T); P = c + d * R[..., None]; P[..., 1] = np.maximum(P[..., 1], .004 + .03 * np.clip(P[..., 1], 0, 1))
    k.sheet('linen', P, (.98, .88, .74), np.stack([H * .5, T * .5], -1), flip=True); k.colbox('grass', (0, .2, .03), np.eye(3), (.38, .2, .42)); k.colbox('grass', (0, .5, -.34), np.eye(3), (.32, .22, .1))
@prop
def lounger(k):
    """Poolside chaise: head end at -Z, feet towards +Z."""
    m = 'oak'; t = (.55, .36, .22)
    for q in (-1, 1):
        k.box(m, (q * .33 - .03, .2, -.95), (q * .33 + .03, .29, .95), .01, t)
        for z in (-.8, .8): k.box(m, (q * .33 - .035, 0, z - .035), (q * .33 + .035, .25, z + .035), .01, t)
    for z in np.arange(-.25, .93, .09): k.box(m, (-.33, .27, z), (.33, .295, z + .065), .005, t)
    a = .82; bx = np.array([[1, 0, 0], [0, math.cos(a), math.sin(a)], [0, -math.sin(a), math.cos(a)]]); hinge = v3(0, .3, -.27)
    up = v3(0, math.sin(a), -math.cos(a)); nn = v3(0, math.cos(a), math.sin(a)); A = np.array([X, nn, up])
    A = np.array([X, nn, -up]) if np.linalg.det(np.array([X, nn, up])) < 0 else A
    for i in range(8): k.obox(m, hinge + up * (.05 + i * .09) - nn * .01, A, [.31, .011, .032], .005, t)
    for q in (-1, 1): k.beam(m, hinge + X * q * .31 - nn * .03, hinge + X * q * .31 + up * .76 - nn * .03, .04, .05, .008, t); k.beam(m, (q * .28, .24, -.85), hinge + X * q * .28 + up * .55 - nn * .05, .03, .03, .006, t)
    cushion(k, 'canvas', (0, .355, .34), (.62, .12, 1.22), (1.05, .98, .86), .2); cushion(k, 'canvas', hinge + up * .4 + nn * .065, (.62, .12, .8), (1.05, .98, .86), .2, A)
    cushion(k, 'stripe', hinge + up * .55 + nn * .17, (.46, .13, .28), None, .5, A); k.colbox('wood', (0, .2, .3), np.eye(3), (.35, .2, .66)); k.colbox('wood', hinge + up * .38, A, (.35, .08, .4))
@prop
def side_table(k):
    k.box('oak', (-.26, .42, -.26), (.26, .455, .26), .008, (.55, .36, .22))
    for x in (-1, 1):
        for z in (-1, 1): k.box('oak', (x * .22 - .022, 0, z * .22 - .022), (x * .22 + .022, .42, z * .22 + .022), .006, (.5, .33, .2))
    k.box('oak', (-.22, .12, -.22), (.22, .14, .22), .006, (.5, .33, .2)); k.colbox('wood', (0, .23, 0), np.eye(3), (.26, .23, .26))
@prop
def umbrella(k):
    k.lathe('stone', [(0, 0), (.3, 0), (.3, .07), (.12, .1), (.05, .1), (0, .1)], sides=24, tint=(.8, .75, .68)); k.tube('oak', [(0, .05, 0), (0, 2.72, 0)], .024, 12, (.75, .5, .32)); k.lathe('oak', [(0, 2.7), (.035, 2.7), (.03, 2.76), (.012, 2.8), (0, 2.82)], sides=12)
    n, R = 8, 1.55; prof = np.linspace(0, 1, 9); sub = 6
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; G = []
        for r in prof:
            row = []
            for s_ in np.linspace(0, 1, sub + 1):
                p = (1 - s_) * v3(math.cos(a0), 0, math.sin(a0)) + s_ * v3(math.cos(a1), 0, math.sin(a1)); sag = math.sin(s_ * math.pi); q = p * R * r * (1 - .035 * sag * r); q[1] = 2.68 - .52 * r ** 1.25 - .05 * sag * r; row.append(q)
            G.append(row)
        G = np.array(G); val = [G[-1], G[-1] - Y * .13 + 0]; k.sheet('canvas', G, (1.1, 1.0, .84), two_sided=True); k.sheet('canvas', np.array(val), (1.1, 1.0, .84), two_sided=True)
        rib = [v3(math.cos(a0) * R * r, 2.66 - .52 * r ** 1.25, math.sin(a0) * R * r) for r in prof]; k.tube('oak', rib, .009, 5, (.6, .4, .25)); k.tube('oak', [(0, 1.95, 0), rib[5]], .007, 5, (.6, .4, .25))
    k.colbox('wood', (0, 1.3, 0), np.eye(3), (.05, 1.3, .05))
@prop
def table_lamp(k):
    k.lathe('ceramic', [(0, 0), (.07, 0), (.075, .015), (.05, .03), (.085, .09), (.1, .15), (.08, .22), (.035, .27), (.02, .29), (.015, .33)], sides=24, tint=(.75, .62, .45)); k.tube('brass', [(0, .3, 0), (0, .42, 0)], .008, 8); k.lathe('bulb', [(0, .36), (.025, .38), (.03, .41), (0, .44)], sides=12)
@prop
def lamp_shade(k): k.lathe('lampshade', [(.17, .33), (.105, .55)], sides=32); pr = np.array([(.168, .33), (.103, .55)]); k.lathe('lampshade', pr[::-1], sides=32)
@prop
def floor_lamp(k): k.lathe('iron', [(0, 0), (.14, 0), (.14, .015), (.02, .035), (.012, .06), (.012, 1.35), (0, 1.36)], sides=20); k.colbox('wood', (0, .7, 0), np.eye(3), (.06, .7, .06))
@prop
def television(k):
    k.box('plastic', (-.72, 0, -.03), (.72, .82, .02), .008); k.add('tv_screen', [(-.70, .02, .0215), (.70, .02, .0215), (.70, .80, .0215), (-.70, .80, .0215)], [0, 1, 2, 0, 2, 3], np.broadcast_to(Z, (4, 3)), [(0, 1), (1, 1), (1, 0), (0, 0)])
@prop
def tv_shelves(k):
    """Entertainment wall: cabinet below, books and display niches around the TV (4.1 m wide, back on z = 0)."""
    p = Pool('game', 'all'); f = Frame((-2.05, 0, 0), X, Y); shelf(k, f, 1.2, 2.2, .34, 4, 1, cupboard=.7, tint=(.72, .5, .36), pool=p); f2 = Frame((.85, 0, 0), X, Y); shelf(k, f2, 1.2, 2.2, .34, 4, 1, cupboard=.7, tint=(.72, .5, .36), skip_books=((1, 0),), pool=p); placed('tv_shelves', p.used); [k.split(q, 2.0) for q in ('BooksNear', 'BooksFar')]
    k.box('walnut', (-.85, 0, 0), (.85, .5, .44), .01, (.72, .5, .36)); k.box('walnut', (-.88, .5, 0), (.88, .54, .47), .012, (.72, .5, .36))
    for i in range(3): x = -.83 + .56 * i; k.box('walnut', (x, .06, .44), (x + .54, .46, .458), .008, (.8, .56, .4)); k.box('brass', (x + .2, .3, .458), (x + .34, .312, .478), .004)
    k.box('walnut', (-.88, 2.08, 0), (.88, 2.25, .36), .01, (.72, .5, .36)); k.box('plastic', (-.3, .54, .15), (.02, .59, .38), .01); k.box('plastic', (-.62, .54, .2), (-.42, .66, .36), .01); k.colbox('wood', (0, .27, .22), np.eye(3), (.88, .27, .23))
@prop
def drum_table(k):
    n = 22
    for i in range(n): a = 2 * math.pi * i / n; k.obox('oak', (.38 * math.cos(a), .2, .38 * math.sin(a)), [[-math.sin(a), 0, math.cos(a)], [0, 1, 0], [math.cos(a), 0, math.sin(a)]], [.052, .18, .014], .006, k.tint(.15, (.8, .55, .36)))
    for y in (.08, .33): k.lathe('iron', [(.396, y), (.398, y), (.398, y + .03), (.392, y + .03)], sides=40)
    k.lathe('oak', [(0, .375), (.44, .375), (.45, .385), (.45, .415), (.44, .425), (0, .425)], sides=40, tint=(.8, .56, .38)); k.lathe('oak', [(0, .02), (.36, .02), (.36, .05)], sides=30, tint=(.5, .35, .25)); k.colbox('wood', (0, .21, 0), np.eye(3), (.32, .21, .32)); k.colbox('wood', (0, .21, 0), [[.707, 0, .707], [0, 1, 0], [-.707, 0, .707]], (.32, .21, .32))
@prop
def coffee_table(k):
    for i in range(5): k.box('oak', (-.55, .37, -.3 + .12 * i), (.55, .42, -.3 + .12 * i + .117), .008, k.tint(.1, W))
    for x in (-1, 1):
        for z in (-1, 1): k.box('oak', (x * .48 - .035, 0, z * .24 - .035), (x * .48 + .035, .37, z * .24 + .035), .01, W)
        k.box('oak', (x * .48 - .02, .3, -.22), (x * .48 + .02, .36, .22), .006, W)
    k.box('oak', (-.46, .12, -.22), (.46, .145, .22), .006, W); k.colbox('wood', (0, .21, 0), np.eye(3), (.55, .21, .3))
@prop
def dining_terrace(k):
    m = 'oak'; t = (.62, .42, .27)
    for i in range(7): k.box(m, (-1.0, .71, -.45 + .13 * i), (1.0, .75, -.45 + .13 * i + .122), .008, k.tint(.08, t))
    k.box(m, (-.85, .62, -.36), (.85, .7, -.32), .006, t); k.box(m, (-.85, .62, .32), (.85, .7, .36), .006, t)
    for x in (-1, 1):
        for z in (-1, 1): k.box(m, (x * .86 - .04, 0, z * .35 - .04), (x * .86 + .04, .71, z * .35 + .04), .012, t)
    k.colbox('wood', (0, .375, 0), np.eye(3), (1.0, .375, .45))
@prop
def slat_chair(k):
    m = 'oak'; t = (.62, .42, .27)
    for x in (-1, 1): k.box(m, (x * .2 - .02, 0, .16), (x * .2 + .02, .62, .2), .006, t); k.beam(m, (x * .2, 0, -.2), (x * .2, .92, -.27), .04, .04, .006, t); k.box(m, (x * .2 - .02, .4, -.22), (x * .2 + .02, .44, .2), .005, t); k.box(m, (x * .2 - .028, .62, -.24), (x * .2 + .028, .645, .22), .006, t)
    for i in range(6): k.box(m, (-.2, .435, -.19 + .068 * i), (.2, .453, -.19 + .068 * i + .056), .004, t)
    for i in range(5): y = .52 + .085 * i; k.box(m, (-.2, y, -.262 + (.62 - y) * .076), (.2, y + .06, -.246 + (.62 - y) * .076), .004, t)
    cushion(k, 'canvas', (0, .475, 0), (.38, .05, .38), (1.0, .93, .8), .3, n=8); k.colbox('wood', (0, .24, 0), np.eye(3), (.22, .24, .22)); k.colbox('wood', (0, .7, -.25), np.eye(3), (.2, .22, .03))
@prop
def bar(k):
    m = 'walnut'; t = (.75, .52, .38); k.box(m, (-.95, 0, -.25), (.95, 1.02, .2), .01, t); k.box('walnut', (-1.02, 1.02, -.32), (1.02, 1.075, .34), .015, (1, .7, .5))
    for i in range(4): x = -.93 + .47 * i; k.box(m, (x, .12, .2), (x + .45, .95, .222), .008, t); k.box(m, (x + .06, .2, .222), (x + .39, .87, .232), .008, (.85, .6, .45))
    k.tube('brass', [(-.95, .18, .32), (.95, .18, .32)], .018, 10); [k.tube('brass', [(x, .18, .2), (x, .18, .32)], .01, 8) for x in (-.8, 0, .8)]; k.colbox('wood', (0, .54, 0), np.eye(3), (1.0, .54, .3))
@prop
def bar_shelf(k):
    for y in (1.35, 1.75): k.box('walnut', (-.85, y, 0), (.85, y + .035, .2), .006, W); [k.beam('iron', (x, y - .14, .01), (x, y, .17), .015, .015, 0) for x in (-.7, .7)]
    for i in range(7): x = -.55 + .09 * i; k.lathe('glassware', [(.028, 1.785), (.03, 1.79), (.036, 1.9)], (x, 0, .1), 14)
@prop
def coffee_maker(k):
    k.box('steel_brushed', (-.13, 0, -.14), (.13, .05, .16), .012); k.box('steel_brushed', (-.13, .05, -.14), (.13, .36, -.02), .012); k.box('steel_brushed', (-.13, .25, -.14), (.13, .37, .12), .015); k.lathe('iron', [(.035, .25), (.035, .2), (.028, .19)][::-1], (0, 0, .06), 14); k.beam('iron', (0, .205, .08), (0, .2, .2), .022, .018, .006); k.lathe('ceramic', [(0, .05), (.026, .05), (.034, .11), (.03, .11), (.024, .06)], (0, 0, .06), 16)
    k.box('iron', (-.09, .3, .118), (.09, .345, .124), .003); [k.lathe('lamp_small', [(0, 0), (.006, 0), (.006, .004), (0, .005)], (x, .322, .124), 8, axis=[X, Z, -Y]) for x in (-.05, 0)]; k.tube('chrome', [(.11, .28, .1), (.135, .22, .12), (.135, .12, .13)], .006, 7)
@prop
def kitchen(k):
    """L-less run along the back wall: x from 0 to 4.0 m, stove gap at 2.2 to 2.75, sink under the window at 1.1."""
    c = (.52, .60, .50); H = .9
    def unit(a, b, drawers=False):
        k.box('paint', (a, .08, .02), (b, H - .04, .58), 0, c); k.box('paint', (a + .02, 0, .02), (b - .02, .08, .52), 0, (.3, .33, .28)); n = max(1, round((b - a) / .5))
        for i in range(n):
            x0, x1 = a + (b - a) * i / n + .005, a + (b - a) * (i + 1) / n - .005; rows = ((.1, .36), (.37, .62), (.63, .85)) if drawers else ((.1, .68), (.69, .85))
            for y0, y1 in rows: k.box('paint', (x0, y0, .58), (x1, y1, .6), .006, c); k.box('paint', (x0 + .05, y0 + .045, .6), (x1 - .05, y1 - .045, .604), .003, (.56, .64, .54)); k.lathe('brass', [(0, 0), (.007, 0), (.007, .012), (.014, .02), (0, .028)], ((x0 + x1) / 2 if y1 - y0 < .4 else x1 - .035, (y0 + y1) / 2 if y1 - y0 < .4 else .6, .604), 10, axis=[X, Z, -Y])
    unit(0, .8, True); unit(.8, 2.2); unit(2.78, 4.0, True)
    k.box('oak', (-.02, H - .04, 0), (.8, H, .63), .008, N_); k.box('oak', (1.42, H - .04, 0), (2.2, H, .63), .008, N_); k.box('oak', (.8, H - .04, 0), (1.42, H, .13), .004, N_); k.box('oak', (2.78, H - .04, 0), (4.02, H, .63), .008, N_)
    k.box('ceramic', (.8, H - .25, .13), (.84, H + .01, .65), .008); k.box('ceramic', (1.38, H - .25, .13), (1.42, H + .01, .65), .008); k.box('ceramic', (.84, H - .25, .61), (1.38, H + .01, .65), .008); k.box('ceramic', (.84, H - .25, .13), (1.38, H + .01, .16), .008); k.box('ceramic', (.84, H - .25, .16), (1.38, H - .2, .61), 0)
    k.tube('brass', [(1.11, H, .08), (1.11, H + .24, .08)] + [(1.11, H + .24 + .09 * math.sin(a), .17 - .09 * math.cos(a)) for a in np.linspace(.2, math.pi, 8)] + [(1.11, H + .2, .26)], .011, 10); [k.lathe('brass', [(.02, H), (.012, H + .02), (.012, H + .05), (.02, H + .06), (0, H + .065)], (x, 0, .08), 10) for x in (.98, 1.24)]
    k.box('tiles', (0, H, 0), (4.0, H + .16, .012), 0); k.box('tiles', (1.95, H, 0), (4.0, 1.5, .012), 0)
    for y in (1.6, 1.95):
        k.box('oak', (2.95, y, 0), (4.0, y + .035, .24), .006, N_); [k.beam('iron', (x, y - .16, .01), (x, y, .2), .016, .016, 0) for x in (3.1, 3.85)]
    for i in range(6): k.lathe('ceramic', [(0, 1.985), (.05, 1.985), (.085, 2.0), (.082, 2.002)], (3.12, .012 * i, .13), 18, (.95, .9, .8)); 
    for i, x in enumerate((3.35, 3.47, 3.59, 3.71)): k.lathe('ceramic', [(0, 1.985), (.035, 1.985), (.042, 2.07), (.036, 2.07), (.03, 1.995)], (x, 0, .13), 14, [(.7, .3, .2), (.9, .85, .7), (.35, .45, .5), (.85, .7, .4)][i])
    for i in range(5): x = 3.05 + .17 * i; k.lathe('glassware', [(0, 1.635), (.05, 1.635), (.05, 1.76), (.04, 1.78)], (x, 0, .12), 14); k.lathe('soil', [(0, 1.64), (.046, 1.64), (.046, 1.70 + .015 * i), (0, 1.70 + .015 * i)], (x, 0, .12), 12, [(1.6, 1.1, .5), (1.6, 1.4, 1), (.7, .3, .1), (1.5, .9, .3), (1, .9, .6)][i]); k.lathe('oak', [(.043, 1.78), (.043, 1.8), (0, 1.8)], (x, 0, .12), 12)
    k.prism(Frame((2.2, 0, 0), Z, Y), Polygon([(0, 1.55), (.5, 1.55), (.5, 1.62), (.25, 1.95), (0, 1.95)]), -.58, 0, 'paint', 'paint', 'paint', c); k.box('paint', (2.33, 1.95, 0), (2.65, 2.7, .24), .0, c); k.colbox('wood', (2.0, .45, .3), np.eye(3), (2.0, .45, .32))
@prop
def library_shelves(k):
    """Two tall cases either side of a lit niche, 5.4 m along the partition."""
    p = Pool('library', 'all'); shelf(k, Frame((0, 0, 0), X, Y), 2.0, 2.3, .34, 5, 2, cupboard=.55, pool=p); shelf(k, Frame((3.35, 0, 0), X, Y), 2.0, 2.3, .34, 5, 2, cupboard=.55, pool=p); placed('library_shelves', p.used); [k.split(q, 1.8) for q in ('BooksNear', 'BooksFar')]; k.box('walnut', (2.0, 0, 0), (3.35, .55, .4), .01, W); k.box('walnut', (1.98, .55, 0), (3.37, .59, .44), .012, W); k.box('walnut', (2.0, 2.1, 0), (3.35, 2.35, .34), .008, W); k.colbox('wood', (2.67, .28, .2), np.eye(3), (.68, .3, .22))
def attic_case(k, part, name, w=1.1, h=1.35, d=.28, n=4, cols=1, panel=False):
    """One of the attic's bookcases, standing on the floor with its back on z = 0. panel finishes a back that people see."""
    p = Pool('attic', part); shelf(k, Frame((0, 0, 0), X, Y), w, h, d, n, cols, pool=p); placed(name, p.used)
    if not panel: return
    b = lambda m, x0, y0, x1, y1, d0, d1, bv=.003, t=None: k.box(m, (x0, y0, -d1), (x1, y1, -d0), bv, t); wd = tuple(.96 * q for q in W); sg = (.36, .43, .33)
    b('paint', .05, .06, w - .05, h - .04, 0, .004, 0, (.20, .25, .18)); m = round((w - .12) / .075); c = (w - .12) / m; [b('paint', .06 + c * i + .0015, .07, .06 + c * (i + 1) - .0015, h - .05, .003, .011, .003, k.tint(.03, sg)) for i in range(m)]       # tongue and groove
    for x0, x1 in ((0, .075), (w - .075, w)): b('walnut', x0, 0, x1, h, 0, .022, .004, wd)
    for y0, y1 in ((.0, .13), (h * .56, h * .56 + .062), (h - .075, h)): b('walnut', .075, y0, w - .075, y1, 0, .021, .004, wd)
    b('walnut', -.03, h, w + .03, h + .05, 0, .045, .012, W); b('walnut', -.012, h - .022, w + .012, h, .0, .034, .006, W); b('walnut', -.02, 0, w + .02, .085, 0, .034, .006, W)
    for y0, y1 in ((.13, h * .56), (h * .56 + .062, h - .075)):       # small ovolo round each panel
        q = [(0, 0), (.012, 0), (.009, .007), (.0, .011)]; r = [(.075, y0), (.075, y1), (w - .075, y1), (w - .075, y0)]
        for (ax, ay), (bx, by) in zip(r, r[1:] + r[:1]): k.beam('walnut', (ax, ay, -.014), (bx, by, -.014), .014, .012, .004, wd)

@prop
def attic_shelves(k): attic_case(k, 'west', 'attic_shelves', panel=True)
@prop
def tall_shelf(k): p = Pool('library', 'all'); shelf(k, Frame((-.55, 0, 0), X, Y), 1.1, 2.1, .3, 6, 1, pool=p); placed('tall_shelf', p.used)
@prop
def rug_large(k): _rug(k, 2.5, 1.7)
@prop
def rug_small(k): _rug(k, 1.7, 1.2)
def _rug(k, w, d):
    n, m = 24, 16; u, v = np.meshgrid(np.linspace(-.5, .5, n), np.linspace(-.5, .5, m)); y = .010 + .002 * np.sin(u * 23) * np.cos(v * 17); k.sheet('rug', np.stack([u * w, y, v * d], -1), uv=np.stack([u + .5, v + .5], -1))
    for q in (-1, 1):
        for i in range(int(d / .022)): z = -d / 2 + .011 + i * .022; k.add('wool', [(q * w / 2, .009, z - .005), (q * w / 2, .009, z + .005), (q * (w / 2 + .06), .003, z + k.rng.normal(0, .006))], [0, 1, 2] if q > 0 else [2, 1, 0], np.broadcast_to(Y, (3, 3)))
@prop
def throw(k):
    """A knitted throw draped over a chair arm: 0.5 m wide, falling both sides of the origin."""
    n, m = 34, 14; s_ = np.linspace(-.42, .5, n); w = np.linspace(-.24, .24, m); G = []
    for a in s_:
        if abs(a) < .1: x, y = a * .9, .02 + .0 * a
        else: x = np.sign(a) * (.09 + .015 * (abs(a) - .1)); y = .02 - (abs(a) - .1)
        G.append([(x + .008 * math.sin(q * 30 + a * 5) * min(1, abs(a) * 5), y, q * (1 + .12 * abs(a)) + .012 * math.sin(a * 14)) for q in w])
    k.sheet('wool', np.array(G), (1.1, .98, .82), two_sided=True)
    for e, sg in ((G[0], -1), (G[-1], 1)):
        for i in range(24): p = np.array(e[0]) + (np.array(e[-1]) - np.array(e[0])) * i / 23; k.tube('wool', [p, p - Y * .06 + X * .004 * sg], .003, 4, (1.1, .98, .82), cap=False)
@prop
def pillow(k): cushion(k, 'linen', (0, .17, 0), (.42, .36, .16), (1, 1, 1), .75)
@prop
def folded_towels(k):
    for i in range(3): cushion(k, 'wool', (0, .035 + .065 * i, 0), (.34, .07, .24), [(1.2, 1.15, 1.05), (.8, .9, .95), (1.2, 1.15, 1.05)][i], .3, n=10)

# The interior design pass ---------------------------------------------------
SAGE = (.33, .40, .30)
def _flat(k, w, d, mat):
    n, m = 26, 20; u, v = np.meshgrid(np.linspace(-.5, .5, n), np.linspace(-.5, .5, m)); k.sheet(mat, np.stack([u * w, .011 + .002 * np.sin(u * 19) * np.cos(v * 13), v * d], -1), uv=np.stack([u + .5, v + .5], -1))
    for q in (-1, 1): k.box('wool', (q * w / 2 - .012, 0, -d / 2), (q * w / 2 + .012, .012, d / 2), .004, (.9, .8, .66))
@prop
def rug_wool(k): _flat(k, 3.2, 2.3, 'rug_wool')
@prop
def rug_runner(k): _flat(k, 2.1, .72, 'rug_runner')
@prop
def rug_round(k):
    m = 56; a = np.linspace(0, 2 * np.pi, m, False); V = [(0, .012, 0)] + [(1.1 * math.cos(t), .012, 1.1 * math.sin(t)) for t in a] + [(1.11 * math.cos(t), .0, 1.11 * math.sin(t)) for t in a]; F = [(0, 1 + (i + 1) % m, 1 + i) for i in range(m)] + [q for i in range(m) for q in ((1 + i, 1 + (i + 1) % m, 1 + m + i), (1 + (i + 1) % m, 1 + m + (i + 1) % m, 1 + m + i))]
    V = np.array(V); k.add('jute', V, F, np.broadcast_to(Y, V.shape), np.clip(V[:, [0, 2]] / 2.2 + .5, .002, .998))
@prop
def console(k):
    """Slim oak table: behind a sofa, or against a wall."""
    k.box('oak', (-.74, .70, -.17), (.74, .74, .17), .01, W); k.box('oak', (-.70, .60, -.145), (.70, .70, .145), .006, W); k.box('oak', (-.70, .16, -.15), (.70, .185, .15), .006, W)
    for x in (-.70, .70):
        for z in (-.135, .135): k.box('oak', (x - .022, 0, z - .022), (x + .022, .70, z + .022), .006, W)
    for x in (-.35, .35): k.box('oak', (x - .32, .615, .145), (x + .32, .69, .156), .004, k.tint(.05, W)); k.lathe('brass', [(0, 0), (.007, 0), (.007, .012), (.014, .02), (0, .028)], (x, .65, .156), 10, axis=[X, Z, -Y])
    k.colbox('wood', (0, .37, 0), np.eye(3), (.74, .37, .17))
@prop
def sideboard(k):
    """Low oak sideboard with reeded doors on turned legs."""
    t = (.86, .66, .48); k.box('oak', (-.85, .16, -.21), (.85, .78, .20), .008, t); k.box('oak', (-.88, .78, -.22), (.88, .815, .225), .01, t); k.colbox('wood', (0, .41, 0), np.eye(3), (.87, .41, .22))
    for x in (-.76, .76):
        for z in (-.15, .15): k.lathe('oak', [(.014, 0), (.018, .02), (.026, .16)], (x, 0, z), 12, t)
    for i in range(4):
        a = -.83 + .417 * i; k.box('oak', (a, .19, .2), (a + .409, .755, .212), .003, k.tint(.04, t))
        for j in range(13): x = a + .032 + j * .0288; k.tube('oak', [(x, .215, .212), (x, .73, .212)], .0125, 6, k.tint(.05, t), cap=False)
        k.lathe('brass', [(0, 0), (.007, 0), (.007, .014), (.013, .02), (0, .026)], (a + (.375 if i % 2 == 0 else .034), .49, .224), 10, axis=[X, Z, -Y])
@prop
def entry_bench(k):
    """Hall bench: shoe cubbies below, a panelled back with brass hooks and a hat shelf above. Back on z = 0."""
    k.box('paint', (-.52, 0, 0), (.52, .06, .36), .004, SAGE); k.box('oak', (-.54, .42, 0), (.54, .455, .40), .01, N_)
    for x in (-.52, -.17, .15, .5): k.box('paint', (x, .06, 0), (x + .02, .42, .36), .003, SAGE)
    for i in range(8): k.box('paint', (-.52 + .13 * i, .455, 0), (-.393 + .13 * i, 1.78, .018), .004, k.tint(.03, SAGE))
    k.box('oak', (-.54, 1.42, .018), (.54, 1.52, .036), .006, N_); k.box('oak', (-.55, 1.78, 0), (.55, 1.81, .24), .008, N_); [k.beam('iron', (x, 1.64, .02), (x, 1.78, .2), .014, .014, 0) for x in (-.46, .46)]
    for i in range(5): x = -.42 + .21 * i; k.tube('brass', [(x, 1.49, .036), (x, 1.485, .085), (x, 1.51, .105)], .007, 8); k.tube('brass', [(x, 1.455, .036), (x, 1.43, .06), (x, 1.44, .08)], .006, 8)
    cushion(k, 'canvas', (0, .49, .2), (1.0, .075, .36), (1.0, .92, .78), .25); k.colbox('wood', (0, .25, .19), np.eye(3), (.54, .25, .2)); k.colbox('wood', (0, 1.1, .02), np.eye(3), (.54, .7, .03))
@prop
def mirror_round(k):
    a = np.linspace(0, 2 * np.pi, 49); k.tube('brass', [(.36 * math.cos(t), .36 + .36 * math.sin(t), .014) for t in a], .014, 10, cap=False); k.lathe('mirror', [(.355, 0), (0, .001)], (0, .36, .012), 48, axis=[X, Z, -Y])
@prop
def pouf(k):
    cushion(k, 'leather', (0, .2, 0), (.62, .40, .62), (1.05, .82, .62), .55, n=18)
    for i in range(10): a = i * math.pi / 5; k.tube('wax', [(.30 * math.cos(a) * q, .205 + .199 * math.cos(math.asin(min(1, q))) ** .55, .30 * math.sin(a) * q) for q in np.linspace(.12, .86, 8)], .0025, 4, (.8, .6, .45))
    k.colbox('wood', (0, .19, 0), np.eye(3), (.25, .19, .25))
def _drape(k, mat, w, z0, z1, top, drop, uv, tint=None, lift=0.0):
    """Cloth over a bed: flat on top, rounded over the edges, hanging in soft folds."""
    s_ = np.concatenate([np.linspace(-drop, 0, 9), np.linspace(.02, 2 * w - .02, 13), np.linspace(2 * w, 2 * w + drop, 9)]); G = []
    for z in np.linspace(z0, z1, 34):
        row = []
        for q in s_:
            out = -q if q < 0 else q - 2 * w if q > 2 * w else 0; sg = -1 if q < w else 1; e = min(out, .06)
            x = sg * (w + .06 * math.sin(e / .06 * 1.3) + .018 * math.sin(z * 17 + sg) * min(1, out * 5) + lift) if out else q - w; y = top + lift - (0 if not out else .035 * (e / .06) ** 2 + max(0, out - .06)) + (.007 * math.sin(q * 9 + z * 5) + .005 * math.sin(z * 13 - q * 4) if not out else 0); row.append((x, y, z))
        G.append(row)
    G = np.array(G); U = np.stack(np.meshgrid(s_, np.linspace(z0, z1, 34)), -1) * uv; k.sheet(mat, G, tint, U, two_sided=True, flip=True)
@prop
def bed(k):
    """Double bed with a linen headboard and a patchwork quilt. Head at -Z."""
    t = (.86, .66, .48); k.box('oak', (-.80, .14, -1.0), (.80, .30, 1.02), .015, t); k.box('oak', (-.84, 0, -1.06), (.84, .92, -1.0), .015, t)
    for x in (-.72, .72): k.box('oak', (x - .04, 0, .92), (x + .04, .16, 1.0), .008, t)
    for i in range(3): cushion(k, 'canvas', (-.53 + .53 * i, .66, -.98), (.525, .46, .08), (.92, .86, .72), .22)
    cushion(k, 'canvas', (0, .40, .02), (1.56, .24, 1.98), (1.05, 1.0, .92), .12); _drape(k, 'canvas', .79, -.55, 1.03, .535, .24, 1., (1.1, 1.05, .98)); _drape(k, 'quilt', .79, .02, 1.05, .535, .34, 1 / 1.7, lift=.014)
    k.sheet('quilt', np.array([[(x, .15 + (.40 - .02 * math.sin(x * 14)) * q, 1.055 + .012 * math.sin(x * 14) * (1 - q)) for x in np.linspace(-.84, .84, 20)] for q in np.linspace(1, 0, 5)]), uv=np.stack(np.meshgrid(np.linspace(0, 1, 20), np.linspace(.65, .9, 5)), -1), two_sided=True)
    for x in (-.38, .38):
        for z, y, a, c, s_ in ((-.86, .72, 62, (1.1, 1.05, .98), (.68, .46, .17)), (-.70, .70, 55, (.27, .34, .21), (.60, .40, .16))): r = math.radians(a); cushion(k, 'linen', (x, y, z), (s_[0], s_[1], s_[2]), c, .62, axes=[X, (0, math.sin(r), -math.cos(r)), (0, math.cos(r), math.sin(r))])
    cushion(k, 'linen', (0, .66, -.53), (.44, .28, .14), (.50, .15, .07), .7, axes=[X, (0, .8, -.6), (0, .6, .8)]); k.colbox('wood', (0, .27, 0), np.eye(3), (.82, .27, 1.04)); k.colbox('wood', (0, .46, -1.03), np.eye(3), (.84, .46, .04))
@prop
def vase_stems(k):
    """Stoneware vase of eucalyptus."""
    k.lathe('ceramic', [(0, 0), (.055, 0), (.085, .06), (.09, .12), (.06, .19), (.032, .22), (.036, .245), (.028, .245), (.026, .21)], sides=28, tint=(.62, .60, .54))
    for i in range(9):
        a = i * 2.4 + k.rng.uniform(-.2, .2); sp = k.rng.uniform(.10, .26); h = k.rng.uniform(.34, .56); L = np.array([(sp * q ** 1.6 * math.cos(a), .2 + h * q, sp * q ** 1.6 * math.sin(a)) for q in np.linspace(0, 1, 9)]); k.tube('rose_stem', L, .0028, 5, (.30, .26, .16))
        for j in range(2, 9):
            for sg in (-1, 1): b = a + sg * 1.4 + j * .9; d = norm(v3(math.cos(b), k.rng.uniform(.1, .7), math.sin(b))); e = norm(np.cross(d, Y)); s_ = .046 * (1.15 - j * .06); c = L[j] + d * s_; P = np.array([c + d * s_ * math.cos(q) + e * s_ * .72 * math.sin(q) for q in np.linspace(0, 2 * np.pi, 8, False)]); n = np.cross(d, e); T = [(0, q, q + 1) for q in range(1, 7)]; g = k.tint(.2, (.10, .17, .09)); k.add('rose_stem', P, T, np.broadcast_to(n, P.shape), C=g); k.add('rose_stem', P, [q[::-1] for q in T], np.broadcast_to(-n, P.shape), C=g)
@prop
def book_stack(k): pile(k, 'book_stack', (0, 0, 0))
@prop
def tray(k): _tray(k, 'tray')
def _tray(k, name):
    """Round wooden tray with candles and a couple of books."""
    k.lathe('walnut', [(0, .0), (.22, 0), (.235, .035), (.225, .035), (.212, .012), (0, .012)], sides=40, tint=(1, .8, .6)); pile(k, name, (-.085, .012, .02), .5)
    for x, z, h in ((.09, -.07, .12), (.12, .04, .08), (.03, -.12, .06)): k.lathe('wax', [(0, .012), (.03, .012), (.03, .012 + h), (.022, .008 + h), (0, .006 + h)], (x, 0, z), 18); k.lathe('flame', [(0, .014 + h), (.006, .022 + h), (.004, .034 + h), (0, .046 + h)], (x, 0, z), 8)
@prop
def blanket(k): [cushion(k, 'wool', (0, .022 + .04 * i, 0), (.46, .046, .32), (.46, .14, .07), .3, n=10) for i in range(3)]
def _print(k, i, w, h):
    k.box('oak', (-w / 2, 0, 0), (w / 2, h, .022), .004, (.55, .40, .30)); k.box('wax', (-w / 2 + .02, .02, .018), (w / 2 - .02, h - .02, .0235), 0); m = min(w, h) * .13; x, y0, y1 = w / 2 - m, m, h - m; q = min(1, (2 * x) / (y1 - y0)) / 2; r = min(1, (y1 - y0) / (2 * x)) / 2
    k.add('prints', [(-x, y0, .0245), (x, y0, .0245), (x, y1, .0245), (-x, y1, .0245)], [0, 1, 2, 0, 2, 3], np.broadcast_to(Z, (4, 3)), [((i + .5 + a * q) / 6, .5 - b * r) for a, b in ((-.98, -1), (.98, -1), (.98, 1), (-.98, 1))])
@prop
def print_moon(k): _print(k, 0, .62, .78)
@prop
def print_fern(k): _print(k, 1, .44, .58)
@prop
def print_water(k): _print(k, 2, .44, .58)
@prop
def print_hills(k): _print(k, 3, .78, .58)
@prop
def print_cottage(k): _print(k, 4, .58, .58)
@prop
def print_lavender(k): _print(k, 5, .40, .58)
@prop
def pillow_rust(k): cushion(k, 'linen', (0, .19, 0), (.46, .40, .17), (.50, .15, .07), .72)
@prop
def pillow_sage(k): cushion(k, 'linen', (0, .19, 0), (.46, .40, .17), (.27, .34, .21), .72)

# The garden ------------------------------------------------------------------
TEAK = (.74, .56, .40)
@prop
def adirondack(k):
    """Low slatted fireside chair, front at +Z."""
    t = TEAK
    for x in (-.29, .29): k.beam('oak', (x, .36, .40), (x, .08, -.46), .028, .10, .006, t); k.box('oak', (x - .02, 0, .36), (x + .02, .56, .44), .006, t); k.box('oak', (x * 1.12 - .07, .56, -.36), (x * 1.12 + .07, .582, .48), .008, k.tint(.05, t)); k.beam('oak', (x * 1.02, .57, -.33), (x * 1.02, .14, -.33), .03, .05, .005, t)
    for i in range(7): q = i / 6; k.obox('oak', (0, .385 - .185 * q, .40 - .62 * q), [X, norm(v3(0, 1, -.31)), norm(v3(0, .31, 1))], [.285, .010, .045], .004, k.tint(.08, t))
    for i in range(7):
        x = (i - 3) * .084; h = .80 - .022 * (i - 3) ** 2; a, b = v3(x * .86, .17, -.22), v3(x * 1.16, .17 + h * .93, -.22 - h * .42); k.beam('oak', a, b, .076, .018, .004, k.tint(.08, t), up=(0, .4, 1))
    for y, z in ((.40, -.345), (.72, -.49)): k.box('oak', (-.29, y - .03, z - .022), (.29, y + .03, z), .004, t)
    cushion(k, 'canvas', (0, .345, .10), (.52, .09, .56), (.98, .92, .80), .3, axes=[X, norm(v3(0, 1, -.31)), norm(v3(0, .31, 1))]); k.colbox('wood', (0, .2, .02), np.eye(3), (.33, .2, .42)); k.colbox('wood', (0, .6, -.42), np.eye(3), (.30, .32, .10))
@prop
def arbor(k):
    """Timber rose arbor, 2.7 m wide, with a gently arched slatted roof. The path runs along Z."""
    t = (.70, .56, .44)
    for x in (-1.28, 1.28):
        for z in (-.36, .36): k.box('timber', (x - .05, -.25, z - .05), (x + .05, 2.35, z + .05), .012, t, 'wood')
        for i in range(8): y = .35 + .25 * i; k.box('timber', (x - .012, y, -.36), (x + .012, y + .03, .36), .003, k.tint(.08, t))
        for z in (-.12, .12): k.box('timber', (x - .010, .1, z - .015), (x + .010, 2.32, z + .015), .003, t)
    arc = [(x, 2.36 + .42 * (1 - (x / 1.55) ** 2), 0) for x in np.linspace(-1.55, 1.55, 11)]
    for z in (-.36, .36): [k.beam('timber', v3(*a) + Z * z, v3(*b) + Z * z, .05, .13, .006, t) for a, b in zip(arc[:-1], arc[1:])]
    for i in range(13): x = -1.5 + .25 * i; y = 2.44 + .42 * (1 - (x / 1.55) ** 2); k.box('timber', (x - .02, y, -.58), (x + .02, y + .05, .58), .005, k.tint(.08, t))
@prop
def garden_swing(k):
    """Porch swing hung from its own little pergola, front at +Z."""
    t = (.70, .56, .44)
    for x in (-1.15, 1.15):
        k.beam('timber', (x, -.05, .62), (x, 2.2, .10), .09, .09, .012, t, 'wood'); k.beam('timber', (x, -.05, -.62), (x, 2.2, -.10), .09, .09, .012, t, 'wood'); k.beam('timber', (x, .55, -.46), (x, .55, .46), .06, .07, .008, t); k.beam('timber', (x, 2.2, -.62), (x, 2.2, .62), .06, .11, .01, t)
    k.box('timber', (-1.35, 2.10, -.06), (1.35, 2.24, .06), .012, t)
    for i in range(9): x = -1.28 + .32 * i; k.box('timber', (x - .022, 2.255, -.75), (x + .022, 2.32, .75), .006, k.tint(.08, t))
    for i in range(6): k.box('oak', (-.80, .44, -.22 + .085 * i), (.80, .462, -.145 + .085 * i), .004, k.tint(.07, TEAK))
    for i in range(5): y = .54 + .095 * i; k.box('oak', (-.80, y, -.27 - .018 * i), (.80, y + .075, -.25 - .018 * i), .004, k.tint(.07, TEAK))
    for x in (-.78, .78):
        k.box('oak', (x - .03, .36, -.27), (x + .03, .44, .30), .006, TEAK); k.box('oak', (x - .035, .66, -.30), (x + .035, .69, .30), .006, TEAK); k.box('oak', (x - .025, .44, .23), (x + .025, .66, .28), .005, TEAK); k.beam('oak', (x, .42, -.25), (x, 1.02, -.36), .045, .04, .005, TEAK)
        for z in (-.26, .26): k.tube('iron', [(x, .68, z), (x, 2.12, z * .12)], .008, 6)
    cushion(k, 'canvas', (0, .505, .0), (1.52, .10, .50), (.98, .92, .80), .22, n=18); r = .28
    for x, c in ((-.56, (.27, .34, .21)), (.54, (.50, .15, .07)), (.28, (.98, .90, .76))): cushion(k, 'linen', (x, .72, -.17), (.42, .36, .15), c, .66, axes=[X, (0, math.cos(r), -math.sin(r)), (0, math.sin(r), math.cos(r))])
    k.colbox('wood', (0, .27, 0), np.eye(3), (.82, .27, .3)); k.colbox('wood', (0, .75, -.31), np.eye(3), (.8, .3, .06))
@prop
def birdbath(k): k.lathe('stone', [(0, 0), (.20, 0), (.20, .05), (.13, .10), (.085, .20), (.075, .45), (.10, .62), (.14, .68), (.34, .74), (.37, .80), (.36, .82), (.31, .79), (0, .755)], sides=32, tint=(.95, .92, .85)); k.lathe('mirror', [(.325, .795), (0, .796)], sides=32); k.colbox('stone', (0, .4, 0), np.eye(3), (.24, .4, .24))
@prop
def potting_bench(k):
    t = (.72, .60, .48)
    for x in (-.62, .62):
        for z in (-.22, .22): k.box('timber', (x - .035, 0, z - .035), (x + .035, .84, z + .035), .008, t)
        k.box('timber', (x - .03, .84, -.255), (x + .03, 1.45, -.20), .008, t)
    for y in (.24, .84): [k.box('timber', (-.70, y, -.27 + .11 * i), (.70, y + .028, -.27 + .11 * i + .104), .005, k.tint(.08, t)) for i in range(5)]
    k.box('timber', (-.70, 1.30, -.26), (.70, 1.33, -.08), .006, t); r = k.rng
    for x, y, z, s in ((-.45, .87, .02, .8), (-.18, .87, -.08, .6), (.05, .87, .06, .5), (-.4, 1.33, -.17, .42), (-.1, 1.33, -.17, .42), (.2, 1.33, -.17, .42), (.45, .27, 0, 1.), (.0, .27, 0, 1.)): k.lathe('terracotta', [(0, 0), (.075, 0), (.105, .15), (.115, .15), (.115, .185), (.095, .185), (.09, .15)], (x, y, z), 16, k.tint(.1), axis=np.eye(3) * s); k.lathe('soil', [(.095, .16), (0, .165)], (x, y, z), 12, axis=np.eye(3) * s)
    k.lathe('copper', [(0, 0), (.10, 0), (.10, .18), (.06, .22), (.05, .22)], (.42, .87, .02), 20); k.tube('copper', [(.50, .92, .02), (.62, 1.0, .02), (.70, 1.12, .02)], .012, 8); k.tube('copper', [(.33, 1.05, .02), (.24, 1.06, .02), (.23, .97, .02), (.32, .92, .02)], .008, 8); k.colbox('wood', (0, .45, 0), np.eye(3), (.70, .45, .28))
@prop
def crook_lamp(k):
    """A tall wrought-iron crook with a lantern hanging from it. It leans out towards +X; the flame is at (.40, 1.72)."""
    k.lathe('iron', [(0, 0), (.085, 0), (.085, .012), (.040, .030), (.020, .050), (.020, .16), (.030, .17), (.030, .185), (.016, .20), (.015, 1.30), (.026, 1.31), (.026, 1.335), (.013, 1.35)], sides=12)
    top = [(0, y, 0) for y in (1.34, 1.70, 1.98)] + [(.20 - .20 * math.cos(a), 2.05 + .20 * math.sin(a), 0) for a in np.linspace(.25, math.pi, 12)]; top += [(.402, 2.02, 0), (.41, 1.995, 0)]
    k.tube('iron', top, .011, 8); a = np.linspace(0, 2.2 * math.pi, 26); r = np.linspace(.085, .018, 26); k.tube('iron', np.c_[.085 - r * np.cos(a) , 1.62 + r * np.sin(a), a * 0], .006, 6)       # scroll under the hook
    q = Kit(3); lantern_body(q, 1.63, .078, .20, scale=1.1); k.merge(q, v3(.402, -.03, 0)); k.tube('iron', [(.402, 1.93, 0), (.402, 2.03, 0)], .0035, 5); k.colbox('stone', (0, 1.0, 0), np.eye(3), (.05, 1.0, .05))
@prop
def spot_stake(k):
    """Small brass garden spotlight on a spike, aimed towards -Z and up."""
    k.lathe('iron', [(0, 0), (.028, .0), (.028, .010), (.009, .018), (.008, .10), (0, .10)], sides=10); c, n = v3(0, .125, 0), norm(v3(0, .85, -.5)); u = X; w = np.cross(n, u); A = np.array([u, n, w])
    k.lathe('brass', [(0, -.050), (.022, -.048), (.034, -.030), (.038, .035), (.044, .055), (.040, .056), (.034, .036)], c, 16, (.55, .42, .30), axis=A); k.lathe('lamp_small', [(.036, .030), (0, .034)], c, 16, axis=A); k.tube('iron', [(-.040, .125, 0), (-.030, .085, 0), (0, .078, 0), (.030, .085, 0), (.040, .125, 0)], .005, 5)
@prop
def wall_lantern(k):
    """Bracket lantern for a stone wall: its back is on z = 0 and the flame hangs .24 m out."""
    k.box('iron', (-.05, -.20, 0), (.05, .16, .012), .004); k.tube('iron', [(0, -.14, .01), (0, -.02, .05), (0, .10, .13), (0, .15, .24), (0, .125, .275)], .009, 8); k.tube('iron', [(0, .10, .01), (0, .15, .12), (0, .15, .24)], .007, 7)
    q = Kit(3); lantern_body(q, -.22, .080, .21, scale=1.1); k.merge(q, v3(0, 0, .24)); k.tube('iron', [(0, .09, .24), (0, .15, .24)], .004, 5)
@prop
def attic_shelves_b(k): attic_case(k, 'east', 'attic_shelves_b')
@prop
def attic_shelves_c(k): attic_case(k, 'nook', 'attic_shelves_c')
@prop
def attic_low(k): attic_case(k, 'landing', 'attic_low', 1.5, .84, .27, 2, 2)
@prop
def attic_low_b(k): attic_case(k, 'eaves', 'attic_low_b', 1.5, .84, .27, 2, 2)
@prop
def book_stack_b(k): pile(k, 'book_stack_b', (0, 0, 0))
@prop
def book_stack_c(k): pile(k, 'book_stack_c', (0, 0, 0))
@prop
def book_stack_d(k): pile(k, 'book_stack_d', (0, 0, 0))
@prop
def book_stack_e(k): pile(k, 'book_stack_e', (0, 0, 0))
@prop
def book_stack_f(k): pile(k, 'book_stack_f', (0, 0, 0))
@prop
def tray_b(k): _tray(k, 'tray_b')

if __name__ == '__main__':
    import os; os.makedirs(OUT, exist_ok=True)
    for i, (n, fn) in enumerate(P.items()):
        if len(sys.argv) > 1 and n not in sys.argv[1:]: continue
        k = Kit(100 + i); k.node = 'Mesh'; fn(k); k.write(OUT + n + '.glb')
