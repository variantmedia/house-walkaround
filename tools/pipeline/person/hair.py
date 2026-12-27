"""Hair: thousands of narrow strips combed back over the scalp to a low tie, a loose tail, and strands that got away.

Strips follow guide curves. On the head they hug a smooth skull; the tail hangs from the tie and has bones of its own,
so it swings. Each strip carries, in its colour, how far from the root it is, a shade of its own and how loose it is."""
import math, numpy as np
from body import Body, INDEX, NAMES
from clothes import unit, normals, compact, catmull_clark, smooth, edges
from outfit import Part
from scipy.spatial import cKDTree

TAIL = 6         # bones in the tail
class Skull:
    """The head as a direction field about its middle: how far out the skin is in any direction."""
    def __init__(s, b):
        F = b.F[b.G == 'body']; c = b.V[F].mean(1); F = F[c[:, 1] > 1.40]; f, V = compact(F, b.V); V, f = catmull_clark(V, f); s.c = np.array([0, 1.60, .035])
        ear = (np.abs(V[:, 0]) > .066) & (V[:, 1] < 1.580) & (V[:, 1] > 1.50) & (np.abs(V[:, 2] - .038) < .026); V = V[~ear]; s.V = V; s.d = unit(V - s.c); s.r = np.linalg.norm(V - s.c, axis=1); s.t = cKDTree(s.d)
    def radius(s, D): d, i = s.t.query(D, k=8); w = 1 / (d + .02) ** 2; return (s.r[i] * w).sum(1) / w.sum(1)
    def on(s, D, h): D = unit(D); return s.c + D * (s.radius(D) + h)[:, None]
    def push(s, P, h):
        """Keeps points at least h above the skin."""
        q = P - s.c; r = np.linalg.norm(q, axis=1); D = q / r[:, None]; m = s.radius(D) + h; return s.c + D * np.maximum(r, m)[:, None]

# Height of the hairline round the head: forehead, temple, the sideburn in front of the ear, over it, behind it, nape
EDGE = ([0, .35, .62, .80, .95, 1.06, 1.13, 1.27, 1.37, 1.60, 1.80, 2.1, 2.5, math.pi], [.500, .492, .445, .335, .05, -.26, -.44, -.47, -.33, -.31, -.50, -.74, -.80, -.77])
def hairline(D):
    """Is this direction from the middle of the head under hair? Positive inside, in rough radians."""
    az = np.arctan2(D[:, 0], D[:, 2]); el = np.arcsin(np.clip(D[:, 1], -1, 1)); a = np.abs(az)
    edge = np.interp(a, *EDGE); return el - edge + .015 * np.sin(az * 23) + .010 * np.sin(az * 41)

def strip(P, N, w0, uvx, rnd, loose, wide, taper=(.35, .55)):
    """A flat ribbon along P, facing N."""
    n = len(P); T = unit(np.gradient(P, axis=0)); S = unit(np.cross(T, N)); t = np.linspace(0, 1, n); w = w0 * np.clip(taper[0] + t / .18, 0, 1) * np.clip(taper[1] + (1 - t) / .22, 0, 1); V = np.vstack([P - S * w[:, None], P + S * w[:, None]])
    UV = np.vstack([np.c_[np.full(n, uvx), t], np.c_[np.full(n, uvx + wide), t]]); C = np.tile(np.c_[t, np.full(n, rnd), np.full(n, loose), np.ones(n)], (2, 1)); F = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]; q = unit(np.cross(S, T)); q = q * np.sign((q * N).sum(1))[:, None]; return V, np.vstack([q, q]), UV, C, np.array(F), t

