"""Hilltop terrain, splat mask, distant mountains and the walkable boundary."""
from layout import *
from kit import *
import cv2
from shapely import contains_xy, distance as sdist, points as spoints
CEN = (3.0, 9.0); BOUND = 38.0
BEDS = unary_union([path_line.buffer(2.05, cap_style=2).intersection(sbox(-4, 2.5, 8, 14.8)).difference(path_line.buffer(PATH_W + .03)), sbox(-4.7, 0, -1.75, 1.5), sbox(1.75, 0, 3.6, 1.45), Point(11.0, 7.3).buffer(1.9), Point(16.6, 6.3).buffer(1.7),
    # Borders against every wall, along the pool's lawn side and round the fire terrace
    sbox(-5.35, -6.9, -CX, -.1), sbox(-CX, -8.05, CX, -CZ), sbox(AX0, -10.95, AX1 + .1, AZ0), sbox(13.2, -10.2, 14.1, -7.4), Point(15.1, -3.4).buffer(1.75), Point(13.9, -4.9).buffer(.95),
    POOL.buffer(2.75).intersection(sbox(5.2, 5.4, 19.4, 11.5)), Point(FIREPIT).buffer(FIRE_R + 1.15).intersection(unary_union([sbox(18.4, FIREPIT[1] + .9, 27, 9), sbox(18.6, -4, 27, FIREPIT[1] - .9)]))]).difference(DECK.buffer(.05)).difference(WALKS).difference(path_line.buffer(PATH_W))
def dist_to(g, x, z): return sdist(g, spoints(np.ravel(x), np.ravel(z))).reshape(np.shape(x))
def ground(x, z):
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); h = height(x, z); d = dist_to(POOL, x, z); h = np.where(d < .55, -3.4, h); return np.where(np.hypot(x - TUB[0], z - TUB[1]) < 1.2, np.minimum(h, -1.0), h)
def axis(a, b, lo, hi, fine, coarse): return np.unique(np.round(np.r_[np.arange(a, lo, coarse), np.arange(lo, hi, fine), np.arange(hi, b + coarse / 2, coarse)], 3))
def near(k):
    xs, zs = axis(-60, 60, -14, 28, .4, 1.5), axis(-52, 68, -14, 24, .4, 1.5); X_, Z_ = np.meshgrid(xs, zs); H = ground(X_, Z_); E = .25
    Nx, Nz = height(X_ + E, Z_) - height(X_ - E, Z_), height(X_, Z_ + E) - height(X_, Z_ - E); N = norm(np.stack([-Nx / (2 * E), np.ones_like(H), -Nz / (2 * E)], -1)); P = np.stack([X_, H, Z_], -1)
    # A few chunks for culling
    step = 24; allV = P.reshape(-1, 3); I = np.arange(len(allV)).reshape(H.shape)
    for a in range(0, len(zs) - 1, step):
        for b in range(0, len(xs) - 1, step):
            s = (slice(a, min(a + step, len(zs) - 1) + 1), slice(b, min(b + step, len(xs) - 1) + 1)); p, n = P[s], N[s]; m, w = p.shape[:2]; J = np.arange(m * w).reshape(m, w)
            F = np.concatenate([np.stack([J[:-1, :-1], J[1:, :-1], J[1:, 1:]], -1).reshape(-1, 3), np.stack([J[:-1, :-1], J[1:, 1:], J[:-1, 1:]], -1).reshape(-1, 3)]); k.node = f'Chunk_{a // step}_{b // step}'; k.add('terrain', p, F, n.reshape(-1, 3), p.reshape(-1, 3)[:, [0, 2]])
    k.collide('terrain', allV, np.concatenate([np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:]], -1).reshape(-1, 3), np.stack([I[:-1, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 3)]))
    for i in range(48): a = (i + .5) / 48 * 2 * math.pi; k.colbox('bounds', (CEN[0] + BOUND * math.cos(a), -5, CEN[1] + BOUND * math.sin(a)), [[math.cos(a), 0, math.sin(a)], Y, [-math.sin(a), 0, math.cos(a)]], [.3, 30, 2.7])
def forest_mask(x, z):
    n = .8 * _n(x, z); return np.clip(np.maximum.reduce([smooth(17, 21, z + n * 2), smooth(-9.5, -13, x + n * 1.5), smooth(-9.5, -12.5, z + n), smooth(20, 23.5, x + n)]), 0, 1)
def _n(x, z): return np.sin(x * .9 + 1.3 * np.sin(z * .7)) * np.cos(z * .8 + np.sin(x * .5))
def mask():
    n = 1536; x, z = np.meshgrid(-45 + (np.arange(n) + .5) * 90 / n, -35 + (np.arange(n) + .5) * 90 / n); d = path_distance(x, z); ap = np.clip(1.0 - (d - PATH_W + .35) / .7, 0, 1); dk = np.minimum(dist_to(DECK, x, z), 9); ap = np.maximum(ap, np.clip(1 - (dk + .25) / .7, 0, 1)); bd = dist_to(BEDS, x, z); b = np.clip(1 - bd / .5, 0, 1)
    f = forest_mask(x, z); im = np.dstack([b, f, ap, np.clip(.5 + .5 * _n(x * .7, z * .6), 0, 1)]); cv2.imwrite('../../textures/terrain/mask.png', (im * 255).astype(np.uint8))   # stored BGRA
def far_height(x, z):
    r = np.hypot(x - 0, z - 8); a = np.arctan2(x, -(z - 8)); w = lambda f, p: np.sin(x * f + p + 1.7 * np.sin(z * f * .83 + p * 1.3)) * np.cos(z * f * 1.07 + p * .7 + 1.3 * np.sin(x * f * .61 + p))
    ridge = 0
    for i, (f, amp) in enumerate(((.0016, 1.), (.0034, .5), (.0075, .24), (.017, .11), (.04, .045))): ridge = ridge + amp * (1 - (np.sqrt(w(f, i * 1.9 + .4) ** 2 + .07) - .15)) ** 1.35
    ridge = ridge / 1.6; lift = 34 * smooth(130, 420, r) + 150 * smooth(420, 1300, r) + 330 * smooth(1200, 3000, r); open_ = .52 + .48 * np.abs(np.sin((a - .75) * .5)) ** 1.2
    return -62 + ridge * lift * (.75 + .5 * open_) - 20 * smooth(150, 500, r) * (1 - ridge)
def far(k):
    rs = np.r_[50, np.geomspace(56, 3900, 88)]; th = np.linspace(0, 2 * np.pi, 289); R, T = np.meshgrid(rs, th, indexing='ij'); x, z = R * np.sin(T), 8 - R * np.cos(T); t = smooth(58, 130, R); h = height(np.clip(x, -90, 90), np.clip(z, -90, 100)) * (1 - t) + far_height(x, z) * t
    inside = np.maximum(np.maximum(-60 - x, x - 60), np.maximum(-52 - z, z - 68)); h = h - 2.2 * (1 - smooth(-2, 3, inside)); P = np.stack([x, h, z], -1)
    k.node = 'Mountains'
    for a in range(0, 288, 36): k.node = f'Mountains_{a // 36}'; k.sheet('mountains', P[:, a:a + 37], uv=P[:, a:a + 37][..., [0, 2]] * .01, flip=True)
if __name__ == '__main__':
    import os, sys; os.makedirs('../../textures/terrain', exist_ok=True)
    k = Kit(1); near(k); k.write('../../models/terrain.glb'); k = Kit(1); far(k); k.write('../../models/mountains.glb'); mask()
