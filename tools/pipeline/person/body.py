"""The person's body: a shape mixed from MakeHuman's CC0 base mesh and targets, its joints and its skin weights.

Everything is in metres, y up, facing +z, standing with the arms held a little away from the sides.
Every bone's rest axes are the model's own, so a bone's pose is simply how far it has turned from rest."""
import gzip, json, os
import numpy as np

SRC = '/opt/assets/person'
MH = SRC + '/mpfb/data'

# Who she is. Macro shape first, then the features that make the face hers.
MACRO = {
    'macrodetails/caucasian-female-young': .62, 'macrodetails/asian-female-young': .26, 'macrodetails/african-female-young': .12,
    'macrodetails/universal-female-young-averagemuscle-averageweight': .72, 'macrodetails/universal-female-young-averagemuscle-minweight': .28,
    'macrodetails/proportions/female-young-averagemuscle-averageweight-idealproportions': .45,
    'macrodetails/height/female-young-averagemuscle-averageweight-minheight': .06,
    'breast/female-young-averagemuscle-averageweight-mincup-averagefirmness': .35,
}
FEATURES = {
    'head/head-oval': .62, 'head/head-fat-decr': .30, 'head/head-scale-horiz-decr': .16, 'head/head-age-incr': .16, 'forehead/forehead-scale-vert-decr': .28, 'forehead/forehead-temple-decr': .12,
    'chin/chin-width-decr': .30, 'chin/chin-height-decr': .10, 'chin/chin-bones-decr': .15, 'chin/chin-prominent-incr': .15, 'chin/chin-triangle': .18, 'chin/chin-jaw-drop-decr': .12,
    'cheek/*-cheek-bones-incr': .42, 'cheek/*-cheek-inner-decr': .16, 'cheek/*-cheek-volume-incr': .10,
    'eyes/*-eye-scale-incr': .10, 'eyes/*-eye-corner2-up': .22, 'eyes/*-eye-height2-decr': .10, 'eyes/*-eye-bag-decr': .15, 'eyes/*-eye-eyefold-concave': .30, 'eyes/*-eye-push2-in': .12,
    'eyebrows/eyebrows-angle-up': .08, 'eyebrows/eyebrows-trans-forward': .12,
    'nose/nose-scale-horiz-decr': .22, 'nose/nose-point-width-decr': .28, 'nose/nose-point-up': .14, 'nose/nose-hump-incr': .10, 'nose/nose-width2-decr': .15, 'nose/nose-nostrils-width-decr': .15,
    'mouth/mouth-scale-horiz-incr': .24, 'mouth/mouth-philtrum-volume-incr': .15, 'mouth/mouth-lowerlip-volume-incr': .32, 'mouth/mouth-upperlip-volume-incr': .26, 'mouth/mouth-cupidsbow-incr': .20, 'mouth/mouth-angles-up': .16, 'mouth/mouth-dimples-in': .10,
    # Nobody's two sides match
    'asym/asym-brown-1-l': .30, 'asym/asym-eye-2-r': .22, 'asym/asym-cheek-1-l': .22, 'asym/asym-jaw-1-r': .22, 'asym/asym-mouth-1-l': .20, 'asym/asym-nose-1-r': .18,
    'neck/neck-scale-vert-incr': .15, 'neck/neck-scale-horiz-decr': .12, 'ears/*-ear-scale-decr': .15, 'ears/*-ear-wing-decr': .2,
}
HEIGHT = 1.68

# Shapes the face can make: ours -> [(MakeHuman unit, how much)]
FACE = {
    'blink_l': [('eye-left-closure', 1)], 'blink_r': [('eye-right-closure', 1)],
    'squint': [('eye-left-slit', .8), ('eye-right-slit', .8)], 'wide': [('eye-left-opened-up', 1), ('eye-right-opened-up', 1)],
    'smile': [('mouth-corner-puller', .8), ('mouth-elevation', .15), ('eye-left-slit', .18), ('eye-right-slit', .18)], 'open': [('mouth-open', 1)], 'part': [('mouth-part-later', .5)],
    'pucker': [('mouth-pursing', .8)], 'press': [('mouth-compression', .8)], 'frown': [('mouth-depression', .7)],
    'brow_up': [('eyebrows-left-up', 1), ('eyebrows-right-up', 1)], 'brow_in': [('eyebrows-left-inner-up', 1), ('eyebrows-right-inner-up', 1)], 'brow_down': [('eyebrows-left-down', 1), ('eyebrows-right-down', 1)],
    'sniff': [('nose-left-elevation', .7), ('nose-right-elevation', .7), ('nose-compression', .5)],
}

