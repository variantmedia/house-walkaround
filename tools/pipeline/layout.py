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
ATTIC_HOLE = (-3.9, -5.25, -3.0, -2.45)   # x0, z0, x1, z1
CHIM = (3.1, -4.8, 4.05, -3.8)
SIDE_DOOR_Z = -5.9            # cottage to library

# Annex
AX0, AX1, AZ0, AZ1 = 4.25, 11.0, -10.0, -2.5
GAME, TERR = 3.0, 6.0
PART_Z = -8.8                 # partition hiding the stairs
AST = dict(x0=5.35, z0=-9.85, z1=-8.95, n=16, run=0.25, rise=3.0)
AHOLE = (6.0, -9.85, 9.35, -8.95)

# Pool and tub
WATER_Y = -0.12
POOL = Polygon(catmull([(7.2, .9), (9, .1), (12, -.2), (15, .1), (17, 1.4), (17.4, 3.2), (16, 4.6), (13.5, 4.9), (11, 5.2), (9.3, 6.4), (7.5, 7.6), (5.5, 7.7), (4.2, 6.6), (4.1, 5.2), (5.2, 4.1), (6.3, 3.1), (6.55, 1.9)], 8, True))
TUB, TUB_R, TUB_H = (5.0, 1.9), 1.45, 0.62      # centre, outer radius, rim height
# Boxes of steam or mist: size, how wide the source is, how thick, how fast it climbs
STEAM = dict(
    steam_tub=dict(half_size=(1.9, 1.25, 1.7), radius=1.05, density=1.5, rise=.20, scale=.40, fade_height=2.1, glow=.55),
    steam_fall=dict(half_size=(1.1, .45, 1.1), radius=.42, stretch=1.5, density=1.8, lamp_color=(.55, .66, .72), rise=.26, scale=.75, fade_height=.75, glow=.45),
    steam_slide=dict(half_size=(1.1, .45, 1.1), radius=.55, density=1.6, lamp_color=(.55, .66, .72), rise=.26, scale=.75, fade_height=.75, glow=.40))
SPILL_W = .44                 # half width of the spillway
def pool_depth(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float)
    steps = np.clip(np.floor((7.75 - z) / .5), 0, 5) * .24 + .12
    # A sun shelf, then broad steps in the near lobe; a slope to the deep end.
    main = 1.45 + 1.15 * np.clip((x - 7.5) / 5, 0, 1) ** 1.3
    return np.where((x < 9.6) & (z > 5.0), np.minimum(steps, main), main)

# Slide: (x, y, z) centre of the flume bottom
SLIDE = np.array([(11.05, 3.12, -4.6), (12.6, 3.0, -4.75), (14.6, 2.65, -4.3), (15.95, 2.15, -2.75), (15.4, 1.68, -1.2), (13.7, 1.25, -.95), (12.35, .85, -.75), (11.95, .42, .25), (12.0, .16, 1.25)])
SLIDE_R = 0.52

# Path centre line from the woods to the door
PATH = catmull([(0, 1.7), (-.15, 3.2), (.4, 5.2), (1.7, 8), (2.7, 11), (2.9, 15), (3.3, 19), (4.6, 24), (5.4, 29), (4.6, 34), (3.6, 40)], 10)
PATH_W = 0.95                 # half width
SPAWN = (4.6, 33.5)
SIGN = (1.72, 2.95, -10)      # name board beside the front steps: x, z, yaw
VIEW = ((2.7, 2.35, 16.0), 45.6)   # reference camera, vertical FOV
path_line = LineString(PATH)

house = unary_union([sbox(-CX, -CZ, CX, 0), sbox(AX0, AZ0, AX1, AZ1)])
deck_outer = unary_union([POOL.buffer(1.5), Point(TUB).buffer(TUB_R + .9), sbox(4.0, -10.0, 13.2, 1.0), sbox(1.9, 3.7, 5, 7.6).buffer(.4)]).buffer(.6).buffer(-.6)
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
    d1 = np.maximum(np.maximum(-5.2 - x, x - 12.5), np.maximum(-10.8 - z, z - 1.5))
    dx, dz = np.maximum(np.maximum(3.5 - x, x - 18.6), 0), np.maximum(np.maximum(-1.2 - z, z - 8.6), 0)
    d2 = np.hypot(dx, dz)
    dp = np.minimum(np.maximum(d1, 0), d2)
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
