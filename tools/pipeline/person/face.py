"""Her skin, painted by where things are on her face rather than by where they fall on a picture.

The source sheet keeps a whole body, which left her face about 1.5 dots to the millimetre: no room for pores, lashes or
lips. Here the head and hands get a sheet of their own, warped so the front of the face has five. Colour, relief and shine
are then drawn from measurements of the finished head: distance from the edge of each lid, from the lips, along the brow."""
import cv2, numpy as np
import scipy.sparse as sp
import scipy.sparse.csgraph as cg
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
from body import Body, INDEX, SRC
from clothes import unit

N = 2048
# Where each piece of the sheet goes: left, top, right, bottom. The head has the rest, above.
HEAD_BOTTOM = .765
ACROSS = PchipInterpolator([.149, .29, .345, .405, .4835, .562, .622, .677, .818], [.004, .055, .125, .215, .5, .785, .875, .945, .996])
DOWN = PchipInterpolator([.641, .735, .79, .93, .965, .994], [.004, .070, .185, .665, .742, HEAD_BOTTOM - .006])
PLACES = {'neck': (.004, .775, .30, .885), 'mouth': (.004, .895, .16, .996), 'socket_r': (.17, .895, .225, .96), 'socket_l': (.235, .895, .29, .96),
          'hand_r': (.31, .775, .648, .996), 'hand_l': (.656, .775, .996, .996), 'wrist_r': (.17, .966, .225, .996), 'wrist_l': (.235, .966, .29, .996)}

def sheet(b):
    """Texture places for the whole base mesh, y down, on our own layout. Only the head and hands mean anything."""
    F, FT = b.group('body'); n = len(b.T); e = np.vstack([FT[:, [i, (i + 1) % 4]] for i in range(4)])
    label = cg.connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1]
    at = np.zeros((n, 3)); at[FT.ravel()] = b.V[F.ravel()]; out = np.zeros((n, 2))
    def put(m, name):
        lo, hi = b.T[m].min(0), b.T[m].max(0); x0, y0, x1, y1 = PLACES[name]; q = (b.T[m] - lo) / (hi - lo); out[m] = np.c_[x0 + q[:, 0] * (x1 - x0), y0 + (1 - q[:, 1]) * (y1 - y0)]
    for i in np.unique(label[np.unique(FT)]):
        m = np.where(label == i)[0]; q = b.T[m]; lo, hi = q.min(0), q.max(0); c = at[m].mean(0); side = 'l' if c[0] > 0 else 'r'
        if lo[0] > .6 and hi[0] > .95 and lo[1] > .1: out[m] = np.c_[ACROSS(q[:, 1]), DOWN(q[:, 0])]; continue
        if len(m) > 1500 and abs(c[0]) > .36: put(m, 'hand_' + side)
        elif lo[0] > .74 and hi[1] < .15: put(m, 'mouth')
        elif hi[0] < .16 and c[1] > 1.45: put(m, 'socket_' + side)
        elif c[1] > .5:
            # The rest of the body is one piece, of which only the neck and the ends of the arms show
            k = at[m]; put(m[(k[:, 1] > 1.335) & (np.abs(k[:, 0]) < .19)], 'neck'); put(m[k[:, 0] > .33], 'wrist_l'); put(m[k[:, 0] < -.33], 'wrist_r')
    return out

