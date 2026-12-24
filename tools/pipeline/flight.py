"""The drone fly-through: a few dozen waypoints become one smooth camera flight.
Writes tests/flythrough.json, played by tests/flythrough.gd. Metres, seconds, degrees."""
import json, sys, numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from layout import SLIDE, height
RATE = 60                       # poses per second
g = lambda x, z: float(height(x, z))
# position, where to look, speed in m/s, field of view (vertical), note
K = [((4.4, 19.0, 39), (3.6, 2.0, 6), 2.6, 54, 'woods'), ((4.5, 13.0, 34), (3.2, 2.0, 7), 4.4, 56, ''), ((4.35, 6.0, 26.5), (2.6, 2.3, 8), 4.4, 60, ''), ((3.38, g(3.38, 19.6) + 1.55, 19.6), (1.8, 2.2, 4), 3.8, 62, 'arbor'),
     ((2.75, 2.1, 12.5), (.9, 2.3, 0), 3.4, 62, 'path'), ((1.05, 1.75, 6.9), (1.0, 1.35, 1.5), 2.2, 62, 'sign'), ((.15, 1.95, 3.2), (0, 1.95, -3), 1.9, 64, 'door'), ((0, 2.05, .6), (.1, 1.95, -5), 1.8, 68, ''),
     ((.05, 2.08, -1.2), (1.4, 1.7, -4.6), 1.6, 70, 'hall'), ((.62, 2.05, -2.6), (2.9, 1.4, -4.3), 1.3, 70, 'living'), ((1.30, 1.78, -3.75), (3.1, 1.05, -4.35), .85, 66, 'fireplace'), ((1.28, 1.85, -4.75), (2.3, 1.35, -6.2), .95, 68, ''),
     ((.75, 1.98, -5.45), (-.9, 1.5, -6.9), 1.25, 72, 'kitchen'), ((-.7, 2.02, -5.50), (-2.9, 1.5, -5.0), 1.5, 72, ''), ((-1.75, 2.02, -5.45), (-2.7, 1.5, -1.8), 1.3, 72, 'dining'), ((-2.75, 2.0, -5.98), (-3.0, 2.2, -2.0), 1.1, 72, ''),
     ((-3.44, 2.2, -5.62), (-3.15, 3.7, -2.4), 1.3, 74, 'stairs'), ((-3.46, 3.55, -4.2), (-2.6, 4.9, -1.2), 1.5, 74, ''), ((-3.35, 4.75, -2.75), (-1.2, 4.7, -2.6), 1.4, 72, ''), ((-2.35, 4.95, -2.95), (.4, 4.3, -5.0), 1.2, 72, 'attic'),
     ((-1.0, 5.0, -3.1), (2.4, 4.5, -4.2), 1.2, 70, ''), ((-.12, 5.05, -2.1), (1.6, 4.9, 1.2), 1.2, 68, ''), ((0, 4.96, -.55), (.0, 4.9, 6), 1.6, 64, 'window'), ((0, 4.96, .5), (-.6, 4.6, 8), 2.4, 62, ''),
     ((-1.1, 5.3, 4.2), (-5.4, 1.8, 9.0), 4.0, 62, 'out'), ((-4.6, 5.0, 6.4), (-7.6, .9, 4.6), 4.4, 62, 'swing'), ((-8.1, 4.5, 4.7), (-8.2, .4, -1.4), 4.2, 64, ''), ((-9.2, 4.1, -.6), (-6.5, .6, -5.5), 4.0, 64, 'garden'), ((-8.2, 4.4, -6.2), (-1.5, 1.6, -9.4), 4.2, 64, ''),
     ((-4.2, 5.4, -10.2), (4.5, 4.2, -9.5), 4.6, 62, 'behind'), ((1.8, 8.6, -12.2), (8.0, 6.8, -6), 4.8, 62, ''), ((7.4, 10.2, -11.2), (8.6, 6.7, -4.6), 4.2, 62, 'terrace'), ((12.2, 10.0, -7.6), (8.3, 6.6, -4.4), 3.8, 62, ''), ((14.0, 8.4, -2.2), (7.6, 5.4, -4.2), 3.6, 62, ''),
     ((11.4, 5.7, 1.5), (7.8, 4.4, -5), 3.2, 64, 'front of annex'), ((8.4, 4.8, -.4), (7.4, 4.1, -6.5), 2.3, 68, ''), ((7.15, 4.68, -2.7), (7.3, 4.0, -8.8), 1.7, 70, 'game room'), ((6.72, 4.66, -4.6), (8.6, 3.95, -8.0), 1.4, 70, ''), ((7.6, 4.70, -5.95), (10.2, 4.1, -5.6), 1.4, 70, 'lounge'), ((9.3, 4.62, -5.4), (12.5, 3.6, -4.6), 1.7, 70, ''),
     ((10.9, 4.35, -4.62), (14.6, 2.9, -4.9), 2.2, 72, 'slide')]
s = SLIDE; n = len(s)
for f, up, v in ((.13, 1.05, 2.8), (.26, 1.05, 3.1), (.37, 1.1, 2.9), (.47, 1.1, 2.6), (.58, 1.1, 2.6), (.70, 1.1, 2.9), (.82, 1.05, 3.0), (.93, .95, 3.0)):
    a, b = s[int(f * (n - 1))], s[min(int((f + .17) * (n - 1)), n - 1)]; K.append(((a[0], a[1] + up, a[2]), (b[0], b[1] + .25, b[2] + (1.5 if f > .9 else 0)), v, 74, ''))
