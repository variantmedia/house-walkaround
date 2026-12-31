"""Synthesises every sound as seamless loops or one-shots. No external recordings."""
import numpy as np, os
from scipy import signal
from scipy.io import wavfile
SR = 32000; rng = np.random.default_rng(12); OUT = '../../audio/'
def noise(n): return rng.normal(size=n)
def band(x, lo, hi, o=2):
    ny = SR / 2; s = signal.butter(o, [max(lo, 15) / ny, min(hi, ny * .98) / ny], 'band', output='sos'); n = len(x); return signal.sosfilt(s, np.r_[x, x, x])[n:2 * n]   # circular, so loops stay seamless
def lfo(n, k, lo=0., hi=1.):
    t = np.arange(n) / n * 2 * np.pi; y = sum(rng.uniform(.4, 1) * np.sin(q * t + rng.uniform(0, 6.28)) for q in range(1, k + 1)); y = (y - y.min()) / np.ptp(y); return lo + (hi - lo) * y
def save(name, x, peak=.7, fade=0): 
    x = np.asarray(x, float)
    if fade: x[-fade:] *= np.linspace(1, 0, fade)
    x = x / np.abs(x).max() * peak; wavfile.write(OUT + name + '.wav', SR, (x * 32767).astype(np.int16))
def ping(n, at, f, dur, amp, bend=0.):
    y = np.zeros(n); m = int(dur * SR); t = np.arange(m) / SR; s = np.sin(2 * np.pi * (f * t + bend * t * t / 2)) * np.exp(-t / dur * 5) * np.minimum(1, t * 900) * amp; i = (at + np.arange(m)) % n; np.add.at(y, i, s); return y
def bubbles(n, rate, f0, f1, amp=1.):
    y = np.zeros(n)
    for _ in range(int(rate * n / SR)): f = np.exp(rng.uniform(np.log(f0), np.log(f1))); d = rng.uniform(.015, .06); m = int(d * SR); t = np.arange(m) / SR; i = (rng.integers(n) + np.arange(m)) % n; np.add.at(y, i, np.sin(2 * np.pi * (f * t + f * rng.uniform(1, 5) * t * t)) * np.exp(-t / d * 5) * np.minimum(1, t * 2000) * rng.random() ** 2 * amp)
    return y
