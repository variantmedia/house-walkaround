"""Offline data for the water: basin masks with solved currents, foam lace, a
droplet sprite and tiling 3D noise. Read by scripts/world/water_sim.gd and shaders."""
import json, math, os
import numpy as np, cv2
from scipy import sparse, ndimage as ndi
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from layout import *
OUT = '../../textures/water/'; DX = .0275; FLOW_MAX = 1.0
rng = np.random.default_rng(9)

def raster(poly, org, n, dx):
    from shapely import contains_xy
    x = org[0] + (np.arange(n[0]) + .5) * dx; z = org[1] + (np.arange(n[1]) + .5) * dx; return contains_xy(poly, *np.meshgrid(x, z))

def currents(mask, dx, force, source=None, steps=360, dt=.06):
    """Incompressible 2D flow on a staggered grid, averaged once it has settled."""
    H, W = mask.shape; idx = -np.ones((H, W), int); idx[mask] = np.arange(mask.sum()); fu = np.zeros((H, W + 1), bool); fv = np.zeros((H + 1, W), bool)
    fu[:, 1:-1] = mask[:, 1:] & mask[:, :-1]; fv[1:-1] = mask[1:] & mask[:-1]
    r, c, d = [], [], []; diag = np.zeros(mask.sum())
    for (a, b) in ((idx[:, :-1][fu[:, 1:-1]], idx[:, 1:][fu[:, 1:-1]]), (idx[:-1][fv[1:-1]], idx[1:][fv[1:-1]])):
        r += [a, b]; c += [b, a]; d += [np.ones(len(a))] * 2; np.add.at(diag, a, -1); np.add.at(diag, b, -1)
    A = sparse.csc_matrix((np.concatenate(d), (np.concatenate(r), np.concatenate(c))), (len(diag),) * 2) + sparse.diags(diag - 1e-6); lu = splu(A.tocsc())
    u = np.zeros((H, W + 1)); v = np.zeros((H + 1, W)); src = np.zeros((H, W)) if source is None else source; acc = [0, 0, 0]
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    for s in range(steps):
        cu, cv_ = (u[:, 1:] + u[:, :-1]) / 2, (v[1:] + v[:-1]) / 2
        back = [yy - cv_ * dt / dx, xx - cu * dt / dx]; cu, cv_ = (ndi.map_coordinates(q, back, order=1, mode='nearest') for q in (cu, cv_))
        cu, cv_ = force(cu, cv_, s * dt); blur = ndi.gaussian_filter(mask.astype(float), .55) + 1e-6; cu, cv_ = (ndi.gaussian_filter(q * mask, .55) / blur for q in (cu, cv_))
        u[:, 1:-1] = (cu[:, 1:] + cu[:, :-1]) / 2; v[1:-1] = (cv_[1:] + cv_[:-1]) / 2; u[~fu] = 0; v[~fv] = 0
        div = (u[:, 1:] - u[:, :-1] + v[1:] - v[:-1]) - src; p = np.zeros((H, W)); p[mask] = lu.solve(div[mask]); u[:, 1:-1] -= np.where(fu[:, 1:-1], p[:, 1:] - p[:, :-1], 0); v[1:-1] -= np.where(fv[1:-1], p[1:] - p[:-1], 0)
        if s > steps * .6: acc = [acc[0] + (u[:, 1:] + u[:, :-1]) / 2, acc[1] + (v[1:] + v[:-1]) / 2, acc[2] + 1]
    return acc[0] / acc[2], acc[1] / acc[2]

