"""Three-level timber and stone annex, its stairs and railings."""
from layout import *
from kit import *
from cottage import railing, window, slope, SLAB, T_DARK, T_MID, T_INT, _fb

RAILS = (AZ0 + .30 + .085, PART_Z - .20)      # the wall side stands off the stone below, the thicker of the two walls

def stairs(k, y0):
    S = AST; r = S['rise'] / S['n']; z0, z1 = S['z0'], S['z1']
    for i in range(S['n']):
        x, y = S['x0'] + i * S['run'], y0 + (i + 1) * r
        k.box('deckboards', (x - .025, y - .04, z0), (x + S['run'], y, z1), .008, T_MID)
        k.box('boards', (x, y - r, z0), (x + .02, y - .035, z1), 0, T_MID)
    x1 = S['x0'] + S['n'] * S['run']
    for z in (z0 - .0, z1): k.beam('timber', (S['x0'] - .05, y0 + .1, z), (x1, y0 + S['rise'] - .06, z), .05, .3, .01, T_DARK)
    a = [(S['x0'] - S['run'] * .5, y0), (x1 - S['run'] * .5, y0 + S['rise']), (x1 + .02, y0 + S['rise']), (x1 + .02, y0 + S['rise'] - .3), (S['x0'] + .2, y0 - .05)]
    V = [(x, y, z) for z in (z1, z0) for x, y in a]; m = 5; F = []
    for i in range(m): j = (i + 1) % m; F += [i, j + m, j, i, i + m, j + m]
    F += [0, 1, 2, 0, 2, 3, 0, 3, 4, 5, 7, 6, 5, 8, 7, 5, 9, 8]; k.collide('wood', V, F[::-1])   # the way round that makes the top of it solid
    k.touch('flight', [(S['x0'] + i * S['run'], y0 + (i + 1) * r, (z0 + z1) / 2) for i in range(S['n'])], Y, size=z1 - z0)
    for z in RAILS:   # handrails, clear of the walls by a hand's thickness
        k.beam('timber', (S['x0'], y0 + 1.0, z), (x1, y0 + S['rise'] + .95, z), .05, .06, .015, T_MID); up = norm(v3(.05 - S['rise'], x1 - S['x0'], 0)); k.touch('rail', [v3(S['x0'], y0 + 1.0, z) + up * .03, v3(x1, y0 + S['rise'] + .95, z) + up * .03], up, size=.05)

    # Iron brackets carry them where there is wall behind, and a post where the terrace flight comes out above it
    rng, k.rng = k.rng, np.random.default_rng(29); high = lambda x: y0 + 1.0 + (x - S['x0']) / (x1 - S['x0']) * (S['rise'] - .05)
    for z, faces in ((RAILS[0], (AZ0 + .30, AZ0 + .24)), (RAILS[1], (PART_Z - .12, PART_Z - .12))):
        for x in [S['x0'] + a for a in ((.35, 1.65, 3.6) if y0 == 0 else (.35, 1.75))]:
            y = high(x) - .03; w = faces[0 if y0 == 0 and y < 2.5 else 1]; o = norm(v3(0, 0, z - w)); k.lathe('iron', [(0, 0), (.026, 0), (.026, .005), (.010, .009), (0, .009)], (x, y - .075, w), 14, axis=np.array([X, o, np.cross(X, o)]))
            k.tube('iron', [(x, y - .075, w), (x, y - .075, w + (z - w) * .55), (x, y - .066, w + (z - w) * .85), (x, y - .045, z), (x, y + .004, z)], .0075, 8)
        if y0 > 0: k.box('timber', (x1 - .075, y0 + S['rise'], z - .025), (x1 - .025, high(x1 - .05) - .02, z + .025), .006, T_MID)
    k.rng = rng

