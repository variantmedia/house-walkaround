"""Scatters vegetation and rocks. Writes build_plants.json, baked to MultiMeshes by tools/bake_vegetation.gd."""
import json
from terrain import *
from terrain import _n
from cottage import T_DARK
rng = np.random.default_rng(77); PL = {}; SOLID = []
# How each kind moves: kind, swings a second, damping, how far a gust bends it, how readily it leans from a body,
# how its stem curves, bough and leaf flutter a second, and how much it gives to touch (negative: only its twigs do).
GRASS, FLOWER, SHRUB, FERN, ROSE, CLIMBER, TREE, FIR = range(8)
SWAY = {'lawn_': (GRASS, 3.2, .22, .42, 1., 1.3, 2.2, 6., 1.), 'tall_grass': (GRASS, 1.5, .13, .36, .8, 1.5, 1.3, 5., 1.2), 'wildflower': (FLOWER, 1.7, .14, .26, .7, 1.4, 1.5, 5.5, 1.2),
    'lavender_': (FLOWER, 1.35, .12, .24, .6, 1.5, 1.4, 5., 1.2), 'periwinkle': (FLOWER, 2.2, .20, .12, .5, 1.3, 1.8, 5., 1.), 'fern_': (FERN, 1.1, .14, .16, .35, 1.4, 1.2, 4.5, 1.2),
    'cabbage': (SHRUB, 2.4, .25, .03, .1, 1.2, 2., 5., .5), 'bush_': (SHRUB, 1.7, .16, .07, .2, 1.3, 1.5, 5., 1.), 'rose': (ROSE, 1.5, .15, .08, .2, 1.3, 1.5, 5., 1.), 'climber': (CLIMBER, 1.1, .20, .006, .02, 1.5, 1.2, 4.6, 1.),
    'trailer': (CLIMBER, 1.3, .16, .05, .1, 1.2, 1.3, 4.8, 1.), 'oak_': (TREE, .33, .07, .032, 0, 1.7, .42, 3.2, -1.), 'birchlike': (TREE, .50, .08, .050, 0, 1.7, .62, 4., -1.), 'fir_': (FIR, .40, .08, .028, 0, 1.8, .50, 3., -1.)}
ROOTS = [[0.] * 16]; SIZE = {}; WIND = np.array([math.cos(2.6), math.sin(2.6)])
def sheltered(x, z):
    """The house takes the edge off the wind for whatever grows close behind it."""
    from shapely.geometry import LineString
    a = Point(x, z); hit = LineString([(x, z), (x - WIND[0] * 7, z - WIND[1] * 7)]).intersection(house); return 0. if hit.is_empty else max(0., 1 - a.distance(hit) / 7)
def plant(sp, x, y, z, H, R):
    """Roots a new plant and returns its number."""
    kind, hz, damp, flex, lean, curve, bough, leaf, give = next(v for k, v in SWAY.items() if sp.startswith(k)); q = rng_sway.uniform(.88, 1.14)
    ROOTS.append([x, y, z, H, hz * q, damp, flex, 1 - .6 * sheltered(x, z), R, kind, lean, 0, curve, bough * q, leaf, give]); return len(ROOTS) - 1
