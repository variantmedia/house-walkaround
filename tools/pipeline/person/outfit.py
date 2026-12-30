"""Finishes the draped clothes into parts ready to export: ribbed bands, seams, texture coordinates in metres, and boots."""
import math, pickle
import numpy as np
import soles
from body import Body, INDEX, NAMES, SRC
from clothes import *

SOLE = .024      # the boots lift her by this much
class Part:
    """A mesh with split texture seams: vertices are (position, uv) pairs. tone is a colour per vertex the shaders read."""
    def __init__(s, name, V, F, UV, W, tone=None, N=None, FUV=None):
        """F: quads or triangles into V. FUV: the same shape into UV when seams split them."""
        F = np.asarray(F); FUV = F if FUV is None else np.asarray(FUV)
        if N is None: N = normals(V, F)
        if F.shape[1] == 4: F, FUV = (np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]) for q in (F, FUV))
        key = np.stack([F.ravel(), FUV.ravel()], 1); u, i = np.unique(key, axis=0, return_inverse=True)
        s.name, s.src, s.V, s.N, s.UV, s.W, s.F = name, u[:, 0], V[u[:, 0]], N[u[:, 0]], UV[u[:, 1]], W[u[:, 0]], i.reshape(-1, 3)
        s.C = np.ones((len(s.V), 4)) if tone is None else tone[u[:, 0]]; s.shapes = {}
def join(name, *P):
    o = Part.__new__(Part); n = np.cumsum([0] + [len(p.V) for p in P]); o.name = name; o.F = np.vstack([p.F + k for p, k in zip(P, n)])
    for a in ('V', 'N', 'UV', 'W', 'C'): setattr(o, a, np.concatenate([getattr(p, a) for p in P]))
    o.shapes = {}; return o
def relax(W, F, times): return np.clip(smooth(W, F, times, keep=np.array([], int)), 0, 1)
def nearest(P, Q): 
    from scipy.spatial import cKDTree
    return cKDTree(Q).query(P)[1]

def band(name, ring, along, profile, W, rib, turns=None):
    """A ribbed band swept round a ring. profile: (distance along, distance out) pairs; along: unit vector per point."""
    n = len(ring); c = ring.mean(0); out = unit(ring - c - np.sum((ring - c) * along, 1, keepdims=True) * along); d = np.linalg.norm(np.roll(ring, -1, 0) - ring, axis=1); u = np.r_[0, np.cumsum(d)]
    V = np.vstack([ring + along * a + out * o for a, o in profile]); m = len(profile); v = np.r_[0, np.cumsum([math.hypot(p[0] - q[0], p[1] - q[1]) for p, q in zip(profile[1:], profile)])]
    UV = np.vstack([np.stack([u, np.full(n + 1, h)], 1) for h in v]); F, G = [], []
    for j in range(m - 1):
        for i in range(n): k = (i + 1) % n; F.append((j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i)); G.append((j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i))
    F, G = np.array(F), np.array(G); f = V[F].mean(1); g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 0]])
    q = int(np.argmax([p[1] + r[1] for p, r in zip(profile[1:], profile)])) * n        # the strip furthest out faces outward
    if np.sum(g[q:q + n] * out) < 0: F, G = F[:, ::-1], G[:, ::-1]
    tone = np.ones((len(V), 4)); tone[:, 0] = rib; return Part(name, V, F, UV, np.tile(W, (m, 1)), tone, FUV=G)

