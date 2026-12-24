"""The great fireplace: chimney breast, firebox, logs, coals and iron. Its own
space, so any house can have one: x runs into the wall, z across, y = 0 is the floor."""
from layout import *
from kit import *
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, zoom
import cv2
OW, OH, DEEP, TALL = .80, 1.34, 1.18, CEIL - FLOOR      # half width, height and depth of the opening
SOOTY = [(.62, .36, .27), (.50, .31, .25), (.70, .42, .30), (.42, .30, .26), (.56, .38, .32)]

def masonry(k):
    k.node = 'Masonry'; back = 1.28; w = OW + .24; up = .86
    for q in (-1, 1): k.box('mortar', (.0, 0, q * (OW + .032)), (back, 1.62, q * w), 0, col='stone')
    k.box('mortar', (.28, 1.62, -up), (back, TALL, up), 0, col='stone'); k.box('mortar', (DEEP + .02, 0, -OW), (back, 1.7, OW), 0, col='stone')
    k.colbox('stone', (.14, 1.5, 0), np.eye(3), (.14, .16, OW))
    front = Frame((0, 0, -w), Z, Y)
    for a in (0, OW * 2 + .24): k.stones(front, sbox(a, 0, a + .24, OH), rows=(.13, .24), widths=(.18, .34), proud=(.02, .05))
    k.stones(Frame((.28, 0, -up), Z, Y), sbox(0, 1.68, up * 2, TALL), rows=(.14, .28), widths=(.2, .5), proud=(.02, .05))
    for z, u, y1 in ((w, X, 1.62), (-w, -X, 1.62), (up, X, TALL), (-up, -X, TALL)):
        x0 = 0 if y1 < 2 else .28; k.stones(Frame((x0 if u[0] > 0 else back, 0, z), u, Y), sbox(0, 0 if y1 < 2 else 1.68, back - x0, y1), rows=(.13, .24), widths=(.18, .4))
    # Oak beam over the opening, with a shelf on corbels
    k.box('timber', (-.09, OH, -w - .10), (.20, OH + .28, w + .10), .025, T_OAK); k.box('timber', (-.17, OH + .28, -w - .18), (.34, OH + .34, w + .18), .014, T_OAK)
    for z in (-w + .12, w - .12): k.box('stone', (-.07, OH - .17, z - .09), (.02, OH, z + .09), .02, (.9, .78, .62))
    k.box('soot', (.0, OH - .004, -OW), (.20, OH, OW), 0)
    # Raised hearth stones
    for i, (a, b) in enumerate(((-1.12, -.42), (-.42, .35), (.35, 1.12))): k.box('flagstone', (-.46, 0, a + .004), (.0, .05, b - .004), .012, k.tint(.05), col='stone')
    # Firebrick lining, narrowing to the throat of the flue
    brick = dict(mat='firebrick', rows=(.068, .072), widths=(.21, .235), proud=(.0, .009), gap=.010, palette=SOOTY)
    def lining(f, poly): k.prism(f, poly, -.03, -.004, 'firebrick', side='soot', tint=(.16, .13, .12)); k.stones(f, poly, **brick)
    lining(Frame((DEEP, 0, -OW), Z, Y), sbox(0, .05, 2 * OW, .92))
    lining(Frame((DEEP, .92, -OW), Z, (-.55, 1, 0)), sbox(0, 0, 2 * OW, 1.0))
    lining(Frame((0, 0, -OW), X, Y), sbox(.0, .05, DEEP, 1.82)); lining(Frame((DEEP, 0, OW), -X, Y), sbox(0, .05, DEEP, 1.82))
    k.box('firebrick', (.20, OH, -OW), (.34, 1.82, OW), 0, (.30, .24, .21)); k.box('soot', (.3, 1.80, -OW), (DEEP, 1.84, OW), 0)
    lining(Frame((0, .06, OW), X, -Z), sbox(0, 0, DEEP, 2 * OW))
    # Nobody walks into the fire
    k.colbox('stone', (.62, .45, 0), np.eye(3), (.48, .42, OW))

T_OAK = (.62, .47, .36)

def grain(P, seed):
    """Cheap smooth 3D noise, -1..1."""
    r = np.random.default_rng(seed); K = r.normal(size=(14, 3)); K *= (r.uniform(.6, 1.7, 14) / np.linalg.norm(K, axis=1))[:, None]
    return np.sin(P @ K.T + r.uniform(0, 6.28, 14)).sum(-1) / 5.3

