"""Builds every texture under textures/ from the downloaded CC0 sources plus
procedural patterns. Sources are expected in /opt/assets (see fetch_assets.py)."""
import os, sys, shutil, math
import numpy as np, cv2
from scipy import ndimage as ndi
from fetch_assets import TEXTURES
SRC, OUT = '/opt/assets', '../../textures'
rng = np.random.default_rng(3)
def rd(p, f=1): a = cv2.imread(p, f); assert a is not None, p; return a.astype(np.float32) / 255
def wr(p, a, q=90):
    p = f'{OUT}/{p}'; os.makedirs(os.path.dirname(p), exist_ok=True)
    cv2.imwrite(p, (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, q] if p.endswith('jpg') else [cv2.IMWRITE_PNG_COMPRESSION, 9])
def normal_from(h, s):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s
    n = np.dstack([np.ones_like(h), gy, -gx]); n /= np.linalg.norm(n, axis=2, keepdims=True); return n * .5 + .5   # BGR
def fbm(n, octaves=5, seed=0, base=4):
    r = np.random.default_rng(seed); o = np.zeros((n, n), np.float32)
    for k in range(octaves):
        m = base * 2 ** k; g = r.normal(size=(m, m)).astype(np.float32); g = np.pad(g, 2, 'wrap'); z = cv2.resize(g, None, fx=n / m, fy=n / m, interpolation=cv2.INTER_CUBIC); c = int(2 * n / m); o += z[c:c + n, c:c + n] * .5 ** k
    return o

def pbr():
    for i in TEXTURES:
        for m in ('diff', 'nor', 'arm'):
            if os.path.exists(f'{SRC}/tex/{i}/{m}.jpg'):
                a = rd(f'{SRC}/tex/{i}/{m}.jpg'); 
                if i in ('rough_linen', 'caban', 'curly_teddy_natural', 'white_plaster_02', 'beige_wall_001', 'long_white_tiles', 'brown_leather'): a = cv2.resize(a, (512, 512), interpolation=cv2.INTER_AREA)
                if m == 'diff' and i in ('rough_linen', 'caban'): g = a.mean(2); a = np.dstack([g / g.mean() * .72] * 3)   # neutral, so materials can tint it
                wr(f'pbr/{i}_{m}.jpg', a, 88)

class Atlas:
    """Canvas with premultiplied compositing of alpha sprites, tracking a normal map."""
    def __init__(s, w, h): s.c = np.zeros((h, w, 3), np.float32); s.a = np.zeros((h, w), np.float32); s.n = np.zeros((h, w, 3), np.float32); s.n[:] = (1, .5, .5)
    def paste(s, spr, x, y, ang, scale, shade=1.0, flip=False, tint=(1, 1, 1)):
        c, a, n, (px, py) = spr; h, w = a.shape; ca, sa = math.cos(ang) * scale, math.sin(ang) * scale; f = -1 if flip else 1
        M = np.array([[ca * f, sa, x - (ca * f * px + sa * py)], [-sa * f, ca, y - (-sa * f * px + ca * py)]], np.float32); sz = (s.a.shape[1], s.a.shape[0])
        A = cv2.warpAffine(a, M, sz, flags=cv2.INTER_AREA if scale < .7 else cv2.INTER_LINEAR); C = cv2.warpAffine(c * a[..., None], M, sz, flags=cv2.INTER_LINEAR); N = cv2.warpAffine(n, M, sz, flags=cv2.INTER_LINEAR, borderValue=(1, .5, .5))
        nx, ny = N[..., 2] * 2 - 1, N[..., 1] * 2 - 1; N = np.dstack([N[..., 0], (ny * math.cos(ang) + nx * f * math.sin(ang)) * .5 + .5, (nx * f * math.cos(ang) - ny * math.sin(ang)) * .5 + .5])
        A3 = A[..., None]; s.c = s.c * (1 - A3) + C * shade * np.array(tint, np.float32)[::-1]; s.n = s.n * (1 - A3) + N * A3; s.a = s.a * (1 - A) + A
    def save(s, name, extra=None):
        # bleed colour outwards so mipmaps do not pick up black
        a = s.a; c = s.c / np.maximum(a, 1e-3)[..., None]; idx = ndi.distance_transform_edt(a < .35, return_distances=False, return_indices=True); c = np.where((a < .35)[..., None], c[idx[0], idx[1]], c)
        wr(f'foliage/{name}_diff.png', np.dstack([c, a])); wr(f'foliage/{name}_nor.jpg', s.n, 88)
def sprite(d, alpha, nor, box, pivot):
    """box and pivot in 0..1 texture units."""
    c, a, n = rd(d), rd(alpha, 0), rd(nor); H, W = a.shape; x0, y0, x1, y1 = (np.array(box) * [W, H, W, H]).astype(int)
    c, n = cv2.resize(c, (W, H)), cv2.resize(n, (W, H)); return c[y0:y1, x0:x1], a[y0:y1, x0:x1], n[y0:y1, x0:x1], (pivot[0] * W - x0, pivot[1] * H - y0)

