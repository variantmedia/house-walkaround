"""Builds her motion bank from Carnegie Mellon captures: walking and running cycles, ways of standing, and small habits.

Each cycle is averaged from every clean stride of a clip and from its own mirror image, which leaves out the actor's
limp and the camera's noise but keeps the weight. Saved raw; tools/bake_motion.gd turns it into models/person/motion.res."""
import json, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d as gf
from scipy.signal import find_peaks
from mocap import *
from body import Body
OUT = '/opt/assets/person/motion'
CYCLE = 40
GAITS = [('stroll', '136_23'), ('walk', '16_22'), ('brisk', '08_09'), ('jog', '35_22')]
# name: (clip, from second, to second, loops)
TAKES = {'stand': ('113_21', .3, 10.6, True), 'stand2': ('82_08', .2, 8.4, True), 'wait': ('137_28', 17.5, 25.0, False), 'folded': ('111_28', 7.0, 13.0, False), 'hips': ('111_28', 12.2, 16.0, False),
         'hair': ('81_01', .1, 6.6, False), 'hair2': ('81_18', .1, 7.4, False), 'stretch': ('113_23', .5, 7.0, False), 'yawn': ('111_32', 0, 5.6, False), 'cold': ('79_68', .3, 9.6, False), 'cold2': ('80_42', .8, 9.4, False), 'rub': ('80_41', .8, 8.2, False)}
MIRROR = {b: (b[:-1] + ('r' if b[-1] == 'l' else 'l') if b[-2:] in ('_l', '_r') else b) for b in BANK}

def signed(q):
    """Quaternions along axis 0 on the same side as the first."""
    q = q.copy(); q[(q * q[:1]).sum(-1) < 0] *= -1; return q
def mean_q(Q):
    """Average of a stack (k, n, 4) over k."""
    Q = Q * np.where((Q * Q[:1]).sum(-1, keepdims=True) < 0, -1, 1); m = Q.mean(0); return m / np.linalg.norm(m, axis=-1, keepdims=True)
def flip(q): return q * [1, -1, -1, 1]       # mirrored in the x = 0 plane
def locals_(G): return np.stack([(G[b] if UP[b] is None else G[UP[b]].inv() * G[b]).as_quat() for b in BANK], 1)
def globals_(L):
    G = {}
    for i, b in enumerate(BANK): r = R.from_quat(L[:, i]); G[b] = r if UP[b] is None else G[UP[b]] * r
    return G
def yawed(G, P, yaw):
    r = R.from_euler('y', -yaw); return {b: r * g for b, g in G.items()}, r.apply(P)
def ground(body, G, root):
    """Lifts or drops the pelvis so that the lowest she stands is flat on the floor."""
    P = pose(body, G, root); low = np.minimum.reduce([P[f'foot_{a}'][:, 1] - body.J[INDEX['foot_l']][1] for a in 'lr'] + [P[f'ball_{a}'][:, 1] - body.J[INDEX['ball_l']][1] for a in 'lr']); root = root.copy(); root[:, 1] -= np.percentile(low, 8); return root

