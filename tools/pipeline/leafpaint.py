"""Paints the houseplant leaves: one 2048 px sheet of colour and coverage, and one of surface relief."""
import os
import numpy as np, cv2
from scipy import ndimage as ndi
from scipy.interpolate import PchipInterpolator as Pchip
N = 2048; SS = 2
# name: x, y, width, height on the sheet. The stem end is at the bottom.
CELLS = dict(monstera=(0, 0, 832, 832), fiddle=(832, 0, 576, 832), calathea=(1408, 0, 384, 640), pothos=(1408, 640, 384, 448), ivy=(1792, 0, 256, 256), basil=(1792, 256, 256, 320), violet=(1792, 576, 256, 256), lemon=(1792, 832, 256, 384),
    fern=(0, 832, 320, 1216), palm=(320, 832, 128, 1216), snake_a=(448, 832, 192, 1216), snake_b=(640, 832, 192, 1216), spider=(832, 832, 128, 1216), chive=(960, 832, 64, 1216), rosemary=(1024, 832, 256, 640), stem=(1024, 1472, 128, 576), wood=(1152, 1472, 128, 576), rind=(1280, 1472, 256, 288), bloom=(1280, 1760, 256, 288), heart=(1408, 1088, 384, 384))
def uv(name):
    """u0, u1, v at the stem end, v at the tip, a hair inside the cell."""
    x, y, w, h = CELLS[name]; return (x + 1.5) / N, (x + w - 1.5) / N, (y + h - 1.5) / N, (y + 1.5) / N
def noise(h, w, cell, seed):
    r = np.random.default_rng(seed); g = r.normal(size=(int(h / cell) + 4, int(w / cell) + 4)).astype(np.float32); return cv2.resize(g, (int(g.shape[1] * cell), int(g.shape[0] * cell)), interpolation=cv2.INTER_CUBIC)[int(cell):int(cell) + h, int(cell):int(cell) + w]
def grid(name):
    _, _, w, h = CELLS[name]; w, h = w * SS, h * SS; y, x = np.mgrid[0:h, 0:w].astype(np.float32); return w, h, (x + .5) / w * 2 - 1, 1 - (y + .5) / h
C = lambda *c: np.array(c, np.float32)
def mix(a, b, t): return a + (b - a) * np.clip(t, 0, 1)[..., None]

def leaf(name, seed, outline, veins, slope, dark, light, rib, attach=0., vein=.55, pucker=1., curve=.35, slits=0, mottle=.12, post=None, vein_w=1.4):
    """outline: (v, half width) points. Side veins leave the midrib every 1 / veins and run forward by slope."""
    w, h, u, v = grid(name); half = np.clip(Pchip(*np.array(outline).T)(v), 1e-4, .97); a = np.abs(u); e = a / half; n1, n2 = noise(h, w, 90 * SS, seed), noise(h, w, 11 * SS, seed + 1); n3 = noise(h, w, 3.2 * SS, seed + 2)
    q = (v - attach - a * w / h * slope * (1 + curve * a)) * veins + np.where(u > 0, .5, 0) * (slits == 0) + n1 * .05; f = q - np.floor(q); d = np.minimum(f, 1 - f) / veins * h     # pixels to the nearest side vein
    inside = e < 1
    if attach: inside &= ~((v < attach) & (a * w / 2 < (attach - v) * h * .42 + 1))
    if slits:
        s = np.abs(f - .5) / veins * h; reach = np.clip((e - slits) / (1 - slits), 0, 1); i = np.floor(q); open_ = (i >= 0) & (v < .92); inside &= ~(open_ & (s < 27 * SS * reach ** .75 * np.clip((.93 - v) * 5, .3, 1)) & (reach > 0)); hole = np.hypot(s / (8 * SS), (e - .23) * half * w / 2 / (20 * SS)) < 1; inside &= ~(hole & (i % 2 == 0) & open_ & (v > .22) & (v < .75))
    rw = (2.6 * SS * w / (256 * SS) * (1 - .8 * v) + .8 * SS); mid = np.exp(-(a * w / 2 / rw) ** 2); side = np.exp(-(d / (vein_w * SS * (1.15 - .7 * np.clip(e, 0, 1)))) ** 2) * (1 - .55 * np.clip(e, 0, 1)) * (v > attach * .6)
    lift = np.clip(d / (h / veins * .5), 0, 1) ** .6 * np.clip(a * w / 2 / (12 * SS), 0, 1) ** .5; col = mix(dark, light, .28 + .42 * lift + .24 * n1 + mottle * n2); col = mix(col, light * 1.12, np.clip((e - .93) / .07, 0, 1) * .45); col = mix(col, rib, side * vein); col = mix(col, rib * 1.05, mid * .9)
    hgt = (lift * pucker * 5.5 + n2 * .22 + n3 * .10 - side * 1.6 + mid * 3.0 - 5 * np.clip((e - .9) / .1, 0, 1) ** 2) * SS
    if post: col, hgt = post(col, hgt, u, v, e, n1, n2, f)
    return inside, col, hgt
