"""Paints models/foliage/fir_a.glb into a side-on card texture for distant firs."""
import json, struct, os
import numpy as np, cv2
from scipy import ndimage as ndi
R = '../../'; H, W = 1024, 384; SPAN = 15.3; WIDTH = SPAN * W / H

def read(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); blob = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(blob, t, a['count'] * c, v['byteOffset']).reshape(-1, c)
    for m in j['meshes']:
        for p in m['primitives']: a = p['attributes']; yield j['materials'][p['material']]['name'], acc(a['POSITION']), acc(a['TEXCOORD_0']), acc(a['COLOR_0'])[:, :3] / 255 * 1.6, acc(p['indices']).reshape(-1, 3)

def bake():
    tex = cv2.imread(R + 'textures/foliage/fir_diff.png', -1).astype(np.float32) / 255; th, tw = tex.shape[:2]
    img = np.zeros((H, W, 4), np.float32); tris = []
    for name, V, UV, C, F in read(R + 'models/foliage/fir_a.glb'):
        P = V.astype(float) * [1, 1, 1]; P[:, 1] = V[:, 1] - V[:, 2] * .28   # seen from slightly above, so the boughs look full
        for f in F: tris.append((V[f][:, 2].mean() - (.6 if name != 'fir' else 0), name, P[f], UV[f], C[f, 1].mean()))
    depth = [t[0] for t in tris]; lo, hi = min(depth), max(depth)
    for z, name, v, uv, ao in sorted(tris, key=lambda t: t[0]):
        q = np.c_[(v[:, 0] / WIDTH + .5) * W, (1 - v[:, 1] / SPAN) * H].astype(np.float32)
        x0, y0 = np.floor(q.min(0)).astype(int) - 1; x1, y1 = np.ceil(q.max(0)).astype(int) + 2; x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, W), min(y1, H)
        if x1 <= x0 or y1 <= y0: continue
        d = q - [x0, y0]; mask = np.zeros((y1 - y0, x1 - x0), np.uint8); cv2.fillConvexPoly(mask, np.round(d).astype(np.int32), 1)
        if name == 'fir':
            M = cv2.getAffineTransform((uv * [tw, th]).astype(np.float32), d.astype(np.float32))
            if abs(np.linalg.det(M[:, :2])) < 1e-6: continue
            p = cv2.warpAffine(tex, M, (x1 - x0, y1 - y0), flags=cv2.INTER_AREA)
        else: p = np.zeros((y1 - y0, x1 - x0, 4), np.float32); p[:] = (.10, .13, .17, 1)
        shade = (.45 + .55 * min(ao, 1)) * (.62 + .38 * (z - lo) / (hi - lo)); hit = (p[..., 3] > .3) & (mask > 0); r = img[y0:y1, x0:x1]; r[hit, :3] = p[hit, :3] * shade; r[hit, 3] = 1
    a = img[..., 3]; i = ndi.distance_transform_edt(a < .5, return_distances=False, return_indices=True); img[..., :3] = img[i[0], i[1], :3]
    cv2.imwrite(R + 'textures/foliage/fir_card_diff.png', (np.dstack([img[..., :3], cv2.GaussianBlur(a, (3, 3), 0)]) * 255).astype(np.uint8), [cv2.IMWRITE_PNG_COMPRESSION, 9]); print('fir card coverage %.2f' % a.mean())