K += [((11.6, .78, 1.9), (8.0, .3, 3.0), 2.6, 70, 'pool'), ((9.9, .60, 3.35), (6.9, .15, 2.0), 1.9, 66, ''), ((8.3, .95, 3.65), (5.8, .45, 1.9), 1.5, 64, 'waterfall'), ((7.35, 1.75, 2.7), (5.2, .7, 1.3), 1.5, 66, 'tub'), ((7.35, 1.85, .8), (7.0, 1.4, -4), 1.7, 68, ''),
      ((7.0, 1.72, -1.6), (8.1, 1.2, -7.5), 1.8, 70, 'library'), ((6.75, 1.62, -4.2), (8.4, 1.1, -8.0), 1.4, 72, ''), ((7.55, 1.58, -6.15), (10.0, 1.1, -7.0), 1.2, 72, ''), ((9.05, 1.58, -5.95), (11.0, 1.2, -4.4), 1.3, 72, ''), ((9.75, 1.62, -4.0), (11.5, 1.2, 1.5), 1.7, 70, ''), ((9.9, 1.8, -1.6), (15, 1.0, 4), 2.4, 66, 'out to the pool'),
      ((11.4, 2.3, 2.2), (21, 1.0, 3.2), 3.4, 62, ''), ((15.2, 2.4, 5.0), (22.3, .9, 2.5), 3.6, 60, ''), ((19.2, 2.0, 5.9), (22.3, .9, 2.5), 2.5, 58, 'fire pit'), ((22.4, 1.75, 5.9), (22.1, .95, 2.3), 1.8, 58, ''), ((25.1, 1.9, 4.6), (20.5, 1.2, 1.9), 1.7, 60, ''), ((26.5, 2.9, 3.0), (17, 1.6, 1.6), 2.0, 60, 'house from the fire'),
      ((28.3, 6.0, 5.5), (13, 1.8, 1.2), 3.2, 58, ''), ((26.5, 11.5, 13.0), (9.0, 1.8, .8), 4.2, 56, 'away'), ((24.6, 14.6, 16.6), (8.0, 1.6, .9), 3.0, 55, ''), ((22.6, 16.6, 18.6), (7.4, 1.5, .9), 1.3, 54, ''), ((21.7, 17.2, 19.2), (7.2, 1.5, .9), .4, 54, 'end')]

P = np.array([k[0] for k in K], float); L = np.array([k[1] for k in K], float); V = np.array([k[2] for k in K]); names = [k[4] for k in K]
for a, b, q in (('hall', 'window', .68), ('swing', 'garden', .8), ('game room', 'slide', .78), ('slide', 'pool', .80), ('library', 'out to the pool', .85)): V[names.index(a):names.index(b)] *= q      # gentler where the turns are tight
u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1) ** .6)]; fine = np.linspace(0, u[-1], 40000); X = CubicSpline(u, P)(fine)
arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; at = np.interp(u, fine, arc)
speed = PchipInterpolator(at, V)(arc); t = np.r_[0, np.cumsum(np.diff(arc) / ((speed[1:] + speed[:-1]) / 2))]
T = np.arange(0, t[-1], 1 / RATE); S = np.interp(T, t, arc); knots = np.interp(at, arc, t)
col = lambda M, a: np.stack([np.interp(S, arc, M[:, i]) for i in range(M.shape[1])], 1) if a is None else PchipInterpolator(a, M)(S)
soft = lambda M, sec: gaussian_filter1d(M, sec * RATE, axis=0, mode='nearest')
pos = soft(col(X, None), .16); look = col(L, at); d = look - pos
yaw = np.unwrap(np.arctan2(-d[:, 0], -d[:, 2])); pitch = np.arctan2(d[:, 1], np.hypot(d[:, 0], d[:, 2]))
yaw, pitch = soft(yaw, .42), soft(pitch, .42); fov = soft(col(np.array([k[3] for k in K], float)[:, None], at)[:, 0], .6)
vel = np.gradient(pos, 1 / RATE, axis=0); rate = np.gradient(yaw, 1 / RATE)
roll = soft(np.clip(np.arctan(np.linalg.norm(vel, axis=1) * rate / 9.81) * .85, -.24, .24), .45)      # leans into its turns
out = np.c_[pos, np.degrees(yaw), np.degrees(pitch), np.degrees(roll), fov]
json.dump(dict(rate=RATE, notes={k[4]: round(float(a), 2) for k, a in zip(K, knots) if k[4]}, poses=out.round(4).tolist()), open('../../tests/flythrough.json', 'w'), separators=(',', ':'))
print(f'{T[-1]:.1f} s, {arc[-1]:.0f} m, turns at most {np.degrees(abs(rate)).max():.0f} deg/s')
for i in np.argsort(-abs(rate))[::1][:1]: print('fastest turn at', round(T[i], 1))
for k, a in zip(K, knots): print(f'{a:6.1f} {k[4]}', end=' |')
print(); j = np.degrees(abs(rate)); print('turn rate by second', [int(j[i * RATE:(i + 1) * RATE].max()) for i in range(int(T[-1]))])