def panels(V, F, sleeve, b):
    """Texture coordinates in metres that run with the knitting: up the front and back, and along each sleeve."""
    UV = []; FUV = np.empty_like(F); base = 0; c = V[F].mean(1); C = np.array([0, 0, .015])
    def lay(sel, fn):
        nonlocal base
        f, vs = compact(F[sel], V)[:2]; UV.append(fn(vs)); FUV[sel] = f + base; base += len(vs)
    body = ~sleeve; front = c[:, 2] - C[2] > 0
    lay(body & front, lambda p: np.stack([np.arctan2(p[:, 0], np.maximum(p[:, 2] - C[2], 1e-3) + .03) * .165, p[:, 1]], 1))
    lay(body & ~front, lambda p: np.stack([-np.arctan2(p[:, 0], np.maximum(C[2] - p[:, 2], 1e-3) + .03) * .165, p[:, 1]], 1))
    for a, sg in (('l', 1), ('r', -1)):
        J = [b.J[INDEX[f'{n}_{a}']] for n in ('upperarm', 'forearm', 'hand')]; d1, d2 = unit(J[1] - J[0]), unit(J[2] - J[1]); l1 = np.linalg.norm(J[1] - J[0])
        def fn(p):
            t1 = (p - J[0]) @ d1; t2 = (p - J[1]) @ d2; k = np.clip((t1 - l1) / .06 + .5, 0, 1)[:, None]; ax = unit(d1 * (1 - k) + d2 * k); o = J[0] + d1 * np.minimum(t1, l1)[:, None]; o = np.where(t2[:, None] > 0, J[1] + d2 * np.maximum(t2, 0)[:, None], o)
            up = unit(np.array([sg * .75, .65, 0]) - ax * (ax @ np.array([sg * .75, .65, 0]))[:, None]); side = np.cross(ax, up); r = p - o
            return np.stack([np.arctan2((r * side).sum(1), (r * up).sum(1)) * .058, np.where(t2 > 0, l1 + t2, t1)], 1)
        sel = sleeve & (c[:, 0] * sg > 0); f, vs = compact(F[sel], V)[:2]; uv = fn(vs); q = uv[f]     # the seam runs under the arm
        wrap = np.ptp(q[:, :, 0], axis=1) > .18; far = wrap[:, None] & (q[:, :, 0] < 0); ids = {}; uv = list(uv); f = f.copy()
        for i, j in zip(*np.where(far)):
            v = f[i, j]
            if v not in ids: ids[v] = len(uv); uv.append(uv[v] + [2 * math.pi * .058, 0])
            f[i, j] = ids[v]
        UV.append(np.array(uv)); FUV[sel] = f + base; base += len(uv)
    return np.vstack(UV), FUV

def jumper_part(b, version=''):
    d = pickle.load(open(SRC + f'/jumper{version}.pkl', 'rb')); V, F, W, rest = d['V'], d['F'], d['W'], d['rest']
    for l, y in ((d['hem'], .862), (d['neck'], None), *((c, None) for c in d['cuffs'])): V[l] = even(V, l, 40, y=y)
    c, g = hips(b); body = W[:, ARM].sum(1) < .3; V[body, 1] = np.maximum(V[body, 1], HEM); around(V, body, c, g, np.clip((.880 - V[body, 1]) / .015, 0, 1))      # gathers sit on the band, not over it
    V[d['hem'], 1] = HEM; V = smooth(V, F, 1, amount=.35, keep=d['hem']); V, F, W, R = catmull_clark(V, F, W, rest); W = relax(W, F, 6); arm = W[:, ARM].sum(1)
    # Raglan sleeves meet the body along the armhole
    UV, FUV = panels(R, F, arm[F].mean(1) > .55, b); tone = np.ones((len(V), 4)); tone[:, 0] = 0
    P = [Part('jumper', V, F, UV, W, tone, FUV=FUV)]
    for l in loops(F):
        ring = respace(even(V, l, 20)); w = W[l][nearest(ring, V[l])]; m = ring[:, 1].mean(); n = len(ring)
        if m < .9: around(ring, slice(None), c, g, 1.0)
        for _ in range(12): w = w * .5 + (np.roll(w, 1, 0) + np.roll(w, -1, 0)) * .25
        if m > 1.2:      # a soft roll neck that folds over on itself
            c = ring.mean(0); tilt = np.tile(unit(np.array([0, 1, .30])), (n, 1)); ring = c + (ring - c) * np.array([.97, 1, .97])
            P.append(band('collar', ring, tilt, [(-.010, -.002), (0, .004), (.014, .000), (.030, -.004), (.042, -.003), (.049, .002), (.050, .008), (.044, .014), (.030, .0165), (.014, .017), (.004, .016), (-.001, .012), (.001, .007)], w, 1))
            if version: P[-1] = roll_neck(b, ring, w)
        elif m < .9: P.append(band('hem', ring, np.tile([0, -1., 0], (n, 1)), [(-.012, -.002), (-.004, .003), (.010, .004), (.030, .003), (.046, .002), (.054, .000), (.057, -.004), (.052, -.007), (.030, -.007)], w, 1))
        else:
            c = ring.mean(0); a = 'l' if c[0] > 0 else 'r'; ax = unit(b.J[INDEX['hand_' + a]] - b.J[INDEX['forearm_twist_' + a]])
            P.append(band('cuff', ring, np.tile(ax, (n, 1)), [(-.010, .000), (-.002, .004), (.010, .003), (.028, -.001), (.044, -.002), (.052, -.004), (.054, -.008), (.048, -.011), (.030, -.011)], w, 1))
    return join('jumper', *P)

