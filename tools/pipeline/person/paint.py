"""Paints the person's textures. Skin starts from a CC0 MakeHuman community skin; the rest is drawn here from nothing.

Written to textures/person/. Colour maps are sRGB jpg or png; *_nor are OpenGL normal maps; *_orm hold occlusion,
roughness and one spare channel that each shader explains."""
import math, os, sys
import cv2, numpy as np
from body import Body, SRC, HEIGHT
from clothes import unit
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../../textures/person')); os.makedirs(OUT, exist_ok=True)

def noise(n, cell, seed, tile=True, m=None):
    """Smooth noise, about -1 to 1, that repeats at the edges."""
    m = m or n; rng = np.random.default_rng(seed); g = rng.normal(0, 1, (max(2, round(n / cell)), max(2, round(m / cell)))).astype(np.float32); g = np.pad(g, 3, mode='wrap'); s = n / (g.shape[0] - 6); t = m / (g.shape[1] - 6)
    r = cv2.resize(g, None, fx=t, fy=s, interpolation=cv2.INTER_CUBIC); a, b = round(3 * s), round(3 * t); return r[a:a + n, b:b + m]
def bumps(H, strength, wrap=True):
    """Height in, normal map out (BGR for cv2)."""
    if wrap: dx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * .5; dy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * .5
    else: dy, dx = np.gradient(H)
    n = np.dstack([-dx * strength, dy * strength, np.ones_like(H)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return ((n * .5 + .5) * 255 + .5).astype(np.uint8)[:, :, ::-1]
def save(n, im, q=93):
    if im.dtype != np.uint8: im = (np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)
    cv2.imwrite(f'{OUT}/{n}', im, [cv2.IMWRITE_JPEG_QUALITY, q] if n.endswith('jpg') else [cv2.IMWRITE_PNG_COMPRESSION, 9])
def bgr(r, g, b): return np.array([b, g, r], np.float32)
def orm(o, r, m): return np.dstack([m, r, o])

def hair(n=1024):
    """Eight strips side by side, root at the top: six full locks and two wispy ones. r = shade of each strand, g = how high it lies, a = cover."""
    S = 2; N = n * S; rng = np.random.default_rng(3); shade = np.zeros((N, N), np.float32); high = np.zeros((N, N), np.float32); alpha = np.zeros((N, N), np.float32); w = N // 8
    for c in range(8):
        wisp = c >= 6; k = 26 if wisp else 120; order = rng.permutation(k); y = np.arange(0, N + 1, 24)
        for j in range(k):
            h = j / k; x0 = rng.uniform(.07, .93) if not wisp else np.clip(rng.normal(.5, .16), .1, .9); t = y / N; end = np.clip(rng.normal(.90, .10), .45, 1.0) if not wisp else rng.uniform(.55, 1.0); draw = x0 + (.5 - x0) * (.10 + .62 * t ** 2.2) * (1.0 if not wisp else .6) + .020 * np.sin(t * rng.uniform(3, 9) + rng.uniform(0, 6)) * t + rng.normal(0, .02) * np.sin(math.pi * t)
            start = rng.uniform(0, .13) if wisp or h > .25 else rng.uniform(0, .05); sh = np.clip(rng.normal(.55, .16) + .15 * (h - .5), .05, 1); th = rng.uniform(2.2, 5.0) if not wisp else rng.uniform(1.6, 2.8)
            for i in range(len(y) - 1):
                if t[i] > end: break
                if t[i] < start: continue
                f = max(1, round(th * np.clip((end - t[i]) / .25 + .25, .3, 1))); a = (int(c * w + draw[i] * w), int(y[i])); b2 = (int(c * w + draw[i + 1] * w), int(y[i + 1])); cv2.line(shade, a, b2, float(sh), f); cv2.line(high, a, b2, float(.25 + .75 * h), f); cv2.line(alpha, a, b2, 1.0, f)
    R = [cv2.resize(q, (n, n), interpolation=cv2.INTER_AREA) for q in (shade, high, alpha)]; al = R[2]; g = np.maximum(al, .02)
    # carry the colour out past the edges so mipmaps do not darken
    sh, hi = R[0] / g, R[1] / g; bl = lambda q: cv2.GaussianBlur(q * al, (0, 0), 9) / np.maximum(cv2.GaussianBlur(al, (0, 0), 9), .02); k = (al > .15).astype(np.float32); sh, hi = sh * k + bl(sh) * (1 - k), hi * k + bl(hi) * (1 - k)
    save('hair.png', np.dstack([np.zeros_like(al), hi, sh, np.clip(al * 1.25, 0, 1)]))

def knit(n=1024):
    """12 cm of knitting: three cables twisting up between ribs of purl, stitch by stitch. The second map is plain 2x2 rib for collar, cuffs and hem."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; tau = 2 * math.pi
    def stitches(u, v, cols, rows):
        """V-shaped stockinette, 0..1."""
        cu = u * cols; f = cu - np.floor(cu); lean = np.abs(f - .5) * 2; q = v * rows + lean * .95; s = q - np.floor(q); leg = np.clip(1 - np.abs(lean - .55) / .55, 0, 1) ** .6; return leg * np.clip(np.sin(s * math.pi), 0, 1) ** .55
    def purl(u, v, cols, rows): return np.clip(.5 + .5 * np.sin(v * rows * tau + math.pi * np.floor(u * cols * 2)) * np.abs(np.sin(u * cols * tau)) ** .5, 0, 1) * .5
    cols, rows = 26, 34; H = .10 * purl(x, y, cols, rows) + .05
    def rope(cx, wide, turns, H):
        """Two strands over and under one another."""
        for k in range(2):
            ph = y * turns * tau + k * math.pi; c = cx + np.sin(ph) * wide * .27; over = np.cos(ph); d = (x - c) / (wide * .27); body = np.sqrt(np.clip(1 - d * d, 0, 1)); slope = np.cos(ph) * wide * .27 * turns * tau; st = stitches((x - c) * 1.0 + .5 / cols, y + 0 * slope, cols * 1.0, rows); h = np.where(body > 0, .34 + .42 * body + .22 * over * body + .20 * st * body, 0); H = np.maximum(H, h)
        return H
    for cx in (.25, .75): H = rope(cx, .30, 2, H)
    for cx in (0, .5, 1.0): r = np.clip(1 - np.abs(x - cx) / .045, 0, 1) ** .5; H = np.maximum(H, r * (.24 + .24 * stitches(x + .5 / cols, y, cols, rows)))
    H += .022 * noise(n, 5, 1) + .018 * noise(n, 24, 2); fuzz = noise(n, 2.5, 5)
    save('knit_nor.png', bumps(cv2.GaussianBlur(H, (0, 0), 1.0), 15)); ao = np.clip(1 - 2.2 * (cv2.GaussianBlur(H, (0, 0), 14, borderType=cv2.BORDER_REPLICATE) - H), .25, 1); save('knit_orm.jpg', orm(ao, .86 + .05 * fuzz, np.clip(H, 0, 1)))
    c = x * 12; f = c - np.floor(c); r = np.clip(np.sin(f * math.pi), 0, 1) ** .6; R = .15 + .55 * r + .22 * stitches(x, y, 24, 34) * r + .02 * noise(n, 5, 8)
    save('rib_nor.png', bumps(cv2.GaussianBlur(R, (0, 0), 1.0), 13)); ao = np.clip(1 - 1.7 * (cv2.GaussianBlur(R, (0, 0), 14) - R), .3, 1); save('rib_orm.jpg', orm(ao, .86 + .05 * fuzz, np.clip(R, 0, 1)))

def denim(n=1024):
    """8 cm of 3/1 right-hand twill with uneven yarn. r = how much blue yarn shows."""
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; k = 64; w = x * k; f = y * k; warp = .5 + .5 * np.cos(2 * math.pi * w); diag = ((np.floor(w) + np.floor(f)) % 4) == 0; weft = cv2.GaussianBlur(diag.astype(np.float32), (0, 0), 2.2); rng = np.random.default_rng(4)
    slub = cv2.resize(rng.normal(0, 1, (12, k)).astype(np.float32), (n, n), interpolation=cv2.INTER_NEAREST); slub = cv2.GaussianBlur(slub, (0, 0), 3); H = .45 + .28 * warp * (1 - weft) - .30 * weft + .05 * slub + .04 * noise(n, 3, 1); blue = np.clip(.78 - .62 * weft + .05 * slub + .03 * noise(n, 60, 7), 0, 1)
    save('denim.jpg', np.dstack([np.clip(1 - .8 * weft, 0, 1), np.clip(H, 0, 1), blue])); save('denim_nor.png', bumps(cv2.GaussianBlur(H, (0, 0), .8), 9))

def leather(n=1024):
    """Pebbled leather: cells of different sizes with creases between them."""
    rng = np.random.default_rng(9); P = rng.uniform(0, n, (2600, 2)).astype(np.float32); from scipy.spatial import cKDTree
    Q = np.vstack([P + [a * n, b * n] for a in (-1, 0, 1) for b in (-1, 0, 1)]); yy, xx = np.mgrid[0:n, 0:n]; wob = np.dstack([xx + 5 * noise(n, 30, 3), yy + 5 * noise(n, 30, 4)]); d, i = cKDTree(Q).query(wob.reshape(-1, 2), k=2); e = (d[:, 1] - d[:, 0]).reshape(n, n).astype(np.float32); cell = (i[:, 0] % 2600).reshape(n, n); H = np.clip(e / 9, 0, 1) ** .5 * .5 + .08 * rng.normal(0, 1, 2600)[cell].astype(np.float32) + .06 * noise(n, 3, 5) + .12 * noise(n, 120, 6)
    save('leather_nor.png', bumps(cv2.GaussianBlur(H, (0, 0), 1.2), 5)); save('leather_orm.jpg', orm(np.clip(.6 + .5 * e / 9, 0, 1), np.clip(.50 - .10 * H + .08 * noise(n, 90, 8), 0, 1), np.clip(.5 + .22 * noise(n, 150, 2) + .10 * noise(n, 20, 1), 0, 1)))

def eye(n=512):
    """The eye from the front, iris in the middle. Hazel: green-grey outside, warm round the pupil. a = how wet and deep the iris is."""
    y, x = (np.mgrid[0:n, 0:n].astype(np.float32) + .5) / n * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x); R = .47; q = r / R; rng = np.random.default_rng(12)
    fib = np.zeros_like(r)
    for k, s in ((60, .5), (120, .3), (210, .25)): ph = rng.uniform(-1, 1, k).astype(np.float32); t = (a + math.pi) / (2 * math.pi) * k + .4 * np.sin(q * 5 + k); i = np.floor(t).astype(int); f = t - i; f = f * f * (3 - 2 * f); fib += s * (ph[i % k] * (1 - f) + ph[(i + 1) % k] * f)
    iris = bgr(.235, .265, .175) * np.ones((n, n, 1), np.float32); warm = np.clip(1 - np.abs(q - .47) / .26, 0, 1)[..., None]; iris = iris * (1 - warm) + bgr(.33, .20, .085) * warm; iris = iris * (1 + .55 * fib[..., None]); coll = np.exp(-((q - .52 - .03 * fib) / .05) ** 2)[..., None]; iris += coll * bgr(.13, .10, .05)
    limb = np.clip((q - .82) / .18, 0, 1)[..., None]; iris = iris * (1 - .82 * limb); pup = np.clip((.36 - q) / .04 + .5, 0, 1)[..., None]; iris = iris * (1 - pup) + .004 * pup
    vein = np.clip(1 - np.abs(noise(n, 60, 21) + .3 * noise(n, 18, 22)) / .05, 0, 1) * np.clip((r - .62) / .4, 0, 1); scl = bgr(.80, .765, .73) * np.ones((n, n, 1), np.float32) * (1 + .03 * noise(n, 40, 23)[..., None]) - bgr(.02, .20, .18) * (vein * .5)[..., None] - bgr(.02, .13, .14) * np.clip((r - .6) / .5, 0, 1)[..., None] ** 2
    k = np.clip((1.03 - q) / .07, 0, 1)[..., None]; col = scl * (1 - k) + np.clip(iris, 0, 1) * k; save('eye.png', np.dstack([np.clip(col, 0, 1), np.clip((1 - q) / .2, 0, 1)]))

def face(b, n=2048):
    """Head: our own layout, cut from the community skin and repainted with brows, lips, a flush and freckles. Hands share the sheet."""
    src = cv2.imread(SRC + '/skins01/skins/onlytheghosts_young_eurasian_female/young_eurasian_female_diffuse.png').astype(np.float32) / 255; S = src.shape[0]
    im = cv2.resize(src, (n, n), interpolation=cv2.INTER_LANCZOS4)
    F = b.F[b.G == 'body']; T = b.FT[b.G == 'body']; pos = np.zeros((n, n, 3), np.float32); hit = np.zeros((n, n), np.uint8)
    # Where on the body each texel is: lets features be painted by place rather than by eye
    uv = b.T.copy(); px = np.c_[uv[:, 0] * n, (1 - uv[:, 1]) * n]; keep = b.V[F].mean(1); keep = (keep[:, 1] > 1.36) | (np.abs(keep[:, 0]) > .40)
    for f, t in zip(F[keep], T[keep]):
        for tri in ((0, 1, 2), (0, 2, 3)):
            q = px[t[list(tri)]]; P = b.V[f[list(tri)]]; lo = np.floor(q.min(0)).astype(int) - 1; hi = np.ceil(q.max(0)).astype(int) + 2; lo = np.maximum(lo, 0); hi = np.minimum(hi, n); gx, gy = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5); A = np.array([q[1] - q[0], q[2] - q[0]]).T
            det = np.linalg.det(A)
            if abs(det) < 1e-9: continue
            w = np.linalg.solve(A, np.stack([gx.ravel() - q[0, 0], gy.ravel() - q[0, 1]])); u, v = w; ok = (u >= -.02) & (v >= -.02) & (u + v <= 1.02); r = (P[0] + np.outer(u, P[1] - P[0]) + np.outer(v, P[2] - P[0]))[ok]; yy, xx = gy.ravel()[ok].astype(int), gx.ravel()[ok].astype(int); pos[yy, xx] = r; hit[yy, xx] = 1
    X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]; head = (hit > 0) & (Y > 1.36); hands = (hit > 0) & ~head; eyeJ = b.J[NAMES_I('eye_l')]; ey, ex = eyeJ[1], eyeJ[0]
    # Even the tone, then warm it: light olive, a little sun
    L = im.mean(2, keepdims=True); ref = im[head & (Z > .10)].mean(0); lowf = cv2.GaussianBlur(im, (0, 0), 60); im = im * (ref / np.maximum(lowf, .05)) ** .35; want = bgr(.745, .535, .425); im = im * (want / ref); detail = im
    front = np.clip((Z - .07) / .04, 0, 1); G = lambda cx, cy, sx, sy: np.exp(-(((np.abs(X) - cx) / sx) ** 2 + ((Y - cy) / sy) ** 2)) * front
    def tint(k, c, a): nonlocal im; im = im * (1 - (k * a)[..., None]) + im * (c / want) * (k * a)[..., None]
    mouth = b.V[np.unique(F)]; lipY = b.tips['jaw'][1]; nose = mouth[np.argmax(mouth[:, 2] * (np.abs(mouth[:, 0]) < .01) * (mouth[:, 1] > ey - .07))]
    tint(G(ex + .012, nose[1] + .004, .020, .015), bgr(.86, .47, .40), .42); tint(G(0, nose[1], .011, .010), bgr(.86, .50, .42), .35); tint(G(.065, nose[1] + .01, .02, .03) * 0 + np.exp(-((np.abs(X) - .073) / .010) ** 2 - ((Y - ey + .02) / .035) ** 2), bgr(.86, .48, .42), .30)
    tint(G(ex, ey - .010, .015, .006), bgr(.62, .42, .40), .35)
    # Freckles over the nose and cheeks
    rng = np.random.default_rng(31); fr = np.zeros((n, n), np.float32); ys, xs = np.where(head & (Z > .09)); pr = (G(0, nose[1] + .012, .040, .016) + .15 * G(0, ey + .03, .05, .02))[ys, xs]; pr = pr / pr.sum()
    big = np.zeros((n * 2, n * 2), np.float32)
    for k in rng.choice(len(ys), 300, p=pr): cv2.circle(big, (int(xs[k] * 2 + rng.integers(0, 2)), int(ys[k] * 2 + rng.integers(0, 2))), int(rng.choice([1, 1, 1, 2, 2])), float(rng.uniform(.2, .8)), -1, cv2.LINE_AA)
    fr = cv2.GaussianBlur(cv2.resize(big, (n, n), interpolation=cv2.INTER_AREA), (0, 0), .9); im = im * (1 - fr[..., None] * .26 * (1 - bgr(.62, .38, .28)))
    # Brows, hair by hair
    br = np.zeros((n * 3, n * 3), np.float32); from scipy.spatial import cKDTree
    sel = head & (Z > .06) & (Y > ey) & (Y < ey + .05); ys, xs = np.where(sel); tr = cKDTree(np.c_[X[sel], Y[sel]])
    def at(x, y): d, i = tr.query([x, y]); return (int(xs[i] * 48 + rng.integers(0, 48)), int(ys[i] * 48 + rng.integers(0, 48))) if d < .003 else None
    for sg in (-1, 1):
        for k in range(330):
            t = rng.uniform(0, 1); x = ex - .0165 + t * .046; arch = .0215 + .0075 * math.sin(min(t / .68, 1) * math.pi / 2) - .0105 * max(t - .66, 0) / .34; th = .0036 * (1 - .75 * max(t - .45, 0) / .55) * min(1, .55 + t * 3); y = ey + arch + rng.uniform(-1, 1) * th; ang = math.radians(78 - 70 * min(t * 1.8, 1) + rng.normal(0, 9)) if rng.random() > .25 * t else math.radians(-14); ln = rng.uniform(.0040, .0068) * (1 - .3 * t); a = at(sg * x, y); c = at(sg * (x + math.cos(ang) * ln), y + math.sin(ang) * ln * .7)
            if a and c and math.hypot(a[0] - c[0], a[1] - c[1]) < 48 * 60: cv2.line(br, a, c, float(rng.uniform(.45, .85)), 2, cv2.LINE_AA, 4)
    br = cv2.resize(br, (n, n), interpolation=cv2.INTER_AREA); soft = cv2.GaussianBlur(br, (0, 0), 4); k = np.clip(br * .95 + soft * .70, 0, .92)[..., None]; im = im * (1 - k) + bgr(.120, .068, .044) * k
    # Lips: the source has the shape; make them hers
    lips = np.clip((src[..., 2] - src[..., 1] * 1.32) / .10, 0, 1); lips = cv2.resize(lips, (n, n)) * G(0, float(b.J[NAMES_I('jaw')][1] - .078), .034, .016); lips = np.clip(cv2.GaussianBlur(lips, (0, 0), 2) * 1.3, 0, 1); tint(lips, bgr(.70, .30, .29), .62)
    # A dark line where the lashes root
    lid = np.zeros((n, n), np.float32); skin = np.clip(im, 0, 1)
    # Scalp under the hair
    from hair import hairline; D = unit(pos - np.array([0, 1.60, .035])); sc = np.where(head, np.clip(hairline(D.reshape(-1, 3)).reshape(n, n) / .16, 0, 1), 0).astype(np.float32); sc = cv2.GaussianBlur(sc, (0, 0), 6) * (.75 + .25 * noise(n, 3, 3)); skin = skin * (1 - .80 * sc[..., None]) + bgr(.09, .055, .04) * .80 * sc[..., None]
    # Nails
    # Only her head and hands are ever drawn: nothing of the rest of the source sheet goes into the game
    wear = np.zeros((n, n), np.uint8); some = b.V[F].mean(1); some = (some[:, 1] > 1.30) & (np.abs(some[:, 0]) < .22) | (np.abs(some[:, 0]) > .36)
    for t in T[some]: cv2.fillPoly(wear, [np.round(px[t]).astype(np.int32)], 1)
    wear = cv2.dilate(wear, np.ones((17, 17), np.uint8)) > 0; skin = np.where(wear[..., None], skin, want)
    save('skin.jpg', skin, 94)
    pores = noise(n, 3.2, 41) * .6 + noise(n, 6, 42) * .4; fine = noise(n, 9, 43); lum = cv2.cvtColor(skin.astype(np.float32), cv2.COLOR_BGR2GRAY); hp = lum - cv2.GaussianBlur(lum, (0, 0), 5); H = -.30 * np.clip(pores - .35, 0, 1) + .05 * fine + hp * .55 * (1 - np.clip(br * 2 + sc, 0, 1)) + br * .35; tz = np.clip(G(0, nose[1] + .02, .018, .05) + G(0, ey + .045, .035, .018), 0, 1)
    save('skin_nor.png', bumps(cv2.GaussianBlur(H, (0, 0), .8), 1.5, False)); rough = .56 - .13 * tz - .20 * lips + .05 * fine + .10 * sc + .06 * np.clip(pores, 0, 1) - .05 * hands + .25 * np.clip(br * 2, 0, 1); thin = np.clip(np.exp(-((np.abs(X) - .075) / .012) ** 2) * np.exp(-((Y - ey + .015) / .026) ** 4) + G(0, nose[1], .016, .012) + hands * .5 + lips * .5, 0, 1); save('skin_orm.jpg', orm(np.ones((n, n), np.float32), rough, .35 + .65 * thin))
def NAMES_I(n): from body import INDEX; return INDEX[n]

if __name__ == '__main__':
    todo = sys.argv[1:] or ['hair', 'knit', 'denim', 'leather', 'eye', 'face']
    if len(todo) > 1:
        import subprocess; p = [subprocess.Popen([sys.executable, __file__, t]) for t in todo]; sys.exit(sum(q.wait() for q in p))
    face(Body()) if todo[0] == 'face' else globals()[todo[0]](); print('painted', todo[0])