def fir():
    d = f'{SRC}/mod/fir_sapling_medium'; g = lambda b, p: sprite(f'{d}/textures/fir_sapling_medium_twigs_diff_1k.jpg', f'{d}/alpha/twigs_alpha.png', f'{d}/textures/fir_sapling_medium_twigs_nor_gl_1k.jpg', b, p)
    big, mid, tee, small = g((.30, .40, .65, .79), (.485, .775)), g((.63, .45, .96, .84), (.79, .83)), g((.65, .03, .95, .38), (.81, .365)), g((.48, .25, .65, .41), (.55, .40))
    A = Atlas(1024, 1024)
    # Left half: a long drooping bough. Right half: a shorter, denser one. Bases at the bottom.
    for cx, L, W, k in ((256, 960, .88, 19), (768, 830, .92, 18)):
        for i in range(k):
            t = i / (k - 1); y = 1010 - t * L * .80; s_ = (1.15 - .62 * t) * W * .85
            for sg in (-1, 1): A.paste([big, mid, tee][rng.integers(3)], cx + sg * 4, y, -sg * (1.12 - .55 * t + rng.normal(0, .07)), s_ * rng.uniform(.8, 1.05), .55 + .45 * t + rng.uniform(-.08, .08), rng.random() < .5)
            if i % 2: A.paste([big, mid][i % 4 // 2], cx, y, rng.normal(0, .12), s_ * .75, .7 + .4 * t, rng.random() < .5)
        A.paste(big, cx, 1010 - L * .74, 0, .8, 1.05)
    A.a[:, 510:514] = 0; A.save('fir')

def leaves():
    """Broadleaf spray (left) and rose/ivy leaflets (right)."""
    d = f'{SRC}/mod/island_tree_02'; g = lambda b, p: sprite(f'{d}/textures/island_tree_02_leaves_diff_1k.jpg', f'{d}/alpha/leaves_alpha.png', f'{d}/textures/island_tree_02_leaves_nor_gl_1k.jpg', b, p)
    L = [g((.01, .01, .16, .41), (.09, .40)), g((.16, .01, .35, .41), (.27, .39)), g((.51, .04, .66, .38), (.59, .36)), g((.0, .62, .19, .98), (.09, .94)), g((.21, .57, .37, 1.), (.31, .98)), g((.41, .6, .57, .98), (.49, .97))]
    L = [l if l[1].max() > .5 else L[0] for l in L]
    A = Atlas(2048, 1024)
    def twig(p, q, w): cv2.line(A.c, p, q, (.05, .09, .14), w, cv2.LINE_AA); cv2.line(A.a, p, q, 1., w, cv2.LINE_AA)
    def spray(cx, base, h, n, s0, tints, ang0=.95, w=6):
        twig((cx, base), (cx, int(base - h * .86)), w)
        for i in range(n):
            t = i / n; y = base - h * (.06 + .80 * t); sg = -1 if i % 2 else 1; a = -sg * (ang0 - .5 * t + rng.normal(0, .15)); l = h * .125 * (1 - t * .6)
            for _ in range(2): A.paste(L[rng.integers(len(L))], cx + rng.normal(0, 8), y, -sg * rng.uniform(.5, 1.5), s0 * rng.uniform(.6, .9), rng.uniform(.45, .8), rng.random() < .5, tints[rng.integers(len(tints))])
            q = (int(cx + sg * l * abs(math.sin(a))), int(y - l * abs(math.cos(a)))); twig((cx, int(y)), q, max(2, w // 2))
            for j in range(3): A.paste(L[rng.integers(len(L))], q[0], q[1], a + (j - 1) * .8 + rng.normal(0, .15), s0 * rng.uniform(.75, 1.1) * (1 - .3 * t), rng.uniform(.65, 1.1), rng.random() < .5, tints[rng.integers(len(tints))])
        A.paste(L[1], cx, base - h * .84, 0, s0 * .9)
    warm = [(1, 1, 1), (1.15, .95, .6), (.9, 1, .8), (1.3, .9, .5), (.8, .95, .7)]
    spray(256, 1016, 985, 24, .36, warm); spray(768, 1016, 960, 22, .38, warm, 1.1)
    green = [(.42, .72, .62), (.5, .8, .6), (.36, .62, .5), (.55, .78, .5)]
    spray(1280, 1016, 960, 27, .32, green, 1.1, 5); spray(1792, 1016, 940, 28, .30, green, 1.2, 5)
    A.a[:, 510:514] = A.a[:, 1022:1026] = A.a[:, 1534:1538] = 0; A.save('leaves')

def lavender():
    """Painted lavender spikes, tall grass blades and small wildflowers in a 4-cell strip."""
    A = np.zeros((512, 2048, 4), np.float32)
    def kept(x, c): return c + 215 * math.tanh((x - c) / 215)      # inside its own cell
    def stroke(x0, y0, x1, y1, bend, w0, w1, c0, c1):
        N = 60; mid = x0 // 512 * 512 + 256
        for i in range(N):
            t = i / N; x = kept(x0 + (x1 - x0) * t + bend * math.sin(t * math.pi / 2) * t, mid); y = y0 + (y1 - y0) * t; w = w0 + (w1 - w0) * t; col = tuple(float(v) for v in np.array(c0) * (1 - t) + np.array(c1) * t) + (1.,); cv2.circle(A, (int(x * 8), int(y * 8)), int(max(w, .6) * 8), col, -1, cv2.LINE_AA, 3)
    for cell in (0, 1):
        for _ in range(34): x = cell * 512 + 256 + rng.normal(0, 26); stroke(x, 511, x + rng.normal(0, 60), rng.uniform(230, 400), rng.normal(0, 40), 2.2, .8, (.10, .20, .13), (.25, .42, .30))
        for _ in range(17):
            x0 = cell * 512 + 256 + rng.normal(0, 22); x1 = cell * 512 + 256 + rng.normal(0, 95); y1 = rng.uniform(30, 170); stroke(x0, 511, x1, y1, 0, 2.6, 2.1, (.12, .24, .16), (.22, .34, .25)); L = rng.uniform(80, 130)
            for j in range(46):
                t = j / 46; yy = y1 + L * t; xx = kept(x1 + (x0 - x1) * (yy - y1) / (511 - y1), cell * 512 + 256); w = 8.5 * (.35 + math.sin(t * math.pi) * .8); q = rng.uniform(.75, 1.25); c = np.array([.62, .30, .42]) * q if rng.random() < .75 else np.array([.75, .48, .58]) * q; cv2.ellipse(A, ((xx + rng.uniform(-w, w), yy), (5.5, 8.5), rng.uniform(0, 180)), tuple(float(v) for v in c) + (1.,), -1, cv2.LINE_AA)
    for _ in range(46): x = 1024 + 256 + rng.normal(0, 24); stroke(x, 511, x + rng.normal(0, 105), rng.uniform(20, 260), rng.normal(0, 60), 3.6, 1.0, (.07, .19, .12), (.20, .48, .38))
    for _ in range(30): x = 1536 + 256 + rng.normal(0, 30); stroke(x, 511, x + rng.normal(0, 80), rng.uniform(190, 400), rng.normal(0, 40), 2.6, .8, (.08, .20, .12), (.18, .42, .28))
    for _ in range(15):
        x0 = 1792 + rng.normal(0, 24); x1 = 1792 + rng.normal(0, 90); y1 = rng.uniform(50, 260); stroke(x0, 511, x1, y1, 0, 2.6, 2.0, (.1, .25, .15), (.18, .4, .26)); c = [(.95, .95, 1.), (.95, .75, .95), (.80, .55, .85), (.55, .85, 1.)][rng.integers(4)]
        x1 = kept(x1, 1792)
        for p in range(7): t = p / 7 * 2 * math.pi; cv2.ellipse(A, ((x1 + 9 * math.cos(t), y1 + 7 * math.sin(t)), (9, 14), math.degrees(t) + 90), tuple(float(v * rng.uniform(.8, 1)) for v in c) + (1.,), -1, cv2.LINE_AA)
        cv2.circle(A, (int(x1), int(y1)), 4, (.15, .6, .85, 1.), -1, cv2.LINE_AA)
    for x in (0, 512, 1024, 1536): A[:, max(x - 2, 0):x + 2, 3] = 0
    a = A[..., 3]; idx = ndi.distance_transform_edt(a < .35, return_distances=False, return_indices=True); c = np.where((a < .35)[..., None], A[..., :3][idx[0], idx[1]], A[..., :3]); wr('foliage/lavender_diff.png', np.dstack([c, a]))

def patterns():
    n = 1024; m = 32; cell = n // m    # one metre of 31 mm glass mosaic
    y, x = np.mgrid[0:n, 0:n]; u, v = (x % cell) / cell, (y % cell) / cell; e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)); tile = np.clip((e - .045) / .05, 0, 1)
    r = rng.random((m, m)); hue = rng.random((m, m)); up = lambda q: np.kron(q, np.ones((cell, cell))); pal = np.array([[.62, .66, .42], [.70, .74, .52], [.56, .58, .34], [.76, .80, .64]])[(hue * 4).astype(int)]   # BGR aqua glass
    col = np.kron(pal, np.ones((cell, cell, 1))) * (.85 + .3 * up(r))[..., None]; grout = np.array([.72, .76, .74]); wr('patterns/pool_tile_diff.jpg', col * tile[..., None] + grout * (1 - tile[..., None]), 92)
    tilt = up(rng.normal(0, .05, (m, m))) * (u - .5) + up(rng.normal(0, .05, (m, m))) * (v - .5); wr('patterns/pool_tile_nor.jpg', normal_from((np.sqrt(tile) * 1.0 + tilt).astype(np.float32), 1.2), 92)
    wr('patterns/pool_tile_arm.jpg', np.dstack([np.zeros((n, n)), .75 - .62 * tile, .6 + .4 * tile]), 90)
    # Rug: symmetric medallion with stepped borders, in wool tones
    H, W = 512, 768; yy, xx = np.mgrid[0:H, 0:W]; X, Y = np.abs(xx / W * 2 - 1), np.abs(yy / H * 2 - 1); q = 48; Xq, Yq = np.floor(X * q * 1.5) / (q * 1.5), np.floor(Y * q) / q; b = np.minimum((1 - Xq) * 1.5, 1 - Yq)
    red, navy, cream, gold = (np.array(c)[::-1] for c in ((.36, .09, .08), (.08, .11, .20), (.72, .62, .46), (.58, .38, .16))); im = np.tile(red, (H, W, 1)).astype(float); d = Xq * 1.15 + Yq
    for lo, hi, c in ((0, .14, gold), (.14, .2, navy), (.2, .42, cream), (.42, .47, navy), (.47, .6, red), (.6, .64, gold)): im[(d >= lo) & (d < hi)] = c
    dots = ((np.floor(X * 36) % 6 == 2) & (np.floor(Y * 24) % 6 == 2)) & (d > .7); im[dots] = cream; dia = (np.abs((X * 12) % 1 - .5) + np.abs((Y * 8) % 1 - .5) < .2) & (d > .7) & ~dots; im[dia] = navy
    for lo, hi, c in ((0, .03, navy), (.03, .06, cream), (.06, .2, navy), (.2, .23, gold), (.23, .26, red)): im[(b >= lo) & (b < hi)] = c
    k = (b > .08) & (b < .18) & ((np.floor(X * 54) + np.floor(Y * 36)) % 4 < 2); im[k] = gold; im *= (.86 + .28 * rng.random((H, W)))[..., None] * (1 + .06 * np.sin(yy * math.pi / 2))[..., None]; wr('patterns/rug_diff.jpg', cv2.GaussianBlur(im.astype(np.float32), (3, 3), .6), 90)
    s = np.zeros((64, 256, 3)); s[:] = (.80, .86, .90)
    for a, w in ((20, 18), (48, 6), (90, 26), (130, 6), (150, 6), (190, 22), (228, 8)): s[:, a:a + w] = (.30, .27, .25)
    wr('patterns/stripe_diff.jpg', s, 92)
    # What is on TV: a mountain road at dusk
    H, W = 576, 1024; yy = np.linspace(0, 1, H)[:, None]; sky = np.array([.42, .20, .16]) * (1 - yy[..., None]) + np.array([.36, .56, .98]) * yy[..., None]; im = np.repeat(sky, W, 1); xs = np.arange(W)
    for i, (h0, amp, c) in enumerate(((.50, .13, (.40, .30, .42)), (.58, .09, (.28, .20, .26)), (.66, .06, (.16, .11, .12)))):
        l = h0 + amp * sum(np.sin(xs / W * f * (1 + i * .5) + p) / f * 3 for f, p in ((3, i), (7, i * 2.1), (17, 1.3 * i), (41, .3))) ; im[np.arange(H)[:, None] / H > l[None]] = c
    g = np.arange(H)[:, None] / H; hor = .70; im = np.where((g > hor)[..., None], np.array([.09, .10, .10]), im); t = (g - hor) / (1 - hor); cx = .52 + .10 * np.sin(np.clip(t, 0, 1) * 2.5) * (1 - t); hw = .012 + .42 * np.clip(t, 0, 1) ** 1.3; X = xs[None] / W; road = (np.abs(X - cx) < hw) & (g > hor); im[np.broadcast_to(road, im.shape[:2])] = (.22, .18, .17); mid = (np.abs(X - cx) < hw * .03) & (g > hor) & ((1 / np.maximum(t, .02) * 3) % 1 < .55); im[mid] = (.4, .75, .95)
    wr('patterns/tv_diff.jpg', cv2.GaussianBlur(im.astype(np.float32), (0, 0), 1.2), 90)
    # Tileable noise and water normals used by several shaders
    f = fbm(512, 6, 5); f = (f - f.min()) / np.ptp(f); wr('patterns/noise.png', f)
    h = np.zeros((512, 512), np.float32); yy, xx = np.mgrid[0:512, 0:512] / 512 * 2 * np.pi
    for _ in range(46): kx, ky = rng.integers(-11, 12, 2); kk = math.hypot(kx, ky) + .5; h += np.sin(kx * xx + ky * yy + rng.uniform(0, 6.28)).astype(np.float32) / kk ** 1.1
    wr('patterns/water_nor.png', normal_from(h, 6.))
    # Caustics: bright filaments where refracted wavefronts cross
    c = np.zeros((512, 512)); pts = rng.random((46, 2)) * 512; yy, xx = np.mgrid[0:512, 0:512]; D = []
    wx, wy = xx + 14 * np.sin(yy / 512 * 4 * np.pi), yy + 14 * np.sin(xx / 512 * 6 * np.pi)
    for p in pts: dx, dy = np.abs((wx - p[0]) % 512), np.abs((wy - p[1]) % 512); D.append(np.hypot(np.minimum(dx, 512 - dx), np.minimum(dy, 512 - dy)))
    D = np.sort(np.array(D), 0); e = D[1] - D[0]; wr('patterns/caustics.png', ndi.gaussian_filter(np.exp(-e / 5.5) + .35 * np.exp(-e / 16), 1.0, mode='wrap') / 1.35)

def interiors():
    """Rugs, the patchwork quilt and the framed prints. Its own random stream, so nothing else shifts."""
    r = np.random.default_rng(77); bgr = lambda *c: np.array(c, float)[::-1]
    # Living room rug: undyed wool with a hand-drawn charcoal diamond lattice
    H, W = 768, 1024; yy, xx = np.mgrid[0:H, 0:W].astype(float); wob = ndi.gaussian_filter(r.normal(size=(H, W)), 14); wob = wob / np.abs(wob).max() * 9
    u, v = (xx + wob) / 128, (yy + np.roll(wob, 90, 1)) / 128; a, b = np.abs((u + v / 1.0) % 2 - 1), np.abs((u - v / 1.0) % 2 - 1); line = np.clip(1 - np.minimum(a, b) / .045, 0, 1); dot = np.clip(1 - np.hypot((u % 2) - 1, (v % 2) - 1) / .13, 0, 1) ** .5
    e = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)); bar = ((e > 26) & (e < 32)) | ((e > 40) & (e < 52)); ink = np.maximum(np.where(e > 60, np.maximum(line, dot * .8), 0), bar * .9)
    pile = ndi.gaussian_filter(r.normal(size=(H, W)), .8); pile /= pile.std(); im = (bgr(.80, .73, .61) * (1 - ink[..., None] * .85) + bgr(.20, .16, .14) * ink[..., None] * .85) * (1 + .055 * pile)[..., None]; wr('patterns/rug_wool_diff.jpg', im, 90)
    # Runner: the red kilim's palette on a long format
    H, W = 256, 768; yy, xx = np.mgrid[0:H, 0:W]; X, Y = np.floor(xx / 6) * 6, np.floor(yy / 6) * 6; e = np.minimum(np.minimum(X, W - 6 - X), np.minimum(Y, H - 6 - Y)); red, navy, cream, gold = bgr(.34, .11, .09), bgr(.09, .12, .19), bgr(.70, .61, .47), bgr(.55, .37, .17)
    im = np.tile(red, (H, W, 1)); d = np.abs((X - 309) % 144 - 72) / 72 + np.abs(Y - 125) / 84
    for lo, hi, c in ((.0, .22, gold), (.22, .4, navy), (.4, .72, cream), (.72, .84, navy)): im[(d >= lo) & (d < hi)] = c
    for lo, hi, c in ((0, 10, navy), (10, 16, cream), (16, 30, navy), (30, 36, gold)): im[(e >= lo) & (e < hi)] = c
    wr('patterns/rug_runner_diff.jpg', cv2.GaussianBlur((im * (.86 + .28 * r.random((H, W)))[..., None]).astype(np.float32), (3, 3), .6), 90)
    # Jute: braided rings on a unit disc
    n = 1024; yy, xx = np.mgrid[0:n, 0:n] / n * 2 - 1; R, A = np.hypot(xx, yy), np.arctan2(yy, xx); k = R * 26; ring = np.floor(k); braid = np.sin(A * np.maximum(ring, 1) * 7 + (k % 1) * 5 + ring * 2.1); shade = .62 + .38 * np.sin((k % 1) * math.pi) ** .6
    im = bgr(.62, .47, .30) * (shade * (1 + .14 * braid) * (1 + .1 * r.random((n, n))))[..., None]; im[(ring >= 21) & (ring < 23)] *= .45; wr('patterns/jute_diff.jpg', im, 90)
    # Patchwork quilt: nine-patch blocks beside pinwheels, with quilting lines
    n = 1024; m = 8; c = n // m; im = np.zeros((n, n, 3)); pal = [bgr(.80, .74, .63), bgr(.56, .27, .22), bgr(.40, .47, .38), bgr(.24, .30, .40), bgr(.72, .52, .27), bgr(.74, .52, .47)]; yy, xx = np.mgrid[0:c, 0:c] / c
    for i in range(m):
        for j in range(m):
            base, acc = pal[0], pal[1 + int(r.integers(5))]
            if (i + j) % 2: q = (np.floor(xx * 3) + np.floor(yy * 3)) % 2 == 0
            else: p, s = xx * 2 % 1, yy * 2 % 1; qx, qy = xx > .5, yy > .5; q = np.where(qx ^ qy, p > s, p < 1 - s)
            t = np.where(q[..., None], acc, base); sprig = (np.hypot((xx * 12) % 1 - .5, (yy * 12) % 1 - .5) < .17); t = np.where((sprig & q)[..., None], t * .6 + pal[0] * .4, t); im[i * c:(i + 1) * c, j * c:(j + 1) * c] = t
    yy, xx = np.mgrid[0:n, 0:n]; g = n // 24; st = np.minimum(np.abs((xx + yy) % (2 * g) - g), np.abs((xx - yy) % (2 * g) - g)); puff = ndi.gaussian_filter(np.clip(st / 9, 0, 1), 1.5); wr('patterns/quilt_diff.jpg', im * (.72 + .28 * puff)[..., None] * (1 + .05 * r.normal(size=(n, n)))[..., None], 90); wr('patterns/quilt_nor.jpg', normal_from((puff * .5).astype(np.float32), 5.), 90)
    # Six prints, side by side: moon over pines, fern, water, hills, the cottage, lavender
    S = 512; out = []; yy, xx = np.mgrid[0:S, 0:S] / S; paper = bgr(.86, .81, .71)
    t = yy[..., None]; im = bgr(.07, .11, .20) * (1 - t) + bgr(.42, .36, .42) * t; d = np.hypot(xx - .64, yy - .28); im += (np.exp(-d * 7) * .35)[..., None]; im[d < .085] = bgr(.95, .90, .76); im = im.copy()
    for lay, (y0, sh) in enumerate(((.62, .30), (.74, .17), (.88, .07))):
        for x in np.arange(-.02, 1.05, .075 + lay * .035): x += r.uniform(-.02, .02); h = r.uniform(.14, .26) * (1 + lay * .4); inside = (np.abs(xx - x) < (yy - (y0 - h)) * .26 * (.72 + .28 * np.abs(np.sin((yy - y0) * 60)))) & (yy > y0 - h); im[inside | (yy > y0)] = bgr(.35, .42, .48) * sh * 2
    out.append(im)
    im = np.tile(paper, (S, S, 1)).copy(); ink = tuple(bgr(.20, .30, .20))
    for q in np.linspace(0, 1, 26):
        x, y = 256 + 60 * math.sin(q * 1.5) - 30, 470 - 400 * q; L = 125 * math.sin(math.pi * min(1, .16 + q * .84)) ** .8
        for sg in (-1, 1): cv2.ellipse(im, ((x + sg * L * .5, y - L * .22), (L, 13 * (1 - q * .5))[::1], sg * -24.), ink, -1, cv2.LINE_AA)
    P = np.array([(256 + 60 * math.sin(q * 1.5) - 30, 470 - 400 * q) for q in np.linspace(0, 1, 30)], int); cv2.polylines(im, [P], False, ink, 3, cv2.LINE_AA); out.append(im)
    f = np.sin(yy * 42 + 3 * np.sin(xx * 5) + 2 * np.sin(xx * 11 + yy * 6)); im = bgr(.12, .40, .42) * (1 - t) + bgr(.05, .20, .27) * t; im = np.where((f > .72)[..., None], paper * .9, im); im = np.where(((f > .2) & (f < .32))[..., None], bgr(.45, .68, .64), im); im[yy < .2] = paper; out.append(im)
    im = np.tile(bgr(.88, .74, .56), (S, S, 1)).copy(); im[np.hypot(xx - .36, yy - .40) < .13] = bgr(.74, .33, .18)
    for i, cc in enumerate(((.66, .52, .42), (.47, .47, .38), (.30, .36, .30), (.17, .22, .20))): im[yy > .5 + .12 * i + .06 * np.sin(xx * (4 + i * 1.7) + i * 2.2)] = bgr(*cc)
    out.append(im)
    im = np.tile(bgr(.13, .17, .27), (S, S, 1)).copy(); im += (yy[..., None] * bgr(.30, .22, .22)); im = im.copy(); [cv2.circle(im, (int(x * S), int(y * S)), 1, tuple(bgr(.95, .9, .75)), -1, cv2.LINE_AA) for x, y in r.random((60, 2)) * [1, .55]]
    pt = lambda *q: np.array([(int(x * S), int(y * S)) for x, y in q]); dark, warm = tuple(bgr(.05, .06, .09)), tuple(bgr(.96, .70, .30)); im[yy > .76 + .03 * np.sin(xx * 7)] = dark
    cv2.fillPoly(im, [pt((.22, .78), (.22, .56), (.16, .57), (.34, .34), (.70, .34), (.86, .57), (.80, .56), (.80, .78))], tuple(bgr(.16, .12, .12)), cv2.LINE_AA); cv2.fillPoly(im, [pt((.36, .60), (.50, .30), (.64, .60))], tuple(bgr(.24, .17, .14)), cv2.LINE_AA); cv2.fillPoly(im, [pt((.72, .42), (.72, .22), (.78, .22), (.78, .48))], tuple(bgr(.16, .12, .12)), cv2.LINE_AA)
    for x0, y0, x1, y1 in ((.28, .62, .38, .71), (.64, .62, .74, .71), (.47, .60, .55, .77), (.46, .43, .54, .51)): cv2.rectangle(im, (int(x0 * S), int(y0 * S)), (int(x1 * S), int(y1 * S)), warm, -1); cv2.line(im, (int((x0 + x1) / 2 * S), int(y0 * S)), (int((x0 + x1) / 2 * S), int(y1 * S)), dark, 3)
    out.append(im)
    im = np.tile(paper, (S, S, 1)).copy()
    for i, x in enumerate((-70, -32, 4, 42, 78)):
        P = [(256 + x * (.35 + 1.0 * q) , 470 - (300 + 40 * math.sin(i * 2.1)) * q) for q in np.linspace(0, 1, 24)]; cv2.polylines(im, [np.array(P, int)], False, tuple(bgr(.28, .36, .22)), 3, cv2.LINE_AA)
        for q in range(12, 24):
            for sg in (-1, 1): cv2.ellipse(im, ((P[q][0] + sg * 7, P[q][1] - 4), (9, 17), sg * 28.), tuple(bgr(.42, .34, .58) * r.uniform(.8, 1.25)), -1, cv2.LINE_AA)
    out.append(im); wr('patterns/prints_diff.jpg', np.hstack(out) * (1 + .03 * r.normal(size=(S, S * 6)))[..., None], 92)