def roll_neck(b, ring, w):
    """A roll neck that closes in on her neck as it rises, folds over and falls outside itself."""
    F = b.F[b.G == 'body']; q = b.V[np.unique(F)]; q = q[(np.abs(q[:, 0]) < .075) & (q[:, 2] < .085)]; hs = np.linspace(1.392, 1.462, 8); C, R = [], []
    for h in hs: k = q[np.abs(q[:, 1] - h) < .012]; k = k[k[:, 2] < np.percentile(k[:, 2], 99.5)]; c = np.array([0, h, (k[:, 2].min() + k[:, 2].max()) / 2]); C.append(c); R.append(girth(k, c, 0))
    c0 = ring.mean(0); a = np.arctan2(ring[:, 0] - c0[0], ring[:, 2] - c0[2]); probe = lambda c: np.c_[c[0] + np.sin(a), np.zeros(len(a)), c[2] + np.cos(a)]; near = np.array([r(probe(c)) for r, c in zip(R, C)]); up = unit(np.array([0, 1, .22])); V = []
    #         (up from the seam, off her neck)
    profile = [(-.012, .004), (-.004, .0045), (.006, .0045), (.018, .0045), (.032, .0045), (.044, .0048), (.052, .0055), (.0565, .0080), (.0575, .0115), (.0545, .0150), (.047, .0172), (.036, .0180), (.024, .0184), (.013, .0184), (.005, .0176), (.0015, .0150), (.003, .0115), (.012, .0095)]
    for h, off in profile:
        p = ring + up * h; y = p[:, 1].mean(); g = np.array([np.interp(y, hs, near[:, i]) for i in range(len(a))]) + off; cz = np.interp(y, hs, [c[2] for c in C]); hug = np.stack([np.sin(a) * g, p[:, 1], cz + np.cos(a) * g], 1); k = np.clip((h + .006) / .022, 0, 1); k = k * k * (3 - 2 * k)
        if off > .012: k = max(k, .80)
        V.append(p * (1 - k) + hug * k + (unit((ring - c0) * [1, 0, 1]) * (off - .0045)) * (1 - k))
    n = len(ring); m = len(profile); V = np.vstack(V); d = np.linalg.norm(np.roll(ring, -1, 0) - ring, axis=1); u = np.r_[0, np.cumsum(d)] * .86; v = np.r_[0, np.cumsum([math.hypot(p[0] - q_[0], p[1] - q_[1]) for p, q_ in zip(profile[1:], profile)])]
    UV = np.vstack([np.stack([u, np.full(n + 1, x)], 1) for x in v]); i, j = np.meshgrid(np.arange(n), np.arange(m - 1)); i, j = i.ravel(), j.ravel(); k = (i + 1) % n; F = np.stack([j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i], 1); G = np.stack([j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i], 1)
    f = V[F]; g = np.cross(f[:, 1] - f[:, 0], f[:, 3] - f[:, 0]); s = 11 * n
    if (g[s:s + n] * (f[s:s + n].mean(1) - c0) * [1, 0, 1]).sum() < 0: F, G = F[:, ::-1], G[:, ::-1]
    t = np.ones((len(V), 4)); return Part('collar', V, F, UV, np.tile(w, (m, 1)), t, FUV=G)