def logs(k, LOGS=FIRE_LOGS, mat='fire_log', bow=.010, tip=1.):
    k.node = 'Logs'; TILE = .32
    for i in range(0, len(LOGS), 2):
        (a, ra), (b, rb) = LOGS[i], LOGS[i + 1]; a, b = v3(*a), v3(*b); L = np.linalg.norm(b - a); d = (b - a) / L
        r0 = norm(np.cross(d, Y)); q0 = np.cross(d, r0); n, s = int(L / .018), 56; t = np.linspace(0, 1, n); an = np.linspace(0, 2 * np.pi, s + 1)
        ax = a + (b - a) * t[:, None] + bow * (np.sin(t * 5 + i) * np.sin(t * np.pi))[:, None] * q0     # a slight natural bow
        ring = np.cos(an)[:, None] * r0 + np.sin(an)[:, None] * q0; R = (ra + (rb - ra) * t)[:, None] * np.ones(s + 1)
        P = ax[:, None] + ring[None] * R[..., None]; R = R * (1 + .055 * grain(P * [9, 9, 4], i) + .035 * grain(P * [38, 38, 12], i + 50))
        # Deep splits that open where the wood has dried
        for j in range(3): R -= .125 * ra * np.exp(-((((an - (j * 2.1 + i) - .35 * np.sin(t * 4 + j)[:, None]) + np.pi) % (2 * np.pi) - np.pi) / .055) ** 2) * np.clip(np.sin(t * np.pi * 1.0 + j) + .25, 0, 1)[:, None]
        R[:, -1] = R[:, 0]; P = ax[:, None] + ring[None] * R[..., None]
        reps = max(1, round(2 * np.pi * ra / TILE)); uv = np.stack(np.broadcast_arrays(an[None] / (2 * np.pi) * reps, (t * L / TILE)[:, None]), -1)
        N = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); N[:, 0] = N[:, -1] = N[:, 0] + N[:, -1]; N = norm(N); N *= np.sign((N * ring[None]).sum(-1).mean())
        ends = np.clip(1 - np.minimum(t, 1 - t) * L / .17, 0, 1) * np.where((t > .5) & (i < 10), tip, 1.)      # 1 at the ends, where bark survives
        C = np.stack(np.broadcast_arrays(0., (i * .137 + .2) % 1, ends[:, None], np.zeros_like(R)), -1)[..., :3] * 1.6
        I = np.arange(n * (s + 1)).reshape(n, s + 1); F = np.concatenate([np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:]], -1).reshape(-1, 3), np.stack([I[:-1, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 3)])
        V = P.reshape(-1, 3); fn = np.cross(V[F[0, 1]] - V[F[0, 0]], V[F[0, 2]] - V[F[0, 0]]); F = F if fn @ N.reshape(-1, 3)[F[0, 0]] > 0 else F[:, ::-1]
        k.add(mat, V, F, N.reshape(-1, 3), uv.reshape(-1, 2), C.reshape(-1, 3))
        for e, sg in ((0, -1), (n - 1, 1)):
            rim = P[e, :-1]; c = ax[e] + d * sg * .004; m = len(rim); V = np.vstack([rim, c + (rim - c) * .55 + d * sg * .005, c[None]])
            F = [[j, (j + 1) % m, m + (j + 1) % m] for j in range(m)] + [[j, m + (j + 1) % m, m + j] for j in range(m)] + [[m + j, m + (j + 1) % m, 2 * m] for j in range(m)]; F = np.array(F)
            if np.cross(V[F[0, 1]] - V[F[0, 0]], V[F[0, 2]] - V[F[0, 0]]) @ d * sg < 0: F = F[:, ::-1]
            k.add(mat, V, F, np.broadcast_to(d * sg, V.shape), np.c_[(V - ax[e]) @ r0, (V - ax[e]) @ q0], (1.6, ((i * .137 + .2) % 1) * 1.6, 1.6 * (tip if e and i < 10 else 1.)))

