"""Looks every line of books.txt up in the Open Library catalogue, and lists any title and
author it can't find together. Run by hand after adding books; needs the network."""
import sys, time, json, re, unicodedata, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
plain = lambda t: re.sub(r'[^a-z0-9 ]', '', unicodedata.normalize('NFKD', t).encode('ascii', 'ignore').decode().lower().replace('&', 'and').replace('-', ' '))
def look(line):
    kind, size, title, author = line.split('|'); q = urllib.parse.urlencode(dict(title=title, author=author.split(' & ')[0], limit=5, fields='title,author_name,first_publish_year,edition_count'))
    for wait in (0, 2, 5, 12):
        time.sleep(wait)
        try: r = json.load(urllib.request.urlopen(urllib.request.Request('https://openlibrary.org/search.json?' + q, headers={'User-Agent': 'asset-fetch/1.0'}), timeout=40)); break
        except Exception as e: r = None
    if r is None: return line, 'NO ANSWER'
    want, last = plain(title), plain(author.split(' & ')[0]).split()[-1]
    for d in r['docs']:
        got = plain(d['title'])
        if (want in got or got in want) and any(last in plain(a) for a in d.get('author_name', [])): return line, None
    return line, [(d['title'], d.get('author_name'), d.get('first_publish_year')) for d in r['docs'][:3]]
if __name__ == '__main__':
    lines = [l.strip() for l in open('books.txt', encoding='utf-8') if l.strip() and l[0] != '#']; pick = sys.argv[1:]; lines = [l for l in lines if not pick or any(p in l for p in pick)]
    seen = {}; [print('TWICE:', l) for l in lines if seen.setdefault(plain(l.split('|')[2]), l) is not l]
    with ThreadPoolExecutor(5) as ex: out = [r for r in ex.map(look, lines) if r[1]]
    for l, why in out: print(l, '->', why)
    print(len(lines), 'books,', len(out), 'not matched')
