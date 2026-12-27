"""The clothes, draped by a cloth simulation over the body so their folds fall as cloth does.

Each garment starts as a looser copy of the body's surface with a little too much cloth in it, is pinned where
ribbing or a waistband would hold it, and is let go. The result is one mesh with the folds in it."""
import numpy as np
from collections import defaultdict
from body import Body, INDEX, NAMES, FINGERS

def unit(a): n = np.linalg.norm(a, axis=-1, keepdims=True); return a / np.where(n < 1e-12, 1, n)
def normals(V, F):
    F = np.asarray(F); N = np.zeros_like(V)
    for i in range(1, F.shape[1] - 1):
        n = np.cross(V[F[:, i]] - V[F[:, 0]], V[F[:, i + 1]] - V[F[:, 0]])
        for j in (0, i, i + 1): np.add.at(N, F[:, j], n)
    return unit(N)
def compact(F, *A): u, i = np.unique(F, return_inverse=True); return (i.reshape(np.shape(F)), *(a[u] for a in A))
def edges(F):
    E = np.vstack([np.sort(np.stack([F[:, i], F[:, (i + 1) % F.shape[1]]], 1), 1) for i in range(F.shape[1])]); return np.unique(E, axis=0, return_inverse=True, return_counts=True)
def loops(F):
    """Boundary loops as ordered vertex lists."""
    E, _, n = edges(F); nb = defaultdict(list)
    for a, b in E[n == 1]: nb[a].append(b); nb[b].append(a)
    out, seen = [], set()
    for s in nb:
        if s in seen: continue
        l = [s]; seen.add(s)
        while True:
            q = [x for x in nb[l[-1]] if x not in seen]
            if not q: break
            l.append(q[0]); seen.add(q[0])
        out.append(np.array(l))
    return out
def catmull_clark(V, F, *A):
    """One step of smooth subdivision of quads. The A are per-vertex values, averaged along."""
    n = len(V); E, inv, cnt = edges(F); m = len(F); inv = inv.reshape(4, m); cf = V[F].mean(1); mid = V[E].mean(1); border = cnt == 1
    adj = np.zeros((len(E), 3)); [np.add.at(adj, inv[i], cf) for i in range(4)]
    ep = np.where(border[:, None], mid, (V[E].sum(1) + adj) / 4)
    val = np.bincount(E.ravel(), minlength=n)[:, None]; R = np.zeros_like(V); [np.add.at(R, E[:, i], mid) for i in (0, 1)]; R /= val
    Q = np.zeros_like(V); k = np.zeros((n, 1)); [(np.add.at(Q, F[:, i], cf), np.add.at(k, F[:, i], 1)) for i in range(4)]; Q /= k
    vp = (Q + 2 * R + (val - 3) * V) / val
    be = E[border]; bv = np.unique(be); s = np.zeros_like(V); [np.add.at(s, be[:, i], V[be[:, 1 - i]]) for i in (0, 1)]; vp[bv] = .75 * V[bv] + .125 * s[bv]
    e = inv + n; f = np.arange(m) + n + len(E)
    G = np.vstack([np.stack([F[:, i], e[i], f, e[(i - 1) % 4]], 1) for i in range(4)])
    return (np.vstack([vp, ep, cf]), G, *(np.vstack([a, a[E].mean(1), a[F].mean(1)]) for a in A))
def smooth(V, F, times, keep=None, amount=.5):
    E, _, n = edges(F); d = np.bincount(E.ravel(), minlength=len(V))[:, None]
    if keep is None: keep = np.unique(E[n == 1])
    for _ in range(times):
        S = np.zeros_like(V); np.add.at(S, E[:, 0], V[E[:, 1]]); np.add.at(S, E[:, 1], V[E[:, 0]]); W = V + (S / np.maximum(d, 1) - V) * amount; W[keep] = V[keep]; V = W
    return V

