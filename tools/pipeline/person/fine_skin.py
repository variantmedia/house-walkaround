"""Skin, eyes and hair strands for the finer version of her. Written to textures/person/fine_*.

The broad colour of her face (paler round the eyes, redder on the cheeks and nose, sallow along the jaw) is taken from two
CC0 photographed skins, one young and one middle-aged, so that it isn't a guess. They have no more than a dot or two to the
millimetre there, so everything smaller is drawn as in face.py: vessels, pigment, freckles, pores, creases, down."""
import sys
import cv2, numpy as np
from scipy.spatial import cKDTree
import face as f_
from face import N, PLACES, sheet, raster, lids, noise, pits, rgb, bell, bleed, cavity, lip_mask, cheeks_
from body import INDEX, SRC
from clothes import unit
from fine import FineBody
from paint import save, bumps
SKINS = SRC + '/skins01/skins/'
YOUNG = SKINS + 'onlytheghosts_young_eurasian_female/young_eurasian_female_diffuse.png'
OLDER = SKINS + 'onlytheghosts_middle_aged_eurasian_female/middleage_eurasian_female_diffuse.png'

def brow(ex, ey, t):
    """The middle of the brow at t (0 by the nose, 1 at the tail), and half its width there: fuller than in face.py, with a clear arch."""
    x = ex - .0165 + t * .0465; y = ey + .0185 + .0062 * np.sin(np.minimum(t / .68, 1) * np.pi / 2) - .0092 * np.maximum(t - .64, 0) / .36
    return x, y, .0041 * np.minimum(1, .66 + t * 1.9) * (1 - .82 * np.maximum(t - .42, 0) / .58)