rng_sway = np.random.default_rng(5)
AVOID = unary_union([sbox(-CX - .3, -CZ - .3, CX + .3, .1), DECK, path_line.buffer(PATH_W + .1), sbox(-1.9, 0, 1.9, 2.1), WALKS, sbox(*COURT).buffer(.12), Point(SWING[:2]).buffer(1.5)] + [Point(x, z).buffer(.33 * q) for x, z, q in URNS])
def put(sp, x, y, z, s=1., yaw=None, pitch=0., roll=0., nrm=None, c=None, host=None):
    """host: the plant this grows on, if not its own. nrm orients local +Z (sprigs) or +Y (roses use up=nrm) along a direction."""
    yaw = rng.uniform(0, 2 * np.pi) if yaw is None else yaw
    if not sp.startswith('lawn') and abs(x - SIGN[0]) < 1.0 and -.35 < z - SIGN[1] < 1.5: return   # keep the name board readable
    cy, sy = math.cos(yaw), math.sin(yaw); M = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    if nrm is not None:
        n = norm(nrm)
        if sp.startswith('rose_'): s1 = norm(np.cross(n, [.3, .1, .9])); M = np.array([s1, n, np.cross(s1, n)]).T @ M
        else: r = norm(np.cross(Y, n)); q = np.array([r, np.cross(n, r), n]).T; ca, sa = math.cos(roll), math.sin(roll); M = q @ np.array([[ca, -sa, 0], [sa, ca, 0], [0, 0, 1]])
    elif pitch: cp, sp_ = math.cos(pitch), math.sin(pitch); M = M @ np.array([[1, 0, 0], [0, cp, -sp_], [0, sp_, cp]])
    M = M * s; PL.setdefault(sp, []).append([*M[0], x, *M[1], y, *M[2], z, rng.random() if c is None else c, 0, 0, 0])
    if host is None and any(sp.startswith(k) for k in SWAY) and sp != 'fir_far':
        if sp not in SIZE:
            from assemble import bounds, has; p = f'models/foliage/{sp}.glb'; SIZE[sp] = bounds(p if has(p) else f'models/ph/{sp}.glb')
        lo, hi = SIZE[sp]; host = plant(sp, x, y, z, hi[1] * s, max(hi[0] - lo[0], hi[2] - lo[2]) / 2 * s)
    PL[sp][-1][13:15] = [(host or 0) % 1024, (host or 0) // 1024]; return host
G = lambda x, z: float(height(x, z))
def scatter(n, region, mind, ok=lambda x, z: True, tries=30):
    x0, z0, x1, z1 = region.bounds; out = np.empty((0, 2)); 
    for _ in range(n * tries):
        if len(out) >= n: break
        p = np.array([rng.uniform(x0, x1), rng.uniform(z0, z1)])
        if not region.contains(Point(p)) or (len(out) and np.min(np.hypot(*(out - p).T)) < mind) or not ok(*p): continue
        out = np.vstack([out, p])
    return out
def roses_on(x, y, z, R, H, n, size=1., host=None):
    if host: ROOTS[host][9] = ROSE
    for _ in range(n): u = norm(rng.normal(size=3)); u[1] = abs(u[1]) * .8 + .15; u = norm(u); put(['rose_a', 'rose_b', 'rose_b', 'rose_c'][rng.integers(4)], x + u[0] * R, y + .08 + u[1] * H, z + u[2] * R, size * rng.uniform(.7, 1.25), nrm=u + Y * .25, host=host)
def forest():
    ring = Point(3, 9).buffer(56); keep = unary_union([path_line.buffer(3.2), sbox(-13, -14.6, 16.5, 3), Point(4, 6).buffer(13.5), Point(FIREPIT).buffer(7.5)]); view = Polygon([(2.7, 17), (2.7, 15), (60, -60), (60, 10), (22, 9)])   # open view to the valley
    P = scatter(300, ring.difference(keep), 2.6, lambda x, z: forest_mask(np.array(x), np.array(z)) > .6 and (not view.contains(Point(x, z)) or (G(x, z) < -7.5 and rng.random() < .8)))
    for x, z in P:
        u = rng.random(); near_house = np.hypot(x - 4, z + 4) < 20; sp = 'fir_a' if u < .42 else 'fir_b' if u < .78 else 'fir_c'
        if z > 16 and u > .86: sp = 'birchlike'
        s = rng.uniform(.8, 1.2); put(sp, x, G(x, z) - .15, z, s); SOLID.append([x, G(x, z), z, .22 * s, 3])
    # Feature trees matched to the reference
    for sp, x, z, yaw, s in (('oak_old', -.45, 11.3, .15, 1.), ('oak_b', -8.2, 5.6, 1.2, .95), ('oak_b', -9.5, 9.5, 3.4, 1.05), ('oak_b', -13.2, -1.5, 5.0, 1.1), ('oak_old', 13.0, 24.5, 2.6, .9), ('oak_b', -6.8, 21.0, .6, 1.0)): put(sp, x, G(x, z) - .05, z, s, yaw); SOLID.append([x, G(x, z), z, .34 * s, 3])
    for x, z in ((-3.2, -13.9), (.5, -15.4), (3.4, -15.2), (6.2, -16.2), (9.4, -15.8), (-9.8, -11.8), (13.6, -15.6), (-13.6, -7)): s = rng.uniform(.85, 1.15); put(['fir_a', 'fir_b'][rng.integers(2)], x, G(x, z) - .1, z, s); SOLID.append([x, G(x, z), z, .22, 3])
    # Beyond the playable area
    n = 0
    while n < 5200:
        r, a = 62 + 460 * rng.random() ** .8, rng.uniform(0, 2 * np.pi); x, z = r * math.sin(a), 8 - r * math.cos(a); t = float(smooth(58, 130, r)); h = float(height(np.clip(x, -90, 90), np.clip(z, -90, 100))) * (1 - t) + float(far_height(np.array(x), np.array(z))) * t
        if _n(x * .03, z * .03) < -.35: continue
        put('fir_far', x, h - .5, z, rng.uniform(8, 16)); n += 1
def undergrowth():
    wood = Point(3, 9).buffer(37).difference(AVOID.buffer(.4)); f = lambda x, z: forest_mask(np.array(x), np.array(z)) > .55
    for sp, n, md, s in (('fern_02_a', 90, 1.1, (.8, 1.4)), ('fern_02_b', 110, 1.1, (.8, 1.4)), ('fern_02_c', 70, 1.1, (.8, 1.4)), ('bush_b', 60, 1.6, (.8, 1.7)), ('tall_grass', 260, .5, (.6, 1.1)), ('wildflower', 150, .5, (.7, 1.1)), ('periwinkle_plant_a', 70, .5, (.8, 1.3))):
        for x, z in scatter(n, wood, md, f): put(sp, x, G(x, z) - .03, z, rng.uniform(*s))
    for sp, n, s in (('rock_moss_set_01_a', 5, (.3, .7)), ('rock_moss_set_01_d', 7, (.25, .6)), ('rock_moss_set_01_e', 5, (.3, .6)), ('rock_moss_set_02_d', 7, (.3, .8)), ('rock_moss_set_02_e', 6, (.3, .8)), ('tree_stump_01', 3, (.8, 1.1))):
        for x, z in scatter(n, wood.difference(path_line.buffer(1.7)), 3., f): put(sp, x, G(x, z) - .12, z, rng.uniform(*s))
def pathside():
    """Low planting along the woodland path so the walk in feels tended."""
    strip = path_line.buffer(5.5).difference(path_line.buffer(PATH_W + .25)).intersection(sbox(-4, 15.5, 14, 44))
    for x, z in scatter(330, strip, .42): d = float(path_distance(np.array(x), np.array(z))); sp = ['fern_02_a', 'fern_02_b', 'fern_02_c', 'tall_grass', 'tall_grass', 'wildflower', 'periwinkle_plant_a', 'bush_low'][rng.integers(8)]; put(sp, x, G(x, z) - .03, z, rng.uniform(.65, 1.15) * (1 if d > 1.7 else .8))
def garden():
    rose_beds = []
    front = BEDS.intersection(sbox(-4.8, 0, 8, 15))
    for x, z in scatter(330, front.buffer(-.1), .26):
        y = G(x, z); d = float(path_distance(np.array(x), np.array(z))); u = rng.random(); edge = d < 1.35; left = x < np.interp(z, PATH[:, 1], PATH[:, 0])
        if Point(11, 7.3).distance(Point(x, z)) < 2.2 or Point(16.6, 6.3).distance(Point(x, z)) < 2: sp = ['tall_grass', 'bush_low', 'wildflower', 'fern_02_c', 'lavender_a'][rng.integers(5)]; put(sp, x, y, z, rng.uniform(.8, 1.2)); continue
        if left and z > 9.2 and u < .75: rose_beds.append((x, y, z)); continue
        if edge: sp = ['bush_low', 'lavender_a', 'wildflower', 'periwinkle_plant_a', 'fern_02_d', 'tall_grass'][rng.integers(6)]; s = rng.uniform(.55, .85)
        else: sp = ['lavender_a', 'lavender_b', 'lavender_a', 'bush_a', 'tall_grass', 'fern_02_a', 'bush_low'][rng.integers(7)]; s = rng.uniform(.8, 1.2)
        put(sp, x, y - .02, z, s)
    borders(BEDS.difference(sbox(-4.8, 0, 8, 15)).difference(AVOID))
    for x, y, z in rose_beds: s = rng.uniform(.75, 1.2); q = put('bush_a', x, y - .02, z, s); roses_on(x, y, z, .42 * s, .52 * s, rng.integers(5, 10), 1.15, q)
    for x, z, s in ((.55, 13.1, 1.15), (1.0, 14.0, 1.0), (.2, 14.3, 1.2)): q = put('bush_b', x, G(x, z) - .1, z, s); roses_on(x, G(x, z) + .1, z, .55 * s, .72 * s, 16, 1.35, q)
    for i in range(9): x = SIGN[0] + (i - 4) * .17; z = SIGN[1] - .42 - .06 * (i % 2); put(['lavender_a', 'wildflower', 'lavender_b'][i % 3], x, G(x, z) - .02, z, .62)
    # Lavender drifts left of the front door, as in the reference
    for x, z in scatter(46, sbox(-6.2, .5, -2.0, 3.6).difference(AVOID), .34): put(['lavender_a', 'lavender_b'][rng.integers(2)], x, G(x, z) - .02, z, rng.uniform(.9, 1.3))
    for x, z, s in ((-3.9, .55, 1), (-3.2, .5, .9), (-2.3, .55, .85), (2.2, .5, .9), (2.9, .55, 1), (3.4, .8, .9)): put('bush_a', x, G(x, z), z, s)
    # Boulders: foreground, by the lawn edge and by the pool
    for sp, x, z, s, yaw, sink in (('namaqualand_boulder_06', -1.05, 13.2, 1.0, .4, .2), ('namaqualand_boulder_05', 1.35, 12.7, .75, 1.3, .15), ('namaqualand_boulder_06', -1.7, 5.4, .75, 2.2, .16), ('namaqualand_boulder_05', 4.1, 9.0, .6, .2, .1), ('rock_moss_set_02_b', 3.35, 9.6, .5, .7, .1), ('rock_moss_set_02_a', 1.75, 4.1, .33, 2.4, .08),
        ('namaqualand_boulder_03', 12.6, 8.5, .45, .5, .3), ('namaqualand_boulder_04', 10.0, 9.3, .42, 2.1, .25), ('namaqualand_boulder_03', 18.2, 7.4, .42, 1.6, .3), ('rock_moss_set_01_d', 13.6, 7.2, .4, .3, .1), ('rock_moss_set_02_e', 20.6, -2.6, .8, 1., .3), ('namaqualand_boulder_04', 15.6, -4.6, .55, 4., .22), ('rock_moss_set_01_a', -6.4, 8.4, .45, 1., .2), ('rock_moss_set_02_d', 6.3, 12.8, .4, 2., .12)): put(sp, x, G(x, z) - sink * s, z, s, yaw)
    for x, z in scatter(34, BEDS, .8, lambda x, z: float(path_distance(np.array(x), np.array(z))) < 1.3): put(['rock_moss_set_02_a', 'rock_moss_set_02_c', 'rock_moss_set_01_f', 'rock_moss_set_02_f'][rng.integers(4)], x, G(x, z) - .03, z, rng.uniform(.09, .2))
def borders(area):
    """Layered planting, as a gardener would: clipped box in front, flowers behind, tall things at the back."""
    ring = area.boundary; walls = unary_union([house, Point(FIREPIT).buffer(.1)])
    for x, z in scatter(620, area.buffer(-.10), .31):
        p = Point(x, z); y = G(x, z) - .02; d = p.distance(walls); near = ring.distance(p); shade = z < -6.6; drift = _n(x * 1.1, z * 1.1)
        if d < 1.3 and d > .55 or (d >= 1.3 and near < .32): sp, s = (('bush_box', (.75, 1.0)) if drift > -.15 else ('periwinkle_plant_a', (.8, 1.2))) if not shade else (('fern_02_d', (.9, 1.3)) if drift > 0 else ('periwinkle_plant_a', (.8, 1.2)))
        elif shade: sp, s = [('fern_02_a', (1.0, 1.6)), ('fern_02_b', (1.0, 1.5)), ('bush_a', (.8, 1.1))][int(rng.integers(3))]
        elif drift > .25: sp, s = 'lavender_a', (.85, 1.2)
        elif drift > -.1: sp, s = 'bush_a', (.75, 1.05)
        elif drift > -.45: sp, s = 'wildflower', (.9, 1.3)
        else: sp, s = 'tall_grass', (.8, 1.15)
        s = rng.uniform(*s); q = put(sp, x, y, z, s)
        if sp == 'bush_a' and not shade: roses_on(x, y, z, .42 * s, .52 * s, int(rng.integers(4, 9)), 1.1, q)
def structures():
    """Things growing in and on what was built: raised beds, urns, arbors."""
    h = GARDEN_BED[2] - .03; (ax, az), (bx, bz), (cx, cz), (dx, dz) = GARDEN_BEDS
    for x, z in ((ax, -3.35), (ax, -2.45)):            # beans up their canes
        bean = plant('climber', x, h, z, 1.5, .30)
        for i in range(26): t = rng.random(); a = rng.uniform(0, 6.28); q = .30 * (1 - t); put('sprig_a', x + q * math.cos(a), h + .1 + 1.4 * t, z + q * math.sin(a), rng.uniform(.4, .65), roll=rng.uniform(-3, 3), nrm=(math.cos(a), .2, math.sin(a)), host=bean)
    for i in range(5):                                  # cabbages in rows
        for j in range(3): put('cabbage', bx + (j - 1) * .46, h + .02, bz + (i - 2) * .38, rng.uniform(.8, 1.15))
    for i in range(6):                                  # herbs
        for j in range(4): put(['tall_grass', 'bush_low', 'lavender_b', 'bush_low', 'wildflower'][(i + j * 2) % 5], cx + (j - 1.5) * .36, h, cz + (i - 2.5) * .32, rng.uniform(.38, .55))
    for z in (-.55, .05, .65):                          # tomatoes
        for x in (-.32, .32): [put('bush_low', dx + x + rng.normal(0, .03), h + .12 + .26 * q, z + rng.normal(0, .03), .52 - .05 * q) for q in range(3)]
    for i, (x, z, s) in enumerate(URNS):
        y = max(G(x, z), 0) + .012 + .54 * s; own = put('bush_a' if i % 3 else 'bush_box', x, y, z, .74 * s if i % 3 else 1.05 * s)
        if i % 3: roses_on(x, y, z, .32 * s, .40 * s, 12, 1.1, own)
        for j in range(7): a = j * .9; put('sprig_b', x + .24 * s * math.cos(a), y + .02, z + .24 * s * math.sin(a), .62 * s, roll=math.pi, nrm=(math.cos(a), -.3, math.sin(a)), host=own)
def lawn():
    area = unary_union([Point(3, 7).buffer(17.5), Point(FIREPIT).buffer(5.5), sbox(-14, -8.5, -5, 8)]).difference(unary_union([sbox(*COURT), loop_line.buffer(.20), spur_line.buffer(.20), *[Point(x, z).buffer(.2) for x, z, _ in URNS], sbox(-CX - .1, -CZ - .2, CX + .1, .1), DECK.buffer(-.1), path_line.buffer(PATH_W - .02), sbox(-1.75, 0, 1.75, 2), BEDS.buffer(-.15)])); x0, z0, x1, z1 = area.bounds; s = .165; X_, Z_ = np.meshgrid(np.arange(x0, x1, s), np.arange(z0, z1, s)); X_ = (X_ + rng.uniform(-s * .55, s * .55, X_.shape)).ravel(); Z_ = (Z_ + rng.uniform(-s * .55, s * .55, Z_.shape)).ravel()
    ok = contains_xy(area, X_, Z_) & (forest_mask(X_, Z_) < rng.random(len(X_)) * .8 + .1); X_, Z_ = X_[ok], Z_[ok]; H = height(X_, Z_); print('lawn tufts', len(X_))
    for x, y, z in zip(X_, H, Z_): put('lawn_a' if rng.random() < .6 else 'lawn_b', x, y, z, rng.uniform(.75, 1.25))
def arbors():
    from assemble import side_of_path
    a, b = np.array(side_of_path(ARBOR_Z, 0)), np.array(side_of_path(ARBOR_Z + 1.5, 0)); d = b - a
    return [(tuple(a), math.atan2(d[0], d[1]), 1.), ((GATE_X, COURT[3]), 0., .86)]
def climbers(k):
    k.node = 'Stems'
    def climb(pts, width, n, roses, base=(0, 0, 0), nrm=Z):
        P = catmull(pts, 8); nrm = v3(*nrm); side = norm(np.cross(Y, nrm)); L = len(P); own = plant('climber', *P[0], max(.5, float(np.linalg.norm(P - P[0], axis=1).max())), width * .7)
        for q in range(3): j = P + side * (np.sin(np.linspace(0, 5 + q, L) + q)[:, None] * width * .35); k.tube('bark', j + nrm * .05, np.linspace(.018, .005, L), 5, (.6, .5, .4))
        for i in range(n):
            p = P[rng.integers(L)] + side * rng.normal(0, width * .5) + Y * rng.normal(0, .08); put('sprig_a' if rng.random() < .6 else 'sprig_b', *(p + nrm * rng.uniform(.05, .13)), rng.uniform(.7, 1.15), roll=rng.uniform(-2.6, 2.6), nrm=nrm + rng.normal(0, .22, 3), host=own)
        for i in range(roses): p = P[rng.integers(L)] + side * rng.normal(0, width * .55) + Y * rng.normal(0, .1); put(['rose_a', 'rose_b', 'rose_b'][rng.integers(3)], *(p + nrm * rng.uniform(.2, .30)), rng.uniform(.85, 1.35), nrm=nrm + Y * .45 + rng.normal(0, .35, 3), host=own)
    climb([(-3.9, 0, 0), (-3.85, 1.2, 0), (-3.95, 2.3, 0), (-3.7, 3.1, 0)], .42, 90, 34)
    climb([(1.55, 0, 0), (1.45, 1.2, 0), (1.6, 2.5, 0), (1.75, 3.5, .1), (2.3, 3.95, .16)], .36, 105, 44); climb([(1.6, 3.3, 0), (1.35, 3.95, .2), (.8, 4.15, .2)], .16, 26, 9)
    climb([(3.75, 0, 0), (3.85, 1.0, 0), (3.75, 2.1, 0), (3.95, 3.0, 0)], .36, 85, 34); climb([(-1.35, 0, 0), (-1.45, .9, 0), (-1.4, 1.9, 0)], .18, 26, 10)
    climb([(-1.7, 4.2, .16), (-2.1, 4.35, .14)], .14, 16, 5); climb([(1.6, 4.25, .16), (2.05, 4.3, .14)], .14, 16, 5)
    # Rose arbors: over the path, and at the kitchen garden gate
    for (ox, oz), yaw, s in arbors():
        c, d = math.cos(yaw), math.sin(yaw); w = lambda x, y, z: (ox + s * (x * c + z * d), G(ox, oz) + s * y, oz + s * (-x * d + z * c))
        for q in (-1, 1): n = (q * c, 0, -q * d); climb([w(q * 1.3, 0, .1), w(q * 1.3, 1.2, -.12), w(q * 1.32, 2.2, .1)], .42, 60, 22, nrm=n); climb([w(q * 1.32, 2.2, .1), w(q * 1.0, 2.66, 0), w(q * .45, 2.84, .05), w(0, 2.88, 0)], .55, 95, 26, nrm=(0, 1, .01))
    def slot(row, x): return min(row, key=lambda i: abs(ROOTS[i][0] - x))   # each stretch of a box moves by itself
    for cx in (-WIN_X, WIN_X):   # window boxes
        row = [plant('trailer', cx + q, 1.27, .2, .42, .25) for q in (-.72, -.24, .24, .72)]
        for i in range(52): dx = rng.uniform(-.9, .9); put('sprig_a' if i % 3 else 'sprig_b', cx + dx, 1.27 + rng.uniform(-.02, .06), rng.uniform(.14, .38), rng.uniform(.6, .95), roll=rng.uniform(-1.1, 1.1), nrm=(rng.normal(0, .3), rng.uniform(-.2, .7), 1), host=slot(row, cx + dx))
        for i in range(46): u = rng.uniform(-.95, .95); put(['rose_a', 'rose_b', 'rose_b', 'rose_c'][rng.integers(4)], cx + u, 1.36 + rng.uniform(-.12, .2), .30 + rng.uniform(-.1, .2), rng.uniform(.85, 1.35), nrm=(rng.normal(0, .3), .6, 1), host=slot(row, cx + u))
    # Terrace planters spilling over the railing
    for cx, cz, w, n in ((5.55, AZ1 + .42, .75, 40), (10.75, AZ1 + .42, .6, 30)):
        row = [plant('trailer', cx + q * w, TERR + 1.05, cz, 1.1, .3) for q in (-.75, -.25, .25, .75)]
        for i in range(int(n * 1.7)): v = rng.random(); dx = rng.uniform(-w, w); put('sprig_a', cx + dx, TERR + 1.08 - v * 1.0 + rng.uniform(-.05, .15), cz + rng.uniform(-.05, .15), rng.uniform(.7, 1.1), roll=rng.uniform(-2.8, 2.8), nrm=(rng.normal(0, .4), rng.uniform(-.3, .6), 1), host=slot(row, cx + dx))
        for i in range(n): v = rng.random() ** 1.3; dx = rng.uniform(-w, w); put(['rose_a', 'rose_b'][i % 2], cx + dx, TERR + 1.18 - v * .95, cz + rng.uniform(.10, .26), rng.uniform(.9, 1.35), nrm=(rng.normal(0, .4), .5, 1), host=slot(row, cx + dx))
if __name__ == '__main__':
    k = Kit(3); climbers(k); k.write('../../models/climbers.glb'); forest(); undergrowth(); pathside(); garden(); structures(); lawn()
    for v in PL.values(): rng.shuffle(v)
    json.dump(dict(plants={s: np.round(v, 4).tolist() for s, v in PL.items()}, trunks=np.round(SOLID, 3).tolist(), roots=np.round(ROOTS, 4).ravel().tolist()), open('build_plants.json', 'w')); print({s: len(v) for s, v in PL.items()})
