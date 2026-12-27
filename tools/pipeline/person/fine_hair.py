"""Hair for the finer version of her: the same loose ponytail, in many more and much narrower locks, with volume and a soft edge.

Three things are made. The locks (person_hairfine) are strips of painted strands in layers, close and dark below, loose and lighter
on top. The strands (person_strands) are single hairs: down at the hairline, wisps at the temples and nape, and flyaways. The game
leaves those out when her head is small in the picture. The cap (person_scalpfine) is a dark skin under both."""
import math, numpy as np
from body import INDEX, NAMES
from clothes import unit, normals, compact, catmull_clark
from outfit import Part
from hair import Skull, TAIL
from scipy.spatial import cKDTree

# A little lower at the temples than in hair.py, and never straight
EDGE = ([0, .20, .42, .62, .80, .95, 1.06, 1.13, 1.27, 1.37, 1.58, 1.72, 1.82, 2.1, 2.5, math.pi], [.405, .412, .410, .378, .290, .06, -.24, -.43, -.47, -.33, -.32, -.62, -.76, -.86, -.88, -.80])
def edge(a): a = np.asarray(a); return np.interp(np.abs(a), *EDGE) + .014 * np.sin(a * 5.3 + .8) * np.clip(1.1 - np.abs(a), 0, 1)
def hairline(D):
    az = np.arctan2(D[:, 0], D[:, 2]); el = np.arcsin(np.clip(D[:, 1], -1, 1)); return el - edge(az) + .010 * np.sin(az * 23) + .007 * np.sin(az * 41)
def at(az, el): return np.stack([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)], -1)

class Locks:
    """Collects strips of one length of points each, all worked out together."""
    def __init__(s): s.P, s.N, s.w, s.ux, s.rnd, s.loose, s.taper, s.W, s.t = ([] for _ in range(9))
    def add(s, P, N, w, ux, rnd, loose, W, taper=(.3, .6), t=None): s.P.append(P); s.N.append(N); s.w.append(w); s.ux.append(ux); s.rnd.append(rnd); s.loose.append(loose); s.W.append(W); s.taper.append(taper); s.t.append(np.linspace(0, 1, len(P)) if t is None else t)
    def part(s, name):
        V, NN, UV, C, F, WW, k = [], [], [], [], [], [], 0
        for P, N, w0, ux, rnd, loose, tp, W, tt in zip(s.P, s.N, s.w, s.ux, s.rnd, s.loose, s.taper, s.W, s.t):
            n = len(P); t = np.linspace(0, 1, n); T = unit(np.gradient(P, axis=0)); S = unit(np.cross(T, N)); w = w0 * np.clip(tp[0] + t / .16, 0, 1) * np.clip(tp[1] + (1 - t) / .30, 0, 1); q = unit(np.cross(S, T)); q *= np.sign((q * N).sum(1))[:, None]
            # Each lock is a little rounded: its edges turn away
            V += [P - S * w[:, None], P + S * w[:, None]]; q = unit(q * .35 + N * .65); NN += [unit(q - S * .22), unit(q + S * .22)]; UV += [np.c_[np.full(n, ux + .004), tt], np.c_[np.full(n, ux + .121), tt]]; C += [np.c_[tt, np.full(n, rnd), np.full(n, loose), np.ones(n)]] * 2
            i = np.arange(n - 1); F.append(np.stack([i, i + 1, n + i + 1, n + i], 1) + k); k += 2 * n; WW += [W, W]
        return Part(name, np.vstack(V), np.vstack(F), np.vstack(UV), np.vstack(WW), np.vstack(C), N=np.vstack(NN))