def jeans_part(b, version=''):
    d = pickle.load(open(SRC + f'/jeans{version}.pkl', 'rb')); V, F, W, rest = d['V'], d['F'], d['W'], d['rest']
    V[d['waist']] = even(V, d['waist'], 20, y=.955)
    for sg in (1, -1): s = (V[:, 0] * sg > 0) & (V[:, 1] < .2); q, g = ankle(b, sg); around(V, s, q, g, np.clip((.150 - V[s, 1]) / .03, 0, 1))
    V = smooth(V, F, 1, amount=.3); V, F, W, R = catmull_clark(V, F, W, rest); W = relax(W, F, 3); c = R[F].mean(1); UV, FUV, base = [], np.empty_like(F), 0; P = []
    for sg, a in ((1, 'l'), (-1, 'r')):
        J = [b.J[INDEX[f'{n}_{a}']] for n in ('thigh', 'calf', 'foot')]
        for fr in (1, -1):       # four panels, with seams down the inside and outside of each leg
            def axis(p): h = p[:, 1]; k = np.clip((J[0][1] - h) / (J[0][1] - J[1][1]), 0, 1)[:, None]; m = np.clip((J[1][1] - h) / (J[1][1] - J[2][1]), 0, 1)[:, None]; o = np.where(h[:, None] > J[1][1], J[0] + (J[1] - J[0]) * k, J[1] + (J[2] - J[1]) * m); return o
            o = axis(c); sel = (c[:, 0] * sg > 0) & ((c[:, 2] - o[:, 2]) * fr >= 0); f, vs = compact(F[sel], R)[:2]; o = axis(vs); r = vs - o; r[:, 2] *= fr
            u = np.arctan2(r[:, 0] * sg, np.maximum(r[:, 2], 1e-3) + .02) * .085
            UV.append(np.stack([u * sg * fr, vs[:, 1]], 1)); FUV[sel] = f + base; base += len(vs)
    # Nothing of the jeans is needed well above the jumper's hem
    seen = V[F][:, :, 1].min(1) < .895
    # tone: r = wear on thighs, knees and seat, g = how near a seam
    th = np.exp(-((R[:, 1] - .68) / .13) ** 2) * np.clip(R[:, 2] / .08, 0, 1) + .8 * np.exp(-((R[:, 1] - .47) / .06) ** 2) * np.clip(R[:, 2] / .08, 0, 1) + .55 * np.exp(-((R[:, 1] - .82) / .06) ** 2) * np.clip(-R[:, 2] / .06, 0, 1)
    tone = np.ones((len(V), 4)); tone[:, 0] = np.clip(th, 0, 1); tone[:, 1] = 0; P.append(Part('jeans', V, F[seen], np.vstack(UV), W, tone, N=normals(V, F), FUV=FUV[seen]))
    for l in loops(F):
        ring = respace(even(V, l, 20))
        if ring[:, 1].mean() > .5: continue
        k, g = ankle(b, np.sign(ring[:, 0].mean())); around(ring, slice(None), k, g, 1.0); w = W[l][nearest(ring, V[l])]; q = band('turnup', ring, np.tile([0, -1., 0], (len(ring), 1)), [(-.026, -.002), (-.025, .0035), (-.010, .004), (.004, .004), (.007, .002), (.006, -.001), (-.020, -.003)], w, 0); q.C[:, 0] = .35; q.C[:, 1] = 1; P.append(q)
    return join('jeans', *P)

