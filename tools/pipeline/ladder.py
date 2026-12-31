"""An iron ladder up the outside of a building, whose sides go on over the top as rails to hold: models/ladder.glb.

It stands at the origin on the ground and is climbed facing -z (see scripts/world/ladder.gd, which has the same numbers)."""
from layout import LADDER
from kit import *

SIDE, RUNG = .021, .0155                 # how thick the sides and the rungs are

def ladder(k, n=LADDER['rungs'], step=LADDER['step'], half=.22, wide=.33, back=.32, top=1.06, ties=LADDER['ties']):
    """n rungs, step apart, the last level with the floor above.
    half, wide: from the middle to a side, below and where she goes through at the top. back: how far in over the floor the sides come down.
    ties: how high it is held to the wall, and how far away the wall is there."""
    k.node = 'Ladder'; H = n * step
    for s in (-1, 1):
        a = [(s * half, y, 0) for y in np.linspace(0, H - .34, 6)] + [(s * wide, y, 0) for y in (H + .06, H + .40, H + top - .22)]
        arc = [(s * wide, H + top - .16 + .16 * math.sin(q), -back / 2 + back / 2 * math.cos(q)) for q in np.linspace(.35, math.pi - .35, 7)]
        b = [(s * wide, y, -back) for y in (H + top - .22, H + .5, H)]
        # Straight where it is straight: the ends of the flare are the only bends below the top.
        P = [a[0], a[5]] + [tuple(p) for p in catmull([(s * half, H - .40, 0), a[5], a[6], (s * wide, H + .14, 0)], 6)[7:13]] + a[7:] + arc + b
        k.tube('iron', P, SIDE, 14)
        for y, z, r in ((0, 0, .055), (H, -back, .050)): k.lathe('iron', [(0, 0), (r, 0), (r, .006), (r - .008, .010), (SIDE + .006, .012), (SIDE + .003, .030), (0, .030)], (s * (half if y == 0 else wide), y, z), 20)
        k.colbox('stone', (s * half, (H - .3) / 2, 0), np.eye(3), [.03, (H - .3) / 2, .03])
        k.colbox('stone', (s * wide, H + top / 2, -back / 2), np.eye(3), [.025, top / 2, back / 2 + .02])
        for y, gap in ties:
            k.tube('iron', [(s * (half + SIDE * .5), y, 0), (s * (half + .045), y, -.05), (s * (half + .045), y, -gap)], .010, 8)
            k.lathe('iron', [(0, 0), (.036, 0), (.036, .005), (.016, .010), (0, .010)], (s * (half + .045), y, -gap), 16, axis=np.array([v3(1, 0, 0), v3(0, 0, 1), v3(0, -1, 0)]))
            for q in (-.021, .021): k.lathe('iron', [(.006, .004), (.006, .010), (0, .012)], (s * (half + .045), y + q, -gap), 8, axis=np.array([v3(1, 0, 0), v3(0, 0, 1), v3(0, -1, 0)]))
    for i in range(1, n + 1):
        w = half if i < n else half + (wide - half) * .52
        k.tube('iron', [(-w, i * step, 0), (w, i * step, 0)], RUNG, 12)
        for s in (-1, 1): k.lathe('iron', [(RUNG, 0), (RUNG + .006, .004), (RUNG + .003, .014)], (s * (w - SIDE - .010), i * step, 0), 12, axis=np.array([v3(0, 1, 0), v3(s, 0, 0), v3(0, 0, 1)]))   # where they are welded in

if __name__ == '__main__':
    k = Kit(61); ladder(k); k.write('../../models/ladder.glb')