def ease(body, name, G, root):
    """Takes the crouch out of a stride. The captures come back with knees some 20 degrees more bent than people's
    are, so the hips are raised until the leg that carries her is nearly straight and she vaults over it. Her feet stay
    exactly where the capture had them."""
    how = {'jog': .45, 'brisk': .9}.get(name, 1.); P = pose(body, G, root); J = lambda n: body.J[INDEX[n]]; rise = []
    for a in 'lr':
        A, B, L1 = P[f'thigh_{a}'], P[f'foot_{a}'], np.linalg.norm(J(f'calf_{a}') - J(f'thigh_{a}')); L2 = np.linalg.norm(J(f'foot_{a}') - J(f'calf_{a}')); most = math.sqrt(L1 * L1 + L2 * L2 + 2 * L1 * L2 * math.cos(math.radians(7))); rise.append(B[:, 1] + np.sqrt(np.maximum(most ** 2 - ((A - B)[:, [0, 2]] ** 2).sum(1), .01)) - A[:, 1])
    up = np.minimum(*rise); up = gf(np.minimum(up, gf(up, 2.2, mode='wrap')), 1.6, mode='wrap'); new = root + np.outer(up * how, [0, 1, 0]); G = dict(G); foot = {a: P[f'foot_{a}'] for a in 'lr'}; Q = pose(body, G, new)
    for a in 'lr':
        A, K, E = Q[f'thigh_{a}'], Q[f'calf_{a}'], Q[f'foot_{a}']; L1, L2 = np.linalg.norm(K - A, axis=1), np.linalg.norm(E - K, axis=1); to = foot[a] - A; d = np.minimum(np.linalg.norm(to, axis=1), (L1 + L2) * .9985); u = to / np.linalg.norm(to, axis=1)[:, None]; h = G[f'thigh_{a}'].apply([.10 if a == 'l' else -.10, 0, 1.]); side = unit(h - u * (h * u).sum(1)[:, None]); x = (L1 ** 2 - L2 ** 2 + d ** 2) / (2 * d); N = A + u * x[:, None] + side * np.sqrt(np.maximum(L1 ** 2 - x ** 2, 0))[:, None]
        for b, o, n in ((f'thigh_{a}', K - A, N - A), (f'calf_{a}', E - K, A + u * d[:, None] - N)):
            o, n = unit(o), unit(n); c = np.cross(o, n); s = np.linalg.norm(c, axis=1, keepdims=True); G[b] = R.from_rotvec(c / np.maximum(s, 1e-9) * np.arctan2(s, (o * n).sum(1, keepdims=True))) * G[b]
    return locals_(G), G, new