def build(b, seed=11):
    rng = np.random.default_rng(seed); K = Skull(b); L = Locks(); nb = len(NAMES); H = INDEX['head']; hold = np.zeros(nb + TAIL); hold[H] = 1
    tie = K.on(unit(np.array([[0, -.30, -1.0]])), .020)[0]; e = unit(tie - K.c); back = unit(np.array([0, -.62, -.78])); part_x = .16
    n = 16000; i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); th = math.pi * (1 + 5 ** .5) * i; D = np.c_[np.sin(ph) * np.cos(th), np.cos(ph), np.sin(ph) * np.sin(th)]; g = hairline(D); keep = g > 0; D, g = D[keep], g[keep]; o = rng.permutation(len(D)); D, g = D[o], g[o]
    # Neighbouring hairs gather into bigger locks that share a lift, a bend and a shade
    seeds = unit(rng.normal(0, 1, (260, 3))); gather = cKDTree(seeds); G_lift, G_wave, G_tone = np.clip(rng.normal(0, .7, 260), -1, 1), rng.uniform(0, 6.3, 260), rng.normal(0, 1, 260)
    def comb(d, h, lift, wave, m=21, loose=0.):
        """From the root over the head and in to the tie. h: how high it lies; lift: how full it stands over the crown."""
        a = unit(d); ang = math.acos(np.clip(a @ e, -1, 1)); s = math.sin(ang)
        if s < 1e-3: return None
        t = np.linspace(0, 1, m); G = (np.sin((1 - t) * ang)[:, None] * a + np.sin(t * ang)[:, None] * e) / s; k = gather.query(a)[1]
        side = math.tanh((a[0] - part_x * max(a[2], 0)) / .13); front = np.clip(a[2] + .15, 0, 1) * np.clip(a[1] - .1, 0, 1); G = unit(G + np.outer(np.sin(np.pi * t) * front * .66, [side, -.10, .10]))
        az, el = np.arctan2(np.abs(G[:, 0]), G[:, 2]), np.arcsin(np.clip(G[:, 1], -1, 1)); over = np.interp(az, [1., 1.22, 1.58, 1.70, 1.80], [-1.2, -.33, -.25, -.40, -1.2]); el = el + (np.maximum(el, over) - el) * np.clip(t / .3, 0, 1) ** .7; G = at(az * np.sign(G[:, 0] + 1e-9), el)
        # Fullness: it stands up from the hairline, rounds over the crown and is drawn in again at the tie
        full = np.sin(np.pi * np.clip(t * .94 + .06, 0, 1)) ** .85; top = np.clip(a[1] + .35, 0, 1) * (.75 + .25 * np.clip(a[2], 0, 1)); hh = .0012 + h * full + lift * (1 + .20 * G_lift[k]) * full * top + wave * np.sin(t * 7.5 + G_wave[k] + rng.normal(0, .5)) * np.sin(np.pi * t) + loose * np.sin(np.pi * t) ** 2
        hh = hh * (1 - t ** 5) + .012 * t ** 5; q = np.sin(t * 6 + G_wave[k] * 2) * .010 * np.sin(np.pi * t); P = K.on(unit(G + np.outer(q, np.cross(a, e))), hh); out = unit(P - K.c)
        spread = np.clip(rng.normal(0, 1, 3), -1.4, 1.4) * [.0062, .0062, .002] - back * -.004; z = np.clip((t - .70) / .30, 0, 1)[:, None] ** 1.4; P = P * (1 - z) + (tie + spread) * z; return P, unit(out * (1 - z * .3) - back * z * .1)
    tone = lambda d, m, s: float(np.clip(rng.normal(m, s) + .10 * G_tone[gather.query(unit(d))[1]], 0, 1)); slot = lambda: rng.integers(0, 6) / 8; wisp = lambda: rng.integers(6, 8) / 8
    W15 = np.tile(hold, (21, 1))
    #               count  height  half-width  lift   wave   shade  loose
    for lay, (cnt, h, w, lift, wave, sh, lo) in enumerate(((760, .0020, .0088, .0095, 0, .30, 0), (1500, .0058, .0056, .0128, .0011, .46, .16), (1250, .0092, .0036, .0150, .0018, .52, .28), (420, .0112, .0024, .0165, .0028, .58, .50))):
        pick = np.linspace(0, len(D) - 1, cnt).astype(int); pick = pick if lay else np.argsort(g)[pick]
        for k in pick:
            near = math.acos(np.clip(D[k] @ e, -1, 1))
            if lay and near < .85 and rng.uniform() > (.30 if D[k][1] > e[1] else .85): continue
            r = comb(D[k] + rng.normal(0, .010, 3), h + rng.uniform(-.0010, .0014), lift * np.clip(.30 + g[k] / .22, .3, 1), wave)
            if r is None: continue
            L.add(r[0], r[1], w * rng.uniform(.75, 1.25) * np.clip(near / .8, .45, 1) * np.clip(.40 + g[k] / .20, .40, 1), slot(), tone(D[k], sh, .10), lo, W15, (.55 if lay == 0 and g[k] > .18 else .05, .28))
    # Along the front the locks narrow to almost nothing, in rows that thin toward the face
    for a in np.repeat(np.linspace(-1.38, 1.38, 520), 3) + rng.normal(0, .004, 1560):
        d = at(a, edge(a) + abs(rng.normal(0, .030)) - .008); r = comb(d, .0022 + rng.uniform(0, .0028), .0085, .0008); L.add(r[0], r[1], rng.uniform(.0011, .0024), wisp(), tone(d, .44, .10), .2, W15, (.06, .28))
    # Where the locks part they fan away from each other, and the cap would show between them: more of them start along that line
    was = rng.bit_generator.state
    for u in np.repeat(np.linspace(.04, 1.0, 110), 6):
        z = math.cos(u * 1.25 + .28); d = unit(np.array([part_x * max(z, 0) + rng.normal(-.02, .075), math.sqrt(max(1 - z * z, .02)), z])); g0 = float(hairline(d[None])[0])
        if g0 < .06: continue
        r = comb(d, rng.uniform(.0030, .0080), .0125 * np.clip(.30 + g0 / .22, .3, 1), .0010)
        if r is not None: L.add(r[0], r[1], rng.uniform(.0040, .0070), slot(), tone(d, .44, .08), .14, W15, (.05, .28))
    rng.bit_generator.state = was
    # The tail: fuller, in waves, and longer than its bones
    J = [tie]; ln = .27; drop = unit(np.array([0, -.80, -.60])); p = tie.copy()
    for k in range(TAIL): p = p + drop * ln / TAIL; drop = unit(drop + np.array([0, -.35, .14])); J.append(p.copy())
    J = np.array(J); cum = np.linspace(0, 1, TAIL + 1); far = 1.34; JJ = np.vstack([J, J[-1] + unit(J[-1] - J[-2] + [0, -.006, .001]) * ln * (far - 1)]); cc = np.r_[cum, far]; cen = lambda t: np.stack([np.interp(t, cc, JJ[:, q]) for q in range(3)], 1)
    def tailw(t): x = np.clip(np.clip(t, 0, 1) * TAIL, 0, TAIL - 1e-3) - .5; w = np.zeros((len(t), nb + TAIL)); i0 = np.clip(np.floor(x).astype(int), 0, TAIL - 1); i1 = np.clip(i0 + 1, 0, TAIL - 1); f = np.where(x < 0, 0, np.clip(x - np.floor(x), 0, 1)); w[np.arange(len(t)), nb + i0] += 1 - f; w[np.arange(len(t)), nb + i1] += f; k = np.clip(1 - t / .10, 0, 1); w *= (1 - k)[:, None]; w[:, H] += k; return w
    curls = rng.uniform(0, 6.3, 14)
    for k in range(1250):
        m = 16; end = float(np.clip(rng.normal(1.17, .11), .8, far)) if k % 4 else rng.uniform(.5, 1.0); t = np.linspace(-.03, end, m); a = rng.uniform(0, 2 * math.pi); q = rng.uniform(.10, 1) ** .55; tc = np.clip(t, 0, far); c = int(a / 6.2832 * 14) % 14
        rad = q * np.interp(tc, [0, .05, .18, .45, .80, 1.05, far], [.0135, .0165, .0315, .0375, .0335, .0220, .0070]); a2 = a + .5 * tc * math.sin(a * 3 + 1) + tc * .7; wv = .0065 * np.sin(tc * 9.5 + curls[c] + rng.normal(0, .35)) * np.clip(tc * 1.4, 0, 1); T = unit(np.gradient(cen(tc), axis=0) + [0, -1e-6, 0]); X = np.array([1., 0, 0]); Y = unit(np.cross(T, X))
        O = X * np.cos(a2)[:, None] * 1.14 + Y * np.sin(a2)[:, None] * .80; sway = np.outer(.0045 * np.sin(tc * 6 + 1.) * tc, X); P = cen(tc) + O * (rad + wv)[:, None] + sway + T * (t - tc)[:, None] * ln
        L.add(P, unit(O + 1e-9), rng.uniform(.0022, .0052), slot() if k % 3 else wisp(), float(np.clip(rng.normal(.36 + .22 * q, .10), 0, 1)), .45 + .4 * q, tailw(t), (.8, .10), np.clip(t / end, 0, 1))
    out = L.part('hairfine'); out.tail = J
    return out, K, J, comb, D, g