def raster(px, A, n=N, grow=.04):
    """Spreads values at the corners of triangles over the dots inside. px (t, 3, 2) in dots, A (t, 3, k)."""
    out = np.zeros((n, n, A.shape[2]), np.float32); hit = np.zeros((n, n), bool)
    e1, e2 = px[:, 1] - px[:, 0], px[:, 2] - px[:, 0]; det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]; lo = np.maximum(np.floor(px.min(1) - 1).astype(int), 0); hi = np.minimum(np.ceil(px.max(1) + 1).astype(int), n)
    size = (hi - lo).max(1)
    for s in np.unique(np.ceil(size / 6).astype(int) * 6):       # triangles of like size together
        k = np.where((np.ceil(size / 6).astype(int) * 6 == s) & (np.abs(det) > 1e-9))[0]
        for part in np.array_split(k, max(1, len(k) * s * s // 3000000 + 1)):
            if not len(part): continue
            g = np.arange(s); X = lo[part, 0][:, None, None] + g[None, None, :]; Y = lo[part, 1][:, None, None] + g[None, :, None]; dx, dy = X + .5 - px[part, 0, 0][:, None, None], Y + .5 - px[part, 0, 1][:, None, None]; d = det[part][:, None, None]
            u = (dx * e2[part, 1][:, None, None] - dy * e2[part, 0][:, None, None]) / d; v = (dy * e1[part, 0][:, None, None] - dx * e1[part, 1][:, None, None]) / d; ok = (u > -grow) & (v > -grow) & (u + v < 1 + grow) & (X < n) & (Y < n)
            t, _, _ = np.nonzero(ok); uu, vv = u[ok][:, None], v[ok][:, None]; a = A[part[t]]; yy, xx = np.broadcast_to(Y, ok.shape)[ok], np.broadcast_to(X, ok.shape)[ok]; out[yy, xx] = a[:, 0] * (1 - uu - vv) + a[:, 1] * uu + a[:, 2] * vv; hit[yy, xx] = True
    return out, hit

def lid_roots(b, side, row):
    """The dozen points of the lash guides that touch the lid, from the inner corner outward. row 2 is the upper lid, 1 the lower."""
    i = np.unique(b.group(f'helper-{side}-eyelashes-{row}')[0]); V = b.V[i]; x = np.abs(V[:, 0]); d = np.linalg.norm(V - b.J[INDEX[f'eye_{side}']], axis=1); near = np.abs(x[:, None] - x[None]) < .0011
    i, x = i[d <= np.where(near, d[None], 9.).min(1) + 1e-9], x[d <= np.where(near, d[None], 9.).min(1) + 1e-9]; return i[np.argsort(x)]
def along(roots, A, t):
    """Values held at the lash roots, read smoothly at t from 0 at the inner corner to 1 at the outer."""
    return PchipInterpolator(np.linspace(0, 1, len(roots)), A[roots], axis=0)(np.clip(t, 0, 1))
def lids(b, side):
    """The edges of the upper and lower lid."""
    return [along(lid_roots(b, side, row), b.V, np.linspace(0, 1, 90)) for row in (2, 1)]

def noise(cell, seed, n=N):
    """Smooth noise, about -1 to 1. cell is in dots."""
    rng = np.random.default_rng(seed); k = max(4, round(n / cell)) + 6; g = rng.normal(0, 1, (k, k)).astype(np.float32); s = n / (k - 6); r = cv2.resize(g, None, fx=s, fy=s, interpolation=cv2.INTER_CUBIC); a = round(3 * s); return r[a:a + n, a:a + n]
def pits(spacing, seed, n=N):
    """Pores: a scatter of small pits, 1 at the middle of each, never quite in rows."""
    rng = np.random.default_rng(seed); k = int(n / spacing); g = (np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1).reshape(-1, 2) + rng.uniform(.05, .95, (k * k, 2))) * spacing; deep = rng.uniform(.35, 1, k * k); out = np.zeros((n, n), np.float32); wide = rng.uniform(.75, 1.35, k * k)
    r = 3; o = np.arange(-r, r + 1); ox, oy = np.meshgrid(o, o); c = np.floor(g).astype(int)
    for dx, dy in zip(ox.ravel(), oy.ravel()):
        x, y = c[:, 0] + dx, c[:, 1] + dy; ok = (x >= 0) & (y >= 0) & (x < n) & (y < n); d2 = (x + .5 - g[:, 0]) ** 2 + (y + .5 - g[:, 1]) ** 2; np.maximum.at(out, (y[ok], x[ok]), (deep * np.exp(-d2 / wide ** 2))[ok].astype(np.float32))
    return out
def rgb(r, g, b): return np.array([b, g, r], np.float32)
def bell(x, w): return np.exp(-(x / w) ** 2)

def brow(ex, ey, t):
    """The middle of the brow at t (0 by the nose, 1 at the tail), and how wide it is there."""
    x = ex - .0150 + t * .0425; y = ey + .0178 + .0062 * np.sin(np.minimum(t / .66, 1) * np.pi / 2) - .0085 * np.maximum(t - .62, 0) / .38
    return x, y, .0034 * np.minimum(1, .62 + t * 2.2) * (1 - .80 * np.maximum(t - .40, 0) / .60)

def paint(b, save):
    from build import piece
    from hair import hairline
    n = N; S = sheet(b); F, FT = b.group('body'); c = b.V[F].mean(1); on = (c[:, 1] > 1.355) & (np.abs(c[:, 0]) < .14); far = np.abs(c[:, 0]) > .36
    for a in 'lr': far |= np.linalg.norm(c - b.J[INDEX[f'hand_{a}']], axis=1) < .09
    p = piece(b, 'head', F[on], FT[on], uv=S, refine=1); hollow = cavity(p); px = p.UV[p.F] * n
    A, head = raster(px, np.dstack([p.V[p.F], p.N[p.F], hollow[p.F][..., None]])); pos, nor, hol = A[..., :3], A[..., 3:6], A[..., 6]
    X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]; front = np.clip((nor[..., 2] + .25) / .5, 0, 1) * head; mm = np.full((n, n), .2, np.float32); du = np.linalg.norm(np.roll(pos, -1, 1) - pos, axis=2) * 1000; mm = np.where(head & np.roll(head, -1, 1) & (du < 2), np.clip(du, .08, 1.2), mm); mm = cv2.GaussianBlur(mm.astype(np.float32), (0, 0), 6)
    ex, ey = b.J[INDEX['eye_l']][:2]; V = b.V[np.unique(F)]; mid = V[np.abs(V[:, 0]) < .012]; k = mid[(mid[:, 1] < ey - .01) & (mid[:, 1] > ey - .06)]; nx, ny, nz = k[np.argmax(k[:, 2])]; aX = np.abs(X)
    G = lambda cx, cy, sx, sy: np.exp(-(((aX - cx) / sx) ** 2 + ((Y - cy) / sy) ** 2)) * front
    # How far each dot is from the edge of the lids and from the inner corner of the eye
    P = pos[head]; up, lo, corner, above = (np.full((n, n), 1., np.float32) for _ in range(4))
    for a in 'lr':
        U, L = lids(b, a); near = np.abs(X - U[:, 0].mean()) < .03
        for M, q in ((up, U), (lo, L)): d = cKDTree(q).query(pos[head & near], distance_upper_bound=.03)[0]; t = np.full((n, n), 1., np.float32); t[head & near] = np.minimum(d, 1.); np.minimum(M, t, out=M)
        inner = (U[0] + L[0]) / 2 - [np.sign(U[0, 0]) * .0012, 0, 0]; corner = np.minimum(corner, np.where(head, np.linalg.norm(pos - inner, axis=2), 1.))
        o = np.argsort(np.abs(U[:, 0])); h = Y - np.interp(aX, np.abs(U[o, 0]), U[o, 1]); above = np.where(near & head, h, above)
    lid = np.minimum(up, lo); lips = lip_mask(b, F, FT, S, n); sc = np.where(head, np.clip(hairline(unit(pos - np.array([0, 1.60, .035])).reshape(-1, 3)).reshape(n, n) / .10, -1, 1), 0).astype(np.float32); scalp = cv2.GaussianBlur(np.clip(sc, 0, 1), (0, 0), 5)
    # --- Colour. Two things colour skin: blood, which is red and gathers where it is thin, and brown pigment, which is patchy.
    base = rgb(.795, .622, .530); im = np.ones((n, n, 3), np.float32) * base; big, mid_, small, tiny = noise(230, 1), noise(75, 2), noise(17, 3), noise(5, 4)
    blood = -.10 + .07 * big + .08 * mid_ + .08 * small + .05 * tiny + .50 * G(ex + .013, ny + .004, .022, .017) + .50 * G(0, ny - .001, .012, .011) + .55 * G(.013, ny - .006, .006, .008) + .22 * G(0, b.tips['jaw'][1] + .008, .014, .010) + .30 * bell(aX - .076, .010) * (np.abs(Y - ey + .015) < .05) * head + .45 * bell(lid, .0030) + .06 * bell(above - .006, .005) * (up < .02) - .20 * G(.026, ny - .030, .012, .016) - .12 * G(0, ey + .045, .03, .018)
    brown = .10 * noise(150, 5) + .12 * noise(40, 6) + .10 * noise(11, 7) + .10 * G(0, ey + .05, .05, .025) + .05 * bell(above - .004, .0045) * (up < .015) + .16 * np.clip(hol, 0, 1)
    blue = .34 * G(ex - .004, ey - .0135, .014, .0050) + .12 * G(.060, ey + .010, .010, .020) + .12 * G(.030, b.tips['jaw'][1] + .004, .025, .016)
    dots = pits(5.2, 11) * (.3 + .7 * cheeks_(G, ex, ey, nx, ny, b)); blood = blood + .10 * dots; brown = brown + .16 * dots; im = im * np.exp(blood[..., None] * rgb(.012, -.150, -.140) + brown[..., None] * rgb(-.085, -.135, -.20) + blue[..., None] * rgb(-.13, -.085, -.02))
    # Freckles and a few moles, each a little ragged; more on one side than the other
    rng = np.random.default_rng(31); ys, xs = np.where(head & (nor[..., 2] > .1)); w = (G(0, ny + .016, .046, .017) * (1 + .25 * np.sign(X)) + .10 * front)[ys, xs]; fr = np.zeros((n * 2, n * 2), np.float32)
    for q in rng.choice(len(ys), 420, p=w / w.sum()): cv2.ellipse(fr, (int(xs[q] * 2), int(ys[q] * 2)), (int(rng.integers(2, 6)), int(rng.integers(2, 5))), float(rng.uniform(0, 180)), 0, 360, float(rng.beta(1.8, 2.6)), -1, cv2.LINE_AA)
    fr = cv2.GaussianBlur(cv2.resize(fr, (n, n), interpolation=cv2.INTER_AREA), (0, 0), .8) * np.clip(1 + .5 * small, .3, 1.6)
    for x, y, r in ((.0405, ny - .0125, .80), (-.0300, ey - .0310, .55), (-.0180, b.tips['jaw'][1] + .012, .5)): fr = np.maximum(fr, 2.1 * np.clip(1.25 - np.hypot(X - x, Y - y) * 1000 / r, 0, 1) * front)
    im *= np.exp(-fr[..., None] * rgb(.20, .37, .50) * (1 - lips[..., None]))
    # Lips: the red shows through thin skin; darker toward the line between them and in the creases
    seam = np.clip(hol, 0, 1.5) * lips; along = np.sin(X * 1000 * 3.1 + 1.7 * noise(40, 8) + 5 * X * 100) * .5 + noise(6, 9) * .25
    im = im * (1 - lips[..., None]) + lips[..., None] * rgb(.725, .480, .440) * np.exp((.06 * mid_ + .05 * small + .045 * along - .30 * seam)[..., None] * rgb(.9, 1.2, 1.1))
    # The corner of the eye and the wet rim of the lids
    pink = np.clip(1.35 * bell(corner, .0026) + .75 * bell(lid, .00085), 0, 1) * head; im = im * (1 - pink[..., None] * .75) + rgb(.76, .47, .43) * pink[..., None] * .75
    im *= (1 - .30 * np.clip(bell(up, .0011) - .3 * pink, 0, 1))[..., None]
    # Brows: most hairs are modelled, standing on a few drawn ones and their own soft shade
    hair_ = np.zeros((n * 2, n * 2), np.float32); sel = head & (Y > ey + .005) & (Y < ey + .045) & (nor[..., 2] > 0) & (aX < .07); qy, qx = np.where(sel); tr = cKDTree(np.c_[X[sel], Y[sel]]); at = lambda x, y: (lambda d, i: (int(qx[i] * 32 + 16), int(qy[i] * 32 + 16)) if d < .002 else None)(*tr.query([x, y])); shade = np.zeros((n, n), np.float32)
    for sg in (-1, 1):
        t = np.clip((aX - ex + .0150) / .0425, 0, 1); _, by, bw = brow(ex, ey, t); inside = bell(np.maximum(np.abs(aX - ex - .00625) - .0195, 0), .0028); shade = np.maximum(shade, bell(Y - by, bw * .85) * inside * front)
        for _ in range(230):
            t = rng.uniform(0, 1) ** .9; x, y, h = brow(ex, ey, t); y += rng.uniform(-1, 1) * h; ang = np.radians(74 - 66 * min(t * 1.7, 1) + rng.normal(0, 10)); ln = rng.uniform(.0035, .0060) * (1 - .3 * t); p0, p1 = at(sg * x, y), at(sg * (x + np.cos(ang) * ln), y + np.sin(ang) * ln * .6)
            if p0 and p1: cv2.line(hair_, p0, p1, float(rng.uniform(.3, .75)), 1, cv2.LINE_AA, 4)
    hair_ = cv2.resize(hair_, (n, n), interpolation=cv2.INTER_AREA); k = np.clip(hair_ * .9 + shade * .34 * (1 + .25 * tiny), 0, .85)[..., None]; im = im * (1 - k) + rgb(.215, .140, .100) * k
    # Down at the edge of the hair, then the scalp under it
    down = np.clip(1 + sc * 3.2, 0, 1) * (1 - scalp) * front; k = (down * np.clip(.16 + .16 * noise(4, 10), 0, .5))[..., None]; im = im * (1 - k) + rgb(.30, .20, .145) * k; k = (scalp * (.72 + .12 * tiny))[..., None]; im = im * (1 - np.clip(k, 0, .9)) + rgb(.115, .075, .055) * np.clip(k, 0, .9)
    # --- Relief, in millimetres
    cheeks = cheeks_(G, ex, ey, nx, ny, b); quiet = (1 - np.clip(bell(lid, .006), 0, .8)) * (1 - lips) * (1 - scalp)
    H = -(.034 + .060 * cheeks) * quiet * pits(5.2, 11) - .016 * quiet * pits(3.4, 12) + .012 * noise(9, 13) + .020 * noise(26, 14) * quiet
    a1, a2 = noise(30, 15), noise(30, 16); H += .010 * quiet * noise(4, 24) - .012 * quiet * np.clip(1 - np.abs(noise(7, 25) + .3 * a1) / .16, 0, 1) - .012 * quiet * np.clip(1 - np.abs(noise(8, 26) + .3 * a2) / .16, 0, 1)
    for dy, a in ((.036, .5), (.043, .7), (.051, .45)): H -= .075 * a * bell(Y - ey - dy - .0012 * noise(160, 17) - .06 * X * X / .05, .00055) * bell(X, .030) * np.clip(.6 + noise(120, 18), 0, 1) * front          # faint lines on the brow
    for d, a in ((.0052, .55), (.0080, .8), (.0112, .5)): H -= .065 * a * bell(lo - d - .0004 * noise(50, 19), .00038) * (Y < ey) * front * np.clip(.7 + .5 * noise(60, 20), 0, 1)                                                 # under the eyes
    H += lips * (-.085 * np.clip(-along, 0, 1) - .03 * pits(6, 21)) + hair_ * .05 + .05 * scalp * noise(3, 22) - .10 * bell(np.minimum(np.abs(lips - .5) * 2, 1), .5) * (np.abs(lips - .5) < .45) * -.35
    hx = cv2.Sobel(H.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) / 8 / mm; hy = cv2.Sobel(H.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) / 8 / mm; q = np.dstack([-hx, hy, np.ones_like(hx)]); q /= np.linalg.norm(q, axis=2, keepdims=True)
    # --- Shine: oilier down the middle, wet at the rims of the eyes, and never even
    oily = np.clip(G(0, ny + .012, .012, .030) + .8 * G(0, ey + .045, .030, .018) + .4 * G(0, b.tips['jaw'][1] + .01, .015, .01), 0, 1); rough = .61 - .12 * oily + .035 * small + .03 * mid_ + .10 * pits(5.2, 11) * quiet - .16 * lips + .05 * lips * along + .06 * hair_ + .14 * scalp; rough = rough * (1 - pink) + .20 * pink
    thin = np.clip(np.clip((aX - .0765) / .006, 0, 1) * bell(Y - ey + .015, .034) * head + G(0, ny - .004, .017, .010) + .5 * lips + .6 * bell(lid, .003), 0, 1); shut = np.exp(-1.15 * np.clip(hol, 0, 2)) * (1 - .25 * bell(up, .0014))
    # --- Hands, neck and the inside of the mouth start from the source skin, evened and brought to her tone
    src = cv2.imread(SRC + '/skins01/skins/onlytheghosts_young_eurasian_female/young_eurasian_female_diffuse.png').astype(np.float32) / 255; f, ft = F[far], FT[far]; tri = lambda M: np.vstack([M[:, [0, 1, 2]], M[:, [0, 2, 3]]]); W = np.c_[b.T[:, 0], 1 - b.T[:, 1]]; g, hand = raster(S[tri(ft)] * n, np.dstack([W[tri(ft)], b.V[tri(f)]])); m = g[..., :2] * src.shape[0]
    pic = cv2.remap(src, m[..., 0].astype(np.float32), m[..., 1].astype(np.float32), cv2.INTER_CUBIC); mean = pic[hand].mean(0); low = cv2.GaussianBlur(np.where(hand[..., None], pic, mean), (0, 0), 40); pic = np.clip(pic / np.maximum(low, .05), .6, 1.35) ** .85 * (low / mean) ** .4 * base * rgb(1.0, .97, .95); im = np.where(hand[..., None], pic * np.exp((.05 * small + .05 * mid_)[..., None] * rgb(.1, 1, 1)), im)
    lum = cv2.cvtColor(pic.astype(np.float32), cv2.COLOR_BGR2GRAY); hh = .9 * (lum - cv2.GaussianBlur(lum, (0, 0), 4)) - .03 * pits(5, 23); hx = cv2.Sobel(hh.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) / 8 * 2.2; hy = cv2.Sobel(hh.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) / 8 * 2.2; qh = np.dstack([-hx, hy, np.ones_like(hx)]); qh /= np.linalg.norm(qh, axis=2, keepdims=True); q = np.where(hand[..., None], qh, q); rough = np.where(hand, .54 + .04 * small, rough); thin = np.where(hand, .5, thin); shut = np.where(hand, 1, shut)
    x0, y0, x1, y1 = (int(v * n) for v in PLACES['mouth']); im[y0 - 8:y1 + 8, max(x0 - 8, 0):x1 + 8] = rgb(.46, .20, .19); rough[y0 - 8:y1 + 8, max(x0 - 8, 0):x1 + 8] = .3
    all_ = head | hand; im = bleed(np.clip(im, 0, 1), all_, base); q = bleed(q.astype(np.float32), all_, np.array([0, 0, 1], np.float32))
    save('skin.jpg', im, 94); save('skin_nor.png', ((q * .5 + .5) * 255 + .5).astype(np.uint8)[:, :, ::-1]); save('skin_orm.jpg', bleed(np.dstack([.35 + .65 * thin, rough, shut]).astype(np.float32), all_, np.array([.35, .55, 1], np.float32)))

