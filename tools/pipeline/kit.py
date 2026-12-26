"""Mesh-building kit for Moonlit Cottage.

A Kit collects triangles per (node, material) and writes a compact GLB. UVs are
in metres; tiling lives in the Godot materials. Vertex colours carry tint.
Materials are referenced by name only: tools/post_import.gd attaches
materials/<name>.tres when Godot imports the file.
"""
import json, math, os, struct
import numpy as np
import mapbox_earcut as earcut
from shapely.geometry import Polygon, MultiPolygon, box as sbox
from shapely.affinity import translate

X, Y, Z = np.eye(3)
def v3(*a): return np.array(a, float)
def norm(a):
    a = np.asarray(a, float); n = np.linalg.norm(a, axis=-1, keepdims=True); return a / np.where(n < 1e-9, 1, n)
def leafcode(rnd, flut):
    """Vertex alpha of a plant: which leaf, and how far along it, 4 bits each."""
    return (np.floor(np.asarray(rnd) * 15.99) * 16 + np.round(np.clip(flut, 0, 1) * 15)) / 255
def smooth_normals(V, F):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    N = np.zeros_like(V)
    for i in range(3): np.add.at(N, F[:, i], fn)
    return norm(N)
def catmull(P, n=12, closed=False):
    P = np.asarray(P, float); m = len(P); out = []
    rng = range(m if closed else m - 1)
    for i in rng:
        g = (lambda k: P[k % m]) if closed else (lambda k: P[min(max(k, 0), m - 1)])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    if not closed: out.append(P[-1])
    return np.array(out)

def slice_plane(V, N, UV, C, F, axis, at):
    """Cuts every triangle that crosses the given planes, so none does."""
    for h in at:
        d = V[:, axis] - h; d = np.where(np.abs(d) < 1e-4, 0, d); sg = np.sign(d); f = sg[F]; hit = (f.min(1) < 0) & (f.max(1) > 0)
        if not hit.any(): continue
        A = [np.asarray(q, float) for q in (V, N, UV, C)]; new = [[] for _ in A]; n = len(V); tri = []; memo = {}
        def mid(i, j):
            k_ = (min(i, j), max(i, j))
            if k_ not in memo:
                t = d[i] / (d[i] - d[j]); memo[k_] = n + len(new[0])
                for q, src in zip(new, A): q.append(src[i] + (src[j] - src[i]) * t)
            return memo[k_]
        for t in F[hit]:
            for side in (-1, 1):
                p = []
                for i, j in zip(t, np.roll(t, -1)):
                    if sg[i] * side >= 0: p.append(i)
                    if sg[i] * sg[j] < 0: p.append(mid(i, j))
                tri += [(p[0], p[q], p[q + 1]) for q in range(1, len(p) - 1)]
        V, N, UV, C = [np.vstack([a, np.array(b)]) for a, b in zip(A, new)]; F = np.vstack([F[~hit], np.array(tri, int)])
    return V, N, UV, C, F

class Frame:
    """A plane: origin plus u, v and outward normal n = u x v."""
    def __init__(s, o, u, v): s.o, s.u, s.v = v3(*o), norm(u), norm(v); s.n = np.cross(s.u, s.v)
    def p(s, u, v, d=0.0):
        u, v, d = np.broadcast_arrays(*(np.asarray(a, float) for a in (u, v, d)))
        return s.o + u[..., None] * s.u + v[..., None] * s.v + d[..., None] * s.n

