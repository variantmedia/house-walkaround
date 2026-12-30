"""Boots stand on heel and ball. The heel lifts the back of the foot, so the front of the boot has to come down to the floor.
Run by itself it fits the boots of the finished figures, whose sources are not kept here:  python3 soles.py person.glb person_fine.glb"""
import json, struct, sys
import numpy as np

LIFT = .014      # how much higher than the heel the front of the sole was cut
FROM, TO = .050, .112      # metres in front of the ankle: the sole comes down between them
KEEP = .070, .125      # and this high up the leather no longer follows

def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def fit(V, N, ankle, ball):
    """V, N: points of one boot, standing on the floor. ankle, ball: its joints."""
    fwd = (ball - ankle) * [1, 0, 1]; fwd /= np.linalg.norm(fwd); z = (V - ankle) @ fwd
    high = 1 - smooth(V[:, 1], *KEEP); down = lambda z: LIFT * smooth(z, FROM, TO)
    steep = (down(z + .001) - down(z - .001)) / .002 * high
    V = V - np.outer(down(z) * high, [0, 1, 0]); N = N + np.outer(steep * N[:, 1], fwd); return V, N / np.linalg.norm(N, axis=1, keepdims=True)

def refit(path):
    d = bytearray(open(path, 'rb').read()); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); body = 28 + n
    if j['asset'].get('extras', {}).get('soles'): print(path, 'is done already'); return
    boots = next(m for m in j['meshes'] if m['name'] == 'person_boots')['primitives'][0]['attributes']
    def view(i): a = j['accessors'][i]; b = j['bufferViews'][a['bufferView']]; return np.ndarray((a['count'], 3), '<f4', d, body + b.get('byteOffset', 0) + a.get('byteOffset', 0), (b.get('byteStride', 12), 4))
    V, N = view(boots['POSITION']), view(boots['NORMAL']); at = {}
    def walk(i, p): q = j['nodes'][i]; p = p + np.array(q.get('translation', [0, 0, 0])); at[q.get('name')] = p; [walk(c, p) for c in q.get('children', [])]
    for r in j['scenes'][0]['nodes']: walk(r, np.zeros(3))
    for s, side in (('l', 1), ('r', -1)): k = V[:, 0] * side > 0; V[k], N[k] = fit(V[k].astype(float), N[k].astype(float), at['foot_' + s], at['ball_' + s])
    a = j['accessors'][boots['POSITION']]; a['min'], a['max'] = V.min(0).tolist(), V.max(0).tolist(); j['asset'].setdefault('extras', {})['soles'] = 1
    t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4); out = d[:12] + struct.pack('<I', len(t)) + d[16:20] + t + d[20 + n:]; out[8:12] = struct.pack('<I', len(out)); open(path, 'wb').write(out); print(path, 'fitted', a['min'], a['max'])

if __name__ == '__main__':
    for p in sys.argv[1:]: refit(p)
