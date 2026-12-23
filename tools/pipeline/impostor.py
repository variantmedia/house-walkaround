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

if __name__ == '__main__': os.chdir(os.path.dirname(os.path.abspath(__file__))); bake()
