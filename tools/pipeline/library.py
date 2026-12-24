"""The books. books.txt lists real titles and authors; this draws a spine for each one
onto a single shared sheet (python3 library.py), models the books, and fills shelves
with them. Every book in the house samples the same three textures and one material."""
import os, sys, json, math, zlib
import numpy as np
from kit import *

HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + '/../../textures/books/'; LIST = HERE + '/../../tests/books.json'
SHEET = (4096, 6144); FONTS = '/opt/assets/fonts/'
seed = lambda *a: np.random.default_rng(zlib.crc32('|'.join(map(str, a)).encode()))
THICK = dict(s=(.0150, .0185), m=(.0210, .0300), l=(.0310, .0400), x=(.0430, .0540))

# --- What each book looks like ------------------------------------------------------------
CLOTH = [(34, 50, 82), (30, 66, 50), (112, 30, 38), (168, 118, 44), (78, 92, 106), (84, 44, 74), (26, 90, 92), (150, 66, 42), (98, 98, 52), (48, 48, 54), (214, 198, 166), (112, 138, 160), (170, 104, 98), (62, 84, 62), (132, 92, 60)]
LEATHER = [(92, 26, 24), (112, 62, 32), (30, 54, 40), (30, 38, 64), (50, 34, 28), (138, 84, 44)]
PAPER = [(196, 74, 48), (238, 226, 200), (40, 74, 110), (222, 168, 60), (58, 104, 84), (150, 42, 52), (60, 56, 78), (92, 142, 150), (228, 206, 170), (34, 40, 50), (186, 120, 92), (120, 128, 72), (206, 150, 140), (116, 76, 108)]
BRIGHT = [(214, 82, 62), (240, 190, 70), (74, 146, 160), (108, 158, 92), (84, 104, 166), (232, 146, 86), (240, 228, 200), (174, 96, 134), (56, 96, 104)]
INK = dict(gold=(222, 178, 92), cream=(244, 234, 208), dark=(38, 32, 30), white=(250, 247, 238), red=(150, 38, 34), blue=(36, 58, 96))
F = lambda d, n: FONTS + d + '/' + n + '.ttf'
FACES = dict(garamond=(F('eb-garamond', 'EBGaramond_600SemiBold'), F('eb-garamond', 'EBGaramond_500Medium_Italic')), cinzel=(F('cinzel', 'Cinzel_700Bold'), F('eb-garamond', 'EBGaramond_600SemiBold')), baskerville=(F('libre-baskerville', 'LibreBaskerville_700Bold'), F('libre-baskerville', 'LibreBaskerville_400Regular')),
    playfair=(F('playfair-display', 'PlayfairDisplay_700Bold'), F('playfair-display', 'PlayfairDisplay_500Medium')), josefin=(F('josefin-sans', 'JosefinSans_700Bold'), F('josefin-sans', 'JosefinSans_600SemiBold')), abril=(F('abril-fatface', 'AbrilFatface_400Regular'), F('jost', 'Jost_500Medium')),
    oswald=(F('oswald', 'Oswald_600SemiBold'), F('oswald', 'Oswald_400Regular')), bebas=(F('bebas-neue', 'BebasNeue_400Regular'), F('archivo-narrow', 'ArchivoNarrow_600SemiBold')), fell=(F('im-fell-english-sc', 'IMFellEnglishSC_400Regular'), F('im-fell-english-sc', 'IMFellEnglishSC_400Regular')),
    slab=(F('alfa-slab-one', 'AlfaSlabOne_400Regular'), F('bitter', 'Bitter_600SemiBold')), bitter=(F('bitter', 'Bitter_700Bold'), F('bitter', 'Bitter_500Medium')), sniglet=(F('sniglet', 'Sniglet_800ExtraBold'), F('jost', 'Jost_600SemiBold')), yeseva=(F('yeseva-one', 'YesevaOne_400Regular'), F('jost', 'Jost_500Medium')),
    jost=(F('jost', 'Jost_700Bold'), F('jost', 'Jost_500Medium')), narrow=(F('archivo-narrow', 'ArchivoNarrow_700Bold'), F('archivo-narrow', 'ArchivoNarrow_500Medium')), caveat=(F('caveat', 'Caveat_700Bold'), F('josefin-sans', 'JosefinSans_600SemiBold')))
MAKE = dict(classic=dict(leather=.42, cloth=.33, paper=.15, jacket=.10), child=dict(cloth=.30, jacket=.40, paper=.30), mystery=dict(paper=.58, jacket=.27, cloth=.15), poetry=dict(cloth=.50, paper=.25, jacket=.10, leather=.15), cook=dict(jacket=.72, cloth=.28), garden=dict(jacket=.5, cloth=.4, paper=.1),
    nature=dict(jacket=.4, cloth=.35, paper=.25), travel=dict(paper=.45, jacket=.30, cloth=.25), fantasy=dict(paper=.45, jacket=.40, leather=.15), home=dict(jacket=.5, paper=.35, cloth=.15))
TYPE = dict(leather=['garamond', 'cinzel', 'fell', 'cinzel'], cloth=['garamond', 'cinzel', 'baskerville', 'josefin', 'fell', 'playfair', 'bitter'], paper=['bebas', 'narrow', 'oswald', 'abril', 'jost', 'bitter', 'playfair', 'slab'], jacket=['playfair', 'abril', 'yeseva', 'oswald', 'josefin', 'jost', 'slab', 'baskerville'], picture=['sniglet', 'slab', 'caveat', 'josefin'])

def catalogue():
    rows = [l.strip().split('|') for l in open(HERE + '/books.txt', encoding='utf-8') if l.strip() and l[0] != '#']
    for r in rows: assert len(r) == 4 and all(q.strip() for q in r) and r[1] in THICK and r[0] in MAKE, r
    return [dict(id=i, kind=k, size=s, title=t, author=a) for i, (k, s, t, a) in enumerate(rows)]

