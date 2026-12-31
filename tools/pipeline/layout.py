"""Single source of truth for positions, in metres. Y up; the cottage front wall
is the plane z = 0 facing +Z, with the front door at x = 0. y = 0 is the patio."""
import numpy as np
from shapely.geometry import Polygon, LineString, Point, box as sbox
from shapely.ops import unary_union
from kit import catmull

# Cottage
CX, CZ = 4.25, 7.0            # half width, depth
WALL = 0.35
FLOOR, CEIL, ATTIC, EAVE = 0.6, 3.3, 3.5, 3.7
PITCH = 1.11                  # main roof rise per metre
RIDGE = EAVE + 3.5 * PITCH
GPEAK, GPITCH = 7.3, 1.4      # front gable: y = GPEAK - GPITCH * |x|
def main_roof(z): return EAVE + (3.5 - abs(z + 3.5)) * PITCH
def gable_roof(x): return GPEAK - GPITCH * abs(x)
WIN_X, WIN_W, WIN_Y0, WIN_Y1 = 2.5, 1.6, 1.45, 2.85
DOOR_W, DOOR_H = 1.1, 2.1
STAIR = dict(x0=-3.9, x1=-3.0, z0=-5.6, rise=2.9, n=15, run=0.21)   # climbs towards +z
ATTIC_HOLE = (-3.9, -5.25, -2.93, -2.64)   # x0, z0, x1, z1: a hand's width wider than the flight, so its rail passes inside
CHIM = (3.1, -4.8, 4.05, -3.8)
HEARTH = (2.62, FLOOR, -4.3)   # middle of the fireplace opening, at floor level
# Fireplace, in its own space: x into the wall, z across. Two rows for each log: end and radius.
FIRE_LOGS = [((.80, .33, -.65), .125), ((.84, .35, .64), .115), ((.75, .555, -.52), .095), ((.71, .575, .47), .10),
             ((.36, .30, -.60), .10), ((.33, .30, .58), .095), ((.575, .32, -.40), .08), ((.59, .29, .42), .09),
             ((.27, .455, -.27), .07), ((.78, .735, -.02), .062), ((.29, .44, .37), .062), ((.75, .72, .10), .072),
             ((.50, .50, -.44), .055), ((.53, .515, .22), .06)]
# The outdoor fire pit: a leaning stack over two base logs. Space of its own: y = 0 is the terrace.
PIT_RIM = .445
import math
_s = [(math.radians(a), r, h) for a, r, h in ((12, .057, .93), (86, .050, .88), (160, .060, .97), (232, .048, .90), (300, .054, .94))]
PIT_LOGS = [q for a, r, h in _s for q in (((.335 * math.cos(a), .335, .335 * math.sin(a)), r), ((-.055 * math.cos(a + .5), h, -.055 * math.sin(a + .5)), r * .72))]
PIT_LOGS += [((-.30, .345, -.17), .062), ((.27, .355, -.09), .056), ((-.25, .35, .19), .058), ((.30, .345, .16), .064), ((-.13, .455, -.24), .044), ((.06, .46, .25), .042)]
SIDE_DOOR_Z = -5.9            # cottage to library

# Annex
AX0, AX1, AZ0, AZ1 = 4.25, 11.0, -10.0, -2.5
GAME, TERR = 3.0, 6.0
PART_Z = -8.8                 # partition hiding the stairs
AST = dict(x0=5.35, z0=-9.85, z1=-8.95, n=16, run=0.25, rise=3.0)
AHOLE = (6.0, -9.85, 9.35, -8.95)
# The iron ladder up the east side to the roof terrace: where it stands, its rungs, and how high it is tied to the wall and how far off that is there.
# gap: how much of the terrace rail is left out for it, to either side.
LADDER = dict(x=11.52, z=-6.92, rungs=20, step=.30, gap=.42, ties=((1.55, .50), (2.88, .36), (4.50, .58)))

# Pool and tub
WATER_Y = -0.12
POOL = Polygon(catmull([(7.2, .9), (9, .1), (12, -.2), (15, .1), (17, 1.4), (17.4, 3.2), (16, 4.6), (13.5, 4.9), (11, 5.2), (9.3, 6.4), (7.5, 7.6), (5.5, 7.7), (4.2, 6.6), (4.1, 5.2), (5.2, 4.1), (6.3, 3.1), (6.55, 1.9)], 8, True))
TUB, TUB_R, TUB_H = (5.0, 1.9), 1.45, 0.62      # centre, outer radius, rim height
# Boxes of steam or mist: size, how wide the source is, how thick, how fast it climbs
STEAM = dict(
    steam_tub=dict(half_size=(1.9, 1.25, 1.7), radius=1.05, density=1.5, rise=.20, scale=.40, fade_height=2.1, glow=.55),
    steam_fall=dict(half_size=(1.1, .45, 1.1), radius=.42, stretch=1.5, density=1.8, lamp_color=(.55, .66, .72), rise=.26, scale=.75, fade_height=.75, glow=.45),
    steam_slide=dict(half_size=(1.1, .45, 1.1), radius=.55, density=1.6, lamp_color=(.55, .66, .72), rise=.26, scale=.75, fade_height=.75, glow=.40))