def paint(b):
    from build import piece
    from fine_hair import hairline
    n = N; S = sheet(b); F, FT = b.group('body'); c = b.V[F].mean(1); on = (c[:, 1] > 1.355) & (np.abs(c[:, 0]) < .14); far = np.abs(c[:, 0]) > .36
    for a in 'lr': far |= np.linalg.norm(c - b.J[INDEX[f'hand_{a}']], axis=1) < .09
    p = piece(b, 'head', F[on], FT[on], uv=S, refine=1); hollow = cavity(p)
    A, head = raster(p.UV[p.F] * n, np.dstack([p.V[p.F], p.N[p.F], hollow[p.F][..., None]])); pos, nor, hol = A[..., :3], A[..., 3:6], A[..., 6]
    X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]; aX = np.abs(X); front = np.clip((nor[..., 2] + .25) / .5, 0, 1) * head
    du = np.linalg.norm(np.roll(pos, -1, 1) - pos, axis=2) * 1000; mm = np.where(head & np.roll(head, -1, 1) & (du < 2), np.clip(du, .08, 1.2), .2); mm = cv2.GaussianBlur(mm.astype(np.float32), (0, 0), 6)
    ex, ey = b.J[INDEX['eye_l']][:2]; V = b.V[np.unique(F)]; mid = V[np.abs(V[:, 0]) < .012]; k = mid[(mid[:, 1] < ey - .01) & (mid[:, 1] > ey - .06)]; nx, ny, nz = k[np.argmax(k[:, 2])]; jaw = b.tips['jaw'][1]
    G = lambda cx, cy, sx, sy: np.exp(-(((aX - cx) / sx) ** 2 + ((Y - cy) / sy) ** 2)) * front
    up, lo, corner, above = (np.full((n, n), 1., np.float32) for _ in range(4))
    for a in 'lr':
        U, L = lids(b, a); near = np.abs(X - U[:, 0].mean()) < .03
        for M, q in ((up, U), (lo, L)): d = cKDTree(q).query(pos[head & near], distance_upper_bound=.03)[0]; t = np.full((n, n), 1., np.float32); t[head & near] = np.minimum(d, 1.); np.minimum(M, t, out=M)
        inner = (U[0] + L[0]) / 2 - [np.sign(U[0, 0]) * .0012, 0, 0]; corner = np.minimum(corner, np.where(head, np.linalg.norm(pos - inner, axis=2), 1.))
        o = np.argsort(np.abs(U[:, 0])); h = Y - np.interp(aX, np.abs(U[o, 0]), U[o, 1]); above = np.where(near & head, h, above)
    lid = np.minimum(up, lo); lips = lip_mask(b, F, FT, S, n); sc = np.where(head, np.clip(hairline(unit(pos - np.array([0, 1.60, .035])).reshape(-1, 3)).reshape(n, n) / .10, -1, 1), 0).astype(np.float32); scalp = cv2.GaussianBlur(np.clip(sc * 1.5, 0, 1), (0, 0), 7)
    # --- The photographs, laid on our own sheet and evened to a multiplier round 1
    tri = lambda M: np.vstack([M[:, [0, 1, 2]], M[:, [0, 2, 3]]]); W = np.c_[b.T[:, 0], 1 - b.T[:, 1]]; g, hit = raster(S[tri(FT[on])] * n, W[tri(FT[on])]); tone = np.ones((n, n, 3), np.float32)
    clear = head & (sc < -.45) & (lips < .02) & (lid > .006) & (nor[..., 2] > -.2)
    for path, w in ((YOUNG, .62), (OLDER, .46)):
        s = cv2.imread(path).astype(np.float32) / 255; m = (g * s.shape[0]).astype(np.float32); q = cv2.remap(s, m[..., 0], m[..., 1], cv2.INTER_CUBIC); q = q / np.median(q[clear], 0); soft = lambda s_: cv2.GaussianBlur(np.where(clear[..., None], q, 0), (0, 0), s_) / np.maximum(cv2.GaussianBlur(clear.astype(np.float32), (0, 0), s_), 1e-3)[..., None]
        k = cv2.GaussianBlur(clear.astype(np.float32), (0, 0), 14)[..., None] ** 1.5; tone *= 1 + (np.clip(soft(5), .72, 1.18) ** w - 1) * k
    # --- Colour. Blood is red and gathers where skin is thin; pigment is brown and patchy; veins under thin skin are blue
    base = rgb(.800, .610, .515); big, mid_, small, tiny = noise(230, 1), noise(75, 2), noise(17, 3), noise(5, 4); im = np.ones((n, n, 3), np.float32) * base * tone
    blood = -.10 + .08 * big + .10 * mid_ + .10 * small + .07 * tiny + .52 * G(ex + .015, ny + .006, .021, .016) + .52 * G(0, ny - .001, .012, .011) + .60 * G(.013, ny - .006, .006, .008) + .24 * G(0, jaw + .008, .014, .010) + .30 * bell(aX - .076, .010) * (np.abs(Y - ey + .015) < .05) * head + .55 * bell(lid, .0032) + .14 * bell(above - .006, .005) * (up < .02) - .16 * G(.026, ny - .030, .012, .016) - .12 * G(0, ey + .045, .03, .018)
    brown = .12 * noise(150, 5) + .14 * noise(40, 6) + .12 * noise(11, 7) + .10 * G(0, ey + .05, .05, .025) + .20 * bell(above - .0045, .0050) * (up < .018) + .22 * np.clip(hol, 0, 1) + .03 * G(ex + .030, ny - .020, .020, .028) + .10 * np.clip((jaw + .004 - Y) / .03, 0, 1) * front
    blue = .40 * G(ex - .004, ey - .0145, .014, .0050) + .14 * G(.060, ey + .010, .010, .020) + .10 * G(.030, jaw + .004, .025, .016)
    dots = pits(5.2, 11) * (.3 + .7 * cheeks_(G, ex, ey, nx, ny, b)); blood += .12 * dots; brown += .18 * dots; im = im * np.exp(blood[..., None] * rgb(.012, -.165, -.150) + brown[..., None] * rgb(-.090, -.140, -.20) + blue[..., None] * rgb(-.14, -.095, -.02))
    rng = np.random.default_rng(31); ys, xs = np.where(head & (nor[..., 2] > .1) & (sc < -.2)); w = (G(0, ny + .016, .050, .018) * (1 + .25 * np.sign(X)) + .09 * front)[ys, xs]; fr = np.zeros((n * 2, n * 2), np.float32)
    for q in rng.choice(len(ys), 620, p=w / w.sum()): cv2.ellipse(fr, (int(xs[q] * 2), int(ys[q] * 2)), (int(rng.integers(2, 6)), int(rng.integers(2, 5))), float(rng.uniform(0, 180)), 0, 360, float(rng.beta(1.7, 2.6)), -1, cv2.LINE_AA)
    fr = cv2.GaussianBlur(cv2.resize(fr, (n, n), interpolation=cv2.INTER_AREA), (0, 0), .9) * np.clip(1 + .5 * small, .3, 1.6)
    for x, y, r in ((.0405, ny - .0125, .75), (-.0300, ey - .0310, .55), (-.0180, jaw + .012, .5)): fr = np.maximum(fr, 2.0 * np.clip(1.25 - np.hypot(X - x, Y - y) * 1000 / r, 0, 1) * front)
    im *= np.exp(-fr[..., None] * rgb(.26, .47, .60) * (1 - lips[..., None]))
    # Lips: a natural rose, deepest along the line between them, and soft where they meet the skin
    seam = np.clip(hol, 0, 1.5) * lips; along = np.sin(X * 1000 * 3.1 + 1.7 * noise(40, 8) + 5 * X * 100) * .5 + noise(6, 9) * .25; l = cv2.GaussianBlur(lips, (0, 0), 2.5)[..., None] * .92
    im = im * (1 - l) + l * rgb(.690, .405, .375) * np.exp((.07 * mid_ + .06 * small + .055 * along - .34 * seam)[..., None] * rgb(.9, 1.2, 1.1))
    # The rims of the lids: wet and pink inside, dark at the roots of the upper lashes, a little darker below
    pink = np.clip(1.35 * bell(corner, .0024) + .70 * bell(lid, .00080), 0, 1) * head; im = im * (1 - pink[..., None] * .72) + rgb(.72, .43, .39) * pink[..., None] * .72
    line = np.clip(.88 * bell(up - .0009, .0014) + .30 * bell(lo - .0006, .0008) + .16 * bell(up, .0026), 0, .9) * (1 - np.clip(1.2 * bell(corner, .0030), 0, 1)); im = im * (1 - line[..., None]) + rgb(.150, .092, .072) * line[..., None]
    # Brows: soft shade and drawn hairs under the modelled ones
    hair_ = np.zeros((n * 2, n * 2), np.float32); sel = head & (Y > ey + .005) & (Y < ey + .045) & (nor[..., 2] > 0) & (aX < .075); qy, qx = np.where(sel); tr = cKDTree(np.c_[X[sel], Y[sel]]); at = lambda x, y: (lambda d, i: (int(qx[i] * 32 + 16), int(qy[i] * 32 + 16)) if d < .002 else None)(*tr.query([x, y])); shade = np.zeros((n, n), np.float32)
    for sg in (-1, 1):
        t = np.clip((aX - ex + .0165) / .0465, 0, 1); _, by, bw = brow(ex, ey, t); inside = bell(np.maximum(np.abs(aX - ex - .00675) - .0215, 0), .0024); shade = np.maximum(shade, bell(Y - by, bw * .92) * inside * front * (.12 + .88 * np.clip(t * 3.4, 0, 1)))
        for _ in range(420):
            t = rng.uniform(0, 1) ** .9; x, y, h = brow(ex, ey, t); y += rng.uniform(-1, 1) * h; ang = np.radians(74 - 66 * min(t * 1.7, 1) + rng.normal(0, 10)); ln = rng.uniform(.0040, .0068) * (1 - .3 * t); p0, p1 = at(sg * x, y), at(sg * (x + np.cos(ang) * ln), y + np.sin(ang) * ln * .6)
            if p0 and p1: cv2.line(hair_, p0, p1, float(rng.uniform(.30, .72) * min(.25 + t * 3.4, 1)), 1, cv2.LINE_AA, 4)
    hair_ = cv2.resize(hair_, (n, n), interpolation=cv2.INTER_AREA); k = np.clip(hair_ * .9 + shade * .36 * (1 + .25 * tiny), 0, .85)[..., None]; im = im * (1 - k) + rgb(.175, .108, .074) * k
    down = np.clip(1 + sc * 2.2, 0, 1) * (1 - scalp) * front; k = (down ** 1.5 * np.clip(.20 + .14 * noise(4, 10), 0, .5))[..., None]; im = im * (1 - k) + rgb(.30, .20, .145) * k; k = np.clip(scalp * (.80 + .12 * tiny), 0, .92)[..., None]; im = im * (1 - k) + rgb(.150, .096, .068) * k
    # --- Relief, in millimetres
    cheeks = cheeks_(G, ex, ey, nx, ny, b); quiet = (1 - np.clip(bell(lid, .006), 0, .8)) * (1 - lips) * (1 - scalp)
    H = -(.040 + .066 * cheeks) * quiet * pits(5.2, 11) - .020 * quiet * pits(3.4, 12) + .012 * noise(9, 13) + .034 * noise(26, 14) * quiet + .060 * noise(80, 27) * quiet
    a1, a2 = noise(30, 15), noise(30, 16); H += .012 * quiet * noise(4, 24) - .014 * quiet * np.clip(1 - np.abs(noise(7, 25) + .3 * a1) / .16, 0, 1) - .014 * quiet * np.clip(1 - np.abs(noise(8, 26) + .3 * a2) / .16, 0, 1)
    for dy, a in ((.036, .4), (.043, .55), (.051, .35)): H -= .075 * a * bell(Y - ey - dy - .0012 * noise(160, 17) - .06 * X * X / .05, .00055) * bell(X, .030) * np.clip(.6 + noise(120, 18), 0, 1) * front
    for d, a in ((.0052, .55), (.0080, .8), (.0112, .5)): H -= .070 * a * bell(lo - d - .0004 * noise(50, 19), .00038) * (Y < ey) * front * np.clip(.7 + .5 * noise(60, 20), 0, 1)
    H += lips * (-.110 * np.clip(-along, 0, 1) - .03 * pits(6, 21)) + hair_ * .05 + .05 * scalp * noise(3, 22) + .035 * bell(np.minimum(np.abs(lips - .5) * 2, 1), .5) * (np.abs(lips - .5) < .45)
    hx = cv2.Sobel(H.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) / 8 / mm; hy = cv2.Sobel(H.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) / 8 / mm; q = np.dstack([-hx, hy, np.ones_like(hx)]); q /= np.linalg.norm(q, axis=2, keepdims=True)
    # --- Shine: oilier down the middle, wet at the rims of the eyes, and never even
    oily = np.clip(G(0, ny + .012, .012, .030) + .7 * G(0, ey + .045, .030, .018) + .4 * G(0, jaw + .01, .015, .01), 0, 1); rough = .60 - .10 * oily + .045 * small + .04 * mid_ + .12 * pits(5.2, 11) * quiet - .19 * lips + .06 * lips * along + .06 * hair_ + .16 * scalp; rough = rough * (1 - pink) + .18 * pink
    thin = np.clip(np.clip((aX - .0765) / .006, 0, 1) * bell(Y - ey + .015, .034) * head + .45 * G(0, ny - .004, .017, .010) + .5 * lips + .6 * bell(lid, .003), 0, 1); shut = np.exp(-1.25 * np.clip(hol, 0, 2)) * (1 - .30 * bell(up, .0018)) * (1 - .10 * G(ex, ey + .008, .018, .006))
    # --- Hands and neck from the young skin, evened and brought to her tone
    src = cv2.imread(YOUNG).astype(np.float32) / 255; f, ft = F[far], FT[far]; g, hand = raster(S[tri(ft)] * n, np.dstack([W[tri(ft)], b.V[tri(f)]])); m = g[..., :2] * src.shape[0]
    pic = cv2.remap(src, m[..., 0].astype(np.float32), m[..., 1].astype(np.float32), cv2.INTER_CUBIC); mean = pic[hand].mean(0); low = cv2.GaussianBlur(np.where(hand[..., None], pic, mean), (0, 0), 40); pic = np.clip(pic / np.maximum(low, .05), .6, 1.35) ** .95 * (low / mean) ** .55 * base * rgb(1.0, .96, .93); im = np.where(hand[..., None], pic * np.exp((.08 * small + .07 * mid_)[..., None] * rgb(.1, 1, 1)), im)
    lum = cv2.cvtColor(pic.astype(np.float32), cv2.COLOR_BGR2GRAY); hh = 1.1 * (lum - cv2.GaussianBlur(lum, (0, 0), 4)) - .03 * pits(5, 23); hx = cv2.Sobel(hh.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) / 8 * 2.2; hy = cv2.Sobel(hh.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) / 8 * 2.2; qh = np.dstack([-hx, hy, np.ones_like(hx)]); qh /= np.linalg.norm(qh, axis=2, keepdims=True); q = np.where(hand[..., None], qh, q); rough = np.where(hand, .54 + .04 * small, rough); thin = np.where(hand, .5, thin); shut = np.where(hand, 1, shut)
    x0, y0, x1, y1 = (int(v * n) for v in PLACES['mouth']); im[y0 - 8:y1 + 8, max(x0 - 8, 0):x1 + 8] = rgb(.40, .16, .15); rough[y0 - 8:y1 + 8, max(x0 - 8, 0):x1 + 8] = .3
    all_ = head | hand; im = bleed(np.clip(im, 0, 1), all_, base); q = bleed(q.astype(np.float32), all_, np.array([0, 0, 1], np.float32))
    save('fine_skin.jpg', im, 95); save('fine_skin_nor.png', ((q * .5 + .5) * 255 + .5).astype(np.uint8)[:, :, ::-1]); save('fine_skin_orm.jpg', bleed(np.dstack([.35 + .65 * thin, rough, shut]).astype(np.float32), all_, np.array([.35, .55, 1], np.float32)), 95)