def strands(b, K, comb, D, g, hairs, seed=23):
    """Single hairs. The hairs function is build.hairs: root, way, bend, length and half-width of each."""
    rng = np.random.default_rng(seed); F = np.unique(b.group('body')[0]); skin_ = F[(b.V[F][:, 1] > 1.46)]; near_ = cKDTree(b.V[skin_])
    def follow(p): q, i = near_.query(p, k=4); w = 1 / (q + 5e-4) ** 2; return skin_[i], w / w.sum(1, keepdims=True)
    hue = lambda k, m=1.: np.array([.200, .118, .072]) * m * rng.uniform(.45, 1.55, (k, 1)) * (1 + rng.normal(0, .05, (k, 3))); P = []
    def lie(d, k):
        p = K.on(d, .0); az = np.arctan2(d[:, 0], d[:, 2]); el = np.arcsin(np.clip(unit(d)[:, 1], -1, 1)); n = unit(np.cross(K.on(at(az, el + .01), 0.) - p, K.on(at(az + .01, el), 0.) - p)); return p, n * np.sign((n * d).sum(1))[:, None], az
    # Down: fine short hairs that thin out over the forehead and temples, combed back with the rest
    k = 5200; a = rng.uniform(-1.40, 1.40, k); d = at(a, edge(a) + .016 - np.abs(rng.normal(0, .029, k))); p, n, az = lie(d, k); low = np.clip((edge(a) - np.arcsin(np.clip(d[:, 1], -1, 1))) / .07, 0, 1); side = np.sign(az - .16); front = np.clip(np.cos(az), 0, 1)
    way = np.c_[side * front * .75, .55 * front + .12, -np.ones(k)] + rng.normal(0, .15, (k, 3)); way = unit(way - n * (way * n).sum(1)[:, None]) + n * rng.uniform(.05, .22, k)[:, None]; P.append(hairs('d', b, p - n * .0002, way, -n * .20, rng.uniform(.009, .024, k) * (1 - .62 * low), rng.uniform(.000034, .000060, k) * (1 - .35 * low), follow(p), hue(k, 1.1)))
    # A few loose locks at each temple, falling in front of the ear in a long curve
    Q = []
    for sg, k, m in ((1, 96, 3), (-1, 66, 2)):
        for lock in range(m):
            o = np.array([sg * (.800 + .035 * lock), .150 - .11 * lock, .60 - .060 * lock]); far = (.105, .078, .058)[lock] * (1.08 if sg > 0 else .94); bow, turn = rng.uniform(.0085, .0125), rng.uniform(.010, .016)
            for _ in range(k // m):
                p = K.on(unit((o + rng.normal(0, .010, 3))[None]), .001)[0]; r = np.linspace(0, 1, 18); L = far * rng.uniform(.62, 1.06); s = rng.normal(0, 1, 3); fan = r ** 1.5 * .0045
                Q.append((p + np.c_[sg * (bow * np.sin(np.pi * np.minimum(r * 1.05, 1)) + .0030 * np.sin(r * 7 + lock)) + s[0] * fan, -L * (r - .10 * np.sin(np.pi * r)), turn * np.sin(r * 3.6) - .010 * r ** 2 + s[1] * fan], rng.uniform(.000040, .000068)))
    P.append(curves(b, Q, hue(len(Q), 1.1)))
    # Flyaways: hairs of the top layer that stand a little off it, and the short ones that never reach the tie
    V, Q = [], []
    for j in rng.choice(len(D), 900, replace=False):
        r = comb(D[j], .0105 + rng.uniform(0, .003), .0155, .003, m=17, loose=rng.uniform(.001, .0085))
        if r is None: continue
        s = rng.integers(0, 5); f = min(17, s + rng.integers(6, 13)); V.append((r[0][s:f], rng.uniform(.000028, .000050)))
    P.append(curves(b, V, hue(len(V), 1.25)))
    # The nape: too short for the tie
    k = 260; a = np.sign(rng.uniform(-1, 1, k)) * rng.uniform(1.9, 3.1, k); d = at(a, edge(a) + rng.uniform(-.01, .06, k)); p, n, _ = lie(d, k); P.append(hairs('n', b, p, np.c_[-np.sign(p[:, 0]) * .2, -np.ones(k) * .45, np.zeros(k)] + rng.normal(0, .18, (k, 3)) + n * .30, np.c_[np.zeros(k), -np.ones(k) * .35, np.zeros(k)] + rng.normal(0, .12, (k, 3)), rng.uniform(.014, .042, k), rng.uniform(.000032, .000050, k), follow(p), hue(k)))
    return P
def curves(b, V, tones):
    """Hairs along given curves, that turn with her head."""
    m = 14; A, N, F, UV, C = [], [], [], [], []; f = np.array([(j, m + j, m + 1 + j, j + 1) for j in range(m - 1)])
    for i, ((P, w), t) in enumerate(zip(V, tones)):
        s = np.linspace(0, len(P) - 1, m); Q = np.stack([np.interp(s, np.arange(len(P)), P[:, q]) for q in range(3)], 1); T = unit(np.gradient(Q, axis=0)); O = unit(Q - [0, 1.60, .035]); S = unit(np.cross(T, O)); r = np.linspace(0, 1, m); ww = (w * np.clip(.2 + r * 8, 0, 1) * (1 - r ** 3 * .9))[:, None]
        A += [Q - S * ww, Q + S * ww]; N += [O, O]; UV += [np.c_[r, np.zeros(m)], np.c_[r, np.ones(m)]]; C += [np.c_[np.tile(t, (2 * m, 1)), np.tile(np.clip(ww[:, 0] / 1e-4, 0, 1), 2)]]; F.append(f + i * 2 * m)
    n = len(V) * 2 * m; W = np.zeros((n, len(NAMES))); W[:, INDEX['head']] = 1; return Part('f', np.vstack(A), np.vstack(F), np.vstack(UV), W, np.vstack(C), N=np.vstack(N))
def shell(b, K):
    """The cap under it all, a little under the lowest locks and shaded at its edge."""
    F = b.F[b.G == 'body']; f, V, W = compact(F[b.V[F].mean(1)[:, 1] > 1.42], b.V, b.W)
    for _ in range(2): V, f, W = catmull_clark(V, f, W)
    d = unit(V - K.c); g = hairline(d); ear = (np.abs(V[:, 0]) > .064) & (V[:, 1] < 1.578) & (V[:, 1] > 1.48) & (np.abs(V[:, 2] - .038) < .024); keep = (g[f].min(1) > .105) & ~ear[f].any(1); f, V, W, g = compact(f[keep], V, W, g); N = normals(V, f); d = unit(V - K.c); rise = np.clip((g - .105) / .30, 0, 1); V = V + N * (.0010 + .0085 * rise * np.clip(d[:, 1] + .4, 0, 1))[:, None]
    tone = np.ones((len(V), 4)); tone[:, :3] = (.92 + .08 * rise)[:, None]; return Part('scalpfine', V, f, np.c_[np.arctan2(d[:, 0], -d[:, 2]) * .1, V[:, 1]], W, tone)