def gait(body, name, clip):
    c = Clip(clip, body, 1); p = c.P['Hips']; fps = c.fps; v = np.gradient(gf(p[:, [0, 2]], 40, axis=0), axis=0) * fps; sp = np.linalg.norm(v, axis=1); h = v / np.maximum(sp, 1e-3)[:, None]
    f = ((c.P['LeftFoot'] - p)[:, [0, 2]] * h).sum(1); pk, _ = find_peaks(gf(f, 4), distance=50, prominence=.15); ang = np.unwrap(np.arctan2(h[:, 0], h[:, 1])); Ls, Rs, sps, pers = [], [], [], []
    for a, e in zip(pk, pk[1:]):
        if np.ptp(ang[a:e]) > .25 or sp[a:e].min() < .3: continue
        i = np.linspace(a, e, CYCLE + 1)[:-1]; pad = lambda q: q; yaw = math.atan2(*(p[e] - p[a])[[0, 2]]); T = np.linspace(a, e, e - a + 1).astype(int); G = {b: g[T] for b, g in c.ours().items()}; G, P = yawed(G, p[T], yaw); L = locals_(G); x = np.linspace(0, len(T) - 1, CYCLE + 1)
        k = np.floor(x).astype(int).clip(0, len(T) - 2); t = (x - k)[:, None, None]; A, B = L[k], L[k + 1]; B = B * np.where((A * B).sum(-1, keepdims=True) < 0, -1, 1); Q = A * (1 - t) + B * t; Q /= np.linalg.norm(Q, axis=-1, keepdims=True)
        root = np.stack([np.interp(x, np.arange(len(T)), P[:, j]) for j in range(3)], 1); s = np.linspace(0, 1, CYCLE + 1)[:, None]
        # Close the loop: spread the mismatch between the first and last pose over the whole stride
        d = R.from_quat(Q[0].reshape(-1, 4)) * R.from_quat(Q[-1].reshape(-1, 4)).inv(); rv = d.as_rotvec(); Q = np.stack([(R.from_rotvec(rv * u) * R.from_quat(Q[j])).as_quat() for j, u in enumerate(s[:, 0])]); adv = root[-1] - root[0]; root = root - root[0] - adv * s; Ls.append(Q[:-1]); Rs.append(root[:-1] + [0, P[:, 1].mean() - root[:, 1].mean(), 0]); sps.append(np.hypot(adv[0], adv[2]) / ((e - a) / fps)); pers.append((e - a) / fps)
    Q, root = mean_q(np.stack(Ls)), np.mean(Rs, 0)
    # Its mirror image, half a stride later
    M = np.stack([flip(Q[:, BANK.index(MIRROR[b])]) for b in BANK], 1); M = np.roll(M, -CYCLE // 2, 0); mr = np.roll(root * [-1, 1, 1], -CYCLE // 2, 0); Q = mean_q(np.stack([Q, M])); root = (root + mr) / 2; root[:, [0, 2]] -= root[:, [0, 2]].mean(0)
    G = globals_(Q); root = ground(body, G, root); Q, G, root = ease(body, name, G, root); P = pose(body, G, root); speed, period = float(np.mean(sps)), float(np.mean(pers)); con = {}
    for a in 'lr':
        w = P[f'ball_{a}'] + np.outer(np.arange(CYCLE) / CYCLE, [0, 0, speed * period]); hi = np.minimum(P[f'foot_{a}'][:, 1] - body.J[INDEX['foot_l']][1], P[f'ball_{a}'][:, 1] - body.J[INDEX['ball_l']][1]); wrap = np.vstack([w[-1:] - [0, 0, speed * period], w, w[:1] + [0, 0, speed * period]]); vel = np.linalg.norm((wrap[2:] - wrap[:-2])[:, [0, 2]], axis=1) / (2 * period / CYCLE); on = (vel < max(.45, speed * .42)) & (hi < .045)
        # longest run of contact round the cycle
        best = (0, 0); 
        for st in range(CYCLE):
            n = 0
            while n < CYCLE and on[(st + n) % CYCLE]: n += 1
            if n > best[1]: best = (st, n)
        con[a] = (best[0] / CYCLE, best[1] / CYCLE)
    print(f'{name:7s} {clip}  {speed:.2f} m/s  stride {speed * period:.2f} m  {len(Ls)} strides  pelvis {root[:, 1].min():.3f}-{root[:, 1].max():.3f}  contact l {con["l"][0]:.2f}+{con["l"][1]:.2f}  r {con["r"][0]:.2f}+{con["r"][1]:.2f}')
    return dict(name=name, frames=CYCLE, cyclic=True, speed=speed, stride=speed * period, contact=[*con['l'], *con['r']]), Q, root

def take(body, name, clip, t0, t1, loop):
    c = Clip(clip, body, 4); a, e = int(t0 * 30), min(int(t1 * 30), c.n); G = {b: g[a:e] for b, g in c.ours().items()}; p = c.P['Hips'][a:e]; f = G['pelvis'].apply([0, 0, 1]); yaw = math.atan2(f[:, 0].mean(), f[:, 2].mean()); G, p = yawed(G, p, yaw); P = pose(body, G, p); mid = (P['foot_l'] + P['foot_r'] + P['ball_l'] + P['ball_r']) / 4; root = p - gf(mid, 8, axis=0, mode='nearest') * [1, 0, 1]
    root = ground(body, G, root); L = gf(np.apply_along_axis(lambda q: q, 0, np.stack([signed(q) for q in locals_(G).transpose(1, 0, 2)], 1)), 1.0, axis=0, mode='nearest'); L /= np.linalg.norm(L, axis=-1, keepdims=True)
    if loop:
        k = 45; t = np.linspace(0, 1, k); t = (t * t * (3 - 2 * t)); A, B = L[-k:], L[:k]; B = B * np.where((A * B).sum(-1, keepdims=True) < 0, -1, 1); m = A * (1 - t)[:, None, None] + B * t[:, None, None]; m /= np.linalg.norm(m, axis=-1, keepdims=True); L = np.vstack([L[k:-k], m]); rm = root[-k:] * (1 - t)[:, None] + root[:k] * t[:, None]; root = np.vstack([root[k:-k], rm])
    print(f'{name:8s} {clip}  {len(L) / 30:.1f} s  pelvis {root.mean(0).round(3)}'); return dict(name=name, frames=len(L), cyclic=loop, speed=0., stride=0., contact=[0, 1, 0, 1]), L, root
def work(a):
    b = Body(); return gait(b, *a[1:]) if a[0] == 'g' else take(b, *a[1:])
if __name__ == '__main__':
    import multiprocessing as mp; jobs = [('g', *g) for g in GAITS] + [('t', n, *t) for n, t in TAKES.items()]; r = mp.Pool(4).map(work, jobs); info = [x[0] for x in r]; at = 0
    for m in info: m['at'] = at; at += m['frames']
    Q = np.concatenate([x[1] for x in r]).astype(np.float32); root = np.concatenate([x[2] for x in r]).astype(np.float32); Q *= np.where(Q[..., 3:] < 0, -1, 1); Q.tofile(OUT + '.rot'); root.tofile(OUT + '.root'); json.dump({'bones': BANK, 'clips': info}, open(OUT + '.json', 'w')); print(at, 'frames', Q.nbytes // 1024, 'KB')
