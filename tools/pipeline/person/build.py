"""Puts the person together and writes models/person/person.glb: one skeleton, one skinned mesh per material, face shapes.

Only what can be seen is written. Under her clothes there is no body: the head and neck stop inside the collar and the
hands stop inside the cuffs. Bones have no rest rotation, so a pose is just how far each bone has turned."""
import json, os, pickle, struct, sys
import numpy as np
from body import Body, BONES, FACE, INDEX, NAMES, PARENT
from clothes import unit, normals, compact, catmull_clark
from outfit import SOLE, Part, join
import hair, outfit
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
        d = unit(V - c); th = np.arccos(np.clip(d[:, 2], -1, 1)); bulge = .00115 * np.clip(1 - (th / .47) ** 2, 0, 1); V = c + d * (r * .985 + bulge)[:, None]
        k = np.hypot(d[:, 0], d[:, 1]); rr = np.where(d[:, 2] > 0, k, 2 - k) / 1.0; s = d[:, :2] / np.maximum(k, 1e-6)[:, None] * np.minimum(rr, .98)[:, None]; T = np.c_[.5 + s[:, 0] * .5, .5 - s[:, 1] * .5]
        P.append(Part('eye', V, f, T, W, np.tile([1., 1, 1, 1], (len(V), 1))))
    return join('person_eye', *P)
def mouth(b):
    P = []
    for g, c in (('helper-upper-teeth', (.80, .76, .68, 1)), ('helper-lower-teeth', (.74, .70, .62, 1)), ('helper-tongue', (.50, .20, .18, 1))): F, FT = b.group(g); P.append(piece(b, g, F, FT, refine=1 if 'teeth' in g else 0, shapes=True)); P[-1].C[:] = c; P[-1].V = P[-1].V - [0, 0, .0035]
    return merge('person_mouth', P)
