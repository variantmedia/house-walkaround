"""Trees, shrubs, roses and grasses. How they move is read from the vertex colour,
see shaders/plants/plant.gdshaderinc: r = how far along its bough, g = ambient occlusion, b = which bough, a = leaf."""
import os
from kit import *
OUT = '../../models/foliage/'
def card(k, mat, base, d, up, L, W, cell, sway, ao, droop=0., seg=2, fold=0.25, center=None, rnd=.5, ph=None, hang=False, crop=1.):
    """A folded, drooping leaf card. sway: bough weight at its tip, or (stem, tip); ph: the bough it grows on; hang: swings from its stem instead of bending with whatever is around it. cell = (u0, u1); the stem end of the texture is at v = 1."""
    w0, w1 = sway if isinstance(sway, tuple) else (.35 * sway, sway); ph = rnd if ph is None else ph; d, up = norm(d), np.asarray(up, float); r = norm(np.cross(d, up)); n = np.cross(r, d); V, UV, C = [], [], []
    for i in range(seg + 1):
        t = i / seg; c = base + d * L * t - Y * droop * L * t * t
        for s_ in (-1, 0, 1): V.append(c + r * s_ * W / 2 - n * abs(s_) * fold * W / 2); UV.append((cell[0] + (cell[1] - cell[0]) * (s_ + 1) / 2, (1 - t) * crop)); C.append((w0 + (w1 - w0) * t, ao * (.75 + .25 * t), ph, leafcode(rnd, t)))
    F = []
    for i in range(seg):
        for j in range(2): a = i * 3 + j; F += [a, a + 1, a + 4, a, a + 4, a + 3]
    V = np.array(V); N = norm(V - center) * .75 + n * .35 if center is not None else np.broadcast_to(n, V.shape); k.add(mat, V, F, norm(N), UV, np.array(C), anchor=base if hang else None)

def rig(k, mat, P, w, ph, ao=1.):
    """Marks the wood just added: w is the bough weight at each path point."""
    V, N, UV, _, F = k.parts[(k.node, mat)][-1]; near = np.argmin(((V[:, None] - np.asarray(P)[None]) ** 2).sum(2), 1); k.parts[(k.node, mat)][-1] = (V, N, UV, np.c_[np.asarray(w)[near], np.full((len(V), 2), (ao, ph)), np.zeros(len(V))], F)
def fir(name, H, seed, rad, step=.42, per=7, bare=.10):
    k = Kit(seed); k.node = 'Mesh'; r = k.rng; lean = r.normal(0, .012, 2); at = lambda y: np.array([lean[0] * y + .05 * math.sin(y * .5), y, lean[1] * y])
    ys = np.linspace(-.4, H, 9); k.tube('trunk_pine', [at(y) for y in ys], (H * .013 + .03) * (1 - np.clip(ys, 0, H) / H * .93), 8, (.8, .8, .8), uvs=(1.2, 1)); rig(k, 'trunk_pine', [at(y) for y in ys], np.zeros(9), 0, .8); y = H * bare; ang = 0
    while y < H * .975:
        t = (y / H - bare) / (1 - bare); L = rad * (1 - t) ** .8 * r.uniform(.8, 1.12) + .22; m = max(3, int(per * (1 - t * .45)))
        for i in range(m):
            a = ang + 2 * math.pi * i / m + r.normal(0, .25); l = L * r.uniform(.72, 1.1) * (.8 if t < .1 else 1); e = -.12 + .75 * t + r.normal(0, .07); d = v3(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)); b = at(y + r.uniform(-.1, .1))
            c = (0, .5) if r.random() < .5 else (.5, 1); card(k, 'fir', b + d * .05, d, Y, l, l * .62, (c[0] + .004, c[1] - .004), (0, .35 + .65 * l / rad), .55 + .45 * min(1, t + .35), .24 * (1 - t), 2, .30, b - Y * l * .5, r.random())
        y += step * (1 - .45 * t); ang += 1.1
    card(k, 'fir', at(H * .93), Y, X, H * .085, H * .05, (.004, .496), (0, .1), 1, 0, 1, .2); card(k, 'fir', at(H * .93), Y, Z, H * .085, H * .05, (.004, .496), (0, .1), 1, 0, 1, .2)
    k.write(OUT + name + '.glb')