def locks(n=2048):
    """Eight strips side by side, root at the top: six full locks and two thin ones. Each strand is a dot or two wide. r = its shade, g = how high it lies, a = cover."""
    S = 2; M = n * S; rng = np.random.default_rng(8); w = M // 8; shade, high, alpha = (np.zeros((M, w), np.float32) for _ in range(3)); out = []
    y = np.arange(0, M + 1, 32); t = y / M
    for c in range(8):
        for q in (shade, high, alpha): q[:] = 0
        thin = c >= 6; k = 46 if thin else 250; clumps = rng.uniform(.10, .90, 7); drift = rng.normal(0, 1, (7, 3))
        for j in range(k):
            h = j / k; q = rng.integers(0, 7); x0 = np.clip(.5 + (clumps[q] - .5) * .55 + rng.normal(0, .135), .05, .95) if not thin else np.clip(rng.normal(.5, .17), .08, .92); end = np.clip(rng.normal(.92, .10), .45, 1.) if not thin else rng.uniform(.6, 1.)
            x = x0 + (.5 - x0) * (.06 + .50 * t ** 2.4) * (1. if not thin else .7) + .022 * np.sin(t * (4 + drift[q, 0]) + drift[q, 1] * 3) * t + rng.normal(0, .018) * np.sin(np.pi * t * rng.uniform(.8, 2)); start = rng.uniform(0, .16) if thin or h > .2 else rng.uniform(0, .05)
            tone = np.clip(rng.normal(.52, .19) + .16 * (h - .5) + .07 * drift[q, 2], .04, 1); fat = rng.uniform(2.0, 4.2) if not thin else rng.uniform(1.8, 3.0)
            for i in range(len(y) - 1):
                if t[i] > end: break
                if t[i] < start: continue
                z = max(1, round(fat * np.clip((end - t[i]) / .3 + .25, .3, 1))); a, b_ = (int(x[i] * w * 16), int(y[i] * 16)), (int(x[i + 1] * w * 16), int(y[i + 1] * 16))
                cv2.line(shade, a, b_, float(tone), z, cv2.LINE_8, 4); cv2.line(high, a, b_, float(.15 + .85 * h), z, cv2.LINE_8, 4); cv2.line(alpha, a, b_, 1., z, cv2.LINE_8, 4)
        out.append([cv2.resize(q, (n // 8, n), interpolation=cv2.INTER_AREA) for q in (shade, high, alpha)])
    sh, hi, al = (np.hstack([o[i] for o in out]) for i in range(3)); g = np.maximum(al, .02); sh, hi = sh / g, hi / g; bl = lambda q: cv2.GaussianBlur(q * al, (0, 0), 9) / np.maximum(cv2.GaussianBlur(al, (0, 0), 9), .02); k = (al > .15).astype(np.float32); sh, hi = sh * k + bl(sh) * (1 - k), hi * k + bl(hi) * (1 - k)
    save('fine_hair.png', np.dstack([np.zeros_like(al), hi, sh, np.clip(al * 1.2, 0, 1)]))

def eye(n=1024):
    """The eye from the front, iris in the middle: hazel brown with amber round the pupil, fibres in two rings, a soft dark rim. a = 1 over the iris. The pupil isn't here: the shader opens and shuts it."""
    y, x = (np.mgrid[0:n, 0:n].astype(np.float32) + .5) / n * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x); R = .395; q = r / R; rng = np.random.default_rng(12); fib = np.zeros_like(r)
    from paint import noise as wrap
    for k, s, bend in ((44, .42, 3), (90, .34, 5), (170, .26, -4), (300, .20, 2)): ph = rng.uniform(-1, 1, k).astype(np.float32); t = ((a + np.pi) / (2 * np.pi) * k + .35 * np.sin(q * bend + k)) % k; i = np.floor(t).astype(int); f = t - i; f = f * f * (3 - 2 * f); fib += s * (ph[i % k] * (1 - f) + ph[(i + 1) % k] * f)
    crypt = np.clip(wrap(n, 34, 31) * 1.2 - .55, 0, 1) * bell(q - .62, .20); mixv = lambda A, B, k: A * (1 - k[..., None]) + B * k[..., None]
    iris = mixv(np.ones((n, n, 1), np.float32) * rgb(.200, .138, .085), rgb(.215, .165, .105), np.clip((q - .55) / .3 + .25 * fib, 0, 1)); iris = mixv(iris, rgb(.285, .182, .100), np.clip(bell(q - .43, .13) * (.85 + .5 * fib), 0, 1)); iris *= (1 + .34 * fib[..., None]); iris += (bell(q - .50 - .035 * fib, .035) * .28)[..., None] * rgb(.16, .105, .060); iris *= (1 - .42 * crypt)[..., None] * (1 + .15 * wrap(n, 22, 24)[..., None])
    limb = np.clip((q - .78) / .22, 0, 1) ** 1.4; iris *= (1 - .80 * limb)[..., None]; iris *= np.clip((q - .18) / .14, .25, 1)[..., None]
    vein = np.clip(1 - np.abs(wrap(n, 70, 21) + .35 * wrap(n, 20, 22)) / .035, 0, 1) * np.clip((np.abs(x) - .46) / .4, 0, 1) * np.clip(.6 + wrap(n, 90, 26), 0, 1); scl = rgb(.760, .725, .690) * np.ones((n, n, 1), np.float32) * (1 + .03 * wrap(n, 40, 23)[..., None]) - rgb(.03, .26, .24) * (vein * .55)[..., None] - rgb(.02, .12, .14) * np.clip((np.abs(x) - .50) / .45, 0, 1)[..., None] ** 1.3
    k = np.clip((1.06 - q) / .15, 0, 1); k = k * k * (3 - 2 * k); save('fine_eye.png', np.dstack([np.clip(mixv(scl, np.clip(iris, 0, 1), k), 0, 1), np.clip((1 - q) / .2, 0, 1)]))

def knit(n=2048):
    """12 cm of cable knitting, at twice the size of paint.knit: every strand of the ropes is a column of V stitches that turns with it, and each stitch is spun from plies."""
    from paint import orm, noise as wrap
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n; tau = 2 * np.pi
    def stitch(u, v):
        """One column of stockinette, u from -1 to 1 across it, v in stitches: two leaning legs of plied yarn. Height 0..1."""
        lean = np.abs(u); s = v + .62 * lean; s = s - np.floor(s); body = np.sqrt(np.clip(1 - ((lean - .50) / .50) ** 2, 0, 1)) * np.sqrt(np.clip(1 - (2 * s - 1) ** 2 * .96, 0, 1)); ply = .5 + .5 * np.sin((s * 1.5 + lean * 2.2 + v * .0) * tau); return body * (.86 + .14 * ply)
    rows = 36; H = .05 + .13 * np.clip(np.sin(y * rows * tau + np.pi * np.floor(x * 44)) * .5 + .5, 0, 1) * np.abs(np.sin(x * 22 * tau)) ** .4       # the purl ground, set back
    for cx in (.25, .75):
        for k in range(2):
            ph = y * 2 * tau + k * np.pi; wide = .30; c = cx + np.sin(ph) * wide * .25; over = np.cos(ph); half = wide * .285; d = (x - c) / half; dome = np.sqrt(np.clip(1 - d * d, 0, 1)); cols = 3; u = (d * cols / 2 + .5) ; u = (u - np.floor(u)) * 2 - 1; st = stitch(u, y * rows + .15 * d); H = np.maximum(H, np.where(dome > 0, .20 + .46 * dome ** .8 + .24 * over * dome + .22 * st * np.clip(dome * 2, 0, 1), 0))
    for cx in (0, .5, 1.): d = (x - cx) / .042; dome = np.sqrt(np.clip(1 - d * d, 0, 1)); H = np.maximum(H, np.where(dome > 0, .20 + .16 * dome + .26 * stitch(d, y * rows) * np.clip(dome * 2, 0, 1), 0))
    fuzz = wrap(n, 2.5, 5); H += .016 * wrap(n, 5, 1) + .020 * wrap(n, 40, 2) + .010 * fuzz; soft = cv2.GaussianBlur(H, (0, 0), 1.3); save('fine_knit_nor.png', bumps(soft, 30)); ao = np.clip(1 - 1.9 * (cv2.GaussianBlur(H, (0, 0), 24, borderType=cv2.BORDER_REPLICATE) - H), .22, 1) * np.clip(1 - 1.6 * (cv2.GaussianBlur(H, (0, 0), 6) - H), .4, 1); save('fine_knit_orm.jpg', orm(ao, .88 + .05 * fuzz, np.clip(H, 0, 1)), 95)

if __name__ == '__main__':
    todo = sys.argv[1:] or ['locks', 'eye', 'knit', 'paint']
    if len(todo) > 1:
        import subprocess; p = [subprocess.Popen([sys.executable, __file__, t]) for t in todo]; sys.exit(sum(q.wait() for q in p))
    paint(FineBody()) if todo[0] == 'paint' else globals()[todo[0]](); print('painted', todo[0])