def main():
    os.makedirs(OUT, exist_ok=True); L = 14 * SR
    save('wind', band(noise(L), 90, 420) * lfo(L, 5, .25, 1) + .55 * band(noise(L), 500, 2600) * lfo(L, 7, .05, 1) ** 2, .5)
    y = np.zeros(L)
    for f, rate, pulses, a in ((4150, 1.9, 3, .5), (4420, 1.6, 4, .32), (3880, 2.3, 3, .25), (4900, 2.9, 2, .14)):
        k = int(L / SR * rate); g = .3 + .7 * lfo(k, 4)
        for i in range(k):
            for p in range(pulses): y += 0 if g[i] < .42 else ping(L, int(i / k * L + rng.normal(0, 60)) + int(p * .034 * SR), f * rng.uniform(.997, 1.003), .028, a * g[i])
    t = np.arange(L) / SR; y += .05 * band(noise(L), 5200, 7400) * (.5 + .5 * np.sin(2 * np.pi * np.round(17 * 14) / 14 * t)); save('crickets', y, .4)
    save('waterfall', band(noise(L), 250, 1600) * lfo(L, 9, .7, 1) + .8 * band(noise(L), 1600, 7000) * lfo(L, 11, .6, 1) + .7 * bubbles(L, 90, 350, 1800), .6)
    save('pool_lap', .3 * band(noise(L), 160, 700) * lfo(L, 12) ** 3 + bubbles(L, 9, 280, 1100, .8) * lfo(L, 9) ** 2, .45)
    save('tub', .5 * band(noise(L), 90, 520) * lfo(L, 9, .7, 1) + 1.3 * bubbles(L, 170, 180, 900), .6)
    save('slide_flow', band(noise(L), 700, 5200) * lfo(L, 13, .6, 1) + .4 * bubbles(L, 60, 500, 2200), .5)
    save('slide_ride', band(noise(4 * SR), 260, 5200) * lfo(4 * SR, 9, .6, 1) + .6 * band(noise(4 * SR), 60, 240), .6)
    save('underwater', band(noise(L), 40, 210) * lfo(L, 5, .5, 1) + .5 * bubbles(L, 5, 160, 520), .55)
    # Fire: deep rush of the flue, flutter of flames. Pops and crackles are separate, so they match what is seen.
    f = np.zeros(L)
    for _ in range(170): i = rng.integers(L); m = rng.integers(40, 420); f[(i + np.arange(m)) % L] += noise(m); rng.random()
    noise(L); lfo(L, 11, .4, 1); state = rng.bit_generator.state     # keeps the sounds after this one unchanged
    flut = lfo(L, 90, .2, 1.9)
    save('fire', (1.0 * band(noise(L), 38, 150) * 3.0 + .75 * band(noise(L), 150, 520) * flut + .16 * band(noise(L), 700, 3200) * lfo(L, 14, .3, 1)) * lfo(L, 9, .65, 1), .7)
    for i in range(4):          # wood bursting: a sharp crack, the knock of the log, splinters
        n = int(.55 * SR); t = np.arange(n) / SR; f0 = rng.uniform(150, 330); y = band(noise(n), 900, 9000) * np.exp(-t / .0035) * 2.2 + np.sin(2 * np.pi * f0 * t) * np.exp(-t / .022) * .9 + np.sin(2 * np.pi * f0 * 2.7 * t) * np.exp(-t / .010) * .5 + band(noise(n), 300, 1500) * np.exp(-t / .03) * .5
        for _ in range(rng.integers(3, 9)): at = rng.uniform(.02, .3); y += band(noise(n), 2500, 11000) * np.exp(-np.maximum(t - at, 0) / .0025) * (t >= at) * rng.uniform(.1, .6)
        save(f'pop_{i}', y, .9, 1500)
    for i in range(6):          # crackles: one to four dry ticks
        n = int(.20 * SR); t = np.arange(n) / SR; y = np.zeros(n)
        for q in range(rng.integers(1, 5)): at = 0 if q == 0 else rng.uniform(.01, .13); y += band(noise(n), rng.uniform(900, 2600), 11000) * np.exp(-np.maximum(t - at, 0) / rng.uniform(.0012, .004)) * (t >= at) * rng.uniform(.3, 1)
        save(f'crackle_{i}', y, .6, 600)
    n = int(1.7 * SR); t = np.arange(n) / SR; save('hiss', band(noise(n), 2200, 9500) * np.minimum(1, t * 18) * np.exp(-t / .55) * (.7 + .3 * np.interp(t, np.linspace(0, 1.7, 40), rng.random(40))), .35, 4000); rng.bit_generator.state = state
    for i in range(4):
        n = int(.26 * SR); t = np.arange(n) / SR; z = lambda lo, hi, d, at=0.: band(np.r_[noise(n), np.zeros(n)], lo, hi)[:n] * np.exp(-np.maximum(t - at, 0) / d) * (t >= at) * np.minimum(1, (t - at).clip(0) * 700)
        save(f'step_stone_{i}', z(700, 3800, .014) + .5 * z(180, 700, .03) + .45 * z(1400, 5200, .022, .055 + .01 * i), .5, 400); q = rng.uniform(88, 118); save(f'step_wood_{i}', np.sin(2 * np.pi * q * t) * np.exp(-t / .045) * .8 + .5 * np.sin(2 * np.pi * q * 2.63 * t) * np.exp(-t / .022) + .3 * z(500, 2200, .014) + .15 * z(900, 3200, .02, .06), .55, 400)
        gr = sum(z(1200, 6500, rng.uniform(.008, .025), rng.uniform(0, .13)) * rng.uniform(.3, 1) for _ in range(9)); save(f'step_grass_{i}', gr + .3 * z(120, 420, .04), .32, 400); save(f'step_water_{i}', .5 * z(300, 3000, .06) + np.r_[bubbles(n, 90, 350, 1400)] * np.exp(-t / .12), .45, 600)
    n = int(1.6 * SR); t = np.arange(n) / SR; nb = lambda lo, hi: band(noise(n), lo, hi); save('splash', nb(110, 900) * np.exp(-t / .13) * 1.3 + nb(900, 7500) * np.exp(-t / .30) * np.minimum(1, t * 40) + .8 * bubbles(n, 240, 280, 1500) * np.exp(-np.maximum(t - .1, 0) / .45), .85, 4000)
    n = int(.7 * SR); t = np.arange(n) / SR; save('stroke', band(noise(n), 260, 2600) * np.sin(np.pi * t / .7) ** 3 + .7 * bubbles(n, 40, 320, 1100) * np.sin(np.pi * t / .7), .4, 1000)
    n = int(1.0 * SR); t = np.arange(n) / SR; ph = np.cumsum(170 + 70 * np.sin(2 * np.pi * 1.1 * t) + 14 * band(noise(n), 15, 60)) / SR; cr = signal.sawtooth(2 * np.pi * ph) * (np.sin(np.pi * t) ** 2); th = np.exp(-np.maximum(t - .88, 0) / .03) * (t > .88); save('door', .30 * band(cr, 500, 2400) + .9 * np.sin(2 * np.pi * 92 * t) * th + .5 * band(noise(n), 200, 1200) * th, .4, 900)
    n = int(.08 * SR); t = np.arange(n) / SR; save('click', band(noise(n), 1200, 6000) * (np.exp(-t / .002) + .6 * np.exp(-np.maximum(t - .022, 0) / .002) * (t > .022)), .4, 100)
    for i, (f, segs) in enumerate(((400, ((0, .42), (.62, .16), (.82, .16), (1.08, .5))), (355, ((0, .5), (.75, .7))))):   # owls
        n = int(2.1 * SR); y = np.zeros(n)
        for a, d in segs: m = int(d * SR); u = np.arange(m) / SR; s = np.sin(2 * np.pi * (f * u - 26 * u * u)) + .18 * np.sin(4 * np.pi * f * u); y[int(a * SR):int(a * SR) + m] += s * np.sin(np.pi * u / d) ** 1.2
        d = signal.fftconvolve(y, np.exp(-np.arange(SR) / SR * 5) * noise(SR) * .004)[:n]; save(f'owl_{i}', y + d, .4, 3000)
    for i in range(2):   # a sleepy thrush-like phrase
        n = int(1.9 * SR); y = np.zeros(n); a = 0.
        for _ in range(6): d = rng.uniform(.07, .2); f0, f1 = rng.uniform(2100, 3600, 2); m = int(d * SR); u = np.arange(m) / m; ph = np.cumsum(f0 + (f1 - f0) * u + 90 * np.sin(u * 40)) / SR; j = int(a * SR); y[j:j + m] += np.sin(2 * np.pi * ph)[:max(0, n - j)] * np.sin(np.pi * u)[:max(0, n - j)] ** 2 * rng.uniform(.4, 1); a += d + rng.uniform(.03, .12)
        save(f'bird_{i}', y + signal.fftconvolve(y, np.exp(-np.arange(SR) / SR * 6) * noise(SR) * .005)[:n], .25, 3000)
    # Two jets driving into the slide's start tub: a steady rush, the boil under it, and a low hum from the pipe
    t = np.arange(L) / SR; hum = sum(a * np.sin(2 * np.pi * f * t + a) for f, a in ((98, .5), (196, .22), (147, .12)))
    save('slide_inlet', .75 * band(noise(L), 900, 6200) * lfo(L, 17, .75, 1) + .8 * band(noise(L), 180, 900) * lfo(L, 13, .7, 1) + 1.1 * bubbles(L, 210, 260, 1500) + .10 * hum, .55)