class Kit:
    def __init__(s, seed=1):
        s.parts, s.cols, s.node, s.rng, s.touches = {}, {}, 'Main', np.random.default_rng(seed), []
    def add(s, mat, V, F, N=None, UV=None, C=None, col=None, anchor=None):
        """anchor: where a leaf is attached, for shaders/plants. It travels as three extra UV columns."""
        V = np.asarray(V, float).reshape(-1, 3); F = np.asarray(F, int).reshape(-1, 3)
        if len(F) == 0: return
        if N is None: N = smooth_normals(V, F)
        if UV is None: UV = np.zeros((len(V), 2))
        if anchor is not None: UV = np.c_[UV, np.broadcast_to(np.asarray(anchor, float), V.shape)]
        C = np.ones((len(V), 3)) if C is None else np.asarray(C, float); C = np.broadcast_to(C, (len(V), C.shape[-1]))      # a fourth value is kept as it is
        s.parts.setdefault((s.node, mat), []).append((V, np.asarray(N, float), np.asarray(UV, float), C, F))
        if col: s.collide(col, V, F)
    def merge(s, q, at=(0, 0, 0), axes=None, node=None):
        """Copies another kit in, moved to a point; axes holds its x, y and z directions as rows."""
        A = np.eye(3) if axes is None else np.asarray(axes, float); at = np.asarray(at, float)
        for (n, m), L in q.parts.items():
            for V, N, UV, C, F in L:
                if np.shape(UV)[1] == 5: UV = np.c_[UV[:, :2], UV[:, 2:] @ A + at]
                s.parts.setdefault((node or s.node, m), []).append((V @ A + at, norm(N @ np.linalg.inv(A).T), UV, C, F))
        for c, L in q.cols.items():
            for V, F in L: s.collide(c, V @ A + at, F)
        for t in q.touches: s.touches.append({**t, 'pts': np.asarray(t['pts']) @ A + at, 'out': t['out'] @ A, 'along': t['along'] @ A})
    def collide(s, surface, V, F): s.cols.setdefault(surface, []).append((np.asarray(V, float), np.asarray(F, int).reshape(-1, 3)))
    def touch(s, kind, pts, out, along=None, size=.05):
        """Says where a person uses this: tools/bake_contacts.gd finds every copy in the house and checks it against the mesh.
        pts lie on the surface (one, or a line of them), out points away from it, along is what the fingers close round,
        and size is how thick that is. Kinds: rail, edge (to lean on), jamb, knob, pull, bar, cup, and flight:
        the front of every tread, for her feet, because what you walk on there is a smooth ramp. Its size is how wide it is."""
        P = np.asarray(pts, float).reshape(-1, 3); a = P[-1] - P[0] if along is None else np.asarray(along, float)
        s.touches.append(dict(kind=kind, pts=P, out=norm(np.asarray(out, float)), along=norm(a) if np.linalg.norm(a) > 0 else v3(0, 1, 0), size=size))
    def tint(s, spread=0.12, base=(1, 1, 1)):
        k = 1 + s.rng.uniform(-spread, spread); h = s.rng.uniform(-spread, spread) * 0.25
        return np.clip(np.array(base) * k * np.array([1 + h, 1, 1 - h]), 0, 1.6)

    # --- solids -------------------------------------------------------------
    def obox(s, mat, c, axes, half, bevel=0.0, tint=None, col=None, uvo=None, skip=()):
        """Oriented box; bevel edges blend the face normals. V runs along the longest axis."""
        c, A, h = np.asarray(c, float), np.asarray(axes, float), np.asarray(half, float)
        if np.linalg.det(A) < 0: A = A * np.array([[1], [1], [-1]])
        b = min(bevel, h.min() * 0.6); long = int(np.argmax(h))
        uvo = s.rng.uniform(0, 9, 2) if uvo is None else np.asarray(uvo)
        V, N, UV, F, ids = [], [], [], [], {}
        for ax in range(3):
            i, j = [(1, 2), (2, 0), (0, 1)][ax]
            for sg in (1, -1):
                base = len(V)
                for a, bb in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.zeros(3); q[ax] = sg * h[ax]; q[i] = a * (h[i] - b); q[j] = bb * (h[j] - b)
                    sgn = [0, 0, 0]; sgn[ax] = sg; sgn[i] = a; sgn[j] = bb
                    ids[(ax, *sgn)] = len(V); V.append(c + q @ A); N.append(A[ax] * sg)
                    if ax == long: UV.append((q[i] + uvo[0], q[j] + uvo[1]))
                    else:
                        o = i if j == long else j
                        UV.append((q[o] + uvo[0] + ax * .37, q[long] + uvo[1]))
                if (ax, sg) not in skip:
                    f = [base, base + 1, base + 2, base, base + 2, base + 3]
                    F += f if sg > 0 else f[::-1]
        if b > 0:
            for ax in range(3):
                i, j = [(1, 2), (2, 0), (0, 1)][ax]
                for a in (1, -1):
                    for bb in (1, -1):
                        def k(face, e):
                            g = [0, 0, 0]; g[ax] = e; g[i] = a; g[j] = bb; return ids[(face, *g)]
                        q = [k(i, -1), k(i, 1), k(j, 1), k(j, -1)]
                        if a * bb > 0: q = q[::-1]
                        # orientation check against the outward diagonal
                        n = np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]])
                        if n @ (A[i] * a + A[j] * bb) < 0: q = q[::-1]
                        F += [q[0], q[1], q[2], q[0], q[2], q[3]]
            for a in (1, -1):
                for bb in (1, -1):
                    for cc in (1, -1):
                        q = [ids[(f, a, bb, cc)] for f in range(3)]
                        n = np.cross(V[q[1]] - V[q[0]], V[q[2]] - V[q[0]])
                        F += q if n @ (np.array([a, bb, cc]) @ A) > 0 else q[::-1]
        s.add(mat, V, F, N, UV, tint, None)
        if col: s.colbox(col, c, A, h)
    def colbox(s, surface, c, A, h):
        q = np.array([[a, b, d] for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]) * h
        F = [0,1,3,0,3,2, 4,6,7,4,7,5, 0,4,5,0,5,1, 2,3,7,2,7,6, 0,2,6,0,6,4, 1,5,7,1,7,3]
        s.collide(surface, np.asarray(c) + q @ np.asarray(A), F)
    def box(s, mat, lo, hi, bevel=0.006, tint=None, col=None, **k):
        lo, hi = np.minimum(lo, hi).astype(float), np.maximum(lo, hi).astype(float)
        s.obox(mat, (lo + hi) / 2, np.eye(3), (hi - lo) / 2, bevel, tint, col, **k)
    def beam(s, mat, a, b, w, h, bevel=0.01, tint=None, col=None, up=(0, 1, 0), **k):
        """Timber from a to b: w is the horizontal width, h the depth along up."""
        a, b = np.asarray(a, float), np.asarray(b, float); d = norm(b - a)
        up = np.asarray(up, float)
        if abs(d @ norm(up)) > 0.99: up = v3(0, 0, 1)
        r = norm(np.cross(d, up)); uu = np.cross(r, d)
        s.obox(mat, (a + b) / 2, [r, uu, d], [w / 2, h / 2, np.linalg.norm(b - a) / 2], bevel, tint, col, **k)
    def tube(s, mat, path, radius, sides=8, tint=None, cap=True, uvs=(1, 1), col=None):
        P = np.asarray(path, float); n = len(P); R = np.broadcast_to(np.asarray(radius, float), (n,))
        T = norm(np.gradient(P, axis=0)); r = np.cross(T[0], [0, 1, 0])
        if np.linalg.norm(r) < 0.05: r = np.cross(T[0], [1, 0, 0])
        r = norm(r); V, N, UV = [], [], []; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        ang = np.linspace(0, 2 * np.pi, sides + 1)
        for i in range(n):
            r = norm(r - T[i] * (r @ T[i])); q = np.cross(T[i], r)
            d = np.cos(ang)[:, None] * r + np.sin(ang)[:, None] * q
            V.append(P[i] + d * R[i]); N.append(d); UV.append(np.c_[ang / (2 * np.pi) * uvs[0], np.full(sides + 1, L[i] * uvs[1])])
        F = []
        for i in range(n - 1):
            for j in range(sides):
                a = i * (sides + 1) + j; b = a + sides + 1; F += [a, a + 1, b + 1, a, b + 1, b]
        V, N, UV = map(np.concatenate, (V, N, UV)); s.add(mat, V, np.array(F).reshape(-1, 3)[:, ::-1] if False else F, N, UV, tint, col)
        if cap:
            for i, sg in ((0, -1), (n - 1, 1)):
                if R[i] < 0.002: continue
                ring = V[i * (sides + 1):(i + 1) * (sides + 1) - 1]; cv = np.vstack([ring, P[i]])
                f = [[j, (j + 1) % sides, sides] for j in range(sides)]
                f = np.array(f)[:, ::-1] if sg < 0 else np.array(f)
                s.add(mat, cv, f, np.broadcast_to(T[i] * sg, cv.shape), (cv - P[i])[:, [0, 2]], tint)
    def lathe(s, mat, profile, origin=(0, 0, 0), sides=20, tint=None, axis=None, uvs=1.0, col=None, arc=2 * np.pi):
        """Revolves (radius, height) points around Y. Points go bottom to top on the outside."""
        pr = np.asarray(profile, float); n = len(pr); ang = np.linspace(0, arc, sides + 1)
        V = np.stack([np.outer(pr[:, 0], np.cos(ang)), np.repeat(pr[:, 1:2], sides + 1, 1), np.outer(pr[:, 0], np.sin(ang))], -1)
        F = []
        for i in range(n - 1):
            for j in range(sides):
                a = i * (sides + 1) + j; b = a + sides + 1; F += [a, b, b + 1, a, b + 1, a + 1]
        F = np.array(F).reshape(-1, 3)
        d = np.gradient(pr, axis=0); nn = norm(np.c_[d[:, 1], -d[:, 0]])
        N = np.stack([np.outer(nn[:, 0], np.cos(ang)), np.repeat(nn[:, 1:2], sides + 1, 1), np.outer(nn[:, 0], np.sin(ang))], -1)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]; rm = max(pr[:, 0].max(), .01)
        UV = np.stack([np.repeat(ang[None] * rm * uvs, n, 0), np.repeat(L[:, None] * uvs, sides + 1, 1)], -1)
        V, N, UV = V.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2)
        if axis is not None: V, N = V @ np.asarray(axis), N @ np.asarray(axis)
        s.add(mat, V + np.asarray(origin), F, N, UV, tint, col)
    def sheet(s, mat, P, tint=None, uv=None, two_sided=False, flip=False, col=None):
        """Grid surface from an (m, n, 3) array."""
        P = np.asarray(P, float); m, n = P.shape[:2]; I = np.arange(m * n).reshape(m, n)
        F = np.concatenate([np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:]], -1).reshape(-1, 3), np.stack([I[:-1, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 3)])
        if flip: F = F[:, ::-1]
        if uv is None:
            du = np.r_[np.zeros((1, n)), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)]
            dv = np.c_[np.zeros((m, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)]
            uv = np.stack([dv, du], -1)
        V = P.reshape(-1, 3); N = smooth_normals(V, F); uv = np.asarray(uv).reshape(-1, 2)
        s.add(mat, V, F, N, uv, tint, col)
        if two_sided: s.add(mat, V, F[:, ::-1], -N, uv, tint)
    def prism(s, frame, poly, d0, d1, front, back=None, side=None, tint=None, col=None, uvo=(0, 0)):
        """Extrudes a shapely polygon (with holes) from depth d0 to d1 along the frame normal."""
        for pg in (poly.geoms if isinstance(poly, MultiPolygon) else [poly]):
            if pg.is_empty: continue
            pg = Polygon(pg.exterior, pg.interiors)
            rings = [np.array(r.coords)[:-1] for r in [pg.exterior, *pg.interiors]]
            if not pg.exterior.is_ccw: rings[0] = rings[0][::-1]
            rings = [rings[0]] + [r if not Polygon(r).exterior.is_ccw else r[::-1] for r in rings[1:]]
            P = np.concatenate(rings); T = earcut.triangulate_float64(P, np.cumsum([len(r) for r in rings]).astype(np.uint32)).reshape(-1, 3)
            a, b = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]
            T = np.where((a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0] > 0)[:, None], T, T[:, ::-1])
            allV, allF, o = [], [], 0
            for m, d, sg in ((front, d1, 1), (back, d0, -1)):
                V = frame.p(P[:, 0], P[:, 1], d); f = T if sg > 0 else T[:, ::-1]
                if m: s.add(m, V, f, np.broadcast_to(frame.n * sg, V.shape), P + uvo, tint)
                allV.append(V); allF.append(f + o); o += len(V)
            for r in rings:
                q = np.roll(r, -1, 0); L = np.r_[0, np.cumsum(np.linalg.norm(q - r, axis=1))]
                for i in range(len(r)):
                    V = np.concatenate([frame.p(*np.array([r[i], q[i]]).T, d0), frame.p(*np.array([r[i], q[i]]).T, d1)])
                    e = q[i] - r[i]; n = norm(frame.u * e[1] - frame.v * e[0]); f = np.array([[0, 1, 3], [0, 3, 2]])
                    if side: s.add(side, V, f, np.broadcast_to(n, V.shape), [(d0, L[i]), (d0, L[i + 1]), (d1, L[i]), (d1, L[i + 1])], tint)
                    allV.append(V); allF.append(f + o); o += 4
            if col: s.collide(col, np.concatenate(allV), np.concatenate(allF))

    # --- mouldings ----------------------------------------------------------
    def sweep(s, mat, profile, path, tint=None, up=(0, 1, 0), caps=True, crease=50, uvo=None):
        """Carries a closed (across, up) profile, given anticlockwise, along a path, with mitred corners. Grain runs along it."""
        pr = np.asarray(profile, float); m = len(pr); P = np.asarray(path, float); d = norm(np.diff(P, axis=0)); d = np.r_[d[:1], d, d[-1:]]; T = norm(d[1:] + d[:-1]); R = norm(np.cross(T, np.asarray(up, float))); U = np.cross(R, T); mitre = 1 / np.maximum((T * d[:-1]).sum(1), .5)
        e = norm(np.roll(pr, -1, 0) - pr); en = np.c_[e[:, 1], -e[:, 0]]; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; W = np.r_[0, np.cumsum(np.linalg.norm(np.roll(pr, -1, 0) - pr, axis=1))]
        o = s.rng.uniform(0, 7, 2) if uvo is None else uvo; c = math.cos(math.radians(crease)); V, N, UV, F = [], [], [], []
        for i in range(m):
            ends = []
            for v, other in ((i, i - 1), ((i + 1) % m, (i + 1) % m)): n = en[i] + en[other] if en[i] @ en[other] > c else en[i]; ends.append((pr[v], n / np.linalg.norm(n)))
            b = len(V)
            for k in range(len(P)):
                for q, (d, n) in enumerate(ends): V.append(P[k] + R[k] * d[0] * mitre[k] + U[k] * d[1]); N.append(R[k] * n[0] + U[k] * n[1]); UV.append((W[i + q] + o[0], L[k] + o[1]))
            for k in range(len(P) - 1): j = b + 2 * k; F += [(j, j + 1, j + 3), (j, j + 3, j + 2)]
        V, N, F = np.array(V), np.array(N), np.array(F); f = F[0]
        if np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]) @ N[f[0]] < 0: F = F[:, ::-1]
        s.add(mat, V, F, N, UV, tint)
        if caps:
            t = earcut.triangulate_float64(pr, np.array([m], np.uint32)).reshape(-1, 3)
            for k, sg in ((0, -1), (len(P) - 1, 1)):
                v = P[k] + pr[:, :1] * R[k] + pr[:, 1:] * U[k]; g = t if np.cross(v[t[0][1]] - v[t[0][0]], v[t[0][2]] - v[t[0][0]]) @ T[k] * sg > 0 else t[:, ::-1]; s.add(mat, v, g, np.broadcast_to(T[k] * sg, v.shape), pr + o, tint)
    def square(s, mat, profile, c=(0, 0, 0), tint=None, chamfer=0., smooth=False, uvo=None):
        """Square-section turning: (half width, height) points from the bottom up, with flat faces and optional chamfered corners."""
        pr = np.asarray(profile, float); o = s.rng.uniform(0, 7, 2) if uvo is None else uvo; q = np.array([(-1, 1), (1, 1), (1, -1), (-1, -1)], float); H = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]
        if chamfer: k = lambda h: np.array([p for i in range(4) for p in ((q[i] * h + (q[i - 1] - q[i]) / 2 * min(chamfer, h * .5)), (q[i] * h + (q[(i + 1) % 4] - q[i]) / 2 * min(chamfer, h * .5)))])
        else: k = lambda h: q * h
        n = 8 if chamfer else 4
        for a in range(len(pr) - 1):
            A, B = k(pr[a, 0]), k(pr[a + 1, 0])
            for i in range(n):
                j = (i + 1) % n; v = np.array([(A[i][0], pr[a, 1], A[i][1]), (A[j][0], pr[a, 1], A[j][1]), (B[j][0], pr[a + 1, 1], B[j][1]), (B[i][0], pr[a + 1, 1], B[i][1])]) + np.asarray(c, float); N = np.cross(v[1] - v[0], v[2] - v[0]) + np.cross(v[2] - v[0], v[3] - v[0])
                if np.linalg.norm(N) < 1e-9: continue
                w = np.linalg.norm(v[1] - v[0]); w2 = np.linalg.norm(v[2] - v[3]); s.add(mat, v, [(0, 1, 2), (0, 2, 3)], np.broadcast_to(norm(N), (4, 3)), [(o[0] + i * .21 - w / 2, H[a] + o[1]), (o[0] + i * .21 + w / 2, H[a] + o[1]), (o[0] + i * .21 + w2 / 2, H[a + 1] + o[1]), (o[0] + i * .21 - w2 / 2, H[a + 1] + o[1])], tint)
        for h, sg, e in ((pr[0], -1, k(pr[0, 0])), (pr[-1], 1, k(pr[-1, 0]))):
            if h[0] < 1e-4: continue
            v = np.c_[e[:, 0], np.full(n, h[1]), e[:, 1]] + np.asarray(c, float); f = np.array([(0, i, i + 1) for i in range(1, n - 1)]); f = f if np.cross(v[f[0][1]] - v[0], v[f[0][2]] - v[0])[1] * sg > 0 else f[:, ::-1]; s.add(mat, v, f, np.broadcast_to(Y * sg, v.shape), e + o, tint)

    # --- cladding -----------------------------------------------------------
    def stones(s, frame, poly, mat='stone', rows=(0.15, 0.34), widths=(0.24, 0.66), proud=(0.015, 0.05), gap=0.012, d=0.0, palette=None, curve=None):
        """Random coursed rubble clipped to a polygon. Every stone is its own rough, bevelled block."""
        pal = palette or [(1.0, .90, .74), (.92, .80, .62), (.80, .70, .58), (1.06, .92, .70), (.72, .66, .58), (.98, .82, .60)]
        x0, y0, x1, y1 = poly.bounds; y = y0; rects = []
        while y < y1:
            h = s.rng.uniform(*rows); x = x0 - s.rng.uniform(0, .3)
            while x < x1:
                w = s.rng.uniform(*widths) * (0.8 + h * 1.2)
                if h > .27 and s.rng.random() < .3:
                    k = h * s.rng.uniform(.4, .6); rects += [(x, y, x + w, y + k), (x, y + k, x + w, y + h)]
                else: rects.append((x, y, x + w, y + h))
                x += w
            y += h
        for (a, b, c, e) in rects:
            r = sbox(a + gap / 2, b + gap / 2, c - gap / 2, e - gap / 2)
            g = r if poly.contains(r) else r.intersection(poly.buffer(-gap / 3))
            for pg in (g.geoms if hasattr(g, 'geoms') else [g]):
                if pg.geom_type != 'Polygon' or pg.area < 0.004: continue
                s._stone(frame, np.array(pg.exterior.coords)[:-1], mat, s.rng.uniform(*proud) + d, d, pal[s.rng.integers(len(pal))], curve)
    def _stone(s, frame, P, mat, h, d0, tint, curve=None):
        Q = []
        for i in range(len(P)):  # subdivide edges
            a, b = P[i], P[(i + 1) % len(P)]; n = max(1, int(np.linalg.norm(b - a) / 0.16))
            Q += [a + (b - a) * k / n for k in range(n)]
        Q = np.array(Q); n = len(Q); c = P.mean(0) if len(P) == 4 else np.array(Polygon(P).representative_point().coords[0])
        r = Q - c; L = np.linalg.norm(r, axis=1, keepdims=True) + 1e-6; m = min(L.min() * .5, 1)
        ring = lambda ins: c + r * np.maximum(1 - ins / L, .25)
        j = lambda k: s.rng.normal(0, k, n)
        hh = h - d0
        rings = [(ring(0), np.full(n, d0 - .02)), (ring(.004 + abs(j(.003))[:, None]), d0 + hh * .55 + j(hh * .08)), (ring(min(.03, m)), d0 + hh * .95 + j(hh * .12)), (ring(min(.09, m * 1.4)), d0 + hh + j(hh * .16))]
        UVo = s.rng.uniform(0, 7, 2); pts = np.concatenate([a for a, _ in rings] + [c[None]]); dep = np.concatenate([b for _, b in rings] + [[d0 + hh * 1.05]])
        F = []
        for k in range(len(rings) - 1):
            for i in range(n):
                a, b = k * n + i, k * n + (i + 1) % n; F += [a, b, b + n, a, b + n, a + n]
        k = (len(rings) - 1) * n; F += sum([[k + i, k + (i + 1) % n, len(pts) - 1] for i in range(n)], [])
        F = np.array(F).reshape(-1, 3)
        if Polygon(Q).exterior.is_ccw is False: F = F[:, ::-1]
        V = frame.p(pts[:, 0], pts[:, 1], dep) if curve is None else curve(pts[:, 0], pts[:, 1], dep)
        ao = np.concatenate([np.full(n, .45), np.full(n, .8), np.ones(n), np.ones(n), [1]])[:, None]
        s.add(mat, V, F, None, pts + UVo, s.tint(.09, tint) * ao)
    def shingles(s, frame, poly, mat='shingle', expose=0.17, widths=(0.11, 0.24), thick=0.022, overhang=0.03, base=(1, 1, 1)):
        """Individual shingles in courses up the slope (frame v points uphill)."""
        x0, y0, x1, y1 = poly.bounds; row = 0; y = y0 - overhang
        def across(h, m):
            """How far the roof reaches to each side of x = m at height h."""
            c = poly.intersection(sbox(x0 - 1, min(max(h, y0 + .002), y1 - .004), x1 + 1, min(max(h, y0 + .002), y1 - .004) + .001)); g = min(getattr(c, 'geoms', [c]), key=lambda q: max(q.bounds[0] - m, m - q.bounds[2]) if len(q.bounds) else 1e9); return (g.bounds[0], g.bounds[2]) if len(g.bounds) else (x0, x1)
        while y < y1:
            strip = poly.intersection(sbox(x0 - 1, max(y, y0) + .002, x1 + 1, max(y, y0) + expose * .5))
            for g in (strip.geoms if hasattr(strip, 'geoms') else [strip]):
                if g.is_empty: continue
                a, b = g.bounds[0], g.bounds[2]; x = a - s.rng.uniform(0, .1)
                while x < b - .015:
                    w = s.rng.uniform(*widths); l, r = max(x + .003, a), min(x + w - .003, b); x += w
                    if r - l < .02: continue
                    dy = s.rng.normal(0, .007); L = min(expose * 1.75, y1 - y + .02); t = thick * s.rng.uniform(.8, 1.35); ti = s.tint(.28, base)
                    l0, r0, l1, r1 = l, r, l, r
                    if l < a + .30 or r > b - .30:      # along a valley or hip the shingle is cut to the line
                        m = (l + r) / 2; (p0, p1), (q0, q1) = across(y, m), across(y + L, m); l0, r0 = np.clip((l, r), p0, max(p1, p0 + .001)); l1, r1 = np.clip((l, r), q0, max(q1, q0 + .001))
                    V = frame.p([l0, r0, r1, l1, l0, r0], [y + dy, y + dy, y + L, y + L, y + dy, y + dy], [t + .022, t + .022 + s.rng.normal(0, .002), .004, .004, .0, .0])
                    n = frame.n; f = norm(-frame.v + .2 * n); o = s.rng.uniform(0, 5, 2)
                    uv = np.array([(l, 0), (r, 0), (r, L), (l, L)]) + o
                    s.add(mat, V[:4], [0, 1, 2, 0, 2, 3], np.broadcast_to(n, (4, 3)), uv, ti)
                    s.add(mat, V[[4, 5, 1, 0]], [0, 1, 2, 0, 2, 3], np.broadcast_to(f, (4, 3)), uv * [1, .1], ti * .7)
                    s.add(mat, V[[4, 0, 3]], [0, 1, 2], np.broadcast_to(-frame.u, (3, 3)), uv[:3], ti * .6)
                    s.add(mat, V[[5, 2, 1]], [0, 1, 2], np.broadcast_to(frame.u, (3, 3)), uv[:3], ti * .6)
            y += expose; row += 1

    # --- output -------------------------------------------------------------
    def merged(s):
        out = {}
        for key, L in s.parts.items():
            o = 0; F = []
            for p in L: F.append(p[4] + o); o += len(p[0])
            if any(p[3].shape[1] == 4 for p in L): L = [(*p[:3], p[3] if p[3].shape[1] == 4 else np.c_[p[3], np.zeros(len(p[3]))], p[4]) for p in L]
            if any(p[2].shape[1] == 5 for p in L): L = [(*p[:2], p[2] if p[2].shape[1] == 5 else np.c_[p[2], p[0]], *p[3:]) for p in L]
            out[key] = [np.concatenate([p[i] for p in L]) for i in range(4)] + [np.concatenate(F)]
        return out
    def split(s, node, cell, level=None, cut=False):
        """Breaks a wide node into tiles, and at one or more floor levels if given. The Mobile renderer lights a mesh with
        at most 8 lamps, so large floors and walls need this. With cut, triangles longer than a tile are cut along the grid."""
        levels = [] if level is None else np.atleast_1d(level).tolist()
        for key in [q for q in s.parts if q[0] == node]:
            for part in s.parts.pop(key):
                V, N, UV, C, F = part
                if cut:
                    for ax in (0, 2): lo, hi = V[:, ax].min(), V[:, ax].max(); V, N, UV, C, F = slice_plane(V, N, UV, C, F, ax, [q * cell for q in range(math.floor(lo / cell) + 1, math.ceil(hi / cell))])
                    V, N, UV, C, F = slice_plane(V, N, UV, C, F, 1, levels)
                q = V[F].mean(1); g = np.floor(q[:, [0, 2]] / cell).astype(int); g = np.c_[g, (q[:, 1:2] > np.array(levels)).sum(1)] if levels else g
                for c in np.unique(g, axis=0):
                    f = F[(g == c).all(1)]; u, i = np.unique(f, return_inverse=True)
                    s.parts.setdefault((node + ''.join(f'_{int(v)}' for v in c).replace('-', 'm'), key[1]), []).append((V[u], N[u], UV[u], C[u], i.reshape(-1, 3)))
    def tris(s): return sum(len(p[4]) for L in s.parts.values() for p in L)
    def record(s, path):
        """Keeps the touches of each model in build_touches.json, under the name the game knows the model by."""
        here = os.path.dirname(os.path.abspath(__file__)); f = os.path.join(here, 'build_touches.json'); all_ = json.load(open(f)) if os.path.exists(f) else {}
        key = 'res://' + os.path.relpath(os.path.abspath(path), os.path.join(here, '../..')); r = lambda q: np.round(q, 5).tolist(); all_.pop(key, None)
        if s.touches: all_[key] = [dict(kind=t['kind'], pts=r(t['pts']), out=r(t['out']), along=r(t['along']), size=round(float(t['size']), 4)) for t in s.touches]
        open(f, 'w').write('{\n' + ',\n'.join(f'{json.dumps(q)}: {json.dumps(v, separators=(",", ":"))}' for q, v in sorted(all_.items())) + '\n}\n')
    def write(s, path):
        s.record(path)
        g = {'asset': {'version': '2.0', 'generator': 'moonlit-cottage pipeline'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [], 'accessors': [], 'bufferViews': [], 'buffers': []}
        blob = bytearray(); mats = {}
        def acc(a, ct, ty, tgt, mm=False, normalized=False):
            while len(blob) % 4: blob.append(0)
            b = a.tobytes(); g['bufferViews'].append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(b), 'target': tgt}); blob.extend(b)
            e = {'bufferView': len(g['bufferViews']) - 1, 'componentType': ct, 'count': len(a) if a.ndim > 1 else a.size, 'type': ty}
            if mm: e['min'], e['max'] = a.min(0).tolist(), a.max(0).tolist()
            if normalized: e['normalized'] = True
            g['accessors'].append(e); return len(g['accessors']) - 1
        nodes = {}
        for (node, mat), (V, N, UV, C, F) in s.merged().items():
            if mat not in mats: mats[mat] = len(g['materials']); g['materials'].append({'name': mat, 'pbrMetallicRoughness': {}})
            c8 = np.c_[(np.clip(C[:, :3] / 1.6, 0, 1) * 255).round().astype(np.uint8), (np.clip(C[:, 3], 0, 1) * 255).round().astype(np.uint8) if C.shape[1] == 4 else np.full(len(C), 255, np.uint8)]
            nodes.setdefault(node, []).append({'attributes': {'POSITION': acc(V.astype('<f4'), 5126, 'VEC3', 34962, True), 'NORMAL': acc(norm(N).astype('<f4'), 5126, 'VEC3', 34962), 'TEXCOORD_0': acc(UV[:, :2].astype('<f4'), 5126, 'VEC2', 34962), 'COLOR_0': acc(c8, 5121, 'VEC4', 34962, normalized=True)}, 'indices': acc(F.astype('<u4').ravel(), 5125, 'SCALAR', 34963), 'material': mats[mat]})
            if UV.shape[1] == 5: nodes[node][-1]['attributes'] |= {'TEXCOORD_2': acc(UV[:, 2:4].astype('<f4'), 5126, 'VEC2', 34962), 'TEXCOORD_3': acc(np.c_[UV[:, 4], np.ones(len(UV))].astype('<f4'), 5126, 'VEC2', 34962)}   # CUSTOM0 in Godot
        for surf, L in s.cols.items():
            o = 0; F = []
            for p in L: F.append(p[1] + o); o += len(p[0])
            V = np.concatenate([p[0] for p in L]).astype('<f4')
            nodes[f'col_{surf}-colonly'] = [{'attributes': {'POSITION': acc(V, 5126, 'VEC3', 34962, True)}, 'indices': acc(np.concatenate(F).astype('<u4').ravel(), 5125, 'SCALAR', 34963)}]
        for name, prims in nodes.items():
            g['meshes'].append({'name': name, 'primitives': prims}); g['nodes'].append({'name': name, 'mesh': len(g['meshes']) - 1}); g['scenes'][0]['nodes'].append(len(g['nodes']) - 1)
        g['buffers'] = [{'byteLength': len(blob)}]
        js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); blob += b'\0' * (-len(blob) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(blob), 0x004E4942) + blob)
        print(f'{path.split("/")[-1]}: {s.tris()} tris, {len(blob) / 1e6:.1f} MB')