# --- The finer firs, from every side ---------------------------------------------------------------
KINDS = ('fir_a_fine', 'fir_b_fine', 'fir_c_fine', 'fir_d_fine'); SIDES, CW, CH, SS, PAD = 8, 192, 512, 3, 6
def one(job):
    """One tree from one side, without light: colour and cover, then which way it faces and how open to the sky it is."""
    kind, side = job; tex = cv2.imread(R + 'textures/foliage/fir_diff.png', -1).astype(np.float32) / 255; th, tw = tex.shape[:2]; parts = list(read(R + f'models/foliage/{kind}.glb'))
    top = max(V[:, 1].max() for _, V, *_ in parts) * 1.01; wide = max(np.hypot(V[:, 0], V[:, 2]).max() for _, V, *_ in parts) * 2.02; a = side / SIDES * 2 * np.pi
    # Seen from the direction (sin a, 0, cos a): right is (cos a, 0, -sin a).
    B = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]]); w, h, p = CW * SS, CH * SS, PAD * SS; img = np.zeros((h, w, 7), np.float32); zb = np.full((h, w), -1e9, np.float32)
    for (name, V, UV, C, F), N in zip(parts, normals(R + f'models/foliage/{kind}.glb')):
        V, N = V @ B.T, N @ B.T; S = np.c_[(V[:, 0] / wide + .5) * (w - 2 * p) + p, h - p - V[:, 1] / top * (h - 2 * p)]
        for f in F:
            q = S[f]; x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, (w, h)); e1, e2 = q[1] - q[0], q[2] - q[0]; det = e1[0] * e2[1] - e1[1] * e2[0]
            if x1 <= x0 or y1 <= y0 or abs(det) < 1e-6: continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + .5 - q[0, 0], np.arange(y0, y1) + .5 - q[0, 1]); u = (gx * e2[1] - gy * e2[0]) / det; v = (gy * e1[0] - gx * e1[1]) / det; t = 1 - u - v; hit = (u >= 0) & (v >= 0) & (t >= 0)
            if not hit.any(): continue
            u, v, t = u[hit], v[hit], t[hit]; W_ = np.stack([t, u, v], 1); z = W_ @ V[f, 2]; yy, xx = np.nonzero(hit); yy += y0; xx += x0; ok = z > zb[yy, xx]; ao = W_ @ C[f, 1]
            if name.startswith('fir'):
                uv = W_ @ UV[f]; c = tex[np.clip((uv[:, 1] * th).astype(int), 0, th - 1), np.clip((uv[:, 0] * tw).astype(int), 0, tw - 1)]; ok &= c[:, 3] > .40; c = c[:, :3]
            else: c = np.broadcast_to(np.array([.13, .17, .22], np.float32), (len(z), 3))
            n = W_ @ N[f]; n[n[:, 2] < 0] *= [1, 1, -1]; yy, xx = yy[ok], xx[ok]; zb[yy, xx] = z[ok]; img[yy, xx] = np.c_[c, np.ones(len(z)), n[:, :2], np.clip(ao, 0, 1)][ok]
    # Deeper in, darker: what lies well behind the outermost needles near it gets less sky.
    solid = img[..., 3] > 0; front = cv2.GaussianBlur(cv2.dilate(np.where(solid, zb, -9).astype(np.float32), np.ones((9 * SS, 5 * SS))), (0, 0), 5 * SS); img[..., 6] *= np.clip(1.08 - .55 * (front - np.where(solid, zb, 0)) / (wide * .5), .3, 1)
    i = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True); full = img[i[0], i[1]]; full[..., 3] = img[..., 3]
    return cv2.resize(full, (CW, CH), interpolation=cv2.INTER_AREA), (wide, top)
def normals(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); blob = b[28 + n:]
    for m in j['meshes']:
        for p in m['primitives']: a = j['accessors'][p['attributes']['NORMAL']]; yield np.frombuffer(blob, '<f4', a['count'] * 3, j['bufferViews'][a['bufferView']]['byteOffset']).reshape(-1, 3)
def sheets():
    from multiprocessing import Pool; jobs = [(k, s) for k in KINDS for s in range(SIDES)]; A = np.zeros((CH * len(KINDS), CW * SIDES, 7), np.float32); sizes = {}
    with Pool(4) as pool:
        for (k, s), (img, size) in zip(jobs, pool.imap(one, jobs)): i = KINDS.index(k); A[i * CH:(i + 1) * CH, s * CW:(s + 1) * CW] = img; sizes[k] = size
    png = [cv2.IMWRITE_PNG_COMPRESSION, 9]; cv2.imwrite(R + 'textures/foliage/fir_turn_diff.png', (np.clip(A[..., :4], 0, 1) * 255).astype(np.uint8), png)
    cv2.imwrite(R + 'textures/foliage/fir_turn_form.png', (np.dstack([A[..., 6], A[..., 5] * .5 + .5, A[..., 4] * .5 + .5]).clip(0, 1) * 255).astype(np.uint8), png)   # r = right, g = up, b = open to the sky
    print('fir sheets', {k: (round(float(a), 3), round(float(b), 3)) for k, (a, b) in sizes.items()}, 'cover %.2f' % A[..., 3].mean())

if __name__ == '__main__': os.chdir(os.path.dirname(os.path.abspath(__file__))); bake()
