"""Puts the person together and writes models/person/person.glb: one skeleton, one skinned mesh per material, face shapes.

Only what can be seen is written. Under her clothes there is no body: the head and neck stop inside the collar and the
hands stop inside the cuffs. Bones have no rest rotation, so a pose is just how far each bone has turned."""
import json, os, pickle, struct, sys
import numpy as np
from body import Body, BONES, FACE, INDEX, NAMES, PARENT
from clothes import unit, normals, compact, catmull_clark
from outfit import SOLE, Part, join
from scipy.spatial import cKDTree
import face, hair, outfit
from face import along, lid_roots
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..')); OUT = ROOT + '/models/person/person.glb'
VERSION = 1

def piece(b, name, F, FT, uv=None, refine=1, shapes=True, tone=None):
    """A piece of the base mesh with its own shapes and weights, smoothed once."""
    used = np.unique(F); at = np.full(len(b.V), -1); at[used] = np.arange(len(used)); f = at[F]; tused = np.unique(FT); tat = np.full(len(b.T), -1); tat[tused] = np.arange(len(tused)); ft = tat[FT]
    V, W, T = b.V[used], b.W[used], (b.T if uv is None else uv)[tused].copy(); keys = list(FACE); D = np.stack([b.face[k][used] for k in keys], 1).reshape(len(used), -1)
    if uv is None: T[:, 1] = 1 - T[:, 1]
    for _ in range(refine): (V, f2, W, D), (T, ft2, *_r) = catmull_clark(V, f, W, D), split_uv(T, ft); f, ft = f2, ft2
    p = Part(name, V, f, T, W, tone, FUV=ft); D = D.reshape(len(V), len(keys), 3)
    if shapes:
        for i, k in enumerate(keys):
            d = D[:, i]
            if np.abs(d).max() < 2e-4: continue
            n = normals(V + d, f) - normals(V, f); p.shapes[k] = (d[p.src], n[p.src])
    return p
def split_uv(T, ft):
    """Texture coordinates are split evenly, not smoothed, so seams stay put. Matches the face order catmull_clark gives."""
    e = {}; V = [*T]; E = lambda a, b: e.setdefault((min(a, b), max(a, b)), None); mid = {}
    def m(a, b):
        k = (min(a, b), max(a, b))
        if k not in mid: mid[k] = len(V); V.append((T[a] + T[b]) / 2)
        return mid[k]
    out = []
    cs = []
    for q in ft: cs.append(len(V)); V.append(T[q].mean(0))
    ms = [[m(q[i], q[(i + 1) % 4]) for i in range(4)] for q in ft]
    for i in range(4):
        for j, q in enumerate(ft): out.append((q[i], ms[j][i], cs[j], ms[j][i - 1]))
    return np.array(V), np.array(out)

def eyes(b):
    P = []
    for a in 'lr':
        F, FT = b.group(f'helper-{a}-eye'); c = b.J[INDEX[f'eye_{a}']]; uv = np.zeros_like(b.T); r = .01574
        # Drawn from straight ahead; the back of the eye takes the white at the picture's rim
        for f, t in zip(F, FT): d = (b.V[f] - c) / r; uv[t] = d[:, :2]
        used = np.unique(F); f, V, W = compact(F, b.V, b.W)
        for _ in range(2): V, f, W = catmull_clark(V, f, W)
        d = unit(V - c); th = np.arccos(np.clip(d[:, 2], -1, 1)); bulge = .00095 * np.clip(1 - (th / .43) ** 2, 0, 1); V = c + d * (r * .985 + bulge)[:, None]
        k = np.hypot(d[:, 0], d[:, 1]); rr = np.where(d[:, 2] > 0, k, 2 - k) / 1.0; s = d[:, :2] / np.maximum(k, 1e-6)[:, None] * np.minimum(rr, .98)[:, None]; T = np.c_[.5 + s[:, 0] * .5, .5 - s[:, 1] * .5]
        P.append(Part('eye', V, f, T, W, np.tile([1., 1, 1, 1], (len(V), 1))))
    return join('person_eye', *P)