def basin(name, poly, org, n, force, source=None, ds=2, gain=1.):
    m = raster(poly, org, (n[0] // ds, n[1] // ds), DX * ds); u, v = currents(m, DX * ds, force, source(m) if source else None); u, v = u * gain, v * gain
    fill = ndi.distance_transform_edt(~m, return_distances=False, return_indices=True); u, v = u[fill[0], fill[1]], v[fill[0], fill[1]]
    up = lambda q: cv2.resize(q.astype(np.float32), n, interpolation=cv2.INTER_CUBIC); M = raster(poly, org, n, DX)
    enc = lambda q: np.clip(up(q) / FLOW_MAX * .5 + .5, 0, 1) * 255; cv2.imwrite(OUT + name + '_field.png', np.dstack([enc(v), enc(u), M * 255]).round().astype(np.uint8)); sp = np.hypot(u, v)[m]; print(name, 'mean current %.2f m/s, peak %.2f' % (sp.mean(), sp.max()))

def grid(org, n, ds=2): x = org[0] + (np.arange(n[0] // ds) + .5) * DX * ds; z = org[1] + (np.arange(n[1] // ds) + .5) * DX * ds; return np.meshgrid(x, z)

def fields():
    b = POOL.bounds; n = (512, 312); org = ((b[0] + b[2]) / 2 - n[0] * DX / 2, (b[1] + b[3]) / 2 - n[1] * DX / 2); X_, Z_ = grid(org, n); fall, chute = (7.25, 1.9), (12.0, 2.0)
    def push(u, v, t):
        a = np.exp(-((X_ - fall[0]) ** 2 / .20 + (Z_ - fall[1]) ** 2 / .22)); c = np.exp(-((X_ - chute[0]) ** 2 + (Z_ - chute[1]) ** 2) / .22)
        return u + a * (.75 - u) * .5 + c * (.25 * np.sin(t * .7) - u) * .2, v + a * (-v) * .3 + c * (.95 - v) * .5
    basin('pool', POOL, org, n, push, gain=.55)
    tn = (96, 96); to = (TUB[0] - tn[0] * DX / 2, TUB[1] - tn[1] * DX / 2); Xt, Zt = grid(to, tn); r = TUB_R - .33
    shape = Point(TUB).buffer(r, 32).union(sbox(TUB[0], TUB[1] - .43, TUB[0] + 1.30, TUB[1] + .43)); jets = [(TUB[0] + (r - .2) * math.cos(a), TUB[1] + (r - .2) * math.sin(a), a) for a in np.radians([60, 120, 180, 240, 300])]
    def swirl(u, v, t):
        for x, z, a in jets: g = np.exp(-((Xt - x) ** 2 + (Zt - z) ** 2) / .035) * .5; u, v = u + g * (-math.cos(a + .55) * .6 - u), v + g * (-math.sin(a + .55) * .6 - v)
        return u, v
    def source(m): lip = m & (Xt > TUB[0] + 1.22); s = np.where(m & ~lip, 1., 0.); q = .42 * lip.any(1).sum(); return s / s.sum() * q - lip / lip.sum() * q
    basin('tub', shape, to, tn, swirl, source)
    json.dump(dict(dx=DX, pool=dict(origin=org, size=n), tub=dict(origin=to, size=tn), flow_max=FLOW_MAX), open('build_waterfields.json', 'w'))

def worley(size, count, seed):
    r = np.random.default_rng(seed); g = int(round(count ** .5)); p = ((np.stack(np.meshgrid(np.arange(g), np.arange(g)), -1).reshape(-1, 2) + r.uniform(.05, .95, (g * g, 2))) / g); t = cKDTree(np.concatenate([p + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)]))
    c = (np.arange(size) + .5) / size; d, _ = t.query(np.stack(np.meshgrid(c, c), -1).reshape(-1, 2), k=2); return (d * g).reshape(size, size, 2)

def spectral(shape, beta, seed, lo=1.):
    k = np.sqrt(sum(np.square(f) for f in np.meshgrid(*[np.fft.fftfreq(s) * s for s in shape], indexing='ij'))); a = np.where(k >= lo, np.maximum(k, 1) ** -beta, 0); f = np.fft.ifftn(np.fft.fftn(np.random.default_rng(seed).normal(size=shape)) * a).real
    o = f.ravel().argsort().argsort().reshape(shape) / f.size; return .5 * o + .5 * np.clip((f / f.std()) / 5 + .5, 0, 1)

def foam():
    """R: lace, thresholded by foam density. G: small bubbles. B: soft noise."""
    n = 1024; warp = [(spectral((n, n), 2.2, s, 2) - .5) * 46 for s in (1, 2)]; yy, xx = np.mgrid[0:n, 0:n]; w = lambda a: cv2.remap(np.tile(a, (3, 3)).astype(np.float32), (xx + n + warp[0]).astype(np.float32), (yy + n + warp[1]).astype(np.float32), cv2.INTER_LINEAR)
    wall = lambda d, k: np.clip(1 - (d[..., 1] - d[..., 0]) / k, 0, 1); a, b, c = worley(n, 100, 3), worley(n, 784, 4), worley(n, 5184, 5); nz = spectral((n, n), 1.5, 6, 2)
    lace = np.maximum.reduce([wall(a, .50) ** 1.6, wall(b, .55) ** 1.6 * .82, wall(c, .7) * .55]); lace = w(lace) * (.55 + .75 * nz); lace = lace.ravel().argsort().argsort().reshape(n, n) / lace.size   # uniform histogram, so density is coverage
    bub = np.clip(1 - np.abs(c[..., 0] - .34) / .13, 0, 1) * .8 + np.clip(1 - c[..., 0] / .3, 0, 1) * .25; cv2.imwrite(OUT + 'foam.png', (np.dstack([nz, bub, lace]) * 255).round().astype(np.uint8))

def noise3d():
    n = 64; a = [spectral((n, n, n), b, s, l) for b, s, l in ((3.2, 11, 1.5), (2.7, 12, 3))]; at = np.zeros((n * 8, n * 8, 3), np.uint8)
    for z in range(n): y, x = divmod(z, 8); at[y * n:(y + 1) * n, x * n:(x + 1) * n] = (np.dstack([np.zeros((n, n)), a[1][z], a[0][z]]) * 255).round()
    cv2.imwrite(OUT + 'noise3d.png', at)

def streaks():
    """Flow direction runs down V. R: broad ropes, G: fine threads, B: roll-wave fronts (steep leading edge)."""
    n = 512; f = np.stack(np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n, indexing='ij'))
    def an(sy, beta, seed, lo): k = np.sqrt((f[0] * sy) ** 2 + f[1] ** 2); a = np.where(k >= lo, np.maximum(k, 1) ** -beta, 0); q = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(n, n))) * a).real; return q.ravel().argsort().argsort().reshape(n, n) / q.size
    rope, thread = an(3.2, 1.7, 21, 3), an(5.0, 1.35, 22, 10); bend = an(.6, 2.4, 23, 1) - .5; v = np.arange(n)[:, None] / n; front = np.zeros((n, n))
    for m, a, s in ((5, 1, .30), (8, .7, .42), (13, .45, .5)): ph = (v * m + bend * s * m * .35 + an(.5, 2.2, 30 + m, 2) * .55) % 1; front = np.maximum(front, a * ph ** 3.2 * np.clip((1 - ph) / .10, 0, 1))
    cv2.imwrite(OUT + 'streaks.png', (np.dstack([np.clip(front, 0, 1), thread, rope]) * 255).round().astype(np.uint8))

def droplet():
    """A lens-like drop: clear middle, bright lower crescent, small highlight."""
    n = 64; y, x = (np.mgrid[0:n, 0:n] + .5) / n * 2 - 1; r = np.hypot(x, y * .95); body = np.clip((.92 - r) / .10, 0, 1); rim = np.exp(-((r - .74) / .13) ** 2); low = np.clip(y * .8 + .35, 0, 1); hi = np.exp(-((x + .28) ** 2 + (y + .34) ** 2) / .03)
    a = body * np.clip(.42 + rim * (.15 + .45 * low) + hi, 0, 1); cv2.imwrite(OUT + 'drop.png', (np.dstack([np.full((n, n, 3), 1.), a]) * 255).round().astype(np.uint8))

if __name__ == '__main__':
    os.chdir(os.path.dirname(os.path.abspath(__file__))); os.makedirs(OUT, exist_ok=True)
    fields(); foam(); noise3d(); streaks(); droplet()