def coals(k):
    k.node = 'Coals'; r = k.rng
    def h(x, z): m = np.hypot((x - .55) / .50, z / .76); e = np.clip((1.05 - m) / .8, 0, 1); return .062 + .050 * e * e * (3 - 2 * e)
    gx, gz = np.meshgrid(np.linspace(.03, 1.12, 60), np.linspace(-.78, .78, 84), indexing='ij'); P = np.stack([gx, h(gx, gz) - .012 + .008 * grain(np.stack([gx, 0 * gx, gz], -1) * 40, 3), gz], -1)
    k.sheet('fire_coal', P, tint=(0, .3 * 1.6, .9 * 1.6), uv=np.stack([gx, gz], -1) / .3, flip=True)
    ball = trimesh_ball()
    for i in range(700):
        a, m = r.uniform(0, 2 * np.pi), np.sqrt(r.random()) * 1.08; x, z = .55 + .50 * m * np.cos(a), .76 * m * np.sin(a)
        size = r.uniform(.011, .034) * (1.0 if m < .8 else .7); V = ball[0] * (1 + .22 * grain(ball[0] * 2.4, 100 + i)[:, None]) * [1, .72, 1.25] * size
        V = np.round(V / size * 2.6) / 2.6 * size * .55 + V * .45       # charcoal breaks into blocky faces
        y, p = r.uniform(0, 6.28), r.normal(0, .5); cy, sy, cp, sp = np.cos(y), np.sin(y), np.cos(p), np.sin(p); V = V @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]])
        k.add('fire_coal', V + [x, h(x, z) + size * .25, z], ball[1], None, V[:, [0, 2]] / .16 + r.uniform(0, 5, 2), (0, r.random() * 1.6, np.clip(m, 0, 1) * 1.6))

def trimesh_ball():
    import trimesh; b = trimesh.creation.icosphere(1); return np.array(b.vertices), np.array(b.faces)

def pit(k):
    """Fire, coals and sooty lining for the outdoor pit; its stone wall belongs to the terrace."""
    logs(k, PIT_LOGS, 'pit_log', .006, .12); k.node = 'Coals'; r = k.rng; h = lambda x, z: .262 + .085 * np.clip(1 - np.hypot(x, z) / .44, 0, 1) ** .8
    a, q = np.meshgrid(np.linspace(0, 2 * np.pi, 73), np.linspace(.001, .475, 26)); x, z = q * np.cos(a), q * np.sin(a); P = np.stack([x, h(x, z) - .010 + .007 * grain(np.stack([x, 0 * x, z], -1) * 40, 3), z], -1); k.sheet('pit_coal', P, tint=(0, .3 * 1.6, .9 * 1.6), uv=np.stack([x, z], -1) / .3, flip=True)
    ball = trimesh_ball()
    for i in range(430):
        a, m = r.uniform(0, 2 * np.pi), np.sqrt(r.random()); x, z = .45 * m * np.cos(a), .45 * m * np.sin(a); size = r.uniform(.011, .031) * (1.0 if m < .8 else .75); V = ball[0] * (1 + .22 * grain(ball[0] * 2.4, 900 + i)[:, None]) * [1, .72, 1.25] * size; V = np.round(V / size * 2.6) / 2.6 * size * .55 + V * .45
        A = np.linalg.qr(r.normal(size=(3, 3)))[0]; A = A * np.sign(np.linalg.det(A)); k.add('pit_coal', V @ A + [x, h(x, z) + size * .25, z], ball[1], None, V[:, [0, 2]] / .16 + r.uniform(0, 5, 2), (0, r.random() * 1.6, np.clip(m, 0, 1) * 1.6))
    k.node = 'Lining'; a = np.linspace(0, 2 * np.pi, 49); y = np.linspace(.22, PIT_RIM - .055, 5); A, H = np.meshgrid(a, y); k.sheet('pit_brick', np.stack([.482 * np.cos(A), H, .482 * np.sin(A)], -1), tint=(.62, .48, .40), uv=np.stack([A * .482, H], -1), flip=True)