def mouth(b):
    P = []
    for g, c in (('helper-upper-teeth', (.80, .76, .68, 1)), ('helper-lower-teeth', (.74, .70, .62, 1)), ('helper-tongue', (.50, .20, .18, 1))): F, FT = b.group(g); P.append(piece(b, g, F, FT, refine=1 if 'teeth' in g else 0, shapes=True)); P[-1].C[:] = c; P[-1].V = P[-1].V - [0, 0, .0035]
    return merge('person_mouth', P)
def hairs(name, b, roots, ways, bends, length, wide, near, tone, tell=False):
    """Single hairs: each a narrow strip from its root along way, bending toward bend, that moves with the skin near its root.
    near: for each hair, base points and how much it follows each. tell: put half its width in the alpha, for strands.gdshader."""
    m = 6; g = np.linspace(0, 1, m)[None, :, None]; ln = np.asarray(length)[:, None, None]; Q = roots[:, None] + unit(ways)[:, None] * g * ln + bends[:, None] * g ** 2 * ln; T = unit(np.gradient(Q, axis=1).reshape(-1, 3)).reshape(Q.shape); out = unit(roots - b.J[INDEX['head']] - [0, .05, 0])[:, None]
    face_ = np.broadcast_to(np.array([0, .15, 1.]), Q.shape); S = unit(np.cross(T, face_).reshape(-1, 3)).reshape(Q.shape); w = (np.asarray(wide)[:, None, None] * (1 - g ** 1.5 * .92)); V = np.concatenate([Q - S * w, Q + S * w], 1).reshape(-1, 3); k = len(roots)
    F = (np.arange(k)[:, None, None] * 2 * m + np.array([(j, m + j, m + 1 + j, j + 1) for j in range(m - 1)])[None]).reshape(-1, 4); ids, ws = near; W = (b.W[ids] * ws[..., None]).sum(1); C = np.c_[np.repeat(tone, 2 * m, 0), np.ones(k * 2 * m)]; UV = np.tile(np.c_[np.tile(np.linspace(0, 1, m), 2), np.repeat([0, 1.], m)], (k, 1)); N = np.broadcast_to(unit(out[:, 0] * .5 + [0, .35, .8])[:, None], (k, 2 * m, 3)).reshape(-1, 3)
    if tell: C[:, 3] = np.clip(np.concatenate([w, w], 1).ravel() / 1e-4, 0, 1)
    p = Part(name, V, F, UV, np.repeat(W, 2 * m, 0), C, N=N)
    for kk in FACE:
        d = np.repeat((b.face[kk][ids] * ws[..., None]).sum(1), 2 * m, 0)
        if np.abs(d).max() > 2e-4: p.shapes[kk] = (d[p.src], np.zeros_like(d[p.src]))
    return p