def build(b, seed=5):
    rng = np.random.default_rng(seed); K = Skull(b); parts = []; W = []; H = INDEX['head']; nb = len(NAMES)
    tie = K.on(unit(np.array([[0, -.30, -1.0]])), .020)[0]; back = unit(np.array([0, -.62, -.78]))
    # Roots spread evenly over the scalp
    n = 9000; i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); th = math.pi * (1 + 5 ** .5) * i; D = np.c_[np.sin(ph) * np.cos(th), np.cos(ph), np.sin(ph) * np.sin(th)]; g = hairline(D); D, g = D[g > 0], g[g > 0]; order = rng.permutation(len(D)); D, g = D[order], g[order]
    part_x = .16         # she parts it a little to her left
    def comb(d, h, lift, wave):
        """From the root, over the skull and in to the tie."""
        m = 13; t = np.linspace(0, 1, m); a = unit(d); e = unit(tie - K.c); ang = math.acos(np.clip(a @ e, -1, 1)); s = np.sin(ang)
        if s < 1e-3: return None
        G = (np.sin((1 - t) * ang)[:, None] * a + np.sin(t * ang)[:, None] * e) / s
        # Off the parting the hair first falls sideways, then sweeps back over the tops of the ears
        side = 1.0 if a[0] > part_x * max(a[2], 0) else -1.0; front = np.clip(a[2] + .15, 0, 1) * np.clip(a[1] - .1, 0, 1); G = G + np.outer(np.sin(np.pi * t) * front * .62, [side, -.12, .10]); G = unit(G)
        # Hair from in front of the ears goes up and over them
        az, el = np.arctan2(np.abs(G[:, 0]), G[:, 2]), np.arcsin(np.clip(G[:, 1], -1, 1)); over = np.interp(az, [1.0, 1.22, 1.6, 1.88, 2.15], [-1.2, -.33, -.25, -.33, -1.2]); el = el + (np.maximum(el, over) - el) * np.clip(t / .3, 0, 1) ** .7; G = np.c_[np.sin(az) * np.cos(el) * np.sign(G[:, 0] + 1e-9), np.sin(el), np.cos(az) * np.cos(el)]
        hh = h * np.sin(np.pi * np.clip(t * 1.05 + .06, 0, 1)) ** .45 + lift * np.sin(np.pi * np.clip(t, 0, 1)) ** 1.2 * np.clip(a[1] + .3, 0, 1); hh = hh * (1 - t ** 4) + .012 * t ** 4 + wave * np.sin(t * 9 + a[0] * 9 + rng.uniform(-.7, .7)) * np.sin(np.pi * t); P = K.on(G, hh); o = unit(P - K.c)
        spread = rng.normal(0, 1, 3) * [.012, .010, .004]; k = np.clip((t - .72) / .28, 0, 1)[:, None] ** 1.5; P = P * (1 - k) + (tie + spread) * k; return P, unit(o * (1 - k * .3) - back * k * .1)
    def add(P, N, w, ux, rnd, loose, wide, WW, taper=(.35, .55)): v, nn, uv, c, f, t = strip(P, N, w, ux, rnd, loose, wide, taper); parts.append((v, nn, uv, c, f)); W.append(np.vstack([WW, WW]))
    head = np.zeros(nb + TAIL); head[H] = 1
    slot = lambda: rng.integers(0, 6) / 8
    # Three layers: a close dark one that covers the scalp, the body of the hair, and a sparse top
    for lay, (cnt, h, w, wd) in enumerate(((620, .0035, .0105, .125), (900, .0085, .0085, .125), (330, .0125, .0062, .125))):
        sel = np.linspace(0, len(D) - 1, cnt).astype(int) if lay else np.argsort(g)[np.linspace(0, len(D) - 1, cnt).astype(int)]
        for k in sel:
            r = comb(D[k] + rng.normal(0, .012, 3), h + rng.uniform(-.0012, .0018) - .0025 * (g[k] < .1), .012 if lay else .009, .0016 * lay)
            near = math.acos(np.clip(D[k] @ unit(tie - K.c), -1, 1))
            if r is None or (lay and near < .95 and rng.uniform() > .25): continue
            add(r[0], r[1], w * rng.uniform(.8, 1.2) * np.clip(near / .8, .45, 1) * np.clip(.35 + g[k] / .16, .35, 1), slot(), np.clip(rng.normal(.45 if lay else .2, .18), 0, 1), .15 * lay, wd, np.tile(head, (len(r[0]), 1)), (.75 if g[k] > .16 else .04, .8) if not lay else (.06, .8))
    # The front edge: finer hair along the hairline so it has no hard border
    az = np.repeat(np.linspace(-1.36, 1.36, 450), 2) + rng.normal(0, .004, 900)
    for a in az:
        el = np.interp(abs(a), *EDGE) + rng.normal(-.004, .030); d = np.array([math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el)]); r = comb(d, .0035 + rng.uniform(0, .003), .009, .001); add(r[0], r[1], .0020 * rng.uniform(.6, 1.3), rng.integers(6, 8) / 8, np.clip(rng.normal(.45, .15), 0, 1), .2, .125, np.tile(head, (len(r[0]), 1)), (.1, .8))
    # Down along the edge: short soft hairs that never reach the tie
    for a in rng.uniform(-1.42, 1.42, 420):
        el = np.interp(abs(a), *EDGE) + rng.normal(-.020, .022); d = np.array([math.sin(a) * math.cos(el), math.sin(el), math.cos(a) * math.cos(el)]); r = comb(d + rng.normal(0, .02, 3), .0016, .003, .002); e = rng.integers(3, 6); P = r[0][:e + 1]; t = np.linspace(0, e, 7); P = np.stack([np.interp(t, np.arange(e + 1), P[:, q]) for q in range(3)], 1); add(P, unit(P - K.c), .0011 * rng.uniform(.6, 1.2), rng.integers(6, 8) / 8, np.clip(rng.normal(.75, .15), 0, 1), .55, .125, np.tile(head, (7, 1)), (.3, .05))
    # The tail
    J = [tie]; ln = .27; drop = unit(np.array([0, -.80, -.60])); p = tie.copy()
    for k in range(TAIL): p = p + drop * ln / TAIL; drop = unit(drop + np.array([0, -.35, .14])); J.append(p.copy())
    J = np.array(J); cum = np.linspace(0, 1, TAIL + 1); cen = lambda t: np.stack([np.interp(t, cum, J[:, q]) for q in range(3)], 1)
    def tailw(t): x = np.clip(t * TAIL, 0, TAIL - 1e-3) - .5; w = np.zeros((len(t), nb + TAIL)); i0 = np.clip(np.floor(x).astype(int), 0, TAIL - 1); i1 = np.clip(i0 + 1, 0, TAIL - 1); f = np.clip(x - np.floor(x), 0, 1); f = np.where(x < 0, 0, f); w[np.arange(len(t)), nb + i0] += 1 - f; w[np.arange(len(t)), nb + i1] += f; k = np.clip(1 - t / .10, 0, 1); w *= (1 - k)[:, None]; w[:, H] += k; return w
    for k in range(560):
        m = 12; end = np.clip(rng.normal(.93, .10), .55, 1.08) if k % 5 else rng.uniform(.45, .85); t = np.linspace(-.03, end, m); a = rng.uniform(0, 2 * math.pi); q = rng.uniform(.25, 1) ** .5; tc = np.clip(t, 0, 1)
        rad = q * np.interp(tc, [0, .06, .22, .5, .8, 1], [.0135, .0155, .0265, .029, .021, .009]); a2 = a + .55 * tc * math.sin(a * 3 + 1) + tc * .5; wv = .0045 * np.sin(tc * 11 + a * 2) * tc; T = unit(np.gradient(cen(tc), axis=0) + [0, -1e-6, 0]); X = np.array([1., 0, 0]); Y2 = unit(np.cross(T, X)); o = X * np.cos(a2)[:, None] * 1.12 + Y2 * np.sin(a2)[:, None] * .86; P = cen(tc) + o * (rad + wv)[:, None] + T * (t - tc)[:, None] * ln
        add(P, unit(o), rng.uniform(.0045, .0085), slot(), np.clip(rng.normal(.35 + .3 * q, .17), 0, 1), .5 + .4 * q, .125, tailw(t), (.8, .25))
    # Strands that got away: at the temples, in front of the ears, at the nape, and a halo of flyaways
    def free(root, dirs, n_, length, width, curl, out, bone=None):
        for _ in range(n_):
            r0 = root + rng.normal(0, .006, 3); m = 22; t = np.linspace(0, 1, m); L = length * rng.uniform(.75, 1.15); d = unit(np.asarray(dirs, float) + rng.normal(0, .10, 3)); P = [r0]
            for j in range(m - 1): d = unit(d + np.array([0, -.16, 0]) + curl * .55 * np.array([math.sin(j * .41 + _), 0, math.cos(j * .41 + _ * 1.3)])); P.append(P[-1] + d * L / (m - 1))
            P = K.push(np.array(P), out * (.3 + t)); P = np.vstack([P[:1], (P[:-2] + 2 * P[1:-1] + P[2:]) / 4, P[-1:]]); P = np.vstack([P[:1], (P[:-2] + 2 * P[1:-1] + P[2:]) / 4, P[-1:]]); add(P, unit(P - K.c), width * rng.uniform(.7, 1.2), rng.integers(6, 8) / 8, np.clip(rng.normal(.6, .15), 0, 1), 1.0, .125, np.tile(head, (m, 1)), (.5, .15))
    for sg in (-1, 1):
        q = K.on(unit(np.array([[sg * .80, .36, .62]])), .004)[0]; free(q, (sg * .30, -.35, .42), 8 if sg > 0 else 6, .150 if sg > 0 else .115, .00115, .11, .003)
        q = K.on(unit(np.array([[sg * .84, -.36, .36]])), .003)[0]; free(q, (sg * .1, -.9, .15), 7, .045, .0009, .12, .002)
        q = K.on(unit(np.array([[sg * .42, -.86, -.78]])), .002)[0]; free(q, (sg * .05, -1, -.05), 6, .034, .0016, .14, .002)
    for k in rng.choice(len(D), 170, replace=False):
        r = comb(D[k], .013, .013, .003); P = r[0] + np.outer(np.sin(np.pi * np.linspace(0, 1, 13)) ** 2, unit(D[k]) * rng.uniform(.002, .009)); e = rng.integers(8, 13); add(P[:e], r[1][:e], .0022, rng.integers(6, 8) / 8, .8, .9, .125, np.tile(head, (e, 1)), (.2, .1))
    n = np.cumsum([0] + [len(p[0]) for p in parts]); V, N, UV, C = (np.vstack([p[i] for p in parts]) for i in range(4)); F = np.vstack([p[4] + o for p, o in zip(parts, n)]); WW = np.vstack(W)
    out = Part('hair', V, F, UV, WW, C, N=N); out.tail = J
    # The tie: a soft band, dark
    m, r1 = 20, .0125; T = unit(J[1] - J[0]); X = np.array([1., 0, 0]); Y2 = unit(np.cross(T, X)); R, F2 = [], []
    for i in range(m):
        for j in range(8): u, v = 2 * math.pi * i / m, 2 * math.pi * j / 8; o = X * math.cos(u) + Y2 * math.sin(u); R.append(tie + T * (.006 + .006 * math.sin(v)) + o * (r1 + .0045 + .0042 * math.cos(v) + .0008 * math.sin(u * 9))); F2.append((i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) % m * 8 + (j + 1) % 8, (i + 1) % m * 8 + j))
    R, F2 = np.array(R), np.array(F2); c = R[F2].mean(1); nn = np.cross(R[F2[:, 1]] - R[F2[:, 0]], R[F2[:, 3]] - R[F2[:, 0]]); rc = c - tie - T * .006; ax = rc - T * (rc @ T)[:, None]; F2 = F2[:, ::-1] if (nn * (rc - unit(ax) * (r1 + .0045))).sum() < 0 else F2
    band = Part('tie', R, F2, np.c_[np.arange(len(R)) % 8 / 8, np.arange(len(R)) // 8 / m], np.tile(head, (len(R), 1))); return out, band, K

def shell(b, K):
    """A thin cap of hair colour under the strips, so no skin shows between them."""
    F = b.F[b.G == 'body']; f, V, W = compact(F[b.V[F].mean(1)[:, 1] > 1.42], b.V, b.W); V, f, W = catmull_clark(V, f, W); d = unit(V - K.c); g = hairline(d); ear = (np.abs(V[:, 0]) > .066) & (V[:, 1] < 1.576) & (V[:, 1] > 1.48) & (np.abs(V[:, 2] - .038) < .022); keep = (g[f].min(1) > .11) & ~ear[f].any(1); f, V, W, g = compact(f[keep], V, W, g); N = normals(V, f); V = V + N * .0018; tone = np.ones((len(V), 4)); tone[:, :3] = (.55 + .45 * np.clip((g - .1) / .25, 0, 1))[:, None]; d = unit(V - K.c); return Part('scalp', V, f, np.c_[np.arctan2(d[:, 0], -d[:, 2]) * .1, V[:, 1]], W, tone)

if __name__ == '__main__':
    h, t, K = build(Body()); print(len(h.V), len(h.F), 'tail', h.tail.round(3).tolist(), 'nan', np.isnan(h.V).any())
