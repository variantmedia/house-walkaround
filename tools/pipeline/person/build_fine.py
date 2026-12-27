"""Writes models/person/person_fine.glb: the finer version of her, on the same skeleton and with the same node names as person.glb,
so that the game can lay one over the other. Run after clothes.py, outfit.py and fine_skin.py."""
import functools, os, pickle
import numpy as np
from scipy.spatial import cKDTree
import build, fine_hair, fine_skin, hair
from body import FACE, INDEX, NAMES, PARENT
from build import ROOT, merge, piece
from clothes import unit
from face import along, lid_roots
from fine import FineBody
from outfit import SOLE, SRC, Part
OUT = ROOT + '/models/person/person_fine.glb'
hairs = functools.partial(build.hairs, tell=True)
LASH = np.array([.030, .020, .016]); BROW = np.array([.098, .062, .045])

def lashes(b):
    """Upper lashes in tufts, longest past the middle, that dip and then curl; a sparse short row below; brows laid hair by hair."""
    P = []; rng = np.random.default_rng(6); F = np.unique(b.group('body')[0]); skin_ = F[(b.V[F][:, 1] > 1.5) & (b.V[F][:, 2] > .06)]; near_ = cKDTree(b.V[skin_])
    F, FT = b.group('body'); c = b.V[F].mean(1); on = (c[:, 1] > 1.54) & (c[:, 2] > .05); fine = piece(b, 'head', F[on], FT[on], refine=2, shapes=False); flat = cKDTree(fine.V[:, :2])
    def follow(p): d, i = near_.query(p, k=4); w = 1 / (d + 5e-4) ** 2; return skin_[i], w / w.sum(1, keepdims=True)
    for a, sg in (('l', 1), ('r', -1)):
        c = b.J[INDEX[f'eye_{a}']]
        for row, L, cnt, up in ((2, .0092, 400, 1), (1, .0042, 80, -1)):
            r = lid_roots(b, a, row); t = np.sort(np.clip((np.arange(cnt) + rng.uniform(-.5, .5, cnt)) / cnt, .05, .94)); p = along(r, b.V, t); o = unit(p - c); every = 4.2 / cnt; tuft = np.round(t / every) * every; lean = (tuft - .42) * .62 + (tuft - t) * 7
            ln = L * np.interp(t, [0, .15, .55, .85, 1], [.45, .72, 1, .86, .30]) * rng.uniform(.66, 1.06, cnt); way = o * .55 + np.c_[sg * lean, np.full(cnt, -.24 if up > 0 else -.32), np.full(cnt, .72)] + rng.normal(0, .045, (cnt, 3)); bend = np.c_[sg * lean * .15, np.full(cnt, .74 if up > 0 else -.12), np.full(cnt, -.12)] * rng.uniform(.8, 1.2, (cnt, 1))
            idx = np.clip(t * (len(r) - 1), 0, len(r) - 1.001); i0 = idx.astype(int); f = idx - i0; P.append(hairs('l', b, p + o * .0002, way, bend, ln, np.where(up > 0, .000085, .000042) * rng.uniform(.8, 1.2, cnt), (np.c_[r[i0], r[i0 + 1]], np.c_[1 - f, f]), LASH * rng.uniform(.6, 1.2, (cnt, 1))))
        k = 620; t = rng.uniform(0, 1, k) ** .90; x, y, h = fine_skin.brow(*b.J[INDEX['eye_l']][:2], t); s = rng.uniform(-1, 1, k); y = y + s * h * .95; i = flat.query(np.c_[sg * x, y])[1]; p, n = fine.V[i], fine.N[i]
        ang = np.radians(74 - 64 * np.minimum(t * 1.6, 1) - 26 * np.maximum(s, 0) * np.minimum(t * 2, 1) + 14 * np.maximum(-s, 0) + rng.normal(0, 8, k)); way = np.c_[sg * np.cos(ang), np.sin(ang), np.zeros(k)]; way = way - n * (way * n).sum(1)[:, None] + n * .15; bend = np.c_[sg * np.full(k, .16), -.18 * np.sin(ang), np.zeros(k)] - n * .11
        # Sparse where the brow begins, so that it has no blunt end
        ln = rng.uniform(.0050, .0092, k) * (1 - .38 * t); wide = rng.uniform(.000036, .000056, k); tone = BROW * rng.uniform(.6, 1.7, (k, 1)); at, share = follow(p); on = rng.uniform(0, 1, k) < np.clip(.16 + t * 3.6, 0, .92)
        P.append(hairs('b', b, (p - n * .0001)[on], way[on], bend[on], ln[on], wide[on], (at[on], share[on]), tone[on]))
    return merge('person_lashfine', P)

if __name__ == '__main__':
    b = FineBody(); clothes = pickle.load(open(SRC + '/outfit_fine.pkl', 'rb')); H, K, tail, comb, D, g = fine_hair.build(b); loose = merge('person_strands', fine_hair.strands(b, K, comb, D, g, hairs)); loose.shapes = {}
    _, tie, _ = hair.build(b); parts = [build.skin(b), build.eyes(b), build.mouth(b), lashes(b), build.tears(b)]; cap = fine_hair.shell(b, K)
    for p, name in zip(parts, ('skinfine', 'eyefine', 'mouth', 'lashfine', 'tear')): p.name = 'person_' + name
    for p, name in zip(clothes, ('jumperfine', 'jeansfine', 'boots')): p.name = 'person_' + name
    cap.name, H.name, tie.name = 'person_scalpfine', 'person_hairfine', 'person_tie'; parts += list(clothes) + [cap, tie, H, loose]
    names = NAMES + [f'tail{i + 1}' for i in range(hair.TAIL)]; J = np.vstack([b.J, tail[:hair.TAIL]]) + [0, SOLE, 0]; par = PARENT + [INDEX['head']] + [len(NAMES) + i for i in range(hair.TAIL - 1)]
    for p in parts:
        if p.W.shape[1] < len(names): p.W = np.hstack([p.W, np.zeros((len(p.W), len(names) - p.W.shape[1]))])
        p.V = p.V + [0, SOLE, 0]; print(f'{p.name:18s} {len(p.V):6d} verts {len(p.F):6d} tris  shapes {len(p.shapes)}')
    build.write(parts, J, names, par, OUT); build.imports(); print(OUT, os.path.getsize(OUT) // 1024, 'KB', sum(len(p.F) for p in parts), 'tris')