def lashes(b):
    """Lashes grow from the edge of each lid, a few to a tuft, dip and curl up; brows lie along the bone. All close and lift with the skin."""
    P = []; rng = np.random.default_rng(2); F = np.unique(b.group('body')[0]); skin_ = F[(b.V[F][:, 1] > 1.5) & (b.V[F][:, 2] > .06)]; body_ = cKDTree(b.V[skin_])
    fine = piece(b, 'head', *(lambda F, FT, c: (F[c], FT[c]))(*b.group('body'), (lambda c: (c[:, 1] > 1.54) & (c[:, 2] > .05))(b.V[b.group('body')[0]].mean(1))), refine=2, shapes=False); flat = cKDTree(fine.V[:, :2])
    def follow(p): d, i = body_.query(p, k=4); w = 1 / (d + 5e-4) ** 2; return skin_[i], w / w.sum(1, keepdims=True)
    for a, sg in (('l', 1), ('r', -1)):
        c = b.J[INDEX[f'eye_{a}']]
        for row, L, cnt, up in ((2, .0082, 150, 1), (1, .0040, 64, -1)):
            r = lid_roots(b, a, row); t = np.sort(np.clip((np.arange(cnt) + rng.uniform(-.5, .5, cnt)) / cnt, .03, .985)); p = along(r, b.V, t); o = unit(p - c); tuft = np.round(t * cnt / 3.2) * 3.2 / cnt; lean = (tuft - .42) * .80 + (tuft - t) * 4
            ln = L * np.interp(t, [0, .15, .55, .85, 1], [.40, .68, 1, .95, .50]) * rng.uniform(.72, 1.08, cnt); way = o * .55 + np.c_[sg * lean, np.full(cnt, -.26 * up if up > 0 else -.30), np.full(cnt, .72)] + rng.normal(0, .05, (cnt, 3)); bend = np.c_[sg * lean * .15, np.full(cnt, .66 if up > 0 else -.10), np.full(cnt, -.10)] * rng.uniform(.8, 1.2, (cnt, 1))
            root = lambda A: along(r, A, t); idx = np.clip(t * (len(r) - 1), 0, len(r) - 1.001); i0 = idx.astype(int); f = idx - i0; near = (np.c_[r[i0], r[i0 + 1]], np.c_[1 - f, f]); P.append(hairs('l', b, p + o * .0002, way, bend, ln, np.where(up > 0, .000135, .000085) * rng.uniform(.8, 1.15, cnt), near, np.tile([.011, .008, .007], (cnt, 1)) * rng.uniform(.8, 1.6, (cnt, 1))))
        # The brow: up from the root by the nose, then swept out along the bone, the top row combed down over the lower
        k = 300; t = rng.uniform(0, 1, k) ** .92; x, y, h = face.brow(*b.J[INDEX['eye_l']][:2], t); s = rng.uniform(-1, 1, k); y = y + s * h * .92; i = flat.query(np.c_[sg * x, y])[1]; p, n = fine.V[i], fine.N[i]
        ang = np.radians(72 - 62 * np.minimum(t * 1.6, 1) - 26 * np.maximum(s, 0) * np.minimum(t * 2, 1) + 12 * np.maximum(-s, 0) + rng.normal(0, 7, k)); way = np.c_[sg * np.cos(ang), np.sin(ang), np.zeros(k)]; way = way - n * (way * n).sum(1)[:, None] + n * .16; bend = np.c_[sg * np.full(k, .16), -.18 * np.sin(ang), np.zeros(k)] - n * .10
        P.append(hairs('b', b, p - n * .0001, way, bend, rng.uniform(.0048, .0082, k) * (1 - .35 * t), rng.uniform(.000085, .000135, k), follow(p), np.tile([.062, .036, .024], (k, 1)) * rng.uniform(.6, 1.7, (k, 1))))
    return merge('person_lash', P)