def design(b, many):
    """Size, binding, colours and type for one book. Several books by one author often match, like a set."""
    r = seed(b['title'], b['author'], 5); q = seed(b['author'], b['kind']) if many[b['author']] >= 3 and seed(b['author']).random() < .7 else r
    m = MAKE[b['kind']]; make = str(q.choice(list(m), p=np.array(list(m.values())) / sum(m.values())))
    if b['kind'] == 'child' and b['size'] == 's': make = 'picture'
    face = str(q.choice(['sniglet', 'josefin', 'playfair', 'bitter', 'yeseva', 'garamond'] if b['kind'] == 'child' and make != 'picture' else TYPE[make]))
    lo, hi = dict(leather=(.198, .232), cloth=(.186, .226), paper=(.176, .200), jacket=(.204, .240), picture=(.205, .262))[make]; h = q.uniform(lo, hi)
    if b['kind'] in ('cook', 'garden') and make != 'paper': h = q.uniform(.232, .262)
    t = r.uniform(*THICK[b['size']]); d = h * (r.uniform(.80, .92) if make == 'picture' else .72 if b['kind'] in ('cook', 'garden') else q.uniform(.64, .70)); pal = dict(leather=LEATHER, cloth=CLOTH, paper=PAPER, jacket=PAPER, picture=BRIGHT)[make]
    c = np.clip(np.array(pal[int(r.integers(len(pal)))]) * r.uniform(.88, 1.10), 0, 255); other = np.array(pal[int(r.integers(len(pal)))]); light = lum(c) > .22
    ink = 'gold' if make == 'leather' or (make == 'cloth' and not light and q.random() < .72) else str(q.choice(['dark', 'red', 'blue'] if light else ['cream', 'white', 'cream'])); 
    if ratio(c, INK[ink]) < 3.6: ink = 'dark' if light else 'cream'
    return dict(b, make=make, face=face, h=round(h, 4), t=round(max(t, .0165) if make != 'picture' else t, 4), d=round(min(d, .195), 4), colour=[int(v) for v in c], other=[int(v) for v in other], ink=ink, plan=int(q.integers(3)), caps=bool(q.random() < .5) or face in ('cinzel', 'bebas'), mark=int(r.integers(6)), age=float(r.uniform(.2, 1) if make != 'jacket' else r.uniform(.1, .6)), first=bool(q.random() < (.35 if make in ('paper', 'jacket') else .0)))

def lum(c): v = (np.asarray(c, float) / 255) ** 2.2; return float(v @ [.2126, .7152, .0722])
def ratio(a, b): a, b = sorted((lum(a), lum(b))); return (b + .05) / (a + .05)

# --- Drawing the spines -------------------------------------------------------------------
_fonts, _cmap = {}, {}
def font(p, s):
    from PIL import ImageFont
    return _fonts.setdefault((p, s), ImageFont.truetype(p, s))
def covers(p, text):
    from fontTools.ttLib import TTFont
    if p not in _cmap: _cmap[p] = TTFont(p).getBestCmap()
    return all(ord(c) in _cmap[p] for c in text)
def cap(p, s): b = font(p, s).getbbox('H', anchor='ls'); return -b[1]
def width(p, s, t): return font(p, s).getlength(t)
def splits(words, n):
    if n == 1: yield [' '.join(words)]; return
    for i in range(1, len(words) - n + 2):
        for rest in splits(words[i:], n - 1): yield [' '.join(words[:i])] + rest
def fit(text, p, L, T, lines=2, most=.60):
    """Largest setting of the text in a box: (cap height, font size, lines). Two lines only when they really are larger."""
    K = 200; c = cap(p, K) / K; best = (0, 0, [text]); words = text.split(' ')
    for n in range(1, min(lines, len(words)) + 1):
        for ls in splits(words, n) if len(words) < 12 or n < 3 else []:
            size = min(L / max(width(p, K, l) for l in ls) * K, T * (most if n == 1 else .68 / n / 1.12) / c); h = size * c
            if h > best[0] * (1.22 if n > 1 else 1): best = (h, size, ls)
    return best
def write(dr, mask, p, best, x, y, fill, anchor='mm'):
    h, size, ls = best; f = font(p, max(int(size), 4)); step = h * 1.48
    for i, l in enumerate(ls):
        yy = y + (i - (len(ls) - 1) / 2) * step + h / 2
        for q in (dr, mask): q.text((x, yy), l, fill if q is dr else 255, f, anchor=anchor[0] + 's')

def mark(d, m, kind, x, y, s, c):
    """Small invented ornaments for the foot of a spine."""
    for q, f in ((d, c), (m, 255)):
        w = max(1, int(s * .16))
        if kind == 0: q.ellipse((x - s, y - s, x + s, y + s), outline=f, width=w); q.ellipse((x - s * .3, y - s * .3, x + s * .3, y + s * .3), fill=f)
        elif kind == 1: q.polygon([(x - s, y), (x, y - s), (x + s, y), (x, y + s)], fill=f)
        elif kind == 2: q.polygon([(x - s, y - s * .1), (x + s * .1, y - s * .9), (x + s * .1, y - s * .6), (x + s, y - s * .6), (x + s, y + s * .6), (x + s * .1, y + s * .6), (x + s * .1, y + s * .9)], fill=f)      # a small house, lying along the spine
        elif kind == 3: q.polygon([(x + s * (1 if i % 2 == 0 else .45) * math.cos(i * math.pi / 5), y + s * (1 if i % 2 == 0 else .45) * math.sin(i * math.pi / 5)) for i in range(10)], fill=f)
        elif kind == 4: q.ellipse((x - s, y - s * .5, x + s, y + s * .5), fill=f); q.line((x - s * 1.4, y, x + s, y), fill=f, width=w)
        else: q.arc((x - s, y - s, x + s, y + s), 40, 320, fill=f, width=int(w * 1.6))