def gallery():
    """Six more prints for the stairs and the attic: a constellation, a lake, a robin, poppies, toadstools and a balloon. All drawn here."""
    r = np.random.default_rng(88); bgr = lambda *c: np.array(c, float)[::-1]; S = 512; K = 2; n = S * K; yy, xx = np.mgrid[0:n, 0:n] / n; t = yy[..., None]; out = []; paper = bgr(.88, .83, .73)
    pt = lambda q: (np.array(q, float) * n * 16).astype(int); C = lambda *c: tuple(float(v) for v in bgr(*c)); AA = cv2.LINE_AA
    def poly(im, q, c): cv2.fillPoly(im, [pt(q)], C(*c), AA, 4)
    def line(im, q, c, w): cv2.polylines(im, [pt(q)], False, C(*c), max(1, int(w * n)), AA, 4)
    def dot(im, x, y, a, c): cv2.circle(im, tuple(pt((x, y))), int(a * n * 16), C(*c), -1, AA, 4)
    def blob(im, x, y, a, b, ang, c, a0=0, a1=360): cv2.ellipse(im, tuple(pt((x, y))), tuple(pt((a, b))), ang, a0, a1, C(*c), -1, AA, 4)
    done = lambda im: out.append(cv2.resize(np.clip(im, 0, 1).astype(np.float32), (S, S), interpolation=cv2.INTER_AREA))
    wash = lambda im, a: im * (1 + a * np.dstack([ndi.zoom(ndi.gaussian_filter(r.normal(size=(64, 64)), 3) * 3, n / 64, order=1)] * 3))
    # The Great Bear over a dark ridge
    im = (bgr(.05, .08, .18) * (1 - t) + bgr(.16, .20, .34) * t).copy(); im = wash(im, .25)
    for x, y, m in r.random((230, 3)): dot(im, x, y * .82, .0010 + .0016 * m ** 4, (.55 + .3 * m, .55 + .28 * m, .52 + .2 * m))
    B = [(.14, .26), (.30, .22), (.41, .29), (.53, .36), (.58, .52), (.80, .50), (.82, .32)]; line(im, B + [B[3]], (.62, .50, .28), .003); [(dot(im, x, y, .014, (.40, .33, .22)), dot(im, x, y, .008, (.98, .88, .62))) for x, y in B]
    poly(im, [(0, 1), (0, .86)] + [(x, .84 - .05 * math.sin(x * 5 + .6) - .016 * math.sin(x * 23)) for x in np.linspace(0, 1, 60)] + [(1, 1)], (.03, .05, .09)); done(im)
    # A lake at first light, with the hills upside down in it
    im = (bgr(.70, .76, .78) * (1 - t * 2).clip(0, 1) + bgr(.96, .80, .62) * (t * 2).clip(0, 1)).copy(); H_ = .52
    for i, (y0, a, c) in enumerate(((.36, .10, (.62, .66, .70)), (.42, .08, (.42, .50, .56)), (.475, .05, (.22, .32, .36)))):
        ridge = y0 + a * (np.sin(xx[0] * (4 + i * 2) + i * 2.4) * .5 + np.sin(xx[0] * 11 + i) * .22 + .10 * np.abs(np.sin(xx[0] * (31 + i * 9)))); im[(yy > ridge) & (yy < H_)] = bgr(*c)
    m = int(H_ * n); L = im[:m][::-1][: n - m]; rip = np.array([np.roll(q, int(3 * K * math.sin(j / K * .23) * (.3 + j / m))) for j, q in enumerate(L)]) if False else L; im[m:m + len(L)] = rip * .80 + bgr(.10, .16, .20) * .20; im[m + len(L):] = im[m + len(L) - 1]; im[m:] *= (1 - .10 * (np.sin(yy[m:] * 260 + np.sin(xx[m:] * 9) * 2) > .82))[..., None]; im = wash(im, .06)
    poly(im, [(.18, .80), (.44, .80), (.41, .835), (.215, .835)], (.33, .13, .09)); line(im, [(.18, .80), (.44, .80)], (.60, .34, .20), .006); line(im, [(.25, .77), (.40, .86)], (.55, .42, .28), .005); done(im)
    # Robin on a winter twig
    im = wash(np.tile(paper, (n, n, 1)).copy(), .04); line(im, [(.04, .74), (.26, .70), (.52, .715), (.78, .66), (.97, .69)], (.28, .20, .15), .013); line(im, [(.60, .70), (.72, .56), (.84, .50)], (.28, .20, .15), .008); line(im, [(.24, .70), (.17, .58)], (.28, .20, .15), .007)
    for x, y in ((.85, .49), (.80, .53), (.17, .57), (.20, .61), (.92, .68)): dot(im, x, y, .018, (.62, .13, .10)); dot(im, x - .005, y - .006, .005, (.92, .60, .52))
    poly(im, [(.62, .52), (.84, .63), (.82, .66), (.60, .60)], (.34, .27, .21)); blob(im, .50, .53, .160, .125, 24, (.44, .35, .27)); blob(im, .455, .575, .110, .085, 24, (.90, .87, .80)); blob(im, .405, .505, .098, .098, 0, (.80, .33, .13)); blob(im, .425, .385, .082, .078, 0, (.44, .35, .27)); blob(im, .388, .405, .058, .060, 0, (.80, .33, .13))
    blob(im, .565, .52, .125, .060, 32, (.33, .26, .20)); [line(im, [(.53 + .03 * i, .50 + .02 * i), (.66 + .02 * i, .60 + .012 * i)], (.24, .18, .14), .004) for i in range(3)]; poly(im, [(.345, .375), (.285, .392), (.347, .402)], (.22, .17, .14)); dot(im, .397, .375, .0125, (.06, .05, .05)); dot(im, .393, .371, .0035, (.95, .95, .95)); [line(im, [(x, .64), (x - .008, .705)], (.40, .26, .18), .006) for x in (.46, .52)]; done(im)
    # Poppies
    im = wash(np.tile(bgr(.90, .86, .76), (n, n, 1)).copy(), .05)
    for x0, x, y, a in ((.44, .30, .34, .110), (.50, .56, .22, .120), (.54, .74, .44, .095), (.47, .44, .55, .080)):
        line(im, [(x0 + (x - x0) * q ** 1.4, 1.0 - (1.0 - y) * q) for q in np.linspace(0, 1, 20)], (.34, .42, .26), .006)
        for i in range(5): b = i * 1.257 + x * 9; blob(im, x + a * .46 * math.cos(b), y + a * .38 * math.sin(b), a * .66, a * .54, math.degrees(b), (.72 + .10 * (i % 2), .17 + .06 * (i % 3), .10))
        dot(im, x, y, a * .20, (.10, .10, .12)); [dot(im, x + a * .33 * math.cos(b), y + a * .30 * math.sin(b), a * .035, (.12, .10, .13)) for b in np.linspace(0, 6.28, 17)]; dot(im, x, y, a * .09, (.50, .56, .36))
    for x, y, d in ((.30, .82, -1), (.68, .80, 1), (.40, .90, -1), (.60, .92, 1)): [blob(im, x + d * .024 * j, y - .032 * j, .060 - .007 * j, .011, -52 * d if d > 0 else 52, (.38, .46, .29)) for j in range(5)]
    done(im)
    # Toadstools in moss
    im = wash((bgr(.80, .80, .70) * (1 - t) + bgr(.52, .60, .48) * t).copy(), .06)
    for i in range(7): x = .05 + .15 * i + .02 * math.sin(i * 5); im[(np.abs(xx - x) < .016 + .010 * (i % 3)) & (yy < .80)] *= bgr(.80, .84, .80)
    for x, y, a in ((.36, .42, .20), (.66, .56, .145), (.50, .72, .085)):
        poly(im, [(x - a * .20, y), (x + a * .20, y), (x + a * .30, .90), (x - a * .30, .90)], (.93, .89, .78)); blob(im, x, y + a * .02, a * .96, a * .19, 0, (.80, .72, .58)); [line(im, [(x + a * .16 * j, y - .004), (x + a * .20 * j, y + a * .18 * math.sqrt(max(0, 1 - (j / 5) ** 2)))], (.66, .56, .44), .002) for j in range(-4, 5)]; blob(im, x, y + a * .04, a, a * .80, 0, (.72, .16, .10), 180, 360); blob(im, x - a * .30, y - a * .45, a * .36, a * .16, -32, (.84, .32, .22))
        for u, v, q in ((-.55, -.24, .10), (-.12, -.56, .13), (.30, -.28, .11), (.58, -.42, .07), (.02, -.16, .07), (-.80, -.08, .05), (.78, -.10, .06), (-.42, -.58, .06)): blob(im, x + u * a, y + v * a, q * a * 1.15, q * a * .85, 0, (.95, .91, .82))
    for x in r.random(420): h = r.uniform(.03, .11); line(im, [(x, 1), (x + r.uniform(-.03, .03), .94 - h)], tuple(np.array((.26, .36, .18)) * r.uniform(.7, 1.5)), .003)
    done(im)
    # A striped balloon over rolling country
    im = wash((bgr(.52, .68, .74) * (1 - t) + bgr(.95, .86, .68) * t).copy(), .05); [blob(im, x, y, a, a * .20, 0, (.96, .93, .86)) for x, y, a in ((.20, .24, .13), (.27, .215, .09), (.80, .44, .12), (.74, .42, .08))]
    for i, c in enumerate(((.62, .68, .50), (.46, .56, .36), (.30, .42, .26))): poly(im, [(0, 1)] + [(x, .72 + .09 * i + .04 * math.sin(x * (5 + i * 2) + i * 2)) for x in np.linspace(0, 1, 50)] + [(1, 1)], c)
    cx, cy, a = .54, .33, .195; cols = ((.72, .22, .14), (.93, .86, .70), (.86, .58, .22), (.93, .86, .70))
    for i in range(9):
        f = lambda e, v: cx + a * math.sin(math.radians(-90 + 20 * e)) * (math.cos(v) if v < 0 else math.cos(v) ** 1.0 * (1 - .10 * v)); V = np.linspace(-math.pi / 2, 1.18, 26); poly(im, [(f(i, v), cy + a * 1.12 * math.sin(v)) for v in V] + [(f(i + 1, v), cy + a * 1.12 * math.sin(v)) for v in V[::-1]], np.array(cols[i % 4]) * (1.06 - .05 * i))
    yb = cy + a * 1.12 * math.sin(1.18); [line(im, [(cx + s * a * .33, yb), (cx + s * .030, yb + .085)], (.25, .18, .13), .002) for s in (-1, -.35, .35, 1)]; poly(im, [(cx - .036, yb + .085), (cx + .036, yb + .085), (cx + .028, yb + .140), (cx - .028, yb + .140)], (.50, .32, .16)); done(im)
    wr('patterns/prints_b_diff.jpg', np.hstack(out) * (1 + .025 * r.normal(size=(S, S * 6)))[..., None], 92)