def edge_hairs(b, K, count=1300):
    """The finest hairs, one by one, where the hair begins: they thin out over the forehead and temples, so it has no border."""
    rng = np.random.default_rng(12); F = np.unique(b.group('body')[0]); skin_ = F[(b.V[F][:, 1] > 1.52) & (b.V[F][:, 2] > -.03)]; body_ = cKDTree(b.V[skin_])
    az = rng.uniform(-1.30, 1.30, count); el = np.interp(np.abs(az), *hair.EDGE) + .010 - np.abs(rng.normal(0, .034, count)); d = np.c_[np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)]; p = K.on(d, 0.)
    n = unit(np.cross(K.on(d + [0, .01, 0], 0.) - p, K.on(d + np.c_[np.cos(az), 0 * az, -np.sin(az)] * .01, 0.) - p)); n *= np.sign((n * d).sum(1))[:, None]
    side = np.sign(az - .16); front = np.clip(np.cos(az), 0, 1); way = np.c_[side * front * .55, .30 * front + .10, -np.ones(count)] + rng.normal(0, .16, (count, 3)); way = unit(way - n * (way * n).sum(1)[:, None]) + n * rng.uniform(.10, .30, count)[:, None]
    # A loose wisp in front of each ear
    P = []
    for sg, k in ((1, 17), (-1, 13)):
        o = unit(np.c_[sg * rng.normal(.86, .03, k), rng.normal(.16, .07, k), rng.normal(.50, .04, k)]); r0 = K.on(o, 0.); ln = rng.uniform(.045, .085, k); q, i = body_.query(r0, k=4); w = 1 / (q + 5e-4) ** 2
        P.append(hairs('w', b, r0, np.c_[sg * rng.normal(.34, .05, k), rng.normal(-.35, .10, k), rng.normal(.34, .08, k)], np.c_[sg * rng.normal(-.30, .05, k), rng.normal(-.75, .08, k), rng.normal(-.42, .10, k)], ln, rng.uniform(.000040, .000062, k), (skin_[i], w / w.sum(1, keepdims=True)), np.tile([.125, .078, .052], (k, 1)) * rng.uniform(.7, 1.6, (k, 1))))
    low = np.clip((np.interp(np.abs(az), *hair.EDGE) - el) / .06, 0, 1); q, i = body_.query(p, k=4); w = 1 / (q + 5e-4) ** 2
    return merge('h', P + [hairs('h', b, p - n * .0002, way, -n * .22, rng.uniform(.008, .019, count) * (1 - .55 * low), rng.uniform(.000032, .000060, count) * (1 - .35 * low), (skin_[i], w / w.sum(1, keepdims=True)), np.tile([.125, .078, .052], (count, 1)) * rng.uniform(.6, 1.7, (count, 1)))])
def tears(b):
    """The wet line where the lower lid meets the eye: water climbs a little way up both, so it is hollow, and finds a light wherever one is."""
    P = []; m, k = 44, 6; R = .01574 * .985 + .00006
    for a in 'lr':
        c = b.J[INDEX[f'eye_{a}']]; r = lid_roots(b, a, 1); t = np.linspace(.015, .985, m); p = along(r, b.V, t); d = unit(p - c); high = .00062 * np.sin(np.pi * np.clip(t * .94 + .03, 0, 1)) ** .5
        up = np.array([0, 1., 0]) - d * d[:, 1:2]; A = c + unit(d * R + unit(up) * high[:, None]) * R; B = c + d * np.maximum(np.linalg.norm(p - c, axis=1), R + .0002)[:, None] + unit(up) * .00006; C = c + unit(d * R + unit(up) * high[:, None] * .12) * (R + .00004)
        s = np.linspace(0, 1, k)[None, :, None]; Q = A[:, None] * (1 - s) ** 2 + 2 * C[:, None] * s * (1 - s) + B[:, None] * s ** 2; N = unit(np.cross(np.gradient(Q, axis=1).reshape(-1, 3), np.gradient(Q, axis=0).reshape(-1, 3))).reshape(Q.shape); N = N * np.sign((N * (d + .5 * unit(up))[:, None]).sum(2, keepdims=True))
        idx = np.clip(t * (len(r) - 1), 0, len(r) - 1.001); i0 = idx.astype(int); f = idx - i0; near = np.c_[r[i0], r[i0 + 1]]; ws = np.c_[1 - f, f]; F = np.array([(i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j) for i in range(m - 1) for j in range(k - 1)])
        T = np.c_[np.repeat(t, k), np.tile(np.linspace(0, 1, k), m)]; q = Part('tear', Q.reshape(-1, 3), F, T, np.repeat((b.W[near] * ws[..., None]).sum(1), k, 0), np.ones((m * k, 4)), N=N.reshape(-1, 3))
        for kk in FACE:
            D = np.repeat((b.face[kk][near] * ws[..., None]).sum(1), k, 0)
            if np.abs(D).max() > 2e-4: q.shapes[kk] = (D[q.src], np.zeros_like(D[q.src]))
        P.append(q)
    return merge('person_tear', P)