def iron(k):
    k.node = 'Iron'
    for z in (-.46, .46):         # andirons with tall ball finials
        k.beam('iron', (.10, .20, z), (.98, .20, z), .030, .034, .004); k.tube('iron', [(.98, .06, z), (.98, .2, z)], .016, 8)
        k.tube('iron', [(.10, .055, z - .11), (.10, .15, z - .07), (.10, .20, z), (.10, .15, z + .07), (.10, .055, z + .11)], .016, 8)
        k.lathe('iron', [(.017, 0), (.017, .10), (.028, .12), (.017, .14), (.015, .36), (.026, .38), (.018, .40), (.044, .44), (.052, .475), (.042, .51), (.012, .53), (0, .545)], (.10, .19, z), 16)
    for x in (.26, .40, .54, .68, .82): k.beam('iron', (x, .218, -.56), (x, .218, .56), .020, .020, .003)
    # Tools on a stand beside the hearth
    x, z = -.24, .93; k.lathe('iron', [(0, .0), (.085, 0), (.085, .012), (.02, .03), (.011, .05), (.011, .66), (.028, .68), (.022, .72), (0, .735)], (x, .05, z), 18); k.tube('iron', [(x, .63, z - .09), (x, .63, z + .09)], .007, 6)
    for i, dz in enumerate((-.085, -.0, .085)):
        dx = -.035 if dz else .035; k.tube('iron', [(x + dx, .68, z + dz), (x + dx, .13, z + dz)], .0065, 7); k.lathe('brass', [(0, 0), (.012, .004), (.015, .04), (.010, .085), (.016, .10), (0, .115)], (x + dx, .68, z + dz), 10)
        if i == 0: k.tube('iron', [(x + dx, .14, z + dz), (x + dx, .10, z + dz), (x + dx - .035, .12, z + dz)], .0065, 6)
        elif i == 1: k.box('iron', (x + dx - .004, .07, z - .05), (x + dx + .004, .20, z + .05), .003)
        else: k.lathe('straw' if False else 'timber', [(.012, .0), (.036, -.03), (.044, -.12), (0, -.121)][::-1], (x + dx, .20, z + dz), 12)

def char_textures():
    """Bark burnt to charcoal: r = distance to the nearest crack, g = plate id, b = fine height, a = ash."""
    n = 1024; r = np.random.default_rng(5); yy, xx = np.mgrid[0:n, 0:n] / n
    def soft(sig, seed, k=1): z = gaussian_filter(np.random.default_rng(seed).normal(size=(n, n)), sig, mode='wrap'); return z / z.std() * k
    def plates(nu, nv, jit, seed, warp):
        q = np.random.default_rng(seed); G = np.stack(np.meshgrid(np.arange(nu), np.arange(nv), indexing='ij'), -1).reshape(-1, 2) + .5; G = G + [0, .5] * (G[:, :1].astype(int) % 2) + q.uniform(-jit, jit, G.shape); G = (G / [nu, nv]) % 1
        S = np.array([nu, nv]) / max(nu, nv); T = np.concatenate([G + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); ids = np.tile(q.random(len(G)), 9)
        P = np.stack([xx + warp * soft(26, seed + 1) + warp * .4 * soft(7, seed + 3), yy + warp * soft(26, seed + 2) + warp * .4 * soft(7, seed + 4)], -1).reshape(-1, 2)
        d, i = cKDTree(T * S).query(P * S, 2, workers=-1); return ((d[:, 1] - d[:, 0]) * max(nu, nv)).reshape(n, n), ids[i[:, 0]].reshape(n, n)
    big, ident = plates(8, 6, .34, 11, .010); small, _ = plates(21, 15, .42, 23, .006)
    crack = np.minimum(np.clip(big / .42, 0, 1), .38 + .62 * np.clip(small / .34, 0, 1)); fibre = gaussian_filter(np.random.default_rng(9).normal(size=(n, n)), (14, 1.3), mode='wrap'); fibre /= fibre.std()
    h = crack ** .6 * .8 + .05 * fibre + .05 * soft(3, 31) + .12 * ident
    ash = np.clip(.5 + .30 * soft(22, 41) + .22 * soft(5, 42) + .10 * soft(1.4, 43), 0, 1) * np.clip(crack * 1.6, .25, 1)
    fine = np.clip(.5 + .16 * fibre + .14 * soft(1.6, 44), 0, 1); o = np.stack([crack, ident, fine, ash], -1)
    cv2.imwrite('../../textures/fire/char_mask.png', (np.clip(o, 0, 1)[..., [2, 1, 0, 3]] * 255).astype(np.uint8))
    gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 7, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 7; N = np.stack([-gx, gy, np.ones_like(h)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    cv2.imwrite('../../textures/fire/char_nor.png', ((N * .5 + .5) * 255).astype(np.uint8)[..., ::-1])

if __name__ == '__main__':
    k = Kit(17); masonry(k); logs(k); coals(k); iron(k); k.write('../../models/hearth.glb'); k = Kit(23); pit(k); k.write('../../models/firepit.glb'); char_textures()