def outdoors():
    """Pea gravel for the kitchen garden: round stones packed by nearest neighbour, tileable."""
    r = np.random.default_rng(78); n = 768; m = 26; g = n / m; gx, gy = np.meshgrid(np.arange(m), np.arange(m)); pts = np.stack([(gx + .5 + r.uniform(-.38, .38, gx.shape)) * g, (gy + .5 + r.uniform(-.38, .38, gx.shape)) * g], -1).reshape(-1, 2)
    from scipy.spatial import cKDTree
    yy, xx = np.mgrid[0:n, 0:n]; d, i = cKDTree(pts, boxsize=n).query(np.stack([xx, yy], -1).reshape(-1, 2) + .01, k=2); d = d.reshape(n, n, 2); i = i[:, 0].reshape(n, n); e = np.clip((d[..., 1] - d[..., 0]) / g, 0, 1); dome = np.sqrt(np.clip(e * 1.5, 0, 1))
    pal = np.array([(.62, .55, .45), (.50, .45, .39), (.72, .66, .56), (.44, .41, .38), (.66, .54, .41)])[:, ::-1]; c = pal[r.integers(len(pal), size=len(pts))] * r.uniform(.82, 1.12, (len(pts), 1)); wr('patterns/gravel_diff.jpg', c[i] * (.28 + .72 * dome)[..., None], 90); wr('patterns/gravel_nor.jpg', normal_from(dome.astype(np.float32), 9.), 90)