def fir_fine(name, H, seed, rad, step=.42, per=7, bare=.10, broken=0., sparse=.07):
    """The same tree as fir() of that size, for Balanced and High: its boughs sag and lift again at the tip, hang like a
    roof on either side instead of lying flat, carry side sprays, and are of uneven length with gaps between them.
    broken: how much of the top is gone. Trunk, height and sway are as fir() has them."""
    k = Kit(seed); k.node = 'Mesh'; r = k.rng; lean = r.normal(0, .012, 2); at = lambda y: np.array([lean[0] * y + .05 * math.sin(y * .5), y, lean[1] * y]); top = H * (1 - broken)
    ys = np.linspace(-.4, top, 9); k.tube('trunk_pine_fine', [at(y) for y in ys], (H * .013 + .03) * (1 - np.clip(ys, 0, H) / H * .93), 8, (.8, .8, .8), uvs=(1.2, 1)); rig(k, 'trunk_pine_fine', [at(y) for y in ys], np.zeros(9), 0, .8); y = H * bare; ang = 0
    thin = r.uniform(0, 2 * math.pi)      # the side its neighbours shaded
    for _ in range(int(5 + H * .3)):      # dead twigs under the living boughs
        a, y0, l = r.uniform(0, 2 * math.pi), r.uniform(.05, bare + .14) * H, r.uniform(.35, .9) * rad * .5; b = at(y0); q = [b, b + v3(math.cos(a) * l * .6, -.05 * l, math.sin(a) * l * .6), b + v3(math.cos(a + .2) * l, -.22 * l, math.sin(a + .2) * l)]
        k.tube('trunk_pine_fine', q, np.array([.016, .010, .003]), 3, (.8, .8, .8), uvs=(1.2, 1)); rig(k, 'trunk_pine_fine', q, np.array([0, .3, .6]) * l / rad, r.random(), .6)
    while y < min(H * .965, top - .1):
        t = (y / H - bare) / (1 - bare); L = rad * (1 - t) ** .78 * r.uniform(.72, 1.14) + .20; m = max(3, int(per * (1 - t * .45)))
        for i in range(m):
            a = ang + 2 * math.pi * i / m + r.normal(0, .30)
            if r.random() < sparse * (1 + 2.2 * max(0, math.cos(a - thin))): continue
            l = L * r.uniform(.62, 1.16) * (.78 if t < .1 else 1) * (1 - .22 * max(0, math.cos(a - thin))); e = -.24 + .95 * t + r.normal(0, .08); d = v3(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)); b = at(y + r.uniform(-.13, .13)); sag = .30 * (1 - t) + .06
            half = lambda: ((0, .5) if r.random() < .5 else (.5, 1)); c = half(); ph = r.random(); w = .35 + .65 * l / rad; C0 = b - Y * l * .45; ao = .50 + .50 * min(1, t + .30); roll = r.normal(0, .16)
            up = norm(Y + np.cross(d, Y) * roll)
            path = lambda q: b + d * l * q - Y * sag * l * (1.55 * q * q - 1.05 * q ** 3)     # down, then up again at the tip
            bough(k, path, up, l * .60, (c[0] + .004, c[1] - .004), (0, w), ao, .80 + .15 * (1 - t), 3 if l > .8 else 2, C0, ph)
            for q, sd in ((r.uniform(.22, .34), 1), (r.uniform(.40, .56), -1)) if l > .7 else ():
                sl = l * r.uniform(.40, .56) * (1 - q * .35); sd = sd if r.random() < .8 else -sd; h = norm(np.cross(d, Y)) * sd; sd_ = norm(d * .62 + h * .70 - Y * r.uniform(.28, .62) * (1.1 - t)); c = half(); p0 = path(q)
                bough(k, lambda u, p0=p0, sd_=sd_, sl=sl: p0 + sd_ * sl * u - Y * .22 * sl * u * u, Y, sl * .62, (c[0] + .004, c[1] - .004), (w * q, w * min(1, q + .45)), ao * (.72 + .28 * q), .7, 1, C0, ph)
        y += step * (1 - .45 * t) * r.uniform(.85, 1.2); ang += 1.1
    if not broken:
        for f, s_ in ((.93, .085), (.955, .06)):
            for ax in (X, Z): card(k, 'fir_fine', at(H * f), Y, ax, H * s_, H * s_ * .55, (.004, .496), (0, .1), 1, 0, 1, .2)
    k.write(OUT + name + '.glb')
