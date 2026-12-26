"""Reads Carnegie Mellon motion capture and puts it on her skeleton."""
import math, os, numpy as np
from scipy.spatial.transform import Rotation as R
from body import INDEX, NAMES, PARENT, SRC
from clothes import unit

# Bones that carry motion in the bank, parents first, and the captured joint each follows
MAP = {'pelvis': 'Hips', 'spine1': 'LowerBack', 'spine2': 'Spine', 'spine3': 'Spine1', 'neck': 'Neck', 'neck2': 'Neck1', 'head': 'Head'}
for a, A in (('l', 'Left'), ('r', 'Right')):
    MAP |= {f'clavicle_{a}': f'{A}Shoulder', f'upperarm_{a}': f'{A}Arm', f'forearm_{a}': f'{A}ForeArm', f'hand_{a}': f'{A}Hand', f'thigh_{a}': f'{A}UpLeg', f'calf_{a}': f'{A}Leg', f'foot_{a}': f'{A}Foot', f'ball_{a}': f'{A}ToeBase'}
BANK = list(MAP)
UP = {n: next((q for q in _up if q in MAP), None) for n in BANK for _up in [[]]} if False else {}
for n in BANK:
    p = PARENT[INDEX[n]]
    while p >= 0 and NAMES[p] not in MAP: p = PARENT[p]
    UP[n] = NAMES[p] if p >= 0 else None

class Clip:
    """A BVH file: G[joint] global rotations, P[joint] positions, 60 a second, in our metres."""
    def __init__(s, name, body, step=2):
        L = open(f'{SRC}/bvh/{name}.bvh').read().split('\n'); s.name = name; stack, J, off, par, chan, order = [], [], {}, {}, [], []; i = 0; end = False
        while not L[i].startswith('MOTION'):
            q = L[i].split()
            if q and q[0] in ('ROOT', 'JOINT'): n = q[1]; J.append(n); par[n] = stack[-1] if stack else None; stack.append(n)
            elif q and q[0] == 'End': stack.append('_end')
            elif q and q[0] == '}': stack.pop()
            elif q and q[0] == 'OFFSET' and stack[-1] != '_end': off[stack[-1]] = np.array(list(map(float, q[1:])))
            elif q and q[0] == 'OFFSET': off['end_' + stack[-2]] = np.array(list(map(float, q[1:])))
            elif q and q[0] == 'CHANNELS': chan += [(stack[-1], c) for c in q[2:]]
            i += 1
        n = int(L[i + 1].split()[1]); D = np.array([list(map(float, l.split())) for l in L[i + 3:i + 3 + n] if l.strip()])[1::step]; s.fps = 120 / step; s.n = len(D); col = {c: k for k, c in enumerate(chan)}
        leg = np.linalg.norm(off['LeftLeg']) + np.linalg.norm(off['LeftFoot']); ours = np.linalg.norm(body.J[INDEX['calf_l']] - body.J[INDEX['thigh_l']]) + np.linalg.norm(body.J[INDEX['foot_l']] - body.J[INDEX['calf_l']]); s.scale = ours / leg
        s.G, s.P = {}, {}
        for j in J:
            r = R.from_euler('ZYX', np.stack([D[:, col[(j, c + 'rotation')]] for c in 'ZYX'], 1), degrees=True)
            if par[j] is None: s.G[j] = r; s.P[j] = np.stack([D[:, col[(j, c + 'position')]] for c in 'XYZ'], 1) * s.scale
            else: s.G[j] = s.G[par[j]] * r; s.P[j] = s.P[par[j]] + s.G[par[j]].apply(off[j] * s.scale)
        # Turn from their resting pose to ours: limbs only, the trunk is upright in both
        kid = {'Arm': 'ForeArm', 'ForeArm': 'Hand', 'UpLeg': 'Leg', 'Leg': 'Foot', 'Foot': 'ToeBase'}; s.fix = {}
        for b, j in MAP.items():
            s.fix[b] = R.identity()
            for k, c in kid.items():
                if j in ('Left' + k, 'Right' + k):
                    side = j[:len(j) - len(k)]; nxt = {'upperarm': 'forearm', 'forearm': 'hand', 'thigh': 'calf', 'calf': 'foot', 'foot': 'ball'}[b[:-2]] + b[-2:]; a = unit(body.J[INDEX[nxt]] - body.J[INDEX[b]]); t = unit(off[side + c]); s.fix[b] = between(a, t)
            if j.endswith('ToeBase'): s.fix[b] = s.fix['foot_' + b[-1]]
            if j.endswith('Hand'): s.fix[b] = s.fix['forearm_' + b[-1]]
    def ours(s, i=slice(None)):
        """Global rotation of each of our bones."""
        return {b: s.G[j][i] * s.fix[b] for b, j in MAP.items()}
def between(a, b):
    c = np.cross(a, b); d = a @ b; return R.from_rotvec(unit(c) * math.atan2(np.linalg.norm(c), d)) if np.linalg.norm(c) > 1e-9 else R.identity()
def pose(body, glob, root):
    """Joint positions of our skeleton from global rotations (dict bone -> Rotation of n) and pelvis places (n,3)."""
    out = {'pelvis': root}; J = lambda n: body.J[INDEX[n]]
    for b in BANK[1:]: out[b] = out[UP[b]] + glob[UP[b]].apply(J(b) - J(UP[b]))
    return out