def sky():
    """Dusk panorama: photographed clouds regraded over a navy to rose gradient.
    Longitude 0 (image centre) is -Z, east (+X) is to the right."""
    a = cv2.imread(f'{SRC}/hdri/evening_road_01_puresky_4k.hdr', -1); H, W = a.shape[:2]; b, g, r = a[..., 0], a[..., 1], a[..., 2]; lum = a.mean(2) + 1e-4
    ratio = r / (b + 1e-4); cloud = np.clip((ratio - .55) / .42, 0, 1); yy = (np.arange(H) + .5) / H; el = (0.5 - yy) * math.pi   # elevation
    big = cv2.GaussianBlur(lum, (0, 0), 90); detail = np.clip(lum / big, .3, 2.2)
    sun = 980 / 1500 * W                      # column of the source sun
    shift = int(W * (.5 + 46 / 360) - sun); roll = lambda q: np.roll(q, shift, 1); cloud, detail = roll(cloud), roll(detail)
    lon = (np.arange(W) + .5) / W * 2 * math.pi - math.pi; LON, EL = np.meshgrid(lon, el); glow_az = math.radians(48); azd = np.angle(np.exp(1j * (LON - glow_az)))
    t = np.clip(EL / (math.pi / 2), 0, 1)[..., None]; zen, mid, low = np.array([.110, .050, .024]), np.array([.225, .115, .062]), np.array([.30, .20, .145])   # BGR linear
    base = np.where(t < .28, low + (mid - low) * (t / .28), mid + (zen - mid) * ((t - .28) / .72)); g1 = (np.exp(-(azd / 1.0) ** 2) * np.exp(-np.clip(EL, 0, 9) / .105))[..., None]; base = base + g1 * np.array([.20, .30, .62]) * 1.15 + (np.exp(-(azd / 1.7) ** 2) * np.exp(-np.clip(EL, 0, 9) / .25))[..., None] * np.array([.10, .05, .14])
    moon_az, moon_el = math.radians(25), math.radians(23); md = np.arccos(np.clip(np.sin(EL) * math.sin(moon_el) + np.cos(EL) * math.cos(moon_el) * np.cos(LON - moon_az), -1, 1))
    lit = np.array([.215, .145, .115]) + np.exp(-md / .22)[..., None] * np.array([.36, .36, .34]) + (np.exp(-(azd / .9) ** 2) * np.exp(-np.clip(EL, 0, 9) / .14))[..., None] * np.array([.24, .30, .62]); lit = lit * (.45 + .62 * detail[..., None] ** 1.5)
    haze = np.clip(EL / .05, 0, 1)[..., None]; k = (cloud ** .8)[..., None] * .86 * haze; out = base * (1 - k) + lit * k * .82
    stars = np.zeros((H, W)); n = 2600; z = rng.uniform(0.05, 1, n); th = rng.uniform(0, 2 * math.pi, n); sy = ((.5 - np.arcsin(z) / math.pi) * H).astype(int); stars[np.clip(sy, 0, H - 1), (th / 2 / math.pi * W).astype(int) % W] = rng.random(n) ** 5 * 2.2 + .12; stars = cv2.GaussianBlur(stars, (0, 0), .75) * 2.4
    out += (stars * (1 - np.clip(cloud * 1.8, 0, 1)) * np.clip(EL / .5, 0, 1))[..., None] * np.array([1, .95, .9]); out[EL < 0] = 0; below = EL < 0; hor = out[H // 2 - 3]; out = np.where(below[..., None], hor[None] * np.clip(1 + EL * 2.2, .10, 1)[..., None], out)
    out = cv2.resize(out.astype(np.float32), (4096, 2048)) if W != 4096 else out; enc = np.sqrt(np.clip(out / 1.0, 0, 1)); enc += rng.normal(0, .5 / 255, enc.shape); wr('sky/dusk_panorama.png', enc)
    # Moon disc with maria and rayed craters
    n = 512; y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]; rr = np.hypot(x, y); f = fbm(n, 6, 11, 3); f = (f - f.mean()) / f.std(); m = .93 - .24 * np.clip(ndi.gaussian_filter(f, 9) * 1.5 + .1, 0, 1) - .035 * f
    for _ in range(150):
        cx, cy = rng.uniform(-.95, .95, 2); s = rng.uniform(.008, .045) * (1 if rng.random() < .93 else 2.2); d = np.hypot(x - cx, y - cy) / s; m += .10 * np.exp(-((d - 1) / .22) ** 2) - .05 * np.exp(-d ** 2) + (.05 * np.exp(-d / 3) if s > .04 else 0)
    wr('sky/moon.png', np.dstack([m * .93, m * .98, m, np.clip((.985 - rr) * 90, 0, 1)]))

if __name__ == '__main__':
    os.chdir(os.path.dirname(os.path.abspath(__file__)))
    for f in (sys.argv[1:] or ['pbr', 'fir', 'leaves', 'lavender', 'patterns', 'interiors', 'gallery', 'outdoors', 'sky']): globals()[f](); print(f, 'done', flush=True)
