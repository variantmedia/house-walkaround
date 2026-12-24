"""Downloads the CC0 source files the pipeline needs from Poly Haven, and the
fonts from npm, into /opt/assets, checking each against its published checksum. Only needed to rebuild
textures or props from scratch: the results are already in the repository.

    python3 fetch_assets.py            # everything
    python3 fetch_assets.py --check    # list what is missing, download nothing
"""
import concurrent.futures as cf, hashlib, json, os, sys, urllib.request

DEST = '/opt/assets'
API = 'https://api.polyhaven.com/files/'
HDRI = ['evening_road_01_puresky']
TEXTURES = '''bark_brown_02 beige_wall_001 brown_leather caban curly_teddy_natural dark_wooden_planks
forest_ground_04 forest_leaves_02 long_white_tiles oak_veneer_01 pine_bark rock_face_03 rocky_terrain_02
rough_linen rough_wood sandstone_cracks stone_pathway walnut_veneer weathered_planks wood_floor_worn
worn_rock_natural_01'''.split()
# Cut into single floorboards, so they are fetched larger
BOARDS_4K = ['wood_floor', 'laminate_floor_02']
MODELS = '''ArmChair_01 Rockingchair_01 bar_chair_round_01 brass_candleholders carrot_cake ceramic_vase_01
chess_set dartboard dining_chair_02 electric_stove fancy_picture_frame_01 fancy_picture_frame_02 fern_02
food_apple_01 lantern_chandelier_01 mantel_clock_01 namaqualand_boulder_03 namaqualand_boulder_04
namaqualand_boulder_05 namaqualand_boulder_06 periwinkle_plant planter_box_02 pot_enamel_01 potted_plant_01
potted_plant_02 potted_plant_04 rock_moss_set_01 rock_moss_set_02 round_wooden_table_01 side_table_01
side_table_tall_01 sofa_02 sofa_03 tea_set_01 throw_pillows_01 tree_stump_01 vintage_cabinet_01
vintage_electric_kettle vintage_grandfather_clock_01 wicker_basket_01 wine_bottles_01 wooden_bowl_01
wooden_cutting_board'''.split()
# Open-licensed fonts for the book spines and labels (SIL OFL 1.1), packaged on npm with their licence
FONTS = {'eb-garamond': '0.4.3', 'playfair-display': '0.4.2', 'cinzel': '0.4.2', 'libre-baskerville': '0.4.3', 'josefin-sans': '0.4.2', 'abril-fatface': '0.4.1', 'oswald': '0.4.2', 'bebas-neue': '0.4.1',
    'im-fell-english-sc': '0.4.0', 'alfa-slab-one': '0.4.1', 'archivo-narrow': '0.4.2', 'bitter': '0.4.2', 'sniglet': '0.4.1', 'yeseva-one': '0.4.1', 'jost': '0.4.2', 'caveat': '0.4.2'}
# Only their leaf textures are used, to paint the foliage atlases
FOLIAGE_SOURCES = ['fir_sapling_medium', 'island_tree_02']

def get(url):
    for attempt in range(4):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'asset-fetch/1.0'}), timeout=120).read()
        except OSError as e:
            error = e
    raise error

def save(entry, path):
    if os.path.exists(path): return 0
    data = get(entry['url'])
    if hashlib.md5(data).hexdigest() != entry['md5']: raise ValueError('checksum mismatch: ' + path)
    os.makedirs(os.path.dirname(path), exist_ok=True); open(path, 'wb').write(data); return len(data)

def files(kind, i):
    """(entry, path) for each file of an asset."""
    f = json.loads(get(API + i))
    if kind == 'hdri': return [(f['hdri']['4k']['hdr'], f'{DEST}/hdri/{i}_4k.hdr')]
    if kind in ('tex', 'tex4k'): return [(f[k]['4k' if kind == 'tex4k' else '1k']['jpg'], f'{DEST}/{kind}/{i}/{s}.jpg') for k, s in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('arm', 'arm')) if k in f]
    g = f['gltf']['1k']['gltf']; d = f'{DEST}/mod/{i}'
    out = [(g, f'{d}/{i}.gltf')] + [(e, f'{d}/{p}') for p, e in g['include'].items()]
    return out + [(f[k]['1k']['png'], f'{d}/alpha/{k}.png') for k in f if 'alpha' in k.lower() or 'opacity' in k.lower()]

def fetch_font(name, version):
    import base64, io, tarfile
    d = f'{DEST}/fonts/{name}'
    if os.path.exists(d): return 0
    if '--check' in sys.argv: return ['fonts/' + name]
    i = json.loads(get(f'https://registry.npmjs.org/@expo-google-fonts/{name}/{version}'))['dist']; data = get(i['tarball'])
    if 'sha512-' + base64.b64encode(hashlib.sha512(data).digest()).decode() != i['integrity']: raise ValueError('checksum mismatch: ' + name)
    os.makedirs(d); t = tarfile.open(fileobj=io.BytesIO(data))
    for m in t.getmembers():
        if m.isfile() and m.name.endswith(('.ttf', 'LICENSE_FONT', 'LICENSE')): open(f'{d}/{os.path.basename(m.name)}', 'wb').write(t.extractfile(m).read())
    return len(data)

def fetch(job):
    if job[0] == 'font': return job[1], fetch_font(job[1], FONTS[job[1]])
    todo = [(e, p) for e, p in files(*job) if not os.path.exists(p)]
    if '--check' in sys.argv: return job[1], [os.path.relpath(p, DEST) for _, p in todo]
    return job[1], sum(save(e, p) for e, p in todo)

if __name__ == '__main__':
    jobs = [('hdri', i) for i in HDRI] + [('tex', i) for i in TEXTURES] + [('tex4k', i) for i in BOARDS_4K] + [('mod', i) for i in MODELS + FOLIAGE_SOURCES] + [('font', i) for i in FONTS]; bad = 0
    with cf.ThreadPoolExecutor(6) as pool:
        for f in cf.as_completed([pool.submit(fetch, j) for j in jobs]):
            try:
                name, r = f.result()
                if r: print(name, r)
            except Exception as e: bad += 1; print('FAILED', repr(e))
    print(len(jobs), 'assets checked,', bad, 'failed'); sys.exit(bad > 0)