def bough(k, path, up, W, cell, sway, ao, fold, seg, center, ph):
    """A bough that follows a path, its two halves hanging like a roof. Darker towards the trunk and under itself."""
    V, UV, C, N = [], [], [], []
    for i in range(seg + 1):
        t = i / seg; c = path(t); d = norm(path(min(t + .05, 1.)) - path(min(t + .05, 1.) - .05)); r = norm(np.cross(d, up)); n = np.cross(r, d)
        for s_ in (-1, 0, 1):
            V.append(c + (r * s_ * .80 - n * abs(s_) * fold) * W / 2 / math.hypot(.80, fold * .55)); N.append(norm(n + r * s_ * fold)); UV.append((cell[0] + (cell[1] - cell[0]) * (s_ + 1) / 2, 1 - t)); C.append((sway[0] + (sway[1] - sway[0]) * t, ao * (.42 + .58 * t) * (1 if s_ == 0 else .90), ph, leafcode(ph, t)))
    F = []
    for i in range(seg):
        for j in range(2): a = i * 3 + j; F += [a, a + 1, a + 4, a, a + 4, a + 3]
    V = np.array(V); k.add('fir_fine', V, F, norm(norm(V - center) * .55 + np.array(N) * .55), UV, np.array(C))
def firs():
    """Writes the finer firs and paints the sheets that stand in for them far off."""
    fir_fine('fir_a_fine', 15, 1, 2.75); fir_fine('fir_b_fine', 11, 2, 2.25, .38); fir_fine('fir_c_fine', 7, 3, 1.75, .33, 7, .04); fir_fine('fir_d_fine', 13, 9, 1.75, .50, 6, .22, .16, .24)
    k = Kit(1); k.node = 'Mesh'; k.add('fir_turn', [(-.5, 0, 0), (.5, 0, 0), (.5, 1, 0), (-.5, 1, 0)], [0, 1, 2, 0, 2, 3], np.tile(Z, (4, 1)), [(0, 1), (1, 1), (1, 0), (0, 0)]); k.write(OUT + 'fir_turn.glb'); import impostor; impostor.sheets()
def fir_far():
    k = Kit(1); k.node = 'Mesh'
    for a in (0, math.pi / 3, 2 * math.pi / 3): card(k, 'fir_far', v3(0, 0, 0), Y, v3(math.sin(a), 0, math.cos(a)), 1.02, .3825, (.002, .998), 0, 1., 0, 1, 0, v3(0, .3, 0))
    k.write(OUT + 'fir_far.glb'); import impostor; impostor.bake()