def build(k):
    zf, zb = AZ1, AZ0; up = Frame((0, 0, 0), X, -Z); plan = lambda x0, z0, x1, z1: sbox(x0, -z1, x1, -z0)
    # --- Ground: stone piers and walls
    k.node = 'Walls'
    walls = [(Frame((AX1, 0, -4.6), -Z, Y), sbox(0, -.3, 5.4, 2.62)), (Frame((AX1, 0, zb), -X, Y), sbox(0, -.3, AX1 - AX0, 2.62)), (Frame((AX0, 0, zb), Z, Y), sbox(0, -.3, 3.0, 2.62))]
    for f, p in walls:
        k.prism(f, p, -.3, 0, 'mortar', 'boards', 'mortar', None, 'stone'); k.node = 'Stones'; k.stones(f, p.buffer(-.003)); k.node = 'Walls'
    pier = Frame((AX1, 0, -4.6), X, Y)
    k.node = 'Stones'; k.stones(Frame((AX1 - .3, 0, -4.6), X, Y), sbox(0, -.1, .3, 2.62), widths=(.3, .5))
    for x in (AX0 + .28, AX1 - .24):   # stone plinths for the front posts
        k.box('mortar', (x - .2, -.2, zf - .42), (x + .2, .62, zf - .02), 0, col='stone')
        for o, u in (((x - .2, 0, zf - .02), X), ((x + .2, 0, zf - .02), -Z), ((x + .2, 0, zf - .42), -X), ((x - .2, 0, zf - .42), Z)): k.stones(Frame(o, u, Y), sbox(0, -.1, .4, .62), rows=(.14, .22), widths=(.18, .34))
        k.box('flagstone', (x - .25, .62, zf - .47), (x + .25, .69, zf + .03), .012)
    # A sill beam closes the joint between the stonework and the floor above
    k.node = 'Trim'; k.box('timber', (AX0 - .02, 2.56, zb - .035), (AX1 + .03, 2.79, zb + .20), .015, T_DARK); k.box('timber', (AX0 - .035, 2.56, zb), (AX0 + .20, 2.79, -CZ), .015, T_DARK)
    # --- Floor slabs with stair openings
    k.node = 'Floors'
    hole = plan(*AHOLE)
    for y, mat, over in ((GAME, 'floorboards_dark', .12), (TERR, 'deckboards', .4)):
        p = plan(AX0, zb, AX1 + (.12 if y == GAME else .3), zf + over).difference(hole)
        k.prism(up, p, y - .05, y, mat, None, 'timber', None); k.prism(up, p, y - .24, y - .05, None, 'boards', 'timber', T_MID, None)
        k.prism(up, p, y - .24, y, None, None, None, col='wood')
        for z in np.arange(-8.4, -2.7, .72): k.box('timber', (AX0 + .02, y - .42, z - .06), (AX1 - .02, y - .24, z + .06), .012, k.tint(.08, T_MID))
        k.box('timber', (AX0, y - .5, zf - .3), (AX1 + .12, y - .2, zf - .08), .02, T_DARK); k.box('timber', (AX1 - .2, y - .5, zb), (AX1 + .02, y - .2, zf - .08), .02, T_DARK)
        k.box('timber', (AX0, y - .27, zf + over - .02), (AX1 + (.14 if y == GAME else .32), y + .015, zf + over + .04), .012, T_DARK)
        k.box('timber', (AX1 + (.10 if y == GAME else .28), y - .27, zb), (AX1 + (.16 if y == GAME else .34), y + .015, zf + over + .04), .012, T_DARK)
    # --- Posts and knee braces
    k.node = 'Trim'
    for x in (AX0 + .28, AX1 - .24):
        k.box('timber', (x - .11, .69, zf - .33), (x + .11, GAME - .24, zf - .11), .02, T_DARK, col='wood'); k.box('timber', (x - .11, GAME, zf - .33), (x + .11, TERR - .24, zf - .11), .02, T_DARK, col='wood')
        for y in (GAME, TERR):
            s_ = 1 if x < 7 else -1
            arc = [(x + s_ * (.1 + .75 * (1 - math.cos(t))), y - 1.25 + .8 * math.sin(t), zf - .22) for t in np.linspace(0, math.pi / 2, 6)]
            for a, b in zip(arc[:-1], arc[1:]): k.beam('timber', a, b, .1, .12, .012, T_DARK, up=(0, 0, 1))
    k.box('timber', (AX1 - .24, GAME, -6.75), (AX1 - .02, TERR - .24, -6.53), .02, T_DARK, col='wood')
    # --- Game level enclosure: plank walls behind, windows to the valley
    k.node = 'Walls'
    BK = Frame((AX1, 0, zb + .12), -X, Y); RT = Frame((AX1 - .06, 0, -6.6), -Z, Y); LF = Frame((AX0 + .06, 0, zb), Z, Y)
    wb = [sbox(1.0, 4.0, 2.2, 5.2)]; wr = [sbox(.7, 4.0, 1.9, 5.3)]
    for f, p, h in ((BK, sbox(0, GAME, AX1 - AX0, TERR - .24), wb), (RT, sbox(0, GAME, 3.4, TERR - .24), wr), (LF, sbox(0, GAME, 3.0, TERR - .24), [])):
        k.prism(f, p.difference(unary_union(h)) if h else p, -.12, 0, 'cladding', 'boards', 'timber', T_MID, 'wood')
    k.node = 'Trim'; window(k, BK, 1.6, 4.0, 1.2, 1.2, 2, 3); window(k, RT, 1.3, 4.0, 1.2, 1.3, 2, 3)
    k.colbox('wood', BK.p(1.6, 4.6, -.1), [BK.u, BK.v, BK.n], [.6, .6, .04]); k.colbox('wood', RT.p(1.3, 4.65, -.1), [RT.u, RT.v, RT.n], [.6, .65, .04])
    # --- Partition that hides the stairs
    k.node = 'Walls'; PF = Frame((0, 0, PART_Z), X, Y)
    g = sbox(AX0, 0, AX1, 2.76).difference(sbox(AX0 + .02, -.1, 5.32, 2.1)); u = sbox(AX0, GAME, AX1, TERR - .24).difference(unary_union([sbox(AX0 + .02, GAME - .1, 5.32, GAME + 2.1), sbox(9.6, GAME - .1, 10.65, GAME + 2.1)]))
    k.prism(PF, g, -.12, 0, 'boards', 'boards', 'timber', T_MID, 'wood'); k.prism(PF, u, -.12, 0, 'boards', 'boards', 'timber', T_MID, 'wood')
    k.node = 'Trim'
    for y, xs in ((0, [(AX0 + .04, 5.32)]), (GAME, [(AX0 + .04, 5.32), (9.6, 10.65)])):
        for a, b in xs:
            for x in (a, b): k.box('timber', (x - .05, y, PART_Z - .15), (x + .05, y + 2.1, PART_Z + .04), .01, T_DARK); [k.touch('jamb', [(x, y, z), (x, y + 2.1, z)], v3(0, 0, o), size=.1) for z, o in ((PART_Z + .04, 1), (PART_Z - .15, -1))]
            k.box('timber', (a - .1, y + 2.1, PART_Z - .15), (b + .1, y + 2.24, PART_Z + .05), .012, T_DARK)
    for y in (0, GAME): k.box('timber', (AX0 + .02, y, -7.06), (AX0 + .27, y + 2.76, -6.90), .012, T_DARK, col='wood')   # corner posts where plank meets stone
    # Library ground: warm boards over the stone inside, floor of flagstones comes from the deck
    k.node = 'Stairs'; stairs(k, 0); stairs(k, GAME)
    k.box('boards', (AST['x0'], .0, AHOLE[1] - .02), (AHOLE[2], .02, AHOLE[1] - .01), 0)
    # Steps from the cottage side door down to the library
    for i in range(3):
        y = FLOOR - .15 * (i + 1); x = AX0 + .02 + .3 * i
        k.box('flagstone', (x, 0 if i == 2 else y - .15, SIDE_DOOR_Z - .6), (x + .32, y, SIDE_DOOR_Z + .6), .012, None)
    front = [(AX0 + .02 + .3 * i + .305, FLOOR - SLAB * (i + 1)) for i in (2, 1, 0)] + [(AX0 + .035, FLOOR)]
    slope(k, 'stone', (-front[0][0], front[0][1]), (-front[-1][0], FLOOR), -.6, .6, -AX0, Frame((0, 0, SIDE_DOOR_Z), -X, Y)); k.touch('flight', [(x, y, SIDE_DOOR_Z) for x, y in front], Y, size=1.2)
    # --- Railings
    k.node = 'Railings'; ir = dict(baluster='iron')
    zr = zf + .02; xr = AX1 + .02
    railing(k, [(AX0 + .45, GAME, zr), (xr, GAME, zr), (xr, GAME, -3.86)], **ir); railing(k, [(xr, GAME, -5.34), (xr, GAME, -6.6)], **ir)
    zt, xt = zf + .3, AX1 + .2
    lz, lg = LADDER['z'], LADDER['gap']      # the way through to the ladder
    railing(k, [(AX0 + .1, TERR, zt), (xt, TERR, zt), (xt, TERR, lz + lg)], **ir); railing(k, [(xt, TERR, lz - lg), (xt, TERR, zb + .1), (AX0 + .1, TERR, zb + .1), (AX0 + .1, TERR, -7.15)], **ir)
    railing(k, [(AX0 + .1, TERR, zt), (AX0 + .1, TERR, zf - .1)], posts=False, **ir)
    x0, z0, x1, z1 = AHOLE
    railing(k, [(x1, TERR, z1 + .06), (x0 - .04, TERR, z1 + .06), (x0 - .04, TERR, z0)], **ir)
    railing(k, [(x1, GAME, z0 + .02), (x1 + .0, GAME, z0 + .06)], posts=False)

if __name__ == '__main__':
    k = Kit(23); build(k); k.split('Stones', 4.0, (2.94, 5.94), True); [k.split(n, 4.0, (2.94, 5.94), True) for n in ('Walls', 'Trim')]; k.split('Floors', 4.0, (1.5, 2.94, 4.5, 5.94), True); k.split('Railings', 20., (2.94, 5.94)); k.write('../../models/annex.glb')