def cheeks_(G, ex, ey, nx, ny, b):
    """Where pores show: beside and on the nose, less on the forehead and chin."""
    return np.clip(G(ex - .006, ny + .004, .022, .022) + G(0, ny, .018, .022) + .7 * G(0, ey + .045, .045, .022) + .5 * G(0, b.tips['jaw'][1] + .01, .02, .014), 0, 1)

def bleed(im, hit, fill):
    """Carries the edge colours a little way out, so seams do not show as lines."""
    im = np.where(hit[..., None], im, 0).astype(np.float32); w = hit.astype(np.float32); out = im.copy(); got = hit.copy()
    for _ in range(4):
        a = cv2.blur(np.where(got[..., None], out, 0), (7, 7)); k = cv2.blur(got.astype(np.float32), (7, 7)); new = ~got & (k > 1e-4); out[new] = a[new] / k[new][:, None]; got |= new
    out[~got] = fill; return out

def cavity(p):
    """How hollow the head is at each point: 1 deep in a fold, below 0 on a ridge."""
    F = p.F; key = np.round(p.V * 1e6).astype(np.int64); _, i = np.unique(key, axis=0, return_inverse=True); i = i.ravel(); m = i.max() + 1; e = np.vstack([i[F[:, [0, 1]]], i[F[:, [1, 2]]], i[F[:, [2, 0]]]]); A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (m, m)).tocsr(); A = ((A + A.T) > 0).astype(float); D = sp.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)); V = np.zeros((m, 3)); V[i] = p.V; NN = np.zeros((m, 3)); np.add.at(NN, i, p.N); NN = unit(NN); L = np.zeros(m); Q = V
    for _ in range(6): Q = D @ (A @ Q)
    L = ((Q - V) * NN).sum(1) * 1000
    for _ in range(1): L = .5 * L + .5 * (D @ (A @ L))
    return np.clip(L / 1.1, -1, 2)[i]