def strap(name, seed, outline, dark, light, lines, post=None, groove=.6):
    """A long leaf with veins running its whole length."""
    w, h, u, v = grid(name); half = np.clip(Pchip(*np.array(outline).T)(v), 1e-4, .95); e = np.abs(u) / half; n1, n2 = noise(h, w, 60 * SS, seed), cv2.resize(noise(h // 24, w, 5 * SS, seed + 1), (w, h)); s = np.cos(u / half * lines * np.pi) * .5 + .5; col = mix(dark, light, .35 + .35 * s + .2 * n1 + .16 * n2); hgt = (s * 1.1 + n2 * .3 - 7 * groove * np.exp(-(e / .10) ** 2) + 3 * np.cos(np.clip(e, 0, 1) * np.pi)) * SS
    if post: col, hgt = post(col, hgt, u / half, v, e, n1, n2, w, h, seed)
    return e < 1, col, hgt

def monstera(): return leaf('monstera', 1, [(0, .30), (.05, .62), (.18, .90), (.36, .95), (.58, .82), (.80, .50), (.93, .20), (1, .01)], 8.0, .62, C(.030, .125, .040), C(.115, .30, .075), C(.36, .52, .20), .15, .55, 1.0, .25, slits=.34, vein_w=2.0)
def fiddle(): return leaf('fiddle', 11, [(0, .10), (.05, .34), (.16, .52), (.34, .50), (.48, .60), (.68, .90), (.80, .93), (.91, .70), (.97, .36), (1, .04)], 7.5, .55, C(.045, .15, .040), C(.17, .34, .085), C(.50, .62, .28), 0, .85, 1.6, .2, vein_w=2.0)
def calathea():
    def paint(c, g, u, v, e, n1, n2, f): band = np.clip((.5 - np.abs(f - .5)) * 5 - 1.1, 0, 1) * np.clip((e - .10) * 6, 0, 1) * np.clip((.93 - e) * 9, 0, 1); c = mix(c, C(.52, .66, .46), (1 - band) * .82 * np.clip((.95 - e) * 10, 0, 1)); return mix(c, C(.030, .13, .055), band * .92), g
    return leaf('calathea', 21, [(0, .12), (.06, .50), (.22, .88), (.45, .96), (.70, .80), (.90, .40), (1, .02)], 9, .60, C(.05, .17, .06), C(.13, .30, .10), C(.62, .74, .50), 0, .3, .7, .4, post=paint)
def pothos():
    def paint(c, g, u, v, e, n1, n2, f): s = np.clip((n2 * .55 + n1 * .8 - .62) * 3, 0, 1); return mix(c, C(.60, .70, .28), s * .75), g
    return leaf('pothos', 31, [(0, .22), (.05, .58), (.20, .93), (.38, .94), (.62, .70), (.84, .32), (1, .01)], 5, .8, C(.055, .20, .035), C(.20, .42, .085), C(.42, .60, .20), .14, .30, .8, .4, post=paint)
def heart(): return leaf('heart', 36, [(0, .26), (.05, .62), (.20, .95), (.38, .93), (.62, .66), (.84, .28), (1, .01)], 5, .8, C(.040, .15, .045), C(.13, .31, .10), C(.34, .50, .24), .15, .35, .8, .4)
def basil(): return leaf('basil', 41, [(0, .10), (.08, .46), (.30, .90), (.52, .90), (.78, .55), (1, .02)], 6, .75, C(.075, .24, .035), C(.24, .47, .10), C(.42, .62, .24), 0, .6, 2.6, .5)
def violet(): return leaf('violet', 46, [(0, .35), (.08, .72), (.30, .95), (.60, .93), (.85, .62), (1, .10)], 6, .6, C(.055, .15, .055), C(.17, .30, .13), C(.36, .46, .28), .08, .7, 1.8, .4, mottle=.22)
def lemon(): return leaf('lemon', 51, [(0, .06), (.10, .40), (.35, .92), (.55, .92), (.80, .52), (1, .02)], 9, .5, C(.045, .16, .030), C(.17, .36, .07), C(.40, .55, .18), 0, .4, .8, .3)
def ivy():
    w, h, u, v = grid('ivy'); x, y = u, (v - .22) * 2; r, t = np.hypot(x, y), np.arctan2(x, y); lobes = [(0, .52, 1.44), (1.08, .46, 1.0), (-1.08, .46, 1.0), (2.15, .50, .66), (-2.15, .50, .66)]; R = np.full_like(r, .30)
    for a, s, L in lobes: R = np.maximum(R, L * np.exp(-((t - a) / s) ** 2 * 1.1))
    n1, n2 = noise(h, w, 40 * SS, 61), noise(h, w, 7 * SS, 62); vein = np.zeros_like(r)
    for a, s, L in lobes: across = np.abs(np.sin(t - a)) * r * w / 2; vein = np.maximum(vein, np.exp(-(across / (2.0 * SS)) ** 2) * (np.cos(t - a) > 0) * np.clip(1.2 - r / L, 0, 1))
    net = np.exp(-(n2 / .16) ** 2) * .28; col = mix(C(.030, .12, .040), C(.105, .25, .085), .4 + .3 * n1 + .2 * n2); col = mix(col, C(.46, .58, .38), np.maximum(vein * .85, net)); col = mix(col, C(.42, .52, .30), np.clip((r / R - .88) * 8, 0, 1) * .55); return r < R * .98, col, (n2 * .8 - vein * 2.5) * SS
def fern():
    w, h, u, v = grid('fern'); col = np.zeros((h, w, 3), np.float32); al = np.zeros((h, w), np.float32); hg = np.zeros((h, w), np.float32); r = np.random.default_rng(71); n = 46
    for i in range(n):
        t = (i + .5) / n; y = h * (1 - t * .985 - .008); L = w * .47 * min(1, (t * 7) ** .5) * (1 - t) ** .42 * 1.12 + 6 * SS; b = h / n * .60
        for sg in (-1, 1):
            a = .16 + .55 * t + r.normal(0, .03); s = np.linspace(0, 1, 26); wd = b * np.clip(1.05 - s ** 2.6, 0, 1) * (1 + .18 * np.sin(s * 42)) * (.75 + .25 * np.clip(1 - s * 3, 0, 1)); X, Y_ = s * L * np.cos(a), -s * L * np.sin(a) + 5 * SS * s * s; P = np.concatenate([np.c_[X, Y_ - wd * .62], np.c_[X, Y_ + wd * .5][::-1]]); P[:, 0] = w / 2 + sg * P[:, 0]; P[:, 1] += y; q = r.uniform(.82, 1.15); c = mix(C(.075, .23, .035), C(.21, .42, .085), np.array([.25 + .6 * t]))[0] * q
            cv2.fillPoly(al, [np.round(P * 8).astype(np.int32)], 1., cv2.LINE_AA, 3); cv2.fillPoly(col, [np.round(P * 8).astype(np.int32)], tuple(float(z) for z in c), cv2.LINE_AA, 3); cv2.polylines(col, [np.round(np.c_[w / 2 + sg * X, Y_ + y] * 8).astype(np.int32)], False, tuple(float(z) for z in c * 1.45), 2 * SS, cv2.LINE_AA, 3); cv2.polylines(hg, [np.round(np.c_[w / 2 + sg * X, Y_ + y] * 8).astype(np.int32)], False, -5., 3 * SS, cv2.LINE_AA, 3)
    cv2.line(al, (w // 2, h), (w // 2, int(h * .02)), 1., 5 * SS, cv2.LINE_AA); cv2.line(col, (w // 2, h), (w // 2, int(h * .02)), (.22, .25, .08), 5 * SS, cv2.LINE_AA); hg += ndi.gaussian_filter(np.minimum(ndi.distance_transform_edt(al > .5), 9 * SS), SS) * .7; return al > .5, col * (1 + .1 * noise(h, w, 14 * SS, 72))[..., None], hg
def palm(): return strap('palm', 81, [(0, .22), (.10, .70), (.35, .92), (.65, .74), (.90, .30), (1, .01)], C(.055, .20, .030), C(.19, .40, .08), 5)
def _snake(name, seed, edge):
    def paint(c, g, u, v, e, n1, n2, w, h, sd):
        wide = lambda c, k: cv2.resize(noise(h, w // 4, c * SS, sd + k), (w, h)); b = np.cos(v * 88 + 1.7 * wide(22, 5) + 1.1 * wide(8, 6)); band = np.clip(b * 1.6 + .15, 0, 1); c = mix(C(.27, .37, .25), C(.040, .125, .055), band) * (1 + .10 * n2 + .08 * n1)[..., None]; k = np.clip((e - .74 - .05 * noise(h, w, 26 * SS, sd + 7)) * 16, 0, 1) if edge else 0 * e; return mix(c, C(.72, .69, .30), k), g
    return strap(name, seed, [(0, .52), (.10, .70), (.45, .95), (.78, .80), (.94, .36), (1, .01)], C(.05, .15, .06), C(.2, .3, .2), 3, paint, .15)
def snake_a(): return _snake('snake_a', 91, True)
def snake_b(): return _snake('snake_b', 96, False)
def spider():
    def paint(c, g, u, v, e, n1, n2, w, h, sd): return mix(c, C(.76, .82, .54), np.clip((.46 + .05 * n1 - e) * 14, 0, 1)), g
    return strap('spider', 101, [(0, .55), (.08, .86), (.50, .84), (.85, .42), (1, .02)], C(.09, .26, .05), C(.26, .48, .12), 4, paint, .5)
def chive(): return strap('chive', 106, [(0, .8), (.8, .72), (1, .05)], C(.08, .27, .07), C(.24, .46, .16), 3, None, 0.)
def rosemary():
    w, h, u, v = grid('rosemary'); col = np.zeros((h, w, 3), np.float32); al = np.zeros((h, w), np.float32); r = np.random.default_rng(111); cv2.line(al, (w // 2, h), (w // 2, int(h * .10)), 1., 5 * SS); cv2.line(col, (w // 2, h), (w // 2, int(h * .10)), (.20, .15, .08), 5 * SS)
    for i in range(300):
        t = i / 300; y = h * (1 - t * .92); sg = r.choice((-1, 1)); a = r.uniform(.5, 1.25) * (1 - .35 * t); L = w * r.uniform(.28, .47) * (1 - .45 * t); q = (int(w / 2 + sg * L * np.sin(a)), int(y - L * np.cos(a))); c = mix(C(.10, .20, .10), C(.28, .40, .25), np.array([r.random()]))[0]; [cv2.line(m, (w // 2, int(y)), q, z, int(5.5 * SS), cv2.LINE_AA) for m, z in ((al, 1.), (col, tuple(float(x) for x in c)))]; cv2.line(col, (w // 2, int(y)), q, tuple(float(x) for x in c * 1.5), SS, cv2.LINE_AA)
    return al > .5, col, np.minimum(ndi.distance_transform_edt(al > .5), 6 * SS)
def _flat(name, seed, a, b, along=1., rough=1.):
    w, h, u, v = grid(name); n = cv2.resize(noise(int(h / along), w, 6 * SS, seed), (w, h)); return np.ones((h, w), bool), mix(a, b, .5 + .35 * n), n * rough * SS
def stem(): return _flat('stem', 121, C(.10, .22, .055), C(.20, .34, .10), 8.)
def wood(): return _flat('wood', 126, C(.17, .12, .075), C(.36, .28, .19), 5., 3.)
def rind(): return _flat('rind', 131, C(.90, .56, .035), C(1., .74, .09), 1., 1.6)
def bloom(): w, h, u, v = grid('bloom'); r = np.hypot(u, (v - .5) * 1.9); n = noise(h, w, 10 * SS, 141); return r < .95, mix(C(.60, .30, .78), C(.30, .10, .56), 1 - r * .9 + .18 * n), n * SS

def bake(out='../../textures/foliage/'):
    A = np.zeros((N, N, 4), np.float32); H = np.zeros((N, N, 3), np.float32); H[:] = (1, .5, .5)      # BGR
    for name, (x, y, w, h) in CELLS.items():
        al, c, g = globals()[name](); i = ndi.distance_transform_edt(~al, return_distances=False, return_indices=True); c = np.clip(c, 0, 1)[i[0], i[1]]; g = g[i[0], i[1]].astype(np.float32); g = ndi.gaussian_filter(g, .8 * SS); gx, gy = np.gradient(g, axis=1), np.gradient(g, axis=0); n = np.dstack([np.ones_like(g), gy, -gx]) ; n /= np.linalg.norm(n, axis=2, keepdims=True)
        dn = lambda q: cv2.resize(q.astype(np.float32), (w, h), interpolation=cv2.INTER_AREA); A[y:y + h, x:x + w, :3] = dn(c)[..., ::-1]; a = dn(al); full = al.all(); A[y:y + h, x:x + w, 3] = a
        if not full: A[[y, y + h - 1], x:x + w, 3] = 0; A[y:y + h, [x, x + w - 1], 3] = 0
        H[y:y + h, x:x + w] = dn(n) * .5 + .5
    os.makedirs(out, exist_ok=True); cv2.imwrite(out + 'house_diff.png', (np.clip(A, 0, 1) * 255 + .5).astype(np.uint8), [cv2.IMWRITE_PNG_COMPRESSION, 9]); cv2.imwrite(out + 'house_nor.jpg', (H * 255 + .5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])
if __name__ == '__main__': os.chdir(os.path.dirname(os.path.abspath(__file__))); bake()