FINGERS = ('thumb', 'index', 'middle', 'ring', 'little')
# name: (parent, MakeHuman bone whose head is this joint, MakeHuman bones whose weights it takes)
def _bones():
    B = {
        'pelvis': (None, 'spine05', ['root', 'spine05', 'pelvis.L', 'pelvis.R']),
        'spine1': ('pelvis', 'spine04', ['spine04']), 'spine2': ('spine1', 'spine03', ['spine03']), 'spine3': ('spine2', 'spine02', ['spine02', 'breast.L', 'breast.R']), 'spine4': ('spine3', 'spine01', ['spine01']),
        'neck': ('spine4', 'neck01', ['neck01']), 'neck2': ('neck', 'neck02', ['neck02', 'neck03']), 'head': ('neck2', 'head', ['head']), 'jaw': ('head', 'jaw', ['jaw', 'tongue00', 'oris05', 'oris06', 'oris06.*', 'oris07.*', 'special04']),
    }
    for a, b in (('l', 'L'), ('r', 'R')):
        n = lambda s: f'{s}_{a}'
        B[n('eye')] = ('head', f'eye.{b}', [f'eye.{b}'])
        B[n('clavicle')] = ('spine4', f'clavicle.{b}', [f'clavicle.{b}', f'shoulder01.{b}'])
        B[n('upperarm')] = (n('clavicle'), f'upperarm01.{b}', [f'upperarm01.{b}']); B[n('upperarm_twist')] = (n('upperarm'), f'upperarm02.{b}', [f'upperarm02.{b}'])
        B[n('forearm')] = (n('upperarm'), f'lowerarm01.{b}', [f'lowerarm01.{b}']); B[n('forearm_twist')] = (n('forearm'), f'lowerarm02.{b}', [f'lowerarm02.{b}'])
        B[n('hand')] = (n('forearm'), f'wrist.{b}', [f'wrist.{b}'] + [f'metacarpal{i}.{b}' for i in range(1, 5)])
        for i, f in enumerate(FINGERS, 1):
            for j in (1, 2, 3): B[n(f'{f}{j}')] = (n('hand') if j == 1 else n(f'{f}{j - 1}'), f'finger{i}-{j}.{b}', [f'finger{i}-{j}.{b}'])
        B[n('thigh')] = ('pelvis', f'upperleg01.{b}', [f'upperleg01.{b}']); B[n('thigh_twist')] = (n('thigh'), f'upperleg02.{b}', [f'upperleg02.{b}'])
        B[n('calf')] = (n('thigh'), f'lowerleg01.{b}', [f'lowerleg01.{b}', f'lowerleg02.{b}'])
        B[n('foot')] = (n('calf'), f'foot.{b}', [f'foot.{b}'])
        B[n('ball')] = (n('foot'), f'toe2-1.{b}', [f'toe{i}-{j}.{b}' for i in range(1, 6) for j in range(1, 4)])
    return B
BONES = _bones()
NAMES = list(BONES)
INDEX = {n: i for i, n in enumerate(NAMES)}
PARENT = [INDEX[BONES[n][0]] if BONES[n][0] else -1 for n in NAMES]

def target(name):
    p = f'{MH}/targets/{name}.target.gz'; D = np.zeros((19158, 3))
    for l in gzip.open(p, 'rt'):
        q = l.split()
        if len(q) == 4 and q[0] != '#': D[int(q[0])] = [float(x) for x in q[1:]]
    return D

def load_obj():
    V, T, F, FT, G, g = [], [], [], [], [], ''
    for l in open(MH + '/3dobjs/base.obj'):
        p = l.split()
        if not p or p[0] == '#': continue
        if p[0] == 'v': V.append([float(x) for x in p[1:4]])
        elif p[0] == 'vt': T.append([float(x) for x in p[1:3]])
        elif p[0] == 'g': g = p[1]
        elif p[0] == 'f': q = [a.split('/') for a in p[1:]]; F.append([int(a[0]) - 1 for a in q]); FT.append([int(a[1]) - 1 for a in q]); G.append(g)
    return np.array(V), np.array(T), np.array(F), np.array(FT), np.array(G)

class Body:
    def __init__(s):
        s.V0, s.T, s.F, s.FT, s.G = load_obj(); V = s.V0.copy()
        for k, w in {**MACRO, **FEATURES}.items():
            for n in ([k.replace('*', c) for c in 'lr'] if '*' in k else [k]): V = V + target(n) * w
        b = np.unique(s.F[s.G == 'body']); s.scale = HEIGHT / np.ptp(V[b, 1]); s.floor = V[b, 1].min()
        s.V = s.fit(V)
        s.face = {k: sum(target('expression/units/caucasian/' + n) * w for n, w in parts) * s.scale for k, parts in FACE.items()}
        s.joints(); s.weigh()
    def fit(s, V): return (V - [0, s.floor, 0]) * s.scale
    def group(s, name): return s.F[s.G == name], s.FT[s.G == name]
    def point(s, h):
        if h['strategy'] == 'CUBE': return s.V[np.unique(s.F[s.G == h['cube_name']])].mean(0)
        if h['strategy'] == 'MEAN': return s.V[h['vertex_indices']].mean(0)
        if h['strategy'] == 'VERTEX': return s.V[h['vertex_index']]
        raise KeyError(h['strategy'])
    def joints(s):
        r = json.load(open(MH + '/rigs/standard/rig.default.json')); s.rig = r.get('bones', r)
        s.J = np.array([s.point(s.rig[BONES[n][1]]['head']) for n in NAMES])
        s.tips = {n: s.point(s.rig[BONES[n][1]]['tail']) for n in NAMES}
        # Eyes turn about the middle of the eyeball
        for a in 'lr': s.J[INDEX[f'eye_{a}']] = s.V[np.unique(s.F[s.G == f'helper-{a}-eye'])].mean(0)
    def weigh(s):
        w = json.load(open(MH + '/rigs/standard/weights.default.json')); w = w.get('weights', w); s.W = np.zeros((len(s.V), len(NAMES))); taken = {}
        import fnmatch
        for n in NAMES:
            for pat in BONES[n][2]:
                for k in w:
                    if k == pat or fnmatch.fnmatch(k, pat): taken[k] = INDEX[n]
        for k, vs in w.items():
            i = taken.get(k, INDEX['head'])
            for v, x in vs: s.W[int(v), i] += x
        t = s.W.sum(1); s.W[t < 1e-6, INDEX['pelvis']] = 1; s.W /= s.W.sum(1, keepdims=True)

if __name__ == '__main__':
    b = Body(); print('scale', b.scale, 'height', b.V[np.unique(b.F[b.G == 'body'])].max(0))
    for n in NAMES:
        if not any(f in n for f in FINGERS): print(f'{n:18s}', b.J[INDEX[n]].round(3))