BANDS = {'upright': (.12, .30, .48, .66, .84), 'along': (.055, .125, .665, .945)}
def spine(b, S, K=3):
    """Colour (h, t, 3), metal, roughness and height for a spine at S pixels a metre, plus where its raised bands sit."""
    from PIL import Image, ImageDraw
    L, T = int(b['h'] * S) * K, int(b['t'] * S) * K; c = tuple(b['colour']); ink = INK[b['ink']]; o = tuple(b['other']); im = Image.new('RGB', (L, T), c); d = ImageDraw.Draw(im); m = Image.new('L', (L, T)); dm = ImageDraw.Draw(m); make = b['make']; r = seed(b['title'], 9)
    title, author = b['title'], b['author']; pt, pa = FACES[b['face']]; bands = None
    if b['caps']: title = title.upper()
    if not covers(pt, title): pt = FACES['baskerville'][0]
    if not covers(pa, author): pa = FACES['garamond'][0]
    assert covers(pt, title) and covers(pa, author), b
    rule = lambda x, w=.010: [q.rectangle((L * x - w * T, 0, L * x + w * T, T), fill=ink if q is d else 255) for q in (d, dm)]
    def put(text, p, x0, x1, tint, lines=2, most=.60, y=.5, box=1., cap_=None):
        e = fit(text, p, L * (x1 - x0), T * box, lines, most)
        if cap_ and e[0] > cap_ * K: e = (cap_ * K, e[1] * cap_ * K / e[0], e[2])
        write(d, dm, p, e, L * (x0 + x1) / 2, T * y, tint); return e[0] / K
    share = np.clip(len(title) * 1.25 / (len(title) * 1.25 + len(author)), .52, .74); size = []
    if make == 'leather':
        up = b['t'] >= .033
        if up:      # words set across the spine, in panels between the bands
            P = Image.new('RGB', (T, L), c); Q = Image.new('L', (T, L)); d2, m2 = ImageDraw.Draw(P), ImageDraw.Draw(Q); e = fit(title, pt, T * .80, L * .15, 4, .34); a = fit(author, pa, T * .78, L * .13, 3, .24); up = min(e[0], a[0]) / K >= 8.
        if up:
            bands = BANDS['upright']; lab = tuple(int(v * .42) for v in o) if ratio(np.array(o) * .42, INK['gold']) > 4 else (52, 22, 20)
            d2.rectangle((T * .03, L * .135, T * .97, L * .285), fill=lab)
            for y in (.143, .277, .02, .98, .108, .315, .465, .495, .645, .675, .825, .855): [q.rectangle((T * .06, L * y - K * .8, T * .94, L * y + K * .8), fill=ink if q is d2 else 255) for q in (d2, m2)]
            write(d2, m2, pt, e, T / 2, L * .21, ink); write(d2, m2, pa, a, T / 2, L * .39, ink); [mark(d2, m2, b['mark'] if b['mark'] in (0, 1, 3) else 1, T / 2, L * y, T * .15, ink) for y in (.57, .75, .92)]; size = [e[0] / K, a[0] / K]
            im = P.transpose(Image.Transpose.ROTATE_90); m = Q.transpose(Image.Transpose.ROTATE_90)
        else:
            bands = BANDS['along']; [rule(x) for x in (.018, .040, .070, .110, .140, .650, .680, .930, .960)]; e = put(title, pt, .155, .635, ink); size = [e, put(author, pa, .69, .92, ink, 2, .44, cap_=e * .86)]
    elif make == 'cloth':
        [rule(x) for x in ((.030, .042, .958, .970) if b['plan'] else (.028, .972))]; x = .07 + (.86 - .02) * share
        if b['plan'] == 2: d.rectangle((L * .055, T * .10, L * (x + .01), T * .90), fill=tuple(int(v * .55) for v in c) if ratio(np.array(c) * .55, ink) > 4 else c)
        e = put(title, pt, .075, x, ink); size = [e, put(author, pa, x + .035, .935, ink, 2, .44, cap_=e * .86)]
    else:
        ground = c; tab = o if ratio(o, c) > 1.5 else tuple(int(v * .6) for v in c); x = .05 + .84 * share; on = lambda g: min((INK[n] for n in ('cream', 'dark', 'white')), key=lambda v: -ratio(v, g)); xm = .05 + .84 * (1 - share) if b['first'] else x; ia = ink
        if b['plan'] == 0: d.rectangle((L * (xm + .008), 0, L, T), fill=tab); ia = on(tab)
        elif b['plan'] == 1: d.rectangle((0, 0, L * .028, T), fill=tab); d.rectangle((L * .972, 0, L, T), fill=tab); d.line((L * (xm + .012), T * .18, L * (xm + .012), T * .82), fill=ink, width=K)
        else: d.rectangle((0, T * .90, L, T), fill=tab); d.rectangle((0, 0, L, T * .10), fill=tab)
        most = .62 if b['plan'] != 2 else .56; bx = 1 if b['plan'] != 2 else .84; e = put(title, pt, *((xm + .03, .905) if b['first'] else (.045, xm - .01)), ia if b['first'] else ink, 2, most, box=bx); size = [e, put(author, pa, *((.045, xm - .01) if b['first'] else (xm + .03, .905)), ink if b['first'] else ia, 2, .46, box=bx, cap_=e * .86)]
        if make == 'picture': [d.ellipse((L * (.012 + .006 * (i % 2)) - T * .05, T * y - T * .05, L * (.012 + .006 * (i % 2)) + T * .05, T * y + T * .05), fill=on(c)) for i, y in enumerate((.2, .5, .8))] if b['plan'] != 1 else None
        blank = Image.new('L', (L, T)); mark(d, ImageDraw.Draw(blank), b['mark'], L * .952, T * .5, min(T * (.17 if b['plan'] != 2 else .14), L * .020), ia if b['plan'] == 0 else ink); m = Image.new('L', (L, T))       # printed, not foil
    C = np.asarray(im.resize((L // K, T // K), Image.Resampling.LANCZOS), np.float32) / 255; M = np.asarray(m.resize((L // K, T // K), Image.Resampling.LANCZOS), np.float32) / 255
    if min(size) < 7.5: return None      # too small to read: the caller makes the book thicker
    foil = M * (b['ink'] == 'gold'); surface(C, foil, b, r); return finish(C, foil, M, b, r) + (bands,)

def surface(C, foil, b, r):
    """Weave, grain, rubbed ends, sunning and creases."""
    from scipy.ndimage import gaussian_filter
    T, L = C.shape[:2]; y, x = np.mgrid[0:T, 0:L]; n = gaussian_filter(r.random((T, L)), 1.0); n = (n - n.mean()) / n.std(); big = gaussian_filter(r.random((T, L)), 9); big = (big - big.mean()) / (big.std() + 1e-6); make = b['make']
    if make == 'cloth': C *= (1 + .055 * np.sin(x * 2.2) * np.sin(y * 2.2 + (x // 2) * .9) + .04 * n)[..., None]
    elif make == 'leather': C *= (1 + .07 * n + .07 * big)[..., None]
    else: C *= (1 + .012 * n)[..., None]
    end = np.minimum(x, L - 1 - x); side = np.minimum(y, T - 1 - y); rub = np.clip(np.exp(-end / 5.) * 1.3 + np.exp(-side / 2.) * .35, 0, 1) * np.clip(.55 + .5 * n + .3 * big, 0, 1) * b['age']; worn = C * .45 + np.array([.70, .60, .46]) * .55 if make in ('leather', 'cloth') else C * .35 + .60
    C[:] = C * (1 - rub[..., None] * .75) + worn * rub[..., None] * .75; foil *= 1 - np.clip(rub * 1.1 + (n > 1.7) * .5 * b['age'], 0, 1); C *= 1 - .07 * b['age'] * (.5 + .5 * np.tanh(big))[..., None]
    if make == 'paper' and b['size'] != 's' and b['age'] > .55:
        for q in range(int(r.integers(1, 3))): yy = T * r.uniform(.2, .8) + np.cumsum(r.normal(0, .10, L)); a = np.exp(-np.abs(y - yy) / .8) * np.clip(gaussian_filter(r.random((1, L)), (0, 12)) * 4 - 1.6, 0, 1) * .5; C[:] = C * (1 - a[..., None]) + .82 * a[..., None]

def finish(C, foil, M, b, r):
    base = dict(cloth=.86, leather=.52, paper=.50, jacket=.40, picture=.42)[b['make']]; R = base * (1 - foil) + .30 * foil; H = {'cloth': 1., 'leather': 1.}.get(b['make'], 0.) * M * -.8 + C.mean(2) * (.8 if b['make'] in ('cloth', 'leather') else 0)
    return tuple(np.rot90(q, -1) for q in (np.clip(C, 0, 1), foil * .85, R, H))

def front(b, S):
    """Front board of a book that lies on top of a pile."""
    from PIL import Image, ImageDraw
    K = 2; W_, H_ = int(b['d'] * S) * K, int(b['h'] * S) * K; c = tuple(b['colour']); ink = INK[b['ink']]; im = Image.new('RGB', (W_, H_), c); m = Image.new('L', (W_, H_)); d, dm = ImageDraw.Draw(im), ImageDraw.Draw(m); pt, pa = FACES[b['face']]; t = b['title'].upper() if b['caps'] else b['title']
    pt = pt if covers(pt, t) else FACES['baskerville'][0]; pa = pa if covers(pa, b['author']) else FACES['garamond'][0]
    for q, f in ((d, ink), (dm, 255)): [q.rectangle((W_ * e, W_ * e, W_ * (1 - e), H_ - W_ * e), outline=f, width=w * K) for e, w in ((.05, 2), (.072, 1))]
    write(d, dm, pt, fit(t, pt, W_ * .74, H_ * .30, 4, .28), W_ / 2, H_ * .30, ink); write(d, dm, pa, fit(b['author'], pa, W_ * .66, H_ * .10, 2, .40), W_ / 2, H_ * .82, ink); mark(d, dm, b['mark'], W_ / 2, H_ * .57, W_ * .085, ink)
    C = np.asarray(im.resize((W_ // K, H_ // K), Image.Resampling.LANCZOS), np.float32) / 255; M = np.asarray(m.resize((W_ // K, H_ // K), Image.Resampling.LANCZOS), np.float32) / 255; foil = M * (b['ink'] == 'gold'); r = seed(b['title'], 11); C = C.copy(); surface(C, foil, b, r); q = finish(C, foil, M, b, r); return tuple(np.rot90(v) for v in q)

def sheet():
    """Draws everything, packs it, and writes the three textures and the list the tests read."""
    import cv2
    from scipy.ndimage import gaussian_filter
    cat = catalogue(); many = {}
    for b in cat: many[b['author']] = many.get(b['author'], 0) + 1
    B = [design(b, many) for b in cat]; S = 2300; art = []
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: done = list(ex.map(_draw, [(b, S) for b in B], chunksize=16))
    B = [b for b, _ in done]; art = [a for _, a in done]
    tops = [b['id'] for b in B if b['title'] in TOPS]; assert len(tops) == len(TOPS), set(TOPS) - {b['title'] for b in B}; items = [('spine', b['id'], a) for b, a in zip(B, art)] + [('front', i, front(B[i], 1500)) for i in tops] + [('swatch', n, a) for n, a in swatches()]
    W_, H_ = SHEET; col = np.full((H_, W_, 3), .5, np.float32); met = np.zeros((H_, W_), np.float32); rou = np.full((H_, W_), .6, np.float32); hei = np.zeros((H_, W_), np.float32); x = y = row = 0; rect = {}; G = 4
    for kind, i, a in sorted(items, key=lambda q: -q[2][0].shape[0]):
        h, w = a[0].shape[:2]
        if x + w + 2 * G > W_: x = 0; y += row; row = 0
        assert y + h + 2 * G <= H_, 'the sheet is full'
        ix = np.clip(np.arange(-G, w + G), 0, w - 1); iy = np.clip(np.arange(-G, h + G), 0, h - 1); s = np.s_[y:y + h + 2 * G, x:x + w + 2 * G]     # edges bleed into the gap, so distant mips stay clean
        for D, q in zip((col, met, rou, hei), a): D[s] = q[iy][:, ix]
        rect[(kind, i)] = [(x + G) / W_, (y + G) / H_, w / W_, h / H_]; row = max(row, h + 2 * G); x += w + 2 * G
    half = lambda a: cv2.resize(a, (W_ // 2, H_ // 2), interpolation=cv2.INTER_AREA); h2 = half(hei); gx, gy = cv2.Sobel(h2, cv2.CV_32F, 1, 0, ksize=3), cv2.Sobel(h2, cv2.CV_32F, 0, 1, ksize=3); n = np.dstack([-gx * .9, gy * .9, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    os.makedirs(OUT, exist_ok=True); w8 = lambda f, a, q: cv2.imwrite(OUT + f, (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, q]); w8('spines_diff.jpg', col, 93); w8('spines_nor.jpg', n * .5 + .5, 90); w8('spines_orm.jpg', np.dstack([np.ones_like(h2), half(rou), half(met)]), 92)
    for b in B: b['spine'] = [round(v, 7) for v in rect[('spine', b['id'])]]; b['front'] = [round(v, 7) for v in rect[('front', b['id'])]] if ('front', b['id']) in rect else None
    old = json.load(open(LIST)) if os.path.exists(LIST) else {}; json.dump(dict(books=B, swatches={i: rect[(k, i)] for k, i in rect if k == 'swatch'}, placed=old.get('placed', {})), open(LIST, 'w'), ensure_ascii=False, indent=0); print(f'{len(B)} spines, sheet used to {(y + row) / H_:.0%}')

def _draw(a):
    b, S = a
    while True:
        out = spine(b, S)
        if out: b['bands'] = out[4]; return b, out[:4]
        b['t'] = round(b['t'] + .002, 4); assert b['t'] < .07, b

def swatches():
    """Plain cloth, leather and paper for the boards, page edges and a headband; boards are tinted by vertex colour."""
    from scipy.ndimage import gaussian_filter
    r = np.random.default_rng(8); H_, W_ = 330, 250; y, x = np.mgrid[0:H_, 0:W_]; n = gaussian_filter(r.random((H_, W_)), 1.); n = (n - n.mean()) / n.std(); big = gaussian_filter(r.random((H_, W_)), 14); big = (big - big.mean()) / big.std(); out = []; one = np.ones((H_, W_), np.float32); side = np.minimum(np.minimum(x, W_ - 1 - x), np.minimum(y, H_ - 1 - y)); rub = 1 + .22 * np.exp(-side / 4.) * np.clip(.5 + .5 * n, 0, 1)
    for name, v, rough, h in (('cloth', 1 + .07 * np.sin(x * 2.2) * np.sin(y * 2.2 + (x // 2) * .9) + .05 * n, .86, .8), ('leather', 1 + .08 * n + .08 * big, .55, .8), ('paper', 1 + .012 * n, .45, 0.)): v = .62 * v * rub * (1 - .05 * np.tanh(big)); out.append((name, (np.dstack([v] * 3).astype(np.float32), one * 0, one * rough, (v * h).astype(np.float32))))
    lines = r.random((H_, 1)) * .16 + gaussian_filter(r.random((H_, W_)), (0, 20)) * .10 + gaussian_filter(r.random((H_, 1)), (3, 0)) * .22; v = np.clip(.62 + lines, 0, 1)[..., None] * np.array([1.0, .93, .79]); out.append(('pages', (v.astype(np.float32), one * 0, one * .9, (v.mean(2) * 1.2).astype(np.float32))))
    s = (np.arange(64) // 6 % 2).astype(np.float32); v = np.tile((s[None, :, None] * np.array([.78, .70, .52]) + (1 - s[None, :, None]) * np.array([.42, .12, .10])), (12, 1, 1)).astype(np.float32); z = np.zeros((12, 64), np.float32); out.append(('band', (v, z, z + .8, z))); return out

# --- The books themselves -----------------------------------------------------------------
_data = None
def data():
    global _data
    if _data is None: _data = json.load(open(LIST, encoding='utf-8'))
    return _data
def swatch(n, x, y):
    """Atlas coordinates on a plain swatch, for a point x, y metres across it."""
    a, b, w, h = data()['swatches'][n]; return np.stack(np.broadcast_arrays(a + np.clip(np.asarray(x, float) / .20, .01, .99) * w, b + np.clip(np.asarray(y, float) / .27, .01, .99) * h), -1)

def book(k, b, P, A, near=True, whole=False, title=False):
    """One book. P is the foot of the spine on the left, seen from the front; A holds the directions of its thickness, its height and out of the spine.
    whole adds the faces a shelf hides; title puts the printed front on the board."""
    A = np.asarray(A, float); P = np.asarray(P, float); t, h, d = b['t'], b['h'], b['d']; at = lambda u, v, n: P + np.stack(np.broadcast_arrays(*(np.asarray(q, float) for q in (u, v, n))), -1) @ A
    sx, sy, sw, sh = b['spine']; hard = b['make'] != 'paper'; board = .0024 if hard else .0007; lip = .003 if hard else 0.; stuff = dict(cloth='cloth', leather='leather').get(b['make'], 'paper'); c = (np.array(b['colour']) / 255 / .62) ** 1.0; c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4); r = seed(b['title'], 3); page = np.array([1, .97, .90]) * r.uniform(.80, 1.0)
    def quad(p, n, uv, tint, node=k.node): p = np.asarray(p); s = np.cross(p[1] - p[0], p[2] - p[0]) @ np.asarray(n); k.add('books', p, [(0, 1, 2), (0, 2, 3)] if s > 0 else [(0, 2, 1), (0, 3, 2)], np.broadcast_to(n, (4, 3)), uv, tint)
    X_, Y_, N_ = A
    if not near:
        quad(at([0, t, t, 0], [0, 0, h, h], 0), N_, [(sx, sy + sh), (sx + sw, sy + sh), (sx + sw, sy), (sx, sy)], None)
        quad(at([0, t, t, 0], h - .001, [0, 0, -d, -d]), Y_, swatch('pages', [.0, .02, .02, .0], [.05, .05, .2, .2]), page * .92)
        for u, s in ((0, -1), (t, 1)): quad(at(u, [0, 0, h, h], [0, -d, -d, 0]), X_ * s, swatch(stuff, [0, d, d, 0], [h, h, 0, 0]), c)
        return
    # Spine: rounded, with raised bands on the leather ones
    m = 6 if t > .02 else 4; s = np.linspace(0, 1, m + 1); bulge = min(.17 * t, .0065) if hard else min(.05 * t, .0012); nx = -np.cos(np.pi * s) * bulge * np.pi / t; rings = [(0, 0, 0)]
    for q in sorted(b['bands'] or (), reverse=True): v = h * (1 - q); rings += [(v - .0045, 0, -.5), (v - .0022, .0019, -.35), (v + .0022, .0019, .35), (v + .0045, 0, .5)]
    rings.append((h, 0, 0)); V = np.array([at(s * t, v, np.sin(np.pi * s) * bulge + up) for v, up, _ in rings]); N = np.array([norm(np.stack([nx, np.full(m + 1, tilt), np.ones(m + 1)], -1)) @ A for _, _, tilt in rings]); U = np.array([np.stack([sx + s * sw, np.full(m + 1, sy + (1 - v / h) * sh)], -1) for v, _, _ in rings]); a = np.arange((len(rings) - 1) * (m + 1)).reshape(len(rings) - 1, m + 1)[:, :-1].ravel(); f = np.concatenate([np.stack([a, a + 1, a + m + 2], 1), np.stack([a, a + m + 2, a + m + 1], 1)])
    k.add('books', V.reshape(-1, 3), f, N.reshape(-1, 3), U.reshape(-1, 2))
    for v, sg in ((h, 1),) + (((0, -1),) if whole else ()):      # the turned-in edge at the head
        o = np.sin(np.pi * s) * bulge; V = np.concatenate([at(s * t, v, o), at(s * t, v, o - .0022)]); a = np.arange(m); f = np.concatenate([np.stack([a, a + 1, a + m + 2], 1), np.stack([a, a + m + 2, a + m + 1], 1)]); k.add('books', V, f if sg > 0 else f[:, ::-1], np.broadcast_to(Y_ * sg, V.shape), swatch(stuff, np.r_[s * t, s * t], .02), c * 1.08)
    # Boards
    for u0, u1, sg in ((0, board, -1), (t - board, t, 1)):
        o, i_ = (u0, u1) if sg < 0 else (u1, u0); g = .0055 if hard and whole else 0       # the groove beside the spine
        fr = b['front'] if title and sg > 0 else None; uv = (lambda n, v: np.stack([fr[0] + np.asarray(n) / d * fr[2], fr[1] + (1 - np.asarray(v) / h) * fr[3]], -1)) if fr else (lambda n, v: swatch(stuff, n, h - np.asarray(v))); tint = None if fr else c
        if g: quad(at([o, o - sg * .0012, o - sg * .0012, o], [0, 0, h, h], [0, -g, -g, 0]), X_ * sg, uv(np.array([0, g, g, 0]), np.array([0, 0, h, h])), tint if fr else c * .8); quad(at([o - sg * .0012, o, o, o - sg * .0012], [0, 0, h, h], [-g, -g - .002, -g - .002, -g]), X_ * sg, uv(np.array([g, g + .002, g + .002, g]), np.array([0, 0, h, h])), tint if fr else c * .9)
        e = g + .002 if g else 0; quad(at(o, [0, 0, h, h], [-e, -d, -d, -e]), X_ * sg, uv(np.array([e, d, d, e]), np.array([0, 0, h, h])), tint)
        quad(at([o, i_, i_, o], h, [0, 0, -d, -d]), Y_, swatch(stuff, [0, .002, .002, 0], [0, 0, d, d]), c * 1.05)
        if hard: quad(at(i_, [h - .012, h - .012, h, h], [0, -d, -d, 0]), -X_ * sg, swatch('paper', [0, d, d, 0], [.0, .0, .01, .01]), page)
        if whole: quad(at([o, i_, i_, o], 0, [0, 0, -d, -d]), -Y_, swatch(stuff, [0, .002, .002, 0], [0, 0, d, d]), c); quad(at([o, i_, i_, o], [0, 0, h, h], -d), -N_, swatch(stuff, [0, .002, .002, 0], [0, 0, h, h]), c * 1.05)
    # Page block, with a headband where it meets the spine
    z = np.array([0., 0., 1., 1.]); w = [board, t - board, t - board, board]; quad(at(w, h - lip, [0, 0, -d + lip, -d + lip]), Y_, swatch('pages', z * .19, np.array([0, 1, 1, 0]) * t * 3), page)
    if hard: x, y, wb, hb = data()['swatches']['band']; quad(at(w, h - lip + .0008, [0, 0, -.003, -.003]), Y_, [(x, y), (x + wb * min(t / .03, 1), y), (x + wb * min(t / .03, 1), y + hb), (x, y + hb)], None)
    if whole:
        quad(at(w, lip, [0, 0, -d + lip, -d + lip]), -Y_, swatch('pages', z * .19, np.array([0, 1, 1, 0]) * t * 3), page * .9); quad(at(w, [lip, lip, h - lip, h - lip], -d + lip), -N_, swatch('pages', z * .19, np.array([0, 1, 1, 0]) * t * 3), page)

# Where each room's books go: shares of one shuffled list, so no title appears twice in a room
ROOMS = dict(attic=dict(west=1.0, east=1.0, nook=1.0, landing=.70, eaves=.70), living=dict(daybed=1.0, fire=.12), library=dict(all=1.0), game=dict(all=1.0))
LEAN = dict(attic=dict(child=3, classic=2, mystery=2, poetry=2, nature=1.4, garden=1, travel=1, cook=.5, fantasy=1.2, home=.6), living=dict(cook=4, garden=4, nature=2, home=2, travel=1.5, poetry=1.2), library={}, game=dict(home=3, travel=2.5, fantasy=3, mystery=2.5, cook=.4, garden=.4, child=.5))
# Loose piles, bottom to top. The top book also gets a printed front.
STACKS = dict(book_stack=['Mastering the Art of French Cooking', 'The Kitchen Diaries', 'Home Cooking', 'The Gardener\'s Year'], book_stack_b=['The Story of Art', 'The Sibley Guide to Birds', 'A Pattern Language', 'The Enchanted April'], book_stack_c=['Middlemarch', 'The Secret Garden', 'Rebecca', 'A Room with a View'], book_stack_d=['The Path Between the Seas', 'Cosmos', 'Walden', 'The Outermost House'], book_stack_e=['Seabiscuit', 'The Boys of Summer', 'High Fidelity', 'Bobby Fischer Teaches Chess'],
    book_stack_f=['Under the Tuscan Sun', 'Venice', 'Out of Africa', 'A Year in Provence'], tray=['The English Flower Garden', 'Pilgrim at Tinker Creek'], tray_b=['Devotions', 'The Wind in the Willows'])
TOPS = [v[-1] for v in STACKS.values()]

class Pool:
    """The books for one bookcase, handed out a kind at a time so shelves look sorted by somebody."""
    def __init__(s, room, part):
        B = data()['books']; loose = {t for v in STACKS.values() for t in v}; r = seed(room, 'order'); w = LEAN[room]; key = lambda b: -math.log(r.random()) / w.get(b['kind'], 1.); order = sorted([b for b in B if b['title'] not in loose], key=key)
        P = ROOMS[room]; tot = sum(P.values()); i = 0.
        for n, v in P.items():
            if n == part: s.left = order[int(i / tot * len(order)):int((i + v) / tot * len(order))]
            i += v
        s.rng = seed(room, part, 'pool'); s.kind = None; s.run = 0; s.used = []
    def next(s, hmax, dmax, tmax=.07):
        if s.run <= 0 or not any(b['kind'] == s.kind for b in s.left):
            c = {}; [c.__setitem__(b['kind'], c.get(b['kind'], 0) + 1) for b in s.left]
            if not c: return None
            K = sorted(c); s.kind = str(s.rng.choice(K, p=np.array([c[q] for q in K]) / sum(c.values()))); s.run = int(s.rng.integers(6, 15))
        for same in (True, False):
            for i, b in enumerate(s.left):
                if (b['kind'] == s.kind or not same) and b['h'] < hmax and b['d'] < dmax and b['t'] < tmax: s.run -= 1; s.used.append(b['id']); return s.left.pop(i)
        return None

def placed(prop, ids):
    d = data(); d['placed'][prop] = [int(i) for i in ids]; json.dump(d, open(LIST, 'w'), ensure_ascii=False, indent=0)

TRINKETS = 9
def trinket(k, f, u, v, n, which, s=1.):
    """Small things that end up on bookshelves. About 9 cm across."""
    P = f.p(u, v, n); A = np.array([f.u, f.v, f.n]) * s; L = lambda m, pr, c=None, sides=20: k.lathe(m, pr, P, sides, c, axis=A); q = lambda m, x0, y0, z0, x1, y1, z1, bv=.002, c=None: k.obox(m, P + np.array([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2]) @ A, A / s, [(x1 - x0) / 2 * s, (y1 - y0) / 2 * s, (z1 - z0) / 2 * s], bv, c)
    if which == 0: L('ceramic', [(0, 0), (.028, 0), (.042, .030), (.038, .070), (.016, .098), (.020, .118), (.016, .118), (.012, .100)], (.42, .55, .62))
    elif which == 1: L('walnut', [(0, 0), (.038, 0), (.040, .008), (.014, .016), (.010, .030), (0, .030)], (.8, .6, .45)); L('ceramic', [(0, .032)] + [(.043 * math.sin(a), .075 - .043 * math.cos(a)) for a in np.linspace(.15, math.pi - .05, 14)], (.36, .52, .56), 24); k.tube('brass', [P + np.array([.049 * math.cos(a), .075 + .049 * math.sin(a), 0]) @ A for a in np.linspace(-1.9, 1.6, 18)], .0022 * s, 6)     # a globe
    elif which == 2: [q('oak', -.030, y, -.030, .030, y + .008, .030, .002, (.8, .7, .55)) for y in (0, .092)]; [k.tube('oak', [P + np.array([x, .008, z]) @ A, P + np.array([x, .092, z]) @ A], .003 * s, 6, (.8, .7, .55)) for x in (-.024, .024) for z in (-.024, .024)]; L('glassware', [(.020, .009), (.021, .030), (.004, .050), (.021, .070), (.020, .091)]); L('soil', [(0, .009), (.018, .009), (.016, .022), (0, .030)], (2.4, 1.9, 1.2), 14)       # an hourglass
    elif which == 3: L('terracotta', [(0, 0), (.028, 0), (.038, .055), (.042, .055), (.042, .068), (.035, .068), (.033, .058)]); L('soil', [(.034, .060), (0, .064)], None, 14); r = k.rng; [k.tube('paint', [P + np.array([.012 * math.cos(a), .062, .012 * math.sin(a)]) @ A, P + np.array([.030 * math.cos(a), .062 + h, .030 * math.sin(a)]) @ A], np.array([.0055, .0012]) * s, 6, (.22, .36, .20)) for a, h in ((0, .05), (1.1, .07), (2.3, .055), (3.4, .075), (4.4, .05), (5.4, .065))]
    elif which == 4: L('brass', [(0, 0), (.034, 0), (.034, .004), (.010, .010), (.007, .040), (.016, .048), (.016, .056), (.010, .056)]); L('wax', [(0, .054), (.0095, .054), (.0095, .125), (0, .127)], None, 12); k.tube('iron', [P + np.array([0, .126, 0]) @ A, P + np.array([.001, .134, 0]) @ A], .0008 * s, 5)
    elif which == 5: q('walnut', -.052, 0, -.036, .052, .050, .036, .004, (.75, .55, .42)); q('walnut', -.055, .050, -.039, .055, .062, .039, .004, (.85, .62, .46)); q('brass', -.007, .036, .0355, .007, .054, .040, .001)
    elif which == 6: L('stone', [(0, 0), (.040, 0), (.046, .014), (.034, .026), (0, .028)], (.9, .86, .78), 12); L('stone', [(0, .026), (.028, .026), (.033, .036), (.024, .045), (0, .047)], (.62, .62, .62), 11); L('stone', [(0, .045), (.017, .045), (.020, .052), (.014, .059), (0, .060)], (1., .92, .8), 10)       # stones from the river
    elif which == 7: q('walnut', -.045, 0, -.004, .045, .118, .004, .002, (.7, .5, .36)); q('linen', -.036, .010, .004, .036, .108, .0052, 0, (.62, .66, .56)); i = int(abs(P @ (97., 53., 31.)) * 10) % 6; k.add('prints_b', [P + np.array([x * .030, .059 + y * .042, .0060]) @ A for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [0, 1, 2, 0, 2, 3], np.broadcast_to(f.n, (4, 3)), [((i + .5 + (.35 * x)) / 6, .5 - .49 * y) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); L_ = np.array([(0, 0, -.045), (0, .070, -.002)]); k.beam('walnut', P + L_[0] @ A, P + L_[1] @ A, .014 * s, .004 * s, 0, (.6, .42, .3))
    else: L('copper', [(0, 0), (.030, 0), (.034, .010), (.034, .050), (.030, .054), (.010, .060), (.007, .072), (.012, .080), (0, .084)], None, 24)

def fill(k, f, u0, u1, v, d1, hmax, pool, depth=.2, density=1.0):
    """Fills one shelf from u0 to u1 with its surface at v. Spines line up near d1, the way people pull them forward. Books come in upright runs,
    with a few leaning at the end of a run, piles lying flat, and small objects in some of the gaps."""
    r = k.rng; wood = k.node; u = u0 + .003; hi = 0; since = 0; A0 = np.array([f.u, f.v, f.n]); last = -1
    def one(b, P, A, whole=False, title=False):
        k.node = 'BooksNear'; book(k, b, P, A, True, whole, title); k.node = 'BooksFar'; book(k, b, P, A, False); k.node = wood
    while u < u1 - .02:
        room = u1 - u; want = r.random() if since >= 5 else 0
        if want > .90 and room > .30:       # a pile lying flat, front boards up, the largest at the bottom
            n = int(r.integers(2, 6)); G = [q for q in (pool.next(min(room - .02, .25), depth) for _ in range(n)) if q]; G.sort(key=lambda b: -b['h'] * b['d']); y = v; w = max(b['h'] for b in G) if G else 0
            while G and y - v + sum(b['t'] for b in G) > hmax - .02: b = G.pop(); pool.used.pop(pool.used.index(b['id'])); pool.left.append(b)
            for i, b in enumerate(G): a = r.normal(0, .035) if i else 0; x = u + .006 + (w - b['h']) * r.uniform(.2, .8); A = np.array([f.v, -f.u * math.cos(a) - f.n * math.sin(a), f.n * math.cos(a) - f.u * math.sin(a)]); one(b, f.p(x + b['h'], y, d1 - r.uniform(0, .010)), A, True); y += b['t'] + .0004
            if G and hmax - (y - v) > .15 and r.random() < .6: t = int(r.integers(TRINKETS)); t = (t + 1) % TRINKETS if t == last else t; last = t; trinket(k, f, u + .006 + w / 2, y, d1 - .07, t, .95)
            u += w + .014; since = 0; hi = 0; continue
        if want > .815 and room > .13 and hmax > .16: t = int(r.integers(TRINKETS)); t = (t + 1) % TRINKETS if t == last else t; last = t; trinket(k, f, u + .062, v, d1 - .065, t, r.uniform(.95, 1.15)); u += .125; since = 2; hi = 0; continue
        if want > .70 and room > .16 and hi:       # one to three tired books leaning on the last upright one
            th = r.uniform(.13, .30); G = [q for q in (pool.next(hmax - .004, depth) for _ in range(int(r.integers(1, 4)))) if q]
            if G: b = G[0]; x = u + (hi * math.tan(th) if b['h'] * math.cos(th) > hi else b['h'] * math.sin(th)) + .001
            for b in G:
                if x + b['t'] * math.cos(th) + .004 > u1: pool.used.pop(pool.used.index(b['id'])); pool.left.append(b); continue
                A = np.array([f.u * math.cos(th) + f.v * math.sin(th), f.v * math.cos(th) - f.u * math.sin(th), f.n]); one(b, f.p(x, v, d1 - r.uniform(0, .012)), A); u = x + b['t'] * math.cos(th) + .003; x += b['t'] / math.cos(th) + .0006
            since = 0; hi = 0; continue
        b = pool.next(hmax - .004, depth, room - .004)
        if b is None: break
        one(b, f.p(u, v, d1 - abs(r.normal(0, .005))), A0); u += b['t'] + r.uniform(.0004, .0018); hi = b['h']; since += 1

def pile(k, name, c, yaw=0.):
    """A loose pile of named books, the last one on top with its title on the front."""
    B = {b['title']: b for b in data()['books']}; y = c[1]; r = k.rng; ids = []
    for i, t in enumerate(STACKS[name]):
        b = B[t]; a = yaw + (r.uniform(-.22, .22) if i else 0); n = np.array([math.sin(a), 0, math.cos(a)]); l = np.array([-math.cos(a), 0, math.sin(a)]); A = np.array([Y, l, n]); P = np.array([c[0], y, c[2]]) - l * b['h'] / 2 + n * b['d'] / 2; near = k.node
        k.node = 'BooksNear'; book(k, b, P, A, True, True, i == len(STACKS[name]) - 1); k.node = 'BooksFar'; book(k, b, P, A, False); k.node = near; y += b['t'] + .0004; ids.append(b['id'])
    placed(name, ids); return y

if __name__ == '__main__': sheet()