def tube(name, P, r, W, tone, sides=6, vscale=1.):
    """A cord along points P."""
    P = np.asarray(P, float); T = unit(np.gradient(P, axis=0)); up = np.array([0, 1., 0]); V, UV, F = [], [], []; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    for p, t, l in zip(P, T, L):
        a = unit(np.cross(t, up) + 1e-6); c = np.cross(a, t)
        for k in range(sides + 1): q = 2 * math.pi * k / sides; V.append(p + (a * math.cos(q) + c * math.sin(q)) * r); UV.append((k / sides * .02, l * vscale))
    m = sides + 1
    for i in range(len(P) - 1):
        for k in range(sides): F.append((i * m + k, i * m + k + 1, (i + 1) * m + k + 1, (i + 1) * m + k))
    V = np.array(V); F = np.array(F); N = unit(V - np.repeat(P, m, 0)); q = V[F]; g = np.cross(q[:, 1] - q[:, 0], q[:, 3] - q[:, 0]); 
    if (g * N[F].mean(1)).sum() < 0: F = F[:, ::-1]
    return Part(name, V, F, np.array(UV), np.tile(W, (len(V), 1)), np.tile(tone, (len(V), 1)), N=N)

def boots_part(b):
    """Ankle boots shaped from the foot: a leather upper, a welted sole with a low heel, and laces."""
    from scipy.spatial import ConvexHull
    V, F, W = suit(b); c = V[F].mean(1); P = []
    for sg, a in ((1, 'l'), (-1, 'r')):
        f, v, w = cut(V, F, W, (c[:, 1] < .135) & (c[:, 0] * sg > 0)); v, f, w = catmull_clark(v, f, w); v = smooth(v, f, 5, amount=.5); N = normals(v, f); foot, ball = b.J[INDEX['foot_' + a]], b.J[INDEX['ball_' + a]]
        fwd = ball - foot; fwd[1] = 0; fwd = unit(fwd); side = np.cross([0, 1., 0], fwd); L = lambda p: np.stack([(p - foot) @ side, p[:, 1], (p - foot) @ fwd], 1)
        G = lambda q: foot * [1, 0, 1] + np.outer(q[:, 0], side) + np.outer(q[:, 1], [0, 1., 0]) + np.outer(q[:, 2], fwd)
        q = L(v + N * .0065); toe = np.clip((q[:, 2] - .10) / .10, 0, 1); q[:, 1] += .006 * toe; q[:, 2] += .006 * toe; q[:, 1] = np.maximum(q[:, 1], .0)      # room for the toes, flat underneath
        shaft = np.clip((q[:, 1] - .10) / .08, 0, 1); q[:, 0] *= 1 + .10 * shaft; q[:, 2] = np.where(shaft > 0, q[:, 2] * (1 + .06 * shaft), q[:, 2]); v = G(q)
        top = [l for l in loops(f)][0]; v[top] = even(v, top, 30, y=.128); v, f, w = catmull_clark(v, f, w); q = L(v); w = relax(w, f, 2); w[:, INDEX['calf_' + a]] *= np.clip((q[:, 1] - .05) / .1, 0, 1); w /= w.sum(1, keepdims=True)
        # Leather folds where the ankle and the toes bend
        n = normals(v, f); cre = .0016 * np.sin((q[:, 1] * 1.0 - q[:, 2] * .35) * 420) * np.exp(-((q[:, 1] - .10) / .025) ** 2) * np.clip((q[:, 2] + .01) / .05, 0, 1) + .0011 * np.sin(q[:, 2] * 520) * np.exp(-((q[:, 2] - .115) / .016) ** 2) * np.clip((q[:, 1] - .035) / .02, 0, 1); v = v + n * cre[:, None]
        tone = np.ones((len(v), 4)); tone[:, 0] = np.clip(np.exp(-((q[:, 1] - .012) / .02) ** 2) + .5 * np.clip((q[:, 2] - .15) / .04, 0, 1), 0, 1); tone[:, 1] = 0
        P.append(Part('upper', v, f, np.stack([q[:, 2] + q[:, 0] * .3, q[:, 1] + np.abs(q[:, 0]) * .6], 1), w, tone))
        P.append(band('collar', respace(even(v, loops(f)[0], 10)), np.tile([0, 1., 0], (len(top) * 2, 1)), [(-.004, .001), (0, .003), (.006, .003), (.009, 0), (.006, -.004), (-.02, -.004)], w[loops(f)[0]], 0))
        # Sole: the outline of the foot seen from above, a little larger, in a welt, a sole and a stacked heel
        low = q[q[:, 1] < .05][:, [0, 2]]; h = low[ConvexHull(low).vertices]; C = respace(np.c_[h[:, 0], np.zeros(len(h)), h[:, 1]]); C = np.array([C[int(i)] * (1 - i % 1) + C[(int(i) + 1) % len(C)] * (i % 1) for i in np.linspace(0, len(C), 57)[:-1]]); C = even(C, np.arange(56), 4)
        ball_w = np.zeros(len(NAMES)); mid = C.mean(0)
        waist = 1 - .13 * np.exp(-((C[:, 2] - .055) / .035) ** 2)[:, None] * np.array([1, 0, 0]); C = mid + (C - mid) * waist
        def rings(sel, prof, tn):
            R = C[sel]; m = len(R); cc = R.mean(0); o = unit(R - cc); V2 = np.vstack([np.c_[R[:, 0] + o[:, 0] * d, np.full(m, y), R[:, 2] + o[:, 2] * d] for y, d in prof]); F2 = [(j * m + i, j * m + (i + 1) % m, (j + 1) * m + (i + 1) % m, (j + 1) * m + i) for j in range(len(prof) - 1) for i in range(m)]
            V2 = np.vstack([V2, [cc[0], prof[-1][0], cc[2]]]); k = len(V2) - 1; F2 += [((len(prof) - 1) * m + i, (len(prof) - 1) * m + (i + 1) % m, k, k) for i in range(m)]; F2 = np.array(F2)
            t = np.clip((V2[:, 2] - (ball - foot) @ fwd + .015) / .03, 0, 1); V2[:, 1] += .010 * np.clip((V2[:, 2] - .15) / .06, 0, 1) ** 2; W2 = np.zeros((len(V2), len(NAMES))); W2[:, INDEX['foot_' + a]] = 1 - t; W2[:, INDEX['ball_' + a]] = t
            g = V2[F2]; nn = np.cross(g[:, 1] - g[:, 0], g[:, 2] - g[:, 0]); 
            q0 = int(np.argmax([p[1] + r[1] for p, r in zip(prof[1:], prof)])) * m
            if (nn[q0:q0 + m] * np.c_[o[:, 0], np.zeros(m), o[:, 2]]).sum() < 0: F2 = F2[:, ::-1]
            tri = np.vstack([F2[:, [0, 1, 2]], F2[:, [0, 2, 3]]]); tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
            V3 = V2[tri].reshape(-1, 3); tn2 = np.tile(tn, (len(V3), 1)); fn = np.repeat(unit(np.cross(V2[tri[:, 1]] - V2[tri[:, 0]], V2[tri[:, 2]] - V2[tri[:, 0]])), 3, 0); s2 = normals(V2, tri)[tri.ravel()]; keepf = (s2 * fn).sum(1) > .8
            return Part('sole', G(V3), np.arange(len(V3)).reshape(-1, 3), V3[:, [2, 1]] + V3[:, [0, 0]] * [.5, .5], W2[tri.ravel()], tn2, N=np.where(keepf[:, None], s2, fn))
        P.append(rings(slice(None), [(.016, -.002), (.0165, .0035), (.010, .0045), (.0095, .003), (-.006, .003), (-.010, .001), (-.010, -.004)], (.2, .5, 1, 1)))
        heel = C[:, 2] < .018; hs = np.where(heel)[0]; g0 = np.where(np.diff(np.r_[hs[-1] - 56, hs]) > 1)[0]; hs = np.roll(hs, -g0[0]) if len(g0) else hs
        P.append(rings(hs, [(-.008, .002), (-.014, .002), (-SOLE, .0005), (-SOLE, -.003)], (.1, 1, 1, 1)))
        # Laces up the front, crossing, then a bow
        J = np.zeros(len(NAMES)); up = L(v); front = lambda y0, x0: up[np.argmin((up[:, 1] - y0) ** 2 * 4 + (up[:, 0] - x0) ** 2 * 6 - .02 * up[:, 2])]
        rows = [front(y, x) for y, x in ()]; rows = []
        for y in np.linspace(.060, .112, 4): z = [up[k] for k in [np.argmin((up[:, 1] - y) ** 2 + (up[:, 0] - x) ** 2 + np.where(up[:, 2] > -.01, 0, 1)) for x in (-.013, 0, .013)]]; rows.append([p + np.array([0, .002, .003]) for p in z])
        Wn = lambda p: w[nearest(G(p[None]), v)[0]]
        for i, (l, m, r) in enumerate(rows):
            P.append(tube('lace', G(np.array([l, (l + m) / 2 + [0, .0012, .0012], m + [0, .001, .002], (m + r) / 2 + [0, .0012, .0012], r])), .0017, Wn(m), (.0, .0, 0, 1)))
            if i < 3:
                l2, m2, r2 = rows[i + 1]; o = np.array([0, .002, .0032]); P.append(tube('lace', G(np.array([l, (l + r2) / 2 * .5 + (m + m2) / 4 + o, r2])), .0016, Wn(m), (0, 0, 0, 1))); P.append(tube('lace', G(np.array([r, (r + l2) / 2 * .5 + (m + m2) / 4 + o * 1.4, l2])), .0016, Wn(m), (0, 0, 0, 1)))
            for e in (l, r): P.append(tube('eyelet', G(np.array([e + [0, 0, -.003], e + [0, .0004, .0012]])), .0030, Wn(e), (1, 0, 0, 1), 8))
    o = join('boots', *P)
    for sg, a in ((1, 'l'), (-1, 'r')): k = o.V[:, 0] * sg > 0; o.V[k], o.N[k] = soles.fit(o.V[k] + [0, SOLE, 0], o.N[k], b.J[INDEX['foot_' + a]], b.J[INDEX['ball_' + a]]); o.V[k] -= [0, SOLE, 0]
    return o