def lashes(b):
    """Lashes grow from the edge of each lid, hair by hair, and close with it."""
    P = []; rng = np.random.default_rng(2)
    for a, sg in (('l', 1), ('r', -1)):
        for row, L, cnt, up in ((2, .0076, 90, 1), (1, .0032, 44, -1)):
            F, FT = b.group(f'helper-{a}-eyelashes-{row}'); used = np.unique(F); c = b.J[INDEX[f'eye_{a}']]; V = b.V[used]; W = b.W[used]; keys = list(FACE); D = np.stack([b.face[k][used] for k in keys], 1); rad = np.linalg.norm(V - c, axis=1)
            root = np.argsort(rad)[:max(12, len(used) // 3)]; x = np.abs(V[root, 0]); o = np.argsort(x); root, x = root[o], x[o]; VV, FF, UU, SRC, NN = [], [], [], [], []
            for k in range(cnt):
                t = (k + rng.uniform(-.4, .4)) / cnt; X = np.interp(t, [0, 1], [x[1], x[-2]]); i = np.argsort(np.abs(x - X))[:3]; w = 1 / (np.abs(x[i] - X) + 4e-4); w /= w.sum(); p = (V[root[i]] * w[:, None]).sum(0); out = unit(p - c); ln = L * (.55 + .55 * np.sin(np.pi * np.clip(t * .85 + .12, 0, 1))) * rng.uniform(.75, 1.1) * (1 if row == 2 else .8); fan = np.array([sg * (t - .42) * .95 + rng.normal(0, .10), 0, 0])
                g = np.linspace(0, 1, 5); d = unit(out * .75 + np.array([0, 0, .55]) + fan + [0, -.12 * up, 0]); lift = np.array([0, up * (1 if up > 0 else .5), 0]); Q = p + d * (g * ln)[:, None] + lift * (g ** 2.0 * ln * .62)[:, None]; wd = .00030 * (1 - g * .85) * (1 if up > 0 else .55); s = unit(np.cross(d, lift)); n0 = sum(map(len, VV)); VV.append(np.vstack([Q - s * wd[:, None], Q + s * wd[:, None]])); FF += [(n0 + j, n0 + j + 1, n0 + 6 + j, n0 + 5 + j) for j in range(4)]; UU.append(np.tile(np.c_[g, g], (2, 1))); SRC += [root[i[0]]] * 10; NN += [unit(out + [0, .3, .5])] * 10
            VV, SRC = np.vstack(VV), np.array(SRC); p = Part('l', VV, np.array(FF), np.vstack(UU), W[SRC], np.tile([.02, .014, .012, 1], (len(VV), 1)), N=np.array(NN))
            for i, kk in enumerate(keys):
                d = D[SRC, i]
                if np.abs(d).max() > 2e-4: p.shapes[kk] = (d[p.src], np.zeros_like(d[p.src]))
            P.append(p)
    return merge('person_lash', P)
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
    for a in 'lr': h, e = b.J[INDEX[f'hand_{a}']], b.J[INDEX[f'forearm_{a}']]; hand |= ((c - h) @ unit(h - e) > -.045) & (np.sign(c[:, 0]) == np.sign(h[0])) & (np.abs(c[:, 0]) > .3)
    h = piece(b, 'head', F[head], FT[head], refine=1); q = piece(b, 'hands', F[hand], FT[hand], refine=1, shapes=False); q.C[:, 0] = 0; return merge('person_skin', [h, q])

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
    nodes.append({'name': 'Person', 'children': list(range(1, k0 + 1))}); nodes += [{'name': p.name.replace('person_', '').capitalize(), 'mesh': i, 'skin': 0} for i, p in enumerate(parts)]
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
    for f in sorted(glob.glob(ROOT + '/textures/person/*.*g')) + [OUT]:
        if os.path.exists(f + '.import'): continue
        rel = os.path.relpath(f, ROOT); nor, hair_ = '_nor' in f, f.endswith('hair.png')
        if f.endswith('.glb'): t = f'[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\nmeshes/ensure_tangents=true\nmeshes/generate_lods=true\nmeshes/create_shadow_meshes=true\nmeshes/light_baking=0\nanimation/import=false\nimport_script/path="res://tools/post_import.gd"\n'
        else: t = f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map={1 if nor else 2}\nmipmaps/generate=true\nmipmaps/preserve_alpha_test_coverage={"true" if hair_ else "false"}\nmipmaps/alpha_test_threshold=0.42\ndetect_3d/compress_to=0\n'
        open(f + '.import', 'w').write(t)

def everything(b):
    clothes = pickle.load(open('/opt/assets/person/outfit.pkl', 'rb')); H, tie, K = hair.build(b); cap = hair.shell(b, K); parts = [skin(b), eyes(b), mouth(b), lashes(b)]
    cap.name, H.name, tie.name = 'person_scalp', 'person_hair', 'person_tie'
    for p in clothes: p.name = 'person_' + p.name
    parts += list(clothes) + [cap, tie, H]; return parts, H.tail
if __name__ == '__main__':
    b = Body(); parts, tail = everything(b); names = NAMES + [f'tail{i + 1}' for i in range(hair.TAIL)]; J = np.vstack([b.J, tail[:hair.TAIL]]); par = PARENT + [INDEX['head']] + [len(NAMES) + i for i in range(hair.TAIL - 1)]
    for p in parts:
        if p.W.shape[1] < len(names): p.W = np.hstack([p.W, np.zeros((len(p.W), len(names) - p.W.shape[1]))])
        p.V = p.V + [0, SOLE, 0]; print(f'{p.name:16s} {len(p.V):6d} verts {len(p.F):6d} tris  shapes {len(p.shapes)}')
    J = J + [0, SOLE, 0]; write(parts, J, names, par, OUT); imports(); print(OUT, os.path.getsize(OUT) // 1024, 'KB', sum(len(p.F) for p in parts), 'tris')