def tree(name, seed, trunk, r0, spread=1.0, sprays=900, leaf='leaf_warm', cells=((0, .5),), size=.75, depth=5, up=.35, children=(4, 4, 3, 3), bias=None, crown=0.):
    """trunk: control points. Limbs branch recursively; sprays grow along the last twigs."""
    k = Kit(seed); k.node = 'Mesh'; r = k.rng; tips = []
    def limb(P, R0, R1, lvl, w0=0., ph=0.):
        P = catmull(P, 6 if lvl < 2 else 3 if lvl < 3 else 1); n = len(P); t = np.linspace(0, 1, n); rad = R0 + (R1 - R0) * t ** .8
        if lvl == 0: rad = rad * (1 + .75 * np.exp(-t * 11))
        w = w0 + (1 - w0) * [0, .5, .5, .5, 1.][min(lvl, 4)] * t ** 1.4; k.tube('trunk_oak', P, rad, [14, 9, 5, 3, 3][min(lvl, 4)], (1, 1, 1), uvs=([2, 1, 1, 1][min(lvl, 3)], .8), cap=False); rig(k, 'trunk_oak', P, w, ph)
        L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum()
        if lvl >= depth - 1:
            tips.append((P, w, ph))
            return
        m = children[min(lvl, len(children) - 1)]
        for i in range(m + 1):
            q = 1.0 if i == m else (.42 if lvl == 0 else .25) + (.55 if lvl == 0 else .7) * (i + r.uniform(0, .6)) / m; j = min(int(q * (n - 1)), n - 1); b = P[j]; T = norm(P[min(j + 1, n - 1)] - P[max(j - 1, 0)]); a = i * 2.4 + r.uniform(0, 1.2); s1 = norm(np.cross(T, v3(.3, 1, .2))); s2 = np.cross(T, s1)
            sp = (.35 if i == m else 1.) * spread; d = norm(T * .75 + (s1 * math.cos(a) + s2 * math.sin(a)) * sp + Y * up + (0 if bias is None else np.array(bias) * .5)); l = L * r.uniform(.5, .72) * (1 if lvl else .85); d = norm(d + Y * max(0., crown + .35 - b[1] - d[1] * l) / l) if crown else d; rr = max(rad[j] * (.80 if i == m else .55), .008); wob = r.normal(0, .13 * l, (2, 3))
            limb([b, b + d * l * .35 + wob[0] * .5, b + d * l * .7 + wob[1] - Y * .03 * l, b + d * l - Y * .1 * l * spread + wob[0]], rr, rr * .35, lvl + 1, w[j], (i * .381966 + .1) % 1 if lvl == 0 else ph)
    limb(trunk, r0, r0 * .45, 0); mid = np.array([P[len(P) // 2] for P, *_ in tips]); c = mid.mean(0); rmax = np.percentile(np.linalg.norm(mid - c, axis=1), 90)
    for i in range(sprays):
        P, w, ph = tips[i % len(tips)]; q = (1 - r.random() ** 1.4 * .92) * (len(P) - 1); j = min(int(q), len(P) - 2); p = P[j] + (P[j + 1] - P[j]) * (q - j); d = norm(P[j + 1] - P[j]); tw = np.interp(q, range(len(P)), w)
        a = i * 2.399 + r.uniform(-.5, .5); s1 = norm(np.cross(d, v3(.3, 1, .2))); s2 = np.cross(d, s1); dd = norm(d * r.uniform(.35, .9) + (s1 * math.cos(a) + s2 * math.sin(a)) * .75 + Y * .12); ce = cells[r.integers(len(cells))]; s_ = size * r.uniform(.65, 1.15); ao = np.clip(.35 + .65 * np.linalg.norm(p - c) / rmax, .3, 1)
        card(k, leaf, p - dd * .02, dd, norm(Y + r.normal(0, .45, 3)), s_, s_ * .56, (ce[0] + .003, ce[1] - .003), (tw, min(1, tw + .15)), ao, .14, 1, .30, c - Y * 1.0, r.random(), ph, True)
    k.write(OUT + name + '.glb'); return tips

def rose_mesh(k, mat, c, R, axis, tint, petals=21, open_=1.0):
    """A garden rose: spiralled, cupped petals that open outwards."""
    ax = norm(axis); s1 = norm(np.cross(ax, v3(.31, .2, .93))); s2 = np.cross(ax, s1); A = np.array([s1, ax, s2]); r = k.rng
    for i in range(petals):
        t = i / (petals - 1); a = i * 2.399; rad = R * (.10 + .55 * t); h = R * (.98 - .34 * t); w = R * (.55 + .65 * t); lean = (-.15 + 1.12 * t ** 1.5) * open_; V, C, UV = [], [], []
        rows = (0, .55, .85, 1) if petals > 10 else (0, .5, 1)
        for u in rows:
            for v in (-1, -.35, .35, 1):
                ph = a + v * w / (rad + R * .30) * .60 * (1 - .10 * u - .22 * u ** 6); out = rad * (.35 + .65 * u) + math.sin(lean) * h * u * .75 + R * t * (.16 * max(0, u - .5) + .10 * (u == 1)); y = h * u * math.cos(lean * .9) - (.05 + .20 * u ** 5) * R * u * v * v - R * t * t * .16 * (u == 1); V.append((math.cos(ph) * out, y - R * .2, math.sin(ph) * out)); q = (.42 + .58 * u) * (.62 + .38 * t) * r.uniform(.96, 1.04); C.append(np.array(tint) * q * (1 + .28 * (1 - t) * np.array([.1, -.5, -.4]))); UV.append((v, u))
        F = []
        for u in range(len(rows) - 1):
            for v in range(3): b = u * 4 + v; F += [b, b + 4, b + 5, b, b + 5, b + 1]
        V = np.array(V); N = smooth_normals(V, np.array(F).reshape(-1, 3)); N = norm(N * .6 + norm(V * [1, .6, 1] + [0, R * .3, 0]) * .6); k.add(mat, V @ A + c, F, N @ A, UV, np.array(C))
    for i in range(5):   # sepals
        a = i * 1.2566; p = [np.array([math.cos(a + q) * R * u, -R * (.18 + .1 * (u > .5)), math.sin(a + q) * R * u]) for u, q in ((.1, -.6), (.1, .6), (.8, 0))]; k.add(mat, np.array(p) @ A + c, [0, 1, 2], np.broadcast_to(-ax, (3, 3)), np.full((3, 2), 2.), (.25, .42, .18))
    # A stem with a few leaflets, so the bloom grows out of its bush
    P = np.array([(0, -R * .1, 0), (R * .10, -R * .9, R * .05), (R * .05, -R * 1.8, -R * .08), (-R * .15, -R * 2.9, 0)]); tube = Kit(1); tube.tube('x', P @ A + c, R * .045, 4, tint=(.30, .42, .18), cap=False); V, N, UV, C, F = next(iter(tube.parts.values()))[0]; k.add(mat, V, F, N, np.full((len(V), 2), 2.), C)
    for i in range(3):
        a = i * 2.2 + .5; d = v3(math.cos(a), .45, math.sin(a)); d = norm(d); q = norm(np.cross(d, Y)); b = P[1 + i // 2] ; L = R * (.95 + .2 * i); W = L * .27; V = np.array([b, b + d * L * .5 + q * W - Y * W * .1, b + d * L * .5 + Y * W * .35, b + d * L * .5 - q * W - Y * W * .1, b + d * L - Y * L * .18]); F = np.array([(0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)]); k.add(mat, V @ A + c, F, np.broadcast_to(norm(Y + d * .2) @ A, (5, 3)), np.full((5, 2), 2.), (.20, .40, .13))
ROSE = [(1.15, .30, .36), (1.2, .42, .44), (1.05, .22, .30), (1.25, .52, .50), (1.1, .34, .42)]
def roses():
    for i in range(3): k = Kit(40 + i); k.node = 'Mesh'; rose_mesh(k, 'rose', v3(0, 0, 0), .05, v3(0, 1, 0), (1.0, 1.0, 1.0), [21, 16, 9][i], [1, .85, .25][i]); k.write(f'{OUT}rose_{"abc"[i]}.glb')
GREEN = ((.5, .75), (.75, 1.0))
def bush(name, seed, R, H, n, cells=GREEN, mat='leaf_green', size=.3, crop=.52):
    k = Kit(seed); k.node = 'Mesh'; r = k.rng
    for i in range(n):
        u = norm(r.normal(size=3)); u[1] = abs(u[1]) * .9 + .05; p = u * [R, H, R] * r.uniform(.3, 1.); d = norm(u * [1, .8, 1] + Y * .45 + r.normal(0, .25, 3)); c = cells[r.integers(len(cells))]; s_ = size * r.uniform(.7, 1.2); card(k, mat, p, d, norm(u + Y * .4 + r.normal(0, .3, 3)), s_ * (.35 + .65 * crop), s_ * .62, (c[0] + .003, c[1] - .003), .5 * p[1] / H + .1, np.clip(.4 + .6 * np.linalg.norm(p / [R, H, R]) * 1.2, .3, 1), .15, 2, .2, v3(0, -.2, 0), r.random(), hang=True, crop=crop)
    k.write(OUT + name + '.glb')
def tufts():
    for n, (c0, mat, H, W, m, cw) in {'lavender_a': (0, 'lavender', .62, .62, 5, .25), 'lavender_b': (1, 'lavender', .56, .60, 5, .25), 'tall_grass': (2, 'lavender', .75, .75, 6, .25), 'wildflower': (3, 'lavender', .42, .42, 4, .25)}.items():
        k = Kit(7); k.node = 'Mesh'
        for i in range(m): a = math.pi * i / m + .2; t = .22 * (1 if i % 2 else -1); card(k, mat, v3(.03 * math.cos(a * 3), -.02, .03 * math.sin(a * 3)), norm(v3(math.cos(a) * t, 1, math.sin(a) * t)), v3(math.cos(a), 0, math.sin(a)), H, W, (c0 * cw + .003, (c0 + 1) * cw - .003), (0, 1), .9, 0, 2, .0, v3(0, -.5, 0), k.rng.random())
        k.write(OUT + n + '.glb')
    for v in range(2):       # lawn tuft from real blades, no alpha test
        k = Kit(60 + v); k.node = 'Mesh'; r = k.rng
        for i in range(26):
            a, q = r.uniform(0, 6.28), .14 * math.sqrt(r.random()); b = v3(math.cos(a) * q, -.01, math.sin(a) * q); h = r.uniform(.055, .115) * (1 + v * .35); th = r.uniform(0, 6.28); w = v3(math.cos(th), 0, math.sin(th)) * .0055; be = v3(-math.sin(th), 0, math.cos(th)) * r.uniform(-.045, .045); P = [b - w, b + w, b + be * .4 + Y * h * .6 - w * .7, b + be * .4 + Y * h * .6 + w * .7, b + be * 1.3 + Y * h]
            k.add('grass_blade', P, [0, 1, 3, 0, 3, 2, 2, 3, 4], np.broadcast_to(norm(Y * 1.4 + be * 5), (5, 3)), None, [(0, .42, r.random(), 0)] * 2 + [(.5, .8, .5, 0)] * 2 + [(1, 1.1, .5, 0)])
        k.write(f'{OUT}lawn_{"ab"[v]}.glb')
def boxball(): bush('bush_box', 24, .30, .34, 150, size=.15, crop=.8)
def cabbage():
    """A loose heart with crinkled outer leaves."""
    from botany import blade, polar
    k = Kit(31); k.node = 'Mesh'
    for i in range(15):
        t = i / 14; a = i * 2.399; e = 1.35 - .85 * t ** 1.1; L = .15 + .09 * t; blade(k, 'violet', v3(0, .035 - .02 * t, 0) + polar(a, 0) * (.012 + .03 * t), polar(a, e), Y - polar(a, 0) * .4, L, L * 1.05, .15 + .3 * t, .55 + .45 * t, (i * .37) % 1, 0, -1.3 + 1.7 * t, .22, 5, 4, .05, k.rng.random(), 'cabbage_leaf')
    k.write(OUT + 'cabbage.glb')
if __name__ == '__main__':
    import sys
    if len(sys.argv) > 1: os.makedirs(OUT, exist_ok=True); [globals()[f]() for f in sys.argv[1].split(',')]; sys.exit()
    os.makedirs(OUT, exist_ok=True)
    fir('fir_a', 15, 1, 2.6); fir('fir_b', 11, 2, 2.1, .38); fir('fir_c', 7, 3, 1.6, .33, 7, .04); fir_far(); firs()
    # The old tree that frames the left of the view leans in and spreads over the path
    tree('oak_old', 5, [(0, -.5, 0), (-.06, 1.2, 0), (.10, 2.8, .1), (.55, 4.3, .1), (1.35, 5.7, -.1)], .30, 1.0, 5200, size=.40, cells=((0, .25), (.25, .5)), up=.30, bias=(.25, .15, -.1), crown=5.0)
    tree('oak_b', 8, [(0, -.5, 0), (.05, 1.6, .05), (-.15, 3.2, 0), (.1, 5.4, .1)], .24, .95, 4600, size=.40, cells=((0, .25), (.25, .5)), up=.4, crown=3.4)
    tree('birchlike', 12, [(0, -.3, 0), (.05, 1.2, .1), (.0, 2.4, -.05), (.1, 3.6, 0)], .11, .8, 2200, size=.34, cells=((0, .25), (.25, .5)), up=.5, crown=2.3)
    for n, m, s_ in (('sprig_a', 4, .34), ('sprig_b', 3, .28)):   # climbing and window-box greenery, growing towards +Z
        k = Kit(90 + m); k.node = 'Mesh'
        for i in range(m): a = k.rng.uniform(-1.4, 1.4); d = norm(v3(math.sin(a), math.cos(a) * .8, k.rng.uniform(.15, .6))); c = GREEN[i % 2]; card(k, 'leaf_green', d * -.04, d, norm(Z + k.rng.normal(0, .3, 3)), s_ * k.rng.uniform(.8, 1.1), s_ * .55, (c[0] + .003, c[1] - .003), .3, .75 + .1 * i, .25, 2, .2, v3(0, -.05, -.4), k.rng.random(), hang=True, crop=.62)
        k.write(OUT + n + '.glb')
    roses(); bush('bush_a', 21, .42, .5, 101); bush('bush_b', 22, .6, .75, 148); bush('bush_box', 24, .30, .34, 150, size=.15, crop=.8); cabbage(); bush('bush_low', 23, .38, .28, 74, size=.24); tufts()