STEAM['smoke_chimney'] = dict(half_size=(1.3, 1.7, 1.3), radius=.30, density=.55, lamp_color=(.36, .38, .44), rise=.55, scale=.55, fade_height=3.2, glow=.0)
STEAM['smoke_pit'] = dict(half_size=(1.7, 1.9, 1.7), radius=.36, density=.60, lamp_color=(.62, .40, .26), rise=.75, scale=.50, fade_height=3.6, glow=.0, soft_base=.75)
SPILL_W = .44                 # half width of the spillway
def pool_depth(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float)
    steps = np.clip(np.floor((7.75 - z) / .5), 0, 5) * .24 + .12
    # A sun shelf, then broad steps in the near lobe; a slope to the deep end.
    main = 1.45 + 1.15 * np.clip((x - 7.5) / 5, 0, 1) ** 1.3
    return np.where((x < 9.6) & (z > 5.0), np.minimum(steps, main), main)

# Slide: (x, y, z) centre of the flume bottom
def slide_path(n=161):
    """Waterslide centreline (bottom of the flume). Curvature is a smooth spline along the
    length, like a real moulded flume: two sweeping bends of at least 1.3 m radius, straight
    at both ends, with no corners. The knots were optimised to land on the pool's edge."""
    from scipy.interpolate import CubicSpline
    q = [-0.22701, 0.37728, 0.74938, 0.64527, 0.73789, 0.44361, -0.04697, -0.64617, -0.62693, 13.82971]
    k, L = q[:-1], q[-1]; s = np.linspace(0, L, 1601); K = CubicSpline(np.linspace(0, L, len(k) + 4), np.r_[0, 0, k, 0, 0], bc_type='clamped')(s); ds = s[1]; run = lambda f: np.r_[0, np.cumsum((f[1:] + f[:-1]) / 2)] * ds
    a = np.arctan2(-.05, 1) + run(K); x, z = 11.05 + run(np.cos(a)), -4.6 + run(np.sin(a)); t = s / L
    y = 3.12 * (2 * t ** 3 - 3 * t ** 2 + 1) - .08 * L * (t ** 3 - 2 * t ** 2 + t) + .16 * (3 * t ** 2 - 2 * t ** 3) - .11 * L * (t ** 3 - t ** 2); return np.c_[x, y, z][::1600 // (n - 1)]
SLIDE = slide_path()
SLIDE_LIP = 12      # where the start tub ends and the flume begins; before that the ride floats level in the tub
_x, _s = SLIDE[:SLIDE_LIP + 1, 0], (SLIDE[SLIDE_LIP + 1, 1] - SLIDE[SLIDE_LIP - 1, 1]) / (SLIDE[SLIDE_LIP + 1, 0] - SLIDE[SLIDE_LIP - 1, 0])
SLIDE[:SLIDE_LIP + 1, 1] = SLIDE[SLIDE_LIP, 1] + _s * (_x - _x[-1]) + _s / (_x[0] - _x[-1]) * -.5 * (_x - _x[-1]) ** 2
SLIDE_R = 0.52

# Path centre line from the woods to the door
PATH = catmull([(0, 1.7), (-.15, 3.2), (.4, 5.2), (1.7, 8), (2.7, 11), (2.9, 15), (3.3, 19), (4.6, 24), (5.4, 29), (4.6, 34), (3.6, 40)], 10)
PATH_W = 0.95                 # half width
SPAWN = (4.6, 33.5)
SIGN = (1.72, 2.95, -10)      # name board beside the front steps: x, z, yaw
VIEW = ((2.7, 2.35, 16.0), 45.6)   # reference camera, vertical FOV
path_line = LineString(PATH)

# The grounds: fire terrace over the valley, kitchen garden, and a stepping-stone loop round the house
FIREPIT, FIRE_R = (22.3, 2.5), 3.15
COURT = (-10.6, -4.5, -5.7, 1.5)      # kitchen garden: x0, z0, x1, z1
GATE_X = -8.15                        # its middle aisle
GARDEN_BEDS = [(x, z) for x in (-9.38, -6.92) for z in (-2.9, .05)]; GARDEN_BED = (.76, 1.0, .42)   # centres; half width, half length, height
SWING = (-5.6, 8.3, 62)               # garden swing: x, z, yaw
LOOP = catmull([(-.75, 4.6), (-3.2, 5.2), (-6.0, 4.6), (-7.9, 3.2), (GATE_X, 1.6), (GATE_X, -4.6), (-7.3, -7.0), (-4.6, -8.9), (0, -9.3), (3.2, -10.6), (6.2, -11.5), (10.8, -11.5), (13.7, -10.6), (14.9, -8.6), (14.6, -7.0), (13.5, -6.4)], 14)
SPUR = catmull([(.35, 7.4), (-1.9, 7.9), (-4.3, 7.7)], 10)
SLIDE_WALK = catmull([(14.9, -8.0), (16.6, -6.2), (17.9, -3.9), (18.1, -1.6), (17.7, .6)], 10)   # branch round the slide to the fire terrace
URNS = [(-2.05, 1.62, 1.), (2.02, 1.55, .92), (11.5, -7.65, 1.05), (11.42, -9.6, .8), (19.35, -.45, 1.0), (18.95, 4.75, .85), (7.0, 9.35, .9)]
ARBOR_Z = 19.6                        # rose arbor over the path, behind the reference camera
loop_line, spur_line = LineString(LOOP), unary_union([LineString(SPUR), LineString(SLIDE_WALK)])
WALKS = unary_union([loop_line.buffer(.42), spur_line.buffer(.42)])

house = unary_union([sbox(-CX, -CZ, CX, 0), sbox(AX0, AZ0, AX1, AZ1)])
deck_outer = unary_union([POOL.buffer(1.5), Point(TUB).buffer(TUB_R + .9), sbox(4.0, -10.0, 13.2, 1.0), sbox(1.9, 3.7, 5, 7.6).buffer(.4), Point(FIREPIT).buffer(FIRE_R), sbox(17.5, 1.5, 20.5, 3.9)]).buffer(.6).buffer(-.6)
DECK = deck_outer.difference(sbox(-9, -20, CX, 0))
DECK_HOLES = unary_union([POOL.buffer(.0), Point(TUB).buffer(TUB_R - .1)])

def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def _noise(x, z):
    n = 0
    for f, a, p in ((.05, 1, 0), (.11, .5, 1.7), (.23, .22, 4.1), (.51, .08, 2.2)):
        n = n + a * np.sin(x * f + p + 1.3 * np.sin(z * f * .8 + p)) * np.cos(z * f * 1.1 - p + np.sin(x * f * .7))
    return n
def flat_mask(x, z):
    """1 where the ground must stay level: buildings, deck and beds next to them."""
    d1 = np.maximum(np.maximum(-11.2 - x, x - 14.5), np.maximum(-12.4 - z, z - 1.8))
    dx, dz = np.maximum(np.maximum(3.5 - x, x - 18.6), 0), np.maximum(np.maximum(-1.2 - z, z - 8.6), 0)
    d2 = np.hypot(dx, dz)
    dp = np.minimum(np.minimum(np.maximum(d1, 0), d2), np.maximum(np.hypot(x - FIREPIT[0], z - FIREPIT[1]) - FIRE_R - .5, 0))
    return 1 - smooth(0, 6, dp)
def height(x, z):
    """Terrain height without the pool pit."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    h = np.zeros(np.broadcast(x, z).shape)
    h = h + 2.9 * smooth(9, 36, z)                       # up towards the woods
    h = h + 0.13 * np.maximum(-2.2 - x, 0) * smooth(-14, 3, z) * (1 - .5 * smooth(-10, -40, x))
    h = h - 26 * smooth(19, 75, x) ** 1.1                # valley to the right
    h = h - 24 * smooth(-12, -62, z)                     # and behind
    h = h - 9 * smooth(-24, -62, x)
    h = h - 7 * smooth(44, 72, z)
    rough = .45 * _noise(x, z) + .1 * _noise(x * 3.1 + 5, z * 2.9)
    m = flat_mask(x, z)
    dpath = path_distance(x, z)
    calm = np.maximum(m, 1 - smooth(1.2, 6, dpath))
    h = h * (1 - m) + rough * (1 - calm) * (0.5 + smooth(14, 40, np.hypot(x - 4, z - 8)))
    return h - .04 * m
def path_distance(x, z):
    x, z = np.broadcast_arrays(x, z); P = PATH[::3]; q = np.stack([x.ravel(), z.ravel()], -1); best = np.full(len(q), 1e9)
    for a, b in zip(P[:-1], P[1:]):
        d = b - a; t = np.clip(((q - a) @ d) / (d @ d), 0, 1)
        best = np.minimum(best, np.linalg.norm(q - (a + t[:, None] * d), axis=1))
    return best.reshape(x.shape)

# Rooftop dinner table: centre, length, width and height, and its chairs as (x, z, yaw) from the centre
TABLE = (7.95, -4.90); TABLE_SIZE = (3.40, 1.06, .765)
CHAIRS = [(-1.14, .66, 180), (-.38, .70, 178), (.38, .65, 183), (1.14, .68, 180), (-1.14, -.67, 1), (-.38, -.65, -3), (.38, -.70, 2), (1.14, -.66, 0), (-1.86, 0, 90), (1.86, .01, -91)]
MAST = 3.02      # height of the umbrella's finial above the deck, where the string lights meet

# Rooms and storeys as (low corner, high corner): the cottage, its attic, the library, the game room and the terrace
ROOMS = [((-4.15, .3, -6.95), (4.15, 3.40, -.05)), ((-4.15, 3.42, -6.95), (4.15, 8.2, -.05)), ((AX0 + .05, -.2, -9.95), (AX1 + .1, 2.92, -2.5)), ((AX0 + .05, 2.95, -9.95), (AX1 + .1, 5.92, -2.5)), ((AX0 + .05, 5.95, -10.1), (AX1 + .35, 10., -2.2))]
