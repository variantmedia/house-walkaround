"""The finer version of her, for the Balanced and High Quality settings: the same woman and the same bones as body.py, looked at harder.

Everything here is added on top of the plain Body, and her joints stay exactly where they were. So every stored movement, seat,
grip and lean fits both versions, and the game can change one for the other while she is standing there."""
import numpy as np
from body import Body, INDEX, NAMES, FINGERS, target, FACE
from clothes import unit, smooth, edges

# On top of body.FEATURES: (target, how much). Kept small: she must still be recognised.
MORE = {
    # Eyes: a larger opening, taller in the middle, with a clear fold over it
    'eyes/*-eye-scale-incr': .62, 'eyes/*-eye-height2-incr': .20, 'eyes/*-eye-height3-incr': .22, 'eyes/*-eye-corner2-up': .10, 'eyes/*-eye-eyefold-up': .25, 'eyes/*-eye-trans-out': .06,
    # A shorter forehead, high cheekbones over a softer hollow, and a jaw that tapers to a small firm chin
    'forehead/forehead-scale-vert-decr': .22, 'head/head-age-incr': .05, 'head/head-fat-decr': .03, 'head/head-oval': .12, 'head/head-scale-depth-incr': .10,
    'cheek/*-cheek-bones-incr': .26, 'cheek/*-cheek-inner-decr': .03, 'cheek/*-cheek-trans-up': .16, 'eyebrows/eyebrows-trans-forward': .22, 'eyebrows/eyebrows-trans-up': .10,
    'chin/chin-prominent-incr': .22, 'chin/chin-width-decr': .10, 'chin/chin-triangle': .10, 'chin/chin-height-decr': .06,
    'nose/nose-point-width-decr': .10, 'nose/nose-width1-decr': .20, 'nose/nose-width3-decr': .22, 'nose/nose-point-up': .10,
    'mouth/mouth-angles-up': .16, 'mouth/mouth-lowerlip-volume-incr': .06, 'mouth/mouth-upperlip-volume-incr': .12, 'mouth/mouth-cupidsbow-incr': .12,
    # A fit figure: a waist, and hips and thighs that answer it
    'torso/measure-waist-circ-decr': .27, 'torso/measure-hips-circ-incr': .12, 'torso/measure-bust-circ-incr': .22, 'buttocks/buttocks-volume-incr': .12, 'hip/hip-scale-horiz-incr': .04, 'stomach/stomach-tone-incr': .25,
}

def bell(x, w): return np.exp(-(x / w) ** 2)

class FineBody(Body):
    def __init__(s):
        super().__init__(); s.plain = s.V.copy(); J = s.J.copy(); tips = dict(s.tips); D = np.zeros_like(s.V); s.missing = []
        for k, w in MORE.items():
            for n in ([k.replace('*', c) for c in 'lr'] if '*' in k else [k]):
                try: D += target(n) * w * s.scale
                except FileNotFoundError: s.missing.append(n)
        # Hands and feet meet the world, and are measured by it: they stay as they are
        fixed = s.W[:, [i for i, n in enumerate(NAMES) if any(n.startswith(p) for p in ('hand', 'forearm', 'foot', 'ball', *FINGERS))]].sum(1)
        s.V = s.plain + D * (1 - np.clip(fixed * 1.5, 0, 1))[:, None]
        # Larger lids are laid round eyeballs that have not moved
        for a in 'lr':
            i = np.unique(s.F[s.G == f'helper-{a}-eye']); c = J[INDEX[f'eye_{a}']]; now = s.V[i]; r0 = np.linalg.norm(s.plain[i] - c, axis=1).mean(); m = now.mean(0)
            back = c - m; d = np.linalg.norm(s.V - m, axis=1); s.V = s.V + back * bell(np.maximum(d - .016, 0), .016)[:, None]; s.V[i] = s.plain[i]; s.eye_radius = r0
        s.J, s.tips = J, tips; s.sculpt(); s.close_lids()
    def sculpt(s):
        """Opens the eyes a little further, along the way the lids travel in a blink: less lid shows, and more eye."""
        for a in 'lr':
            d = s.face[f'blink_{a}']; s.V = s.V - d * np.where(d[:, 1] < 0, .135, .05)[:, None]
    def close_lids(s):
        """A wider eye needs a longer blink: each lid goes as far as it must to meet the other."""
        from face import lid_roots
        for a in 'lr':
            k = f'blink_{a}'; d = s.face[k]; U, L = lid_roots(s, a, 2), lid_roots(s, a, 1); t = np.linspace(.08, .92, 22); at = lambda r, A: np.stack([np.interp(t, np.linspace(0, 1, len(r)), A[r][:, q]) for q in range(3)], 1)
            for _ in range(2):
                gap = (at(U, s.V) - at(L, s.V))[:, 1]; shut = (at(L, d) - at(U, d))[:, 1]; need = np.clip((gap + .0004) / np.maximum(shut, 1e-4), .9, 1.7); need = np.convolve(np.pad(need, 3, 'edge'), np.ones(7) / 7, 'valid'); x = np.abs(at(U, s.V)[:, 0]); o = np.argsort(x); d = d * np.interp(np.abs(s.V[:, 0]), x[o], need[o])[:, None]
            # Nothing of the upper lid goes past the lower one, which at the outer corner it would.
            low = at(L, s.V + d); x = np.abs(low[:, 0]); o = np.argsort(x); stop = np.interp(np.abs(s.V[:, 0] + d[:, 0]), x[o], low[o, 1]) - .0006; past = (d[:, 1] < -.0008) & (s.V[:, 1] + d[:, 1] < stop); d[past] *= np.clip((stop - s.V[:, 1])[past] / d[past, 1], 0, 1)[:, None]
            s.need = float(np.median(gap / np.maximum(shut, 1e-5))); s.face[k] = d

def measure(b):
    from face import lids
    U, L = lids(b, 'l'); inner = (U[0] + L[0]) / 2; outer = (U[-1] + L[-1]) / 2; m = np.interp(b.J[INDEX['eye_l']][0], np.sort(U[:, 0]), U[np.argsort(U[:, 0]), 1]), np.interp(b.J[INDEX['eye_l']][0], np.sort(L[:, 0]), L[np.argsort(L[:, 0]), 1]); c = b.J[INDEX['eye_l']]
    return dict(wide=round(1000 * abs(outer[0] - inner[0]), 1), tall=round(1000 * (m[0] - m[1]), 1), over_middle=round(1000 * (m[0] - c[1]), 1), under_middle=round(1000 * (c[1] - m[1]), 1), between=round(2000 * abs(inner[0]), 1))

if __name__ == '__main__':
    print('plain', measure(Body())); b = FineBody(); print('fine ', measure(b)); print('missing', b.missing, 'blink x', round(b.need, 2)); y = b.V[:, 1]
    for h in (1.25, 1.12, 1.04, .98, .90, .85, .70, .50):
        for n, V in (('plain', b.plain), ('fine', b.V)):
            q = V[np.unique(b.F[b.G == 'body'])]; q = q[(np.abs(q[:, 1] - h) < .015) & (np.abs(q[:, 0]) < .22)]; print(n, h, 'wide', np.ptp(q[:, 0]).round(3), 'deep', np.ptp(q[:, 2]).round(3), end='   ')
        print()