def merge(name, P):
    o = join(name, *P); n = np.cumsum([0] + [len(p.V) for p in P])
    for k in FACE:
        if any(k in p.shapes for p in P):
            a = np.zeros((n[-1], 3)); c = np.zeros((n[-1], 3))
            for p, i in zip(P, n):
                if k in p.shapes: a[i:i + len(p.V)], c[i:i + len(p.V)] = p.shapes[k]
            o.shapes[k] = (a, c)
    return o
def skin(b):
    """Head and neck down to inside the collar, and the hands from inside the cuffs."""
    F, FT = b.group('body'); c = b.V[F].mean(1); head = (c[:, 1] > 1.355) & (np.abs(c[:, 0]) < .12)
    hand = np.zeros(len(F), bool)
    for a in 'lr': h, e = b.J[INDEX[f'hand_{a}']], b.J[INDEX[f'forearm_{a}']]; hand |= ((c - h) @ unit(h - e) > -.075) & (np.sign(c[:, 0]) == np.sign(h[0])) & (np.abs(c[:, 0]) > .3)
    uv = face.sheet(b); h = piece(b, 'head', F[head], FT[head], uv=uv, refine=1); q = piece(b, 'hands', F[hand], FT[hand], uv=uv, refine=1, shapes=False); q.C[:, 0] = 0; return merge('person_skin', [h, q])

def node_name(part):
    """person_skin and the finer person_skinfine are both the node Skin, so that one can stand in for the other."""
    return part.replace('person_', '').removesuffix('fine').capitalize()