def lip_mask(b, F, FT, S, n):
    """Where the lips are, 0 to 1, found from the red of the source skin and redrawn sharp at this size."""
    src = cv2.imread(SRC + '/skins01/skins/onlytheghosts_young_eurasian_female/young_eurasian_female_diffuse.png').astype(np.float32) / 255; src = cv2.GaussianBlur(src, (0, 0), 1.2); y = float(b.J[INDEX['jaw']][1] - .038); c = b.V[F].mean(1); k = (np.abs(c[:, 0]) < .045) & (np.abs(c[:, 1] - y) < .035) & (c[:, 2] > .09)
    t = np.vstack([FT[k][:, [0, 1, 2]], FT[k][:, [0, 2, 3]]]); W = np.c_[b.T[:, 0], 1 - b.T[:, 1]]; g, hit = raster(S[t] * n, W[t]); m = (g * src.shape[0]).astype(np.float32); red = src[..., 2] - src[..., 1] * 1.32; r = cv2.remap(np.clip(red / .10, 0, 1), m[..., 0], m[..., 1], cv2.INTER_CUBIC) * hit; r = cv2.morphologyEx(r, cv2.MORPH_CLOSE, np.ones((61, 9), np.uint8)); r = cv2.GaussianBlur(r, (0, 0), 11); return np.clip((r - .42) / .20, 0, 1).astype(np.float32)
