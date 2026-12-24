"""Real floorboards. Cuts single oak boards out of two CC0 floor scans into one atlas
(floors() in this file), and lays them one by one with staggered joints (lay())."""
import os, math, sys
import numpy as np
from layout import *
from kit import *

LEN = 1.7                                   # metres along the atlas; every board starts at a real joint
WIDTHS = [.189] * 9 + [.2125] * 8           # metres across each board in the atlas, top to bottom
EDGE = np.r_[0, np.cumsum(WIDTHS)] / sum(WIDTHS)
WEAR_RECT = (-3.95, -6.7, 7.9, 6.4)         # x0, z0, width, depth covered by the wear map

# Where people walk: door to fire, kitchen, stairs, passage; and round the attic
ROUTES = [[[(0, -.3), (.1, -1.7), (.5, -2.7), (1.1, -3.1), (1.8, -3.4), (1.85, -5.1), (2.7, -5.8), (3.9, -5.95)], [(1.8, -5.3), (.6, -5.55), (-1.6, -5.6), (-2.6, -5.85), (-3.45, -5.9)], [(.1, -1.9), (-1.0, -2.6), (-1.65, -3.6), (-1.65, -5.4)], [(-.1, -1.6), (-1.5, -1.6)]],
          [[(-3.45, -2.6), (-3.2, -2.1), (-2.4, -2.1), (-2.15, -2.8), (-.9, -2.85), (.6, -3.1), (1.35, -3.5), (1.35, -5.3)], [(-2.2, -2.8), (-2.0, -5.0), (-1.9, -5.8)]]]
# Atlas rows wide enough for a whole tread
TREAD_ROWS = range(9, 17)

def uv(row, a, b, flip=False):
    """Atlas coordinates for a point a metres along and b (0..1) across a board."""
    b = 1 - np.asarray(b, float) if flip else np.asarray(b, float)
    return np.stack(np.broadcast_arrays(np.asarray(a, float) / LEN, EDGE[row] + (EDGE[row + 1] - EDGE[row]) * b), -1)

def lay(k, poly, y, axis='z', mat='floor_oak', widths=(.150, .172, .189, .2125), lengths=(.75, 1.7), tone=(1, 1, 1), spread=.10):
    """Covers a polygon in (x, z) with single boards running along an axis. No two neighbours share a joint or a piece of wood."""
    r = k.rng; along = lambda p: p if axis == 'x' else p[:, ::-1]; x0, z0, x1, z1 = poly.bounds
    a0, a1, c0, c1 = (x0, x1, z0, z1) if axis == 'x' else (z0, z1, x0, x1); c = c0 - r.uniform(0, .1); before = []; above = set(); last = [-1, -1]; n = 0
    while c < c1:
        w = widths[r.integers(len(widths))]; a = a0 - r.uniform(0, 1.4); joints = []; used = set()
        while a < a1:
            for _ in range(30):
                L = r.uniform(*lengths)
                if all(abs(a + L - j) > .28 for j in before): break
            row = next(q for q in r.permutation(17) if q not in last and q not in above); last = [last[1], row]; used.add(row); flip = bool(r.random() < .5)
            q = sbox(a, c, a + L, c + w); q = q if axis == 'x' else Polygon([(p[1], p[0]) for p in q.exterior.coords]); q = q.intersection(poly); t = np.array(tone) * k.tint(spread)
            for g in getattr(q, 'geoms', [q]):
                if g.geom_type != 'Polygon' or g.area < 1e-5: continue
                P = np.array(g.exterior.coords)[:-1]; F = earcut.triangulate_float64(P, np.array([len(P)], np.uint32)).reshape(-1, 3); V = np.c_[P[:, 0], np.full(len(P), y), P[:, 1]]
                s = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1]; F = np.where((s > 0)[:, None], F, F[:, ::-1]); s_ = along(P)
                k.add(mat, V, F, np.broadcast_to(Y, V.shape), uv(row, s_[:, 0] - a, (s_[:, 1] - c) / w, flip), t); n += 1
            a += L; joints.append(a)
        before = joints; above = used; c += w
    return n

def edge_strip(k, a, b, out, y, w=.055, h=.028, mat='floor_oak', tone=(1, 1, 1), row=2, ends=False):
    """Rounded nosing: runs from a to b (x, z), projecting towards out, with its top at y."""
    a, b, o = v3(a[0], y, a[1]), v3(b[0], y, b[1]), v3(out[0], 0, out[1]); L = np.linalg.norm(b - a); rd = h / 2; t = np.linspace(0, math.pi, 9)
    pr = [(-w, 0)] + [(rd * math.sin(q), -rd + rd * math.cos(q)) for q in t] + [(-w, -h)]; nn = [(0, 1)] + [(math.sin(q), math.cos(q)) for q in t] + [(0, -1)]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]; V, N, U = [], [], []
    for p, al in ((a, .0), (b, L)):
        for (d, e), (nx, ny), q in zip(pr, nn, s): V.append(p + o * d + Y * e); N.append(o * nx + Y * ny); U.append(uv(row, .05 + al, .15 + q / .189))
    m = len(pr); F = [f for i in range(m - 1) for f in ((i, i + 1, m + i + 1), (i, m + i + 1, m + i))]; V = np.array(V); F = np.array(F)
    if np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]) @ Y < 0: F = F[:, ::-1]
    k.add(mat, V, F, N, U, tone)
    if ends:
        for p, sg in ((V[:m], -1), (V[m:], 1)):
            n = norm(b - a) * sg; f = np.array([(0, i, i + 1) for i in range(1, m - 1)]); f = f if np.cross(p[1] - p[0], p[2] - p[0]) @ n > 0 else f[:, ::-1]; k.add(mat, p, f, np.broadcast_to(n, p.shape), uv(row, .3 + np.array(pr)[:, 0], .5 + np.array(pr)[:, 1] / .189), np.array(tone) * .85)