def grains(n, rate, lo, hi, dur, swell=None):
    """Thousands of tiny dry contacts, as leaves make against each other. Wraps, so loops stay seamless."""
    y = np.zeros(n); sources = [band(noise(SR), lo * f, hi * f) for f in (.7, .85, 1., 1.2, 1.4)]
    for i in rng.integers(0, n, int(rate * n / SR)):
        if swell is not None and rng.random() > swell[i]: continue
        d = dur * rng.uniform(.4, 1.8); m = int(d * 5 * SR); s = sources[rng.integers(5)]; j = rng.integers(SR - m); np.add.at(y, (i + np.arange(m)) % n, s[j:j + m] * np.exp(-np.arange(m) / SR / d) * rng.uniform(.15, 1) ** 2)
    return y
def plants():
    """Rustles: grass, leaves, big soft leaves, tree tops and one brush of the hand."""
    n = 5 * SR; save('rustle_grass', grains(n, 340, 2600, 9000, .010, lfo(n, 23, .25, 1)) + .10 * band(noise(n), 3000, 9500) * lfo(n, 19, .2, 1), .5)
    save('rustle_leaves', grains(n, 260, 1100, 6500, .014, lfo(n, 27, .15, 1)) + .05 * band(noise(n), 900, 5200) * lfo(n, 17, .2, 1), .5)
    save('rustle_soft', grains(n, 90, 420, 3000, .030, lfo(n, 21, .1, 1)) + .07 * band(noise(n), 300, 2000) * lfo(n, 13, .2, 1), .5)
    n = 13 * SR; save('canopy', band(noise(n), 450, 5200, 1) * lfo(n, 21, .45, 1) + .9 * grains(n, 420, 1500, 6500, .012, lfo(n, 31, .2, 1)) + .5 * band(noise(n), 160, 700) * lfo(n, 9, .3, 1), .5)
    n = int(.75 * SR); t = np.arange(n) / SR; env = np.minimum(1, t * 14) * np.exp(-np.maximum(t - .12, 0) / .16); save('brush', grains(n, 620, 900, 6500, .012, env) + .10 * band(noise(n), 900, 6000) * env, .6, 4000)

