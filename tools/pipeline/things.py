"""What she picks up: two mugs, a wine glass, a tumbler, and three books that open and can be read.
python3 things.py writes the page sheets (textures/pages) and the models (models/things).

Every cup stands on y = 0. 'Drink' is the space inside it: shaders/drink.gdshader fills it to a level.
A book lies as its reader sees it: x to the left, y up out of the page, z to the head. Its left half is modelled
lying open, and turns about the hinge to close it."""
import os, sys
from kit import *
import tableware as tw
from library import data, swatch, FONTS

HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + '/../../models/things/'; SHEETS = HERE + '/../../textures/pages/'
# Out of copyright everywhere: the opening pages, from the words Project Gutenberg gives. '# II.' starts a chapter.
BOOKS = dict(willows='The Wind in the Willows', pride='Pride and Prejudice', april='The Enchanted April')
GRID = (4, 3); CELL = (512, 683)

# --- Setting the pages --------------------------------------------------------------------
def set_pages(name):
    """Sets the opening of a book in type, twelve pages to a sheet, read across."""
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    b = next(q for q in data()['books'] if q['title'] == BOOKS[name]); w, h = b['d'] - .003, b['h'] - .006
    S = 6000; W, H = int(w * S), int(h * S); f = lambda n, s: ImageFont.truetype(f'{FONTS}eb-garamond/EBGaramond_{n}.ttf', int(s * S)); body = f('500Medium', .0046); small = f('400Regular_Italic', .0037); big = f('500Medium', .0074); lead = .00575 * S
    lines = open(f'{HERE}/pages/{name}.txt', encoding='utf-8').read().split('\n'); no, head = lines[0].split('|'); paras = [q for q in lines[1:] if q]; r = np.random.default_rng(len(name)); pages = []
    def fresh(n):
        im = Image.new('RGB', (W, H), (243, 234, 214)); d = ImageDraw.Draw(im); inner = .017 * S; outer = .014 * S; x0 = outer if n % 2 == 0 else inner; x1 = W - (inner if n % 2 == 0 else outer)
        if n > 1: d.text(((x0 + x1) / 2, .0095 * S), b['title'] if n % 2 == 0 else (head or b['author']).title(), (70, 60, 52), small, anchor='ms')
        d.text((x0 if n % 2 == 0 else x1, H - .0075 * S), str(n + 2), (70, 60, 52), small, anchor='ls' if n % 2 == 0 else 'rs'); return im, d, x0, x1
    # Page 0 is the title page's back: the book opens at the start of chapter one, on the right.
    im, d, x0, x1 = fresh(0); d.text((W / 2, H * .36), b['title'], (54, 44, 38), big, anchor='ms'); d.text((W / 2, H * .36 + lead * 2), b['author'], (70, 60, 52), small, anchor='ms'); pages.append(im)
    im, d, x0, x1 = fresh(1); y = H * .20; d.text(((x0 + x1) / 2, y), no, (54, 44, 38), big, anchor='ms'); y += lead * 1.7
    if head: d.text(((x0 + x1) / 2, y), head.upper(), (54, 44, 38), body, anchor='ms')
    y += lead * 2.4; foot = H - .0155 * S; done = False
    for i, p in enumerate(paras):
        if p[0] == '#':
            y += lead * .9
            if y > foot - lead * 3:
                pages.append(im); done = len(pages) == GRID[0] * GRID[1]
                if not done: im, d, x0, x1 = fresh(len(pages)); y = .0195 * S + lead
            if done: break
            d.text(((x0 + x1) / 2, y), p[2:], (54, 44, 38), body, anchor='ms'); y += lead * 1.9; continue
        words = p.split(); first = i > 0 and paras[i - 1][0] != '#'
        while words and not done:
            x = x0 + (lead * .9 if first else 0); n = 1
            while n < len(words) and d.textlength(' '.join(words[:n + 1]), body) <= x1 - x: n += 1
            row, words = words[:n], words[n:]; ink = (46, 38, 34)
            if words:
                gap = (x1 - x - sum(d.textlength(q, body) for q in row)) / max(n - 1, 1)
                for q in row: d.text((x, y), q, ink, body, anchor='ls'); x += d.textlength(q, body) + gap
            else: d.text((x, y), ' '.join(row), ink, body, anchor='ls')
            first = False; y += lead
            if y > foot:
                pages.append(im); done = len(pages) == GRID[0] * GRID[1]
                if not done: im, d, x0, x1 = fresh(len(pages)); y = .0195 * S
        if done: break
    assert done, name + ': not enough words for its pages'
    sheet = Image.new('RGB', (GRID[0] * CELL[0], GRID[1] * CELL[1]))
    for n, im in enumerate(pages): sheet.paste(im.resize(CELL, Image.LANCZOS), (n % GRID[0] * CELL[0], n // GRID[0] * CELL[1]))
    os.makedirs(SHEETS, exist_ok=True); sheet.save(f'{SHEETS}{name}.jpg', quality=90)

# --- Cups ---------------------------------------------------------------------------------
def coaster(k): k.node = 'FineCoaster'; k.lathe('slate_top', [(0, -.0055), (.050, -.0055), (.052, -.0035), (.052, -.0005), (.0515, 0), (0, 0)], (0, 0, 0), 24)
def inside(k, prof, c, sides=28, m='drink'): k.node = 'Drink'; k.lathe(m, prof, (0, 0, 0), sides, c)
def mug(k, c, r=.041, h=.088):
    """The handle points along z."""
    coaster(k); k.node = 'FineCup'
    k.lathe('ceramic', [(0, .002), (r * .80, .002), (r * .82, 0), (r * .88, 0), (r * .97, .006), (r, .014), (r, .06), (r, h - .003), (r - .0008, h - .0008), (r - .0020, h), (r - .0032, h - .0008), (r - .004, h - .003), (r - .004, .016), (r - .008, .010), (0, .009)], (0, 0, 0), 40, c)
    k.tube('ceramic', catmull([Z * (r * a) + Y * h * b for a, b in ((.95, .80), (1.28, .86), (1.62, .76), (1.70, .54), (1.52, .32), (1.22, .20), (.95, .20))], 4), .0052, 10, c)
    inside(k, [(0, .0095), (r - .0085, .0105), (r - .0045, .0165), (r - .0045, h - .001), (0, h - .001)], (.20, .085, .040), m='cocoa')
    k.node = 'Float'
    for j in range(5): a = j * 1.32; q = .012 + .009 * (j % 2); t = .25 * math.sin(a * 3); k.lathe('wax', [(0, -.005), (.0070, -.0045), (.0080, .0005), (.0068, .0050), (0, .0058)], (q * math.cos(a), 0, q * math.sin(a)), 12, (1.02, .98, .92), axis=np.array([norm(v3(1, -t, 0)), norm(v3(t, 1, .1)), norm(v3(0, -.1, 1))]))
def wine(k):
    k.node = 'FineCup'; tw.wine_glass(k, (0, 0, 0), .98, None, sides=32)
    inside(k, [(0, .0950), (.0165, .1005), (.0322, .1200), (.0380, .1475), (.0352, .1810), (.0302, .2065), (0, .2065)], (.30, .012, .035), 32)
def glass(k):
    """Spring water and two lumps of ice."""
    r, h = .036, .095; coaster(k); k.node = 'FineCup'; tw.tumbler(k, (0, 0, 0), r, h, sides=32)
    inside(k, [(0, .0105), (r * .86, .0108), (r * .985 - .0022, h - .002), (0, h - .002)], (.80, .86, .88), 32)
    k.node = 'Float'; A = np.linalg.qr(np.array([[1, .2, .1], [0, 1, .15], [.1, 0, 1]]))[0]; k.obox('ice', v3(-.012, -.006, .006), A, [.0105, .0105, .0105], .002); k.obox('ice', v3(.013, -.007, -.005), A[:, [1, 2, 0]], [.0105, .0105, .0105], .002)

# --- Books --------------------------------------------------------------------------------
def volume(k, name):
    b = next(q for q in data()['books'] if q['title'] == BOOKS[name]); t, h, d = b['t'], b['h'], b['d']; H = t / 2; hard = b['make'] != 'paper'; board = .0024 if hard else .0007; lip = .003 if hard else .0004; stuff = dict(cloth='cloth', leather='leather').get(b['make'], 'paper')
    c = np.array(b['colour']) / 255 / .62; c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4); page = np.array([1, .97, .90]) * .92; sx, sy, sw, sh = b['spine']; fr = b['front']; bulge = min(.17 * t, .0065) if hard else .0012
    top = lambda u: H * (1 - .24 * np.exp(-np.asarray(u, float) / (.05 * d)) - .10 * np.clip((np.asarray(u, float) / d - .80) / .20, 0, 1) ** 2)       # how high the open pages lie, from the gutter out
    U = np.r_[np.linspace(0, .22, 9), np.linspace(.32, 1, 9)] * (d - lip)
    for side, s in (('Left', 1), ('Right', -1)):
        k.node = side
        def quad(p, n, uv, tint): p = np.asarray(p, float) * [s, 1, 1]; n = v3(*n) * [s, 1, 1]; f = np.cross(p[1] - p[0], p[2] - p[0]) @ n > 0; k.add('books', p, [(0, 1, 2), (0, 2, 3)] if f else [(0, 2, 1), (0, 3, 2)], np.broadcast_to(n, (4, 3)), uv, tint)
        z0, z1 = -h / 2, h / 2
        # The board. The left one is the front, so it carries the printed title; shut, its head is still at the head.
        if s > 0 and fr: uv = [(fr[0] + q * fr[2], fr[1] + v * fr[3]) for q, v in ((0, 1), (1, 1), (1, 0), (0, 0))]; tint = None
        else: uv = swatch(stuff, [0, d, d, 0], [h, h, 0, 0]); tint = c
        quad([(0, 0, z0), (d, 0, z0), (d, 0, z1), (0, 0, z1)], -Y, uv, tint)
        quad([(d, 0, z0), (d, board, z0), (d, board, z1), (d, 0, z1)], X, swatch(stuff, [0, .002, .002, 0], [0, 0, h, h]), c * 1.05)
        for z, n in ((z0, -Z), (z1, Z)): quad([(0, 0, z), (d, 0, z), (d, board, z), (0, board, z)], n, swatch(stuff, [0, d, d, 0], [0, 0, .002, .002]), c)
        for x0, x1, a, e in ((d - lip, d, z0, z1), (0, d, z0, z0 + lip), (0, d, z1 - lip, z1)): quad([(x0, board, a), (x1, board, a), (x1, board, e), (x0, board, e)], Y, swatch('paper', [0, .01, .01, 0], [0, 0, .01, .01]), page)
        # Half the spine
        m = 4; q = np.linspace(0, .5, m + 1); V = np.array([(-math.sin(math.pi * u) * bulge * s, u * t, z) for z in (z0, z1) for u in q]); N = np.array([norm(v3(-1 * s, -math.cos(math.pi * u) * bulge * math.pi / t, 0)) for _ in (0, 1) for u in q])
        # Shut, the right half's part of the spine is the lower one, which is the back of the book.
        uu = q if s > 0 else 1 - q; UV = np.array([(sx + (1 - u if s < 0 else u) * 0 + u * sw, sy + sh * (1 - e)) for e in (0, 1) for u in uu]); j = np.arange(m); f = np.concatenate([np.stack([j, j + 1, j + m + 2], 1), np.stack([j, j + m + 2, j + m + 1], 1)]); f = f if (np.cross(V[f[0][1]] - V[f[0][0]], V[f[0][2]] - V[f[0][0]]) @ N[0]) > 0 else f[:, ::-1]; k.add('books', V, f, N, UV)
        # The block of pages: its fore-edge, head and tail
        e = d - lip; quad([(e, board, z0 + lip), (e, float(top(e)), z0 + lip), (e, float(top(e)), z1 - lip), (e, board, z1 - lip)], X, swatch('pages', np.array([0, 1, 1, 0]) * .19, np.array([0, 1, 1, 0]) * H * 3), page)
        for z, n in ((z0 + lip, -Z), (z1 - lip, Z)):
            P = [[(u, board, z) for u in U], [(u, float(y), z) for u, y in zip(U, top(U))]]
            for i in range(len(U) - 1): quad([P[0][i], P[0][i + 1], P[1][i + 1], P[1][i]], n, swatch('pages', np.array([0, .02, .02, 0]), np.array([0, 0, 1, 1]) * H * 3), page)
        # The page that shows
        k.node = 'Page' + side; G = np.array([[(s * u, float(y) + .0002, z) for u, y in zip(U, top(U))] for z in (z0 + lip, z1 - lip)]); u = U / U[-1]; du = np.gradient(top(U), U); N = np.array([norm(v3(-s * g, 1, 0)) for g in du]); u = 1 - u if s > 0 else u; j = np.arange(len(U) - 1); w = len(U); f = np.concatenate([np.stack([j, j + 1, j + w + 1], 1), np.stack([j, j + w + 1, j + w], 1)]); f = f[:, ::-1] if s > 0 else f
        V = G.reshape(-1, 3); f = f if (np.cross(V[f[0][1]] - V[f[0][0]], V[f[0][2]] - V[f[0][0]])[1]) > 0 else f[:, ::-1]; k.add('page_' + name, V, f, np.vstack([N, N]), np.array([(q, v) for v in (1, 0) for q in u]))
    # The page that is turning: flat here, bent by shaders/page.gdshader
    k.node = 'Leaf'; n = 16; e = d - lip; V = [(-e * i / n, 0, z) for z in (-h / 2 + lip, h / 2 - lip) for i in range(n + 1)]; j = np.arange(n); f = np.concatenate([np.stack([j, j + n + 2, j + 1], 1), np.stack([j, j + n + 1, j + n + 2], 1)]); k.add('page_' + name, V, f, np.broadcast_to(Y, (2 * n + 2, 3)), [(i / n, v) for v in (1, 0) for i in range(n + 1)])
    return dict(t=t, h=h, d=d, lip=lip, top=round(float(top(d * .4)), 5))
def rest(k):
    """Two books for hers to lie on, so that there is room under it for her fingers."""
    from library import book; B = {b['title']: b for b in data()['books']}; y = 0
    for i, (t, a) in enumerate((('Walden', .16), ('The Secret Garden', -.10))):
        b = B[t]; n = np.array([math.cos(a), 0, math.sin(a)]); l = np.array([-math.sin(a), 0, math.cos(a)]); P = np.array([.0, y, .0]) - l * b['h'] / 2 + n * b['d'] / 2; k.node = 'BooksRest'; book(k, b, P, np.array([Y, l, n]), True, True, False); y += b['t'] + .0004
    return y

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); want = sys.argv[1:]
    for n in BOOKS:
        if not want or n in want or 'pages' in want: set_pages(n)
    facts = {}
    for i, (n, fn) in enumerate(dict(mug_red=lambda k: mug(k, (.52, .16, .10)), mug_green=lambda k: mug(k, (.30, .40, .34)), wine=wine, glass=glass, **{'book_' + q: (lambda k, q=q: volume(k, q)) for q in BOOKS}, book_rest=rest).items()):
        k = Kit(400 + i); facts[n] = fn(k); k.touches = []; k.write(OUT + n + '.glb')
    print({n: v for n, v in facts.items() if v})