def drape(V, F, pin, collider, extra=.06, frames=60, mass=.35, bend=2.0, stretch=18., seed=1, friction=12., dist=.004):
    """Blender's cloth solver. pin: 0..1 per vertex. extra: how much bigger the cloth is than its starting shape."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.frame_start, sc.frame_end = 1, frames; Z = lambda P: [(p[0], -p[2], p[1]) for p in P]
    cm = bpy.data.meshes.new('body'); cm.from_pydata(Z(collider[0]), [], collider[1].tolist()); co = bpy.data.objects.new('body', cm); sc.collection.objects.link(co)
    co.modifiers.new('c', 'COLLISION'); co.collision.thickness_outer = dist; co.collision.cloth_friction = friction
    rng = np.random.default_rng(seed); P = V + rng.normal(0, .0004, V.shape); m = bpy.data.meshes.new('cloth'); m.from_pydata(Z(P), [], F.tolist()); o = bpy.data.objects.new('cloth', m); sc.collection.objects.link(o)
    g = o.vertex_groups.new(name='pin')
    for w in np.unique(np.round(pin, 2)):
        if w > 0: g.add(np.where(np.round(pin, 2) == w)[0].tolist(), float(w), 'REPLACE')
    c = o.modifiers.new('cloth', 'CLOTH'); q = c.settings; q.quality = 5; q.mass = mass; q.vertex_group_mass = 'pin'; q.pin_stiffness = 6
    q.tension_stiffness = q.compression_stiffness = stretch; q.shear_stiffness = stretch * .5; q.bending_stiffness = bend; q.bending_damping = .6; q.air_damping = 2.5; q.shrink_min = -extra
    k = c.collision_settings; k.collision_quality = 2; k.distance_min = dist; k.use_self_collision = False
    c.point_cache.frame_start, c.point_cache.frame_end = 1, frames
    for f in range(1, frames + 1): sc.frame_set(f)
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); r = np.empty(len(V) * 3, np.float32); e.vertices.foreach_get('co', r); r = r.reshape(-1, 3).astype(float); return np.stack([r[:, 0], r[:, 2], -r[:, 1]], 1)

ARM = [i for i, n in enumerate(NAMES) if any(n.startswith(p) for p in ('upperarm', 'forearm', 'hand', *FINGERS))]
def suit(b):
    """The smooth body suit that comes with the base mesh, which clothes are cut from."""
    F, V, W = compact(b.F[b.G == 'helper-tights'], b.V, b.W); return V, F, W
def cut(V, F, W, keep):
    F = F[keep]; return compact(F, V, W)

def even(P, loop, times=60, plane=None, y=None):
    """A boundary loop made into a smooth ring, optionally level or lying in a best plane."""
    Q = P[loop].copy(); m = Q.mean(0); size = np.linalg.norm(Q - m, axis=1).mean()
    for _ in range(times): Q = Q * .5 + (np.roll(Q, 1, 0) + np.roll(Q, -1, 0)) * .25
    Q = m + (Q - m) * size / np.linalg.norm(Q - m, axis=1).mean()      # smoothing alone would draw the ring in
    if y is not None: Q[:, 1] = y
    if plane: c = Q.mean(0); n = np.linalg.svd(Q - c)[2][2]; Q -= np.outer((Q - c) @ n, n)
    return Q
def respace(Q):
    """The same ring with its points evenly spread."""
    C = np.vstack([Q, Q[:1]]); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]; t = np.linspace(0, d[-1], len(Q) + 1)[:-1]; return np.stack([np.interp(t, d, C[:, i]) for i in range(3)], 1)

def girth(P, c, off):
    """How far out things reach in each direction round a centre, as a smooth function of the angle."""
    a = np.arctan2(P[:, 0] - c[0], P[:, 2] - c[2]); r = np.hypot(P[:, 0] - c[0], P[:, 2] - c[2]); T = np.linspace(-np.pi, np.pi, 73)[:-1]; R = np.array([r[np.abs(np.angle(np.exp(1j * (a - t)))) < .26].max(initial=0) for t in T]) + off
    for _ in range(4): R = R * .5 + (np.roll(R, 1) + np.roll(R, -1)) * .25
    return lambda q: np.interp(np.arctan2(q[:, 0] - c[0], q[:, 2] - c[2]), np.r_[T, np.pi], np.r_[R, R[0]])
def around(P, sel, c, g, k):
    """Moves points out or in to that girth, by k."""
    r = np.hypot(P[sel, 0] - c[0], P[sel, 2] - c[2]); f = 1 + (g(P[sel]) / np.maximum(r, 1e-4) - 1) * k; P[sel, 0] = c[0] + (P[sel, 0] - c[0]) * f; P[sel, 2] = c[2] + (P[sel, 2] - c[2]) * f
HEM = .862
# How each garment is cut. close: how far it is laid off her before it is let go; slack: how much cloth there is to spare.
PLAIN = dict(top=.010, waist=.020, arm=.012, slack=.07, jeans=.005, leg=.012, jeans_slack=.055, smooth=10, gather=.015, mass=.32, bend=1.6)
# Closer to her, for fine.py: less to spare at the waist, so that it follows her and doesn't pile up on the hem
CLOSE = dict(top=.0075, waist=.0125, arm=.0045, slack=.020, jeans=.0025, leg=.0050, jeans_slack=.034, smooth=12, gather=.014, mass=.34, bend=3.2)
def hips(b): V, F, W = suit(b); q = V[(V[:, 1] > .79) & (V[:, 1] < .88) & (W[:, ARM].sum(1) < .3)]; c = np.array([0, 0, q[:, 2].mean()]); return c, girth(q, c, .014)
def ankle(b, sg): V, F, W = suit(b); q = V[(V[:, 1] > .095) & (V[:, 1] < .15) & (V[:, 0] * sg > 0)]; c = q.mean(0) * [1, 0, 1]; return c, girth(q, c, .0165)

def jumper(b, cut_=PLAIN):
    V, F, W = suit(b); c = V[F].mean(1); arm = W[:, ARM].sum(1)[F].mean(1)
    F, V, W = cut(V, F, W, (c[:, 1] > .845) & ((c[:, 1] < 1.425) | (arm > .4)))
    bV, bF = V.copy(), F.copy(); V, F, W = catmull_clark(V, F, W)
    a = W[:, ARM].sum(1); L = loops(F); neck = max(L, key=lambda l: V[l, 1].mean()); hem = min(L, key=lambda l: V[l, 1].mean()); cuffs = [l for l in L if l is not neck and l is not hem]
    keep = np.concatenate(L); V[neck] = even(V, neck, 30, plane=True); V[hem] = even(V, hem, 60, y=.862)
    for l in cuffs: V[l] = even(V, l, 20, plane=True)
    V = smooth(V, F, 4, keep=keep, amount=.4); N = normals(V, F)
    y = V[:, 1]; out = cut_['top'] + cut_['waist'] * np.clip((1.33 - y) / .25, 0, 1) * (1 - a) + cut_['arm'] * a
    P = smooth(V + N * out[:, None], F, cut_['smooth']); pin = np.zeros(len(V))
    def hold(loop, reach, w, off):
        d = np.min(np.linalg.norm(V[:, None] - V[loop][None], axis=2), 1); k = np.clip(1 - d / reach, 0, 1); near = k > 0; pin[near] = np.maximum(pin[near], k[near] ** .5 * w); P[near] = P[near] * (1 - k[near, None]) + (V + N * off)[near] * k[near, None]
        r = P[loop] - P[loop].mean(0); P[loop] = even(P, loop, 4)
    hold(neck, .03, 1, .006); hold(hem, .035, 1, cut_['gather'])
    for l in cuffs: hold(l, .025, 1, .010)
    c, g = hips(b); k = np.clip((.885 - V[:, 1]) / .015, 0, 1) * (a < .3); around(P, slice(None), c, g, k)
    R = drape(P, F, pin, (bV, bF), extra=cut_['slack'], frames=45, mass=cut_['mass'], bend=cut_['bend'], stretch=14)
    return dict(V=R, F=F, W=W, neck=neck, hem=hem, cuffs=cuffs, arm=a, rest=V)

def jeans(b, cut_=PLAIN):
    V, F, W = suit(b); c = V[F].mean(1); arm = W[:, ARM].sum(1)[F].mean(1)
    F, V, W = cut(V, F, W, (c[:, 1] < .96) & (c[:, 1] > .062) & (arm < .3))
    bV, bF = V.copy(), F.copy(); V, F, W = catmull_clark(V, F, W); L = loops(F); waist = max(L, key=lambda l: V[l, 1].mean()); hems = [l for l in L if l is not waist]
    V[waist] = even(V, waist, 30, y=.955)
    for h in hems: q = even(V, h, 40, plane=True); V[h] = q
    N = normals(V, F); y = V[:, 1]; low = np.clip((.55 - y) / .42, 0, 1); P = smooth(V + N * (cut_['jeans'] + cut_['leg'] * low)[:, None], F, 6); pin = np.zeros(len(V))
    d = np.min(np.linalg.norm(V[:, None] - V[waist][None], axis=2), 1); pin = np.maximum(pin, np.clip(1 - d / .05, 0, 1) ** .5)
    for h in hems:
        # The hem sits round the shaft of the boot
        d = np.min(np.linalg.norm(V[:, None] - V[h][None], axis=2), 1); sg = np.sign(V[h, 0].mean()); c, g = ankle(b, sg); near = V[:, 0] * sg > 0; around(P, near, c, g, np.clip((.15 - V[near, 1]) / .05, 0, 1)); P[h, 1] = .090; pin = np.maximum(pin, np.clip(1 - d / .03, 0, 1) ** .5)
    R = drape(P, F, pin, (bV, bF), extra=cut_['jeans_slack'], frames=45, mass=.45, bend=3.5, stretch=30, dist=.003)
    return dict(V=R, F=F, W=W, waist=waist, hems=hems, rest=V)

if __name__ == '__main__':
    import pickle, sys, subprocess
    # clothes.py            both garments of both versions, side by side
    # clothes.py jumper [fine]     one of them
    if len(sys.argv) > 1:
        fine = 'fine' in sys.argv[2:]
        if fine: from fine import FineBody
        pickle.dump(globals()[sys.argv[1]](FineBody() if fine else Body(), CLOSE if fine else PLAIN), open(f'/opt/assets/person/{sys.argv[1]}{"_fine" if fine else ""}.pkl', 'wb'))
    else: [p.wait() for p in [subprocess.Popen([sys.executable, __file__, *g]) for g in (('jumper',), ('jeans',), ('jumper', 'fine'), ('jeans', 'fine'))]]