def things():
    """A cup put down on slate, a book on a book, and a page turned over."""
    n = int(.28 * SR); t = np.arange(n) / SR; hit = lambda f, d, a, at=0.: np.sin(2 * np.pi * f * np.maximum(t - at, 0)) * np.exp(-np.maximum(t - at, 0) / d) * (t >= at) * a
    save('set_cup', .9 * band(noise(n), 1400, 7000) * np.exp(-t / .0035) + hit(1730, .030, .35) + hit(2890, .020, .22) + hit(4410, .011, .12) + hit(240, .022, .55) + .35 * (hit(1690, .022, .30, .034) + band(noise(n), 1600, 6000) * np.exp(-np.maximum(t - .034, 0) / .003) * (t >= .034)), .32, 800)
    save('set_book', band(noise(n), 120, 900) * np.exp(-t / .020) + hit(118, .045, .9) + .25 * band(noise(n), 900, 5000) * np.exp(-t / .012), .34, 800)
    n = int(1.1 * SR); t = np.arange(n) / SR; sw = np.exp(-((t - .30) / .17) ** 2) + .55 * np.exp(-((t - .74) / .10) ** 2); save('page', band(noise(n), 1500, 9000) * sw * (.6 + .4 * lfo(n, 40)) + .5 * grains(n, 500, 1800, 8000, .004, sw / sw.max()) + .20 * band(noise(n), 250, 1200) * sw, .28, 3000)

def rungs():
    """A shoe on an iron rung: the knock of the sole, and the bar and its long sides ringing a little after it."""
    global rng
    rng = np.random.default_rng(77); n = int(.42 * SR); t = np.arange(n) / SR
    for i in range(4):
        f = rng.uniform(560, 660); y = .9 * band(noise(n), 180, 1300) * np.exp(-t / .014) + .35 * band(noise(n), 1500, 6000) * np.exp(-t / .004) + .8 * np.sin(2 * np.pi * rng.uniform(120, 145) * t) * np.exp(-t / .035)
        for q, d, a in ((1., .10, .34), (2.76, .075, .20), (5.40, .045, .10), (1.62, .060, .14)): y += a * np.sin(2 * np.pi * f * q * t + rng.uniform(0, 6.28)) * np.exp(-t / d)
        save(f'step_iron_{i}', y * np.minimum(1, t * 3000), .42, 2500)

if __name__ == '__main__': os.chdir(os.path.dirname(os.path.abspath(__file__))); (things() if 'things' in __import__('sys').argv else rungs() if 'rungs' in __import__('sys').argv else (main(), plants(), things(), rungs()))