def write(parts, J, names, parents, path):
    """A glTF with one skeleton."""
    buf = bytearray(); views, acc = [], []
    def put(a, comp, typ, target=None, bounds=False, norm=False):
        while len(buf) % 4: buf.append(0)
        v = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': a.nbytes}; buf.extend(a.tobytes())
        if target: v['target'] = target
        views.append(v); d = {'bufferView': len(views) - 1, 'componentType': comp, 'count': len(a), 'type': typ}
        if bounds: d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        if norm: d['normalized'] = True
        acc.append(d); return len(acc) - 1
    f32 = lambda a: np.ascontiguousarray(a, np.float32); nodes = []; k0 = 1 + len(parts)
    kids = [[] for _ in names]
    for i, p in enumerate(parents):
        if p >= 0: kids[p].append(i)
    ibm = np.tile(np.eye(4), (len(J), 1, 1)); ibm[:, 3, :3] = -J; skins = [{'inverseBindMatrices': put(f32(ibm).reshape(-1, 16), 5126, 'MAT4'), 'joints': [k0 + 1 + i for i in range(len(J))], 'skeleton': k0 + 1}]
    meshes, mats = [], []
    for m, p in enumerate(parts):
        o = np.argsort(-p.W, 1)[:, :4]; w = np.take_along_axis(p.W, o, 1); w = w / w.sum(1, keepdims=True); o = np.where(w > 0, o, 0); wq = np.round(w * 65535).astype(int); wq[:, 0] += 65535 - wq.sum(1)
        at = {'POSITION': put(f32(p.V), 5126, 'VEC3', 34962, True), 'NORMAL': put(f32(unit(p.N)), 5126, 'VEC3', 34962), 'TEXCOORD_0': put(f32(p.UV), 5126, 'VEC2', 34962), 'TEXCOORD_1': put(f32(p.V[:, [0, 1]]), 5126, 'VEC2', 34962), 'COLOR_0': put(np.ascontiguousarray(np.clip(p.C * 65535, 0, 65535), np.uint16), 5123, 'VEC4', 34962, norm=True), 'JOINTS_0': put(o.astype(np.uint8).copy(), 5121, 'VEC4', 34962), 'WEIGHTS_0': put(wq.astype(np.uint16), 5123, 'VEC4', 34962, norm=True)}
        prim = {'attributes': at, 'indices': put(p.F.astype(np.uint32).ravel(), 5125, 'SCALAR', 34963), 'material': m}; me = {'name': p.name, 'primitives': [prim]}
        if p.shapes: prim['targets'] = [{'POSITION': put(f32(d), 5126, 'VEC3', 34962, True), 'NORMAL': put(f32(n), 5126, 'VEC3', 34962)} for d, n in p.shapes.values()]; me['extras'] = {'targetNames': list(p.shapes)}; me['weights'] = [0] * len(p.shapes)
        meshes.append(me); mats.append({'name': p.name, 'doubleSided': False})
    nodes.append({'name': 'Person', 'children': list(range(1, k0 + 1))}); nodes += [{'name': node_name(p.name), 'mesh': i, 'skin': 0} for i, p in enumerate(parts)]
    nodes.append({'name': 'Skeleton', 'children': [k0 + 1 + i for i, q in enumerate(parents) if q < 0]})
    for i, n in enumerate(names):
        d = {'name': n, 'translation': (J[i] - (J[parents[i]] if parents[i] >= 0 else 0)).tolist()}
        if kids[i]: d['children'] = [k0 + 1 + c for c in kids[i]]
        nodes.append(d)
    g = {'asset': {'version': '2.0', 'generator': 'house-walkaround person pipeline'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': nodes, 'meshes': meshes, 'materials': mats, 'skins': skins, 'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': len(buf)}]}
    j = json.dumps(g, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    while len(buf) % 4: buf.append(0)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(buf)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(buf), 0x4E4942) + buf)

def imports():
    """Tells Godot how to import what this folder wrote. Existing settings are left alone."""
    import glob
    for f in sorted(glob.glob(ROOT + '/textures/person/*.*g')) + sorted(glob.glob(ROOT + '/models/person/*.glb')):
        if os.path.exists(f + '.import'): continue
        rel = os.path.relpath(f, ROOT); nor, hair_ = '_nor' in f, f.endswith('hair.png')
        if f.endswith('.glb'): t = f'[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\nmeshes/ensure_tangents=true\nmeshes/generate_lods=true\nmeshes/create_shadow_meshes=true\nmeshes/light_baking=0\nanimation/import=false\nimport_script/path="res://tools/post_import.gd"\n'
        else: t = f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map={1 if nor else 2}\nmipmaps/generate=true\nmipmaps/preserve_alpha_test_coverage={"true" if hair_ else "false"}\nmipmaps/alpha_test_threshold=0.42\ndetect_3d/compress_to=0\n'
        open(f + '.import', 'w').write(t)

def everything(b):
    clothes = pickle.load(open('/opt/assets/person/outfit.pkl', 'rb')); H, tie, K = hair.build(b); cap = hair.shell(b, K); parts = [skin(b), eyes(b), mouth(b), merge('person_lash', [lashes(b), edge_hairs(b, K)]), tears(b)]
    cap.name, H.name, tie.name = 'person_scalp', 'person_hair', 'person_tie'
    for p in clothes: p.name = 'person_' + p.name
    parts += list(clothes) + [cap, tie, H]; return parts, H.tail
if __name__ == '__main__':
    b = Body(); parts, tail = everything(b); names = NAMES + [f'tail{i + 1}' for i in range(hair.TAIL)]; J = np.vstack([b.J, tail[:hair.TAIL]]); par = PARENT + [INDEX['head']] + [len(NAMES) + i for i in range(hair.TAIL - 1)]
    for p in parts:
        if p.W.shape[1] < len(names): p.W = np.hstack([p.W, np.zeros((len(p.W), len(names) - p.W.shape[1]))])
        p.V = p.V + [0, SOLE, 0]; print(f'{p.name:16s} {len(p.V):6d} verts {len(p.F):6d} tris  shapes {len(p.shapes)}')
    J = J + [0, SOLE, 0]; write(parts, J, names, par, OUT); imports(); print(OUT, os.path.getsize(OUT) // 1024, 'KB', sum(len(p.F) for p in parts), 'tris')