def floors():
    """textures/floor: the board atlas and the wear map."""
    import cv2
    from scipy.ndimage import gaussian_filter1d, gaussian_filter
    S = '/opt/assets/tex4k/'; OUT = '../../textures/floor/'; os.makedirs(OUT, exist_ok=True); W_, H_ = 1024, 4096; rows = (EDGE * H_).round().astype(int); D = [np.zeros((H_, W_, 3), np.float32) for _ in range(3)]; i = 0
    for name, turn, seams in (('wood_floor', True, None), ('laminate_floor_02', False, 512)):
        d, n, a = (cv2.imread(f'{S}{name}/{m}.jpg').astype(np.float32) / 255 for m in ('diff', 'nor', 'arm'))
        if turn:   # its boards run up the picture: turn everything, and the normals with it
            d, n, a = (cv2.rotate(q, cv2.ROTATE_90_CLOCKWISE) for q in (d, n, a)); n = np.dstack([n[..., 0], 1 - n[..., 2], n[..., 1]])
        g = d.mean(2); r = g.mean(1); dip = r - gaussian_filter1d(r, 40, mode='wrap'); step = 4096 / (9 if turn else 8); off = min(range(int(step)), key=lambda o: sum(dip[int(o + step * q + j) % 4096] for q in range(int(4096 / step)) for j in (-1, 0, 1)))
        for q in range(9 if turn else 8):
            c = int(off + step * q); c += int(np.argmin(np.take(dip, range(c - 14, c + 15), mode='wrap'))) - 14; e = int(off + step * (q + 1)); e += int(np.argmin(np.take(dip, range(e - 14, e + 15), mode='wrap'))) - 14
            band = lambda m: np.take(m, range(c, e), axis=0, mode='wrap'); col = band(g)[30:-30].mean(0); j = int(np.argmin(col - gaussian_filter1d(col, 25, mode='wrap')))
            for t, m in zip(D, (d, n, a)): t[rows[i]:rows[i + 1]] = cv2.resize(np.roll(band(m), -j, 1), (W_, rows[i + 1] - rows[i]), interpolation=cv2.INTER_AREA)
            # One honey-oak tone for every board; the difference between boards comes from vertex tints
            b = D[0][rows[i]:rows[i + 1]]; l = b.mean(2, keepdims=True); m = np.median(l); hue = b / np.maximum(l, .02); hue = hue / np.median(hue, (0, 1)); target = np.array([.395, .525, .640])   # BGR, display values
            D[0][rows[i]:rows[i + 1]] = np.clip(target * (l / m) ** 1.18 * (1 + .35 * (hue - 1)), 0, 1); i += 1
    put = lambda f, a, q: cv2.imwrite(OUT + f, (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, q]); put('boards_diff.jpg', D[0], 91); put('boards_nor.jpg', D[1], 90); put('boards_arm.jpg', D[2], 88)
    # Wear: R ground floor, G attic, B stair treads
    n, m = 512, int(512 * WEAR_RECT[3] / WEAR_RECT[2]); rng = np.random.default_rng(4); w = np.zeros((m, n, 3), np.float32); px = lambda p: (int((p[0] - WEAR_RECT[0]) / WEAR_RECT[2] * n), int((p[1] - WEAR_RECT[1]) / WEAR_RECT[3] * m))
    for ch, lines in enumerate(ROUTES):
        c = np.zeros((m, n), np.float32)
        for l in lines: cv2.polylines(c, [np.array([px(p) for p in catmull(l, 8)], np.int32)], False, 1., 26, cv2.LINE_AA)
        c = gaussian_filter(c, 15); c *= .75 + .5 * gaussian_filter(rng.random((m, n)), 9) / .5 * .5; w[..., ch] = c / c.max()
    yy, xx = np.mgrid[0:m, 0:n]; x, z = WEAR_RECT[0] + (xx + .5) / n * WEAR_RECT[2], WEAR_RECT[1] + (yy + .5) / m * WEAR_RECT[3]; S_ = STAIR; f = ((z - S_['z0'] + .03) / S_['run']) % 1
    w[..., 2] = np.exp(-((x + 3.47 + .03 * np.sin(z * 9)) / .21) ** 2) * np.exp(-((f - .16) / .34) ** 2) * (z > S_['z0'] - .03) * (z < -2.6) * (x < -3.0)
    cv2.imwrite(OUT + 'wear_mask.png', (np.clip(w[..., ::-1], 0, 1) * 255).astype(np.uint8)); print('board atlas', D[0].shape, 'wear', w.shape)

if __name__ == '__main__': floors()