def over(top, under, gap=.0065):
    """Lifts the lower part of one garment clear of the one beneath, spread out softly so that no dent shows where it was lifted."""
    from scipy.spatial import cKDTree
    from clothes import normals
    N = normals(under.V, under.F); tree = cKDTree(under.V); on = np.where((top.V[:, 1] < .99) & (top.V[:, 1] > .855) & (top.W[:, ARM].sum(1) < .3))[0]
    for _ in range(4):
        d, i = tree.query(top.V[on], k=6); w = 1 / (d + 1e-3) ** 2; w /= w.sum(1, keepdims=True); n = unit((N[i] * w[..., None]).sum(1)); far = ((top.V[on][:, None] - under.V[i]) * N[i]).sum(2); near = d[:, 0] < .03
        need = np.where(near, np.clip(gap - (far * w).sum(1), 0, .02), 0)
        q = cKDTree(top.V[on]); j = q.query(top.V[on], k=24)[1]; need = np.maximum(need, need[j].mean(1)); top.V[on] += n * need[:, None]
    print('lifted', round(1000 * float(need.max()), 1), 'mm left'); return top

def parts(b, version=''):
    P = [jumper_part(b, version), jeans_part(b, version), boots_part(b)]
    if version: over(P[0], P[1])
    return P
if __name__ == '__main__':
    from fine import FineBody
    for version, b in (('', Body()), ('_fine', FineBody())):
        P = parts(b, version); pickle.dump(P, open(SRC + f'/outfit{version}.pkl', 'wb'))
        for p in P: print(version, p.name, len(p.V), len(p.F), 'nan' if np.isnan(p.V).any() or np.isnan(p.N).any() else 'ok', 'uv', p.UV.min(0).round(2), p.UV.max(0).round(2))
