"""Downloads the CC0 source files the pipeline needs from Poly Haven, and the
fonts from npm, into /opt/assets, checking each against its published checksum. What the person is made from
comes too, from MakeHuman and a pinned copy of the Carnegie Mellon captures, checked against the checksums below.
Only needed to rebuild textures, props or her from scratch: the results are already in the repository.

    python3 fetch_assets.py            # everything
    python3 fetch_assets.py --person   # only what she is made from
    python3 fetch_assets.py --check    # list what is missing, download nothing
"""
import concurrent.futures as cf, hashlib, json, os, sys, urllib.request

DEST = os.environ.get('ASSETS', '/opt/assets')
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

# What the person is built from (docs/ASSETS.md has the licences). Zips are unpacked: only the files under the
# folder named are kept, in /opt/assets/person/NAME
PERSON = {
    'mpfb': ('https://extensions.blender.org/download/sha256:c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad/add-on-mpfb-v2.0.18.zip',
        'c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad', 'data/'),
    'skins01': ('https://files1.makehumancommunity.org/asset_packs/skins01/skins01_cc0.zip',
        '7495ab99287053bd19ff1636114e64b608994d9f7437fea6cc75ea387f96dba9', 'skins/onlytheghosts_young_eurasian_female/')}
CAPTURES = 'https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/09a07f54f3bbb58797325f009282d0b2048a2871/data/{:03d}/{}.bvh'
CLIPS = {
    '08_09': '938c69eb38b69bb061fdd4919141ecb03c1f3d593d1a6040ec599ea25deb5940',
    '111_28': 'b44410be23d5895756b97960e0e40e78365f71a00ca4400edec6ea806d1a085d',
    '111_32': '92df8d8ced5d00cafe432dffbdda74f32dd7d466d31d2c7b32ccc464d9c687db',
    '113_21': '127c9364e77f6a8eb4197a4d58959f71758072a4db2f05e0360464aef16ce57a',
    '113_23': '2ff82f09544ee3d38d4ff6a6544a37e6d244b7f73a39a057d05088201871a9de',
    '136_23': '873fe10e924aac6bea10156670b1aafbdffd1d472bd6a2d5ae978c1d2570f9ec',
    '137_28': '10ee250f5676265860a4fa4bad8c5d74af7116c038f9fea998e1bbd7f4d395ad',
    '16_22': 'ad0f1cd8fb4c1d41adabd8c62128b3cdd7362eb99ec45c13ab1eb1befb552553',
    '35_22': '335c86754e24df60f8d39c55c7d9d293768b55f628825f496e7f61fb07da9801',
    '79_68': 'e0a6259d2301a7073024fb56e18ccc01dc843d61040d347ddae6f2a5c28abe25',
    '80_41': '536888eb134dd4c6a85167782ed475d41a1cfea0929e57b66d8e8b0173d3e3c5',
    '80_42': 'f13cf3525be61e65404a669379f21a58789527e73f3478c8737b99e57182e483',
    '81_01': 'af6ef168c2a87ed670a1855b6aa26584c4d1ec023631283c290fc08d227a3327',
    '81_18': 'd016a6352b7840a576d49a650f4845fd2885d26a6cab40d7c60a2bb92bab0260',
    '82_08': '5f3e7cbbd18456914f94f1e87d2da8515361e325467f86e06b0011ba201045de',
}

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

def sha(data, want, name):
    if hashlib.sha256(data).hexdigest() != want: raise ValueError('checksum mismatch: ' + name)
    return data

def fetch_person(name):
    import io, zipfile
    d = f'{DEST}/person/{name}'
    if os.path.exists(d): return 0
    if '--check' in sys.argv: return ['person/' + name]
    url, want, keep = PERSON[name]; data = sha(get(url), want, name); z = zipfile.ZipFile(io.BytesIO(data)); n = 0
    for m in z.namelist():
        # The add-on's folder may sit inside another one in the zip
        at = 0 if m.startswith(keep) else m.find('/' + keep) + 1
        if m.endswith('/') or '..' in m or not m[at:].startswith(keep): continue
        p = f'{d}.part/{m[at:]}'; os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(z.read(m)); n += 1
    if not n: raise ValueError('nothing under ' + keep + ' in ' + name)
    os.rename(d + '.part', d); return len(data)

def fetch_clip(name):
    p = f'{DEST}/person/bvh/{name}.bvh'
    if os.path.exists(p): return 0
    if '--check' in sys.argv: return ['person/bvh/' + name]
    data = sha(get(CAPTURES.format(int(name.split('_')[0]), name)), CLIPS[name], name); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(data); return len(data)

def fetch(job):
    if job[0] == 'person': return job[1], fetch_person(job[1])
    if job[0] == 'clip': return job[1], fetch_clip(job[1])
    if job[0] == 'font': return job[1], fetch_font(job[1], FONTS[job[1]])
    todo = [(e, p) for e, p in files(*job) if not os.path.exists(p)]
    if '--check' in sys.argv: return job[1], [os.path.relpath(p, DEST) for _, p in todo]
    return job[1], sum(save(e, p) for e, p in todo)

if __name__ == '__main__':
    jobs = [('hdri', i) for i in HDRI] + [('tex', i) for i in TEXTURES] + [('tex4k', i) for i in BOARDS_4K] + [('mod', i) for i in MODELS + FOLIAGE_SOURCES] + [('font', i) for i in FONTS]; bad = 0
    person = [('person', i) for i in PERSON] + [('clip', i) for i in CLIPS]; jobs = person if '--person' in sys.argv else jobs + person
    with cf.ThreadPoolExecutor(6) as pool:
        for f in cf.as_completed([pool.submit(fetch, j) for j in jobs]):
            try:
                name, r = f.result()
                if r: print(name, r)
            except Exception as e: bad += 1; print('FAILED', repr(e))
    print(len(jobs), 'assets checked,', bad, 'failed'); sys.exit(bad > 0)
