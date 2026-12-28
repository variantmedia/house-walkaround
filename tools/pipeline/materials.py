"""Writes materials/*.tres, texture import numpy as np
import settings and GLB import settings."""
import os, json, glob, math, re
import numpy as np
from layout import STEAM, FLOOR, ATTIC
from boards import WEAR_RECT
R = '../../'
def srgb(c): return tuple(12.92 * x if x <= .0031308 else 1.055 * x ** (1 / 2.4) - .055 for x in c)
def col(c, a=1.0): r = srgb(c); return f'Color({r[0]:.4f}, {r[1]:.4f}, {r[2]:.4f}, {a})'
def tres(name, cls, tex, props, ext=None):
    L = [f'[gd_resource type="{cls}" load_steps={len(tex) + 1 + (1 if ext else 0)} format=3]', '']
    if ext: L.append(f'[ext_resource type="Shader" path="res://shaders/{ext}.gdshader" id="s"]')
    ids = {}
    for k, p in tex.items(): ids[k] = f't{len(ids)}'; L.append(f'[ext_resource type="{'Texture3D' if '3d' in p else 'Texture2D'}" path="res://textures/{p}" id="{ids[k]}"]')
    L += ['', '[resource]']
    if ext: L.append('shader = ExtResource("s")'); L += [f'shader_parameter/{k} = ExtResource("{i}")' for k, i in ids.items()] + [f'shader_parameter/{k} = {v}' for k, v in props.items() if k != 'order'] + ([f"render_priority = {props['order']}"] if 'order' in props else [])
    else: L += [f'{k} = ExtResource("{i}")' for k, i in ids.items()] + [f'{k} = {v}' for k, v in props.items()]
    open(f'{R}materials/{name}.tres', 'w').write('\n'.join(L) + '\n')
def pbr(name, t, tile, tint=(1, 1, 1), nscale=1.0, rough=1.0, vc=True, **kw):
    """Tiled PBR material; tile is metres per repeat. Vertex tints were divided by 1.6 on export."""
    s = 1.6 if vc else 1.0; p = {'albedo_color': col([c * s for c in tint]), 'normal_enabled': 'true', 'normal_scale': nscale, 'uv1_scale': f'Vector3({1 / tile:.4f}, {1 / tile:.4f}, 1)'}
    if vc: p['vertex_color_use_as_albedo'] = 'true'
    p.update(kw); tres(name, 'ORMMaterial3D', {'albedo_texture': f'pbr/{t}_diff.jpg', 'normal_texture': f'pbr/{t}_nor.jpg', 'orm_texture': f'pbr/{t}_arm.jpg'}, p)
def plain(name, tint, rough=.5, metal=0., vc=True, **kw):
    s = 1.6 if vc else 1.0; p = {'albedo_color': col([c * s for c in tint]), 'roughness': rough, 'metallic': metal}
    if vc: p['vertex_color_use_as_albedo'] = 'true'
    p.update(kw); tres(name, 'StandardMaterial3D', {}, p)
def glow(name, c, energy, albedo=None, **kw): plain(name, albedo or c, .6, vc=False, emission_enabled='true', emission=col(c), emission_energy_multiplier=energy, **kw)

os.makedirs(R + 'materials', exist_ok=True)
pbr('stone', 'worn_rock_natural_01', 1.6, (1.12, 1.05, .93), 1.4); pbr('mortar', 'sandstone_cracks', 1.4, (.58, .50, .42)); pbr('reveal', 'worn_rock_natural_01', 1.6, (.8, .72, .62)); pbr('flagstone', 'worn_rock_natural_01', 1.3, (.86, .76, .66), 1.0)
pbr('paving', 'stone_pathway', 2.0, (1.12, 1.0, .88), 1.3)
pbr('shingle', 'weathered_planks', .9, (1.0, 1.02, 1.12), 1.2); pbr('roofdeck', 'dark_wooden_planks', 1.4, (.35, .32, .30)); pbr('timber', 'rough_wood', 1.3, (.74, .54, .40), 1.1)
pbr('boards', 'dark_wooden_planks', 1.5, (1.5, 1.12, .78)); pbr('cladding', 'weathered_planks', 1.6, (.8, .62, .48)); pbr('deckboards', 'dark_wooden_planks', 1.5, (1.25, .98, .74)); pbr('floorboards', 'wood_floor_worn', 1.7, (.66, .63, .58)); pbr('floorboards_dark', 'wood_floor_worn', 1.7, (.55, .42, .33))
tres('books', 'ORMMaterial3D', dict(albedo_texture='books/spines_diff.jpg', normal_texture='books/spines_nor.jpg', orm_texture='books/spines_orm.jpg'), dict(albedo_color='Color(1.0, 0.97, 0.92, 1)', vertex_color_use_as_albedo='true', normal_enabled='true', normal_scale=.7, texture_filter=5, texture_repeat='false'))
tres('floor_oak', 'ShaderMaterial', dict(diff_tex='floor/boards_diff.jpg', nor_tex='floor/boards_nor.jpg', arm_tex='floor/boards_arm.jpg', wear_tex='floor/wear_mask.png', noise_tex='patterns/noise.png'), dict(wear_rect='Vector4(%g, %g, %g, %g)' % (WEAR_RECT[0], WEAR_RECT[1], 1 / WEAR_RECT[2], 1 / WEAR_RECT[3]), storeys='Vector2(%g, %g)' % (FLOOR + .03, ATTIC - .05), tint='Color(0.93, 0.86, 0.765, 1)'), 'wood_floor')
pbr('walnut', 'walnut_veneer', 1.0, (.80, .66, .56), .6); pbr('oak', 'oak_veneer_01', 1.0, (1.0, .84, .66), .6); pbr('door_wood', 'rough_wood', 1.4, (.95, .62, .40), .7); pbr('plaster', 'beige_wall_001', 2.0, (1.0, .90, .76)); pbr('tiles', 'long_white_tiles', .7, (.95, .92, .84))
pbr('linen', 'rough_linen', .5, (.95, .84, .70), .8); pbr('canvas', 'caban', .5, (.98, .90, .78), .5); pbr('wool', 'curly_teddy_natural', .35, (1.05, 1.0, .92)); pass
pbr('leather', 'brown_leather', .6, (.7, .5, .4)); pbr('bark', 'bark_brown_02', .5, (.8, .6, .45)); pbr('bark_oak', 'bark_brown_02', 1.0, (.72, .62, .54), 1.5); pbr('bark_pine', 'pine_bark', 1.0, (.72, .60, .54), 1.2); pbr('soil', 'forest_ground_04', .8, (.42, .34, .28))
plain('iron', (.028, .026, .025), .48, .75); plain('steel', (.32, .33, .34), .38, .9); plain('steel_brushed', (.46, .46, .47), .3, .95); plain('chrome', (.7, .7, .72), .1, 1.); plain('brass', (.62, .42, .17), .28, 1.); plain('copper', (.30, .17, .11), .45, .85); plain('lead', (.16, .17, .19), .55, .6)
plain('paint', (1, 1, 1), .42); plain('plastic', (.012, .012, .014), .35); plain('ceramic', (.86, .83, .77), .16); plain('ball', (.95, .95, .95), .06); plain('soot', (.022, .019, .017), .95); plain('book', (1, 1, 1), .62); plain('gilt', (.75, .55, .22), .35, .9); plain('wax', (.95, .88, .72), .5); plain('felt', (.035, .20, .10), .95); plain('rose_stem', (1, 1, 1), .7)
plain('sign_gilt', (.95, .74, .40), .38, metallic=.35, emission_enabled='true', emission=col((1., .66, .28)), emission_energy_multiplier=.10)
plain('flume', (.74, .60, .43), .14, clearcoat_enabled='true', clearcoat=.6, clearcoat_roughness=.06, cull_mode=2)
A = dict(transparency=1); plain('glass', (.55, .62, .66), .03, 0, False, **A); 
def alpha(name, c, a, **kw): p = {'albedo_color': col(c, a), 'transparency': 1, **kw}; tres(name, 'StandardMaterial3D', {}, p)
alpha('glass', (.50, .56, .60), .05, roughness=.02, metallic_specular=.6); tres('glassware', 'ShaderMaterial', {}, dict(order=1), 'glass'); alpha('lantern_glass', (1., .72, .38), .20, roughness=.12, cull_mode=2, emission_enabled='true', emission=col((1., .46, .14)), emission_energy_multiplier=.55)
glow('bulb', (1., .56, .22), 8.); glow('string_bulb', (1., .50, .17), 11.); pass; glow('lamp_pool', (.70, 1., .92), 9.); glow('lamp_small', (1., .4, .1), 3.); pass
tres('weathered', 'StandardMaterial3D', dict(albedo_texture='pbr/oak_veneer_01_diff.jpg', normal_texture='pbr/oak_veneer_01_nor.jpg'), dict(albedo_color=col([c * 1.6 for c in (.70, .68, .64)]), vertex_color_use_as_albedo='true', roughness=.80, normal_enabled='true', normal_scale=1.3)); pbr('awning', 'caban', .5, (.98, .90, .78), .4, cull_mode=0, backlight_enabled='true', backlight=col((.50, .40, .26)))
plain('peel', (1, 1, 1), .42, metallic_specular=.35); plain('crust', (1, 1, 1), .78); plain('cork', (.52, .36, .22), .9); plain('foil', (1, 1, 1), .34, .35); tres('liquor', 'ShaderMaterial', {}, {}, 'liquor')
tres('bottle_glass', 'ShaderMaterial', {}, dict(order=1, tinted=1., body=.04, edge_dark=.42), 'glass'); tres('labels', 'StandardMaterial3D', {'albedo_texture': 'bar/labels_diff.jpg'}, dict(roughness=.62, texture_filter=5))
tres('rug', 'StandardMaterial3D', {'albedo_texture': 'patterns/rug_diff.jpg'}, dict(roughness=.96, albedo_color=col((.95, .9, .85)))); tres('stripe', 'StandardMaterial3D', {'albedo_texture': 'patterns/stripe_diff.jpg'}, dict(roughness=.9, uv1_scale='Vector3(3, 3, 1)')); pass
for n in ('rug_wool', 'rug_runner', 'jute', 'prints'): tres(n, 'StandardMaterial3D', {'albedo_texture': f'patterns/{n}_diff.jpg'}, dict(roughness=.96 if n != 'prints' else .55, metallic_specular=.2))
tres('quilt', 'StandardMaterial3D', {'albedo_texture': 'patterns/quilt_diff.jpg', 'normal_texture': 'patterns/quilt_nor.jpg'}, dict(roughness=.95, normal_enabled='true', normal_scale=.8, cull_mode=2)); plain('mirror', (.80, .80, .78), .03, 1., vc=False)
tres('gravel', 'StandardMaterial3D', {'albedo_texture': 'patterns/gravel_diff.jpg', 'normal_texture': 'patterns/gravel_nor.jpg'}, dict(roughness=.95, normal_enabled='true', normal_scale=1.2, uv1_scale='Vector3(1.6, 1.6, 1)'))
pbr('ashlar', 'worn_rock_natural_01', 1.9, (.86, .80, .72), .8); plain('terracotta', (.50, .25, .14), .8)
tres('campfire', 'ShaderMaterial', dict(noise_tex='water/noise3d.png'), dict(order=4), 'fire/campfire')
# Shader materials
N = 'patterns/noise.png'; WN = 'patterns/water_nor.png'
tres('pool_tile', 'ShaderMaterial', dict(diff_tex='patterns/pool_tile_diff.jpg', nor_tex='patterns/pool_tile_nor.jpg', arm_tex='patterns/pool_tile_arm.jpg', caustic_tex='patterns/caustics.png'), dict(caustic_strength=.75), 'pool_tile')
WS = json.load(open('build_water.json')); V4 = lambda rows: 'PackedVector4Array(%s)' % ', '.join('%.4g, %.4g, %.4g, %.4g' % tuple(r) for r in rows); (TX, TZ), WT = WS['tub'], dict(normal_tex=WN, foam_tex='water/foam.png')
JETS = [(TX + .72 * math.cos(math.radians(a)), TZ + .72 * math.sin(math.radians(a)), .30, 1.) for a in (60, 120, 180, 240, 300)] + [(TX - .05, TZ, .42, .8)]
tres('pool_water', 'ShaderMaterial', WT, dict(order=-2, foam_scale=1.6, lamps=V4([(*q, 1.) for q in WS['pool_lights']])), 'pool_water')
tres('tub_water', 'ShaderMaterial', WT, dict(order=-2, lamps=V4([(TX, .02, TZ, .8)]), jets=V4(JETS), aeration=1.3, ripple_scale=1.1, ripple_strength=.10, foam_scale=2.2, refraction=.30), 'pool_water')
tres('waterfall', 'ShaderMaterial', dict(noise_tex=N, streak_tex='water/streaks.png'), {}, 'waterfall'); tres('slide_fall', 'ShaderMaterial', dict(noise_tex=N, streak_tex='water/streaks.png'), dict(raggedness=.86, glow=.05), 'waterfall')
import slidestart as SS
tres('start_water', 'ShaderMaterial', dict(noise_tex=N, normal_tex=WN, caustic_tex='patterns/caustics.png', foam_tex='water/foam.png'), dict(order=-2, jets=V4([(p[0], p[2], *(lambda d: d / np.linalg.norm(d))(SS.nozzle(i)[1][[0, 2]])) for i, p in enumerate(SS.LANDS)])), 'start_water')
from bar import MIRROR
from touches import HALL_MIRROR
L_ = dict(diff_tex='pbr/rough_linen_diff.jpg', nor_tex='pbr/rough_linen_nor.jpg')
tres('flame', 'ShaderMaterial', {}, {}, 'flame'); tres('lampshade', 'ShaderMaterial', dict(weave_tex=L_['diff_tex']), {}, 'lampshade'); tres('curtain', 'ShaderMaterial', L_, {}, 'curtain'); tres('tv_screen', 'ShaderMaterial', dict(view_tex='patterns/tv_diff.jpg'), {}, 'television')
tres('motes', 'ShaderMaterial', {}, {}, 'motes'); tres('wisp', 'ShaderMaterial', dict(noise_tex=N), {}, 'wisp'); tres('fairy', 'ShaderMaterial', {}, {}, 'fairy'); tres('prints_b', 'StandardMaterial3D', {'albedo_texture': 'patterns/prints_b_diff.jpg'}, dict(roughness=.55, metallic_specular=.2))
tres('hall_mirror', 'ShaderMaterial', dict(room_tex='patterns/hall_mirror.jpg', noise_tex=N), dict(eye='Vector3(%g, %g, %g)' % HALL_MIRROR, room_depth=4.6, brightness=.80, foxing=.35), 'bar_mirror')
tres('bar_mirror', 'ShaderMaterial', dict(room_tex='bar/mirror.jpg', noise_tex=N), dict(eye='Vector3(%g, %g, %g)' % MIRROR), 'bar_mirror')
tres('bar_top', 'ShaderMaterial', dict(diff_tex='pbr/walnut_veneer_diff.jpg', nor_tex='pbr/walnut_veneer_nor.jpg', arm_tex='pbr/walnut_veneer_arm.jpg', noise_tex=N), {}, 'bar_top')
alpha('ice', (.55, .60, .63), .38, roughness=.06, metallic_specular=.8); plain('foam', (.62, .62, .62), .9); pbr('slate_top', 'worn_rock_natural_01', .9, (.19, .205, .27), .5); glow('shelf_strip', (1., .60, .28), 3.2)
tres('damp', 'ShaderMaterial', dict(noise_tex=N), {}, 'damp'); tres('wet_print', 'ShaderMaterial', {}, {}, 'wet_print'); tres('drink', 'ShaderMaterial', dict(noise_tex=N), {}, 'drink'); tres('cocoa', 'ShaderMaterial', dict(noise_tex=N), dict(cloudy=1.0), 'drink'); [tres('page_' + n, 'ShaderMaterial', dict(sheet=f'pages/{n}.jpg'), {}, 'page') for n in ('willows', 'pride', 'april')]; plain('rubber', (1, 1, 1), .86); plain('pipe', (1, 1, 1), .32)
tres('slide_water', 'ShaderMaterial', dict(noise_tex=N, normal_tex=WN, caustic_tex='patterns/caustics.png', streak_tex='water/streaks.png', foam_tex='water/foam.png'), dict(order=-1), 'slide_water')
for n, d in STEAM.items(): tres(n, 'ShaderMaterial', dict(noise_tex='water/noise3d.png'), dict({k: col(v) if k == 'lamp_color' else v for k, v in d.items()}, order=3, half_size='Vector3(%g, %g, %g)' % d['half_size']), 'water/steam')
N3 = dict(noise_tex='water/noise3d.png'); CH = dict(char_mask='fire/char_mask.png', char_nor='fire/char_nor.png', bark_diff='pbr/bark_brown_02_diff.jpg', bark_nor='pbr/bark_brown_02_nor.jpg', **N3)
tres('fire_log', 'ShaderMaterial', CH, {}, 'fire/fire_log'); tres('fire_coal', 'ShaderMaterial', CH, dict(coal=1.0, ember_energy=1.7, ashen=.75), 'fire/fire_log'); tres('flames', 'ShaderMaterial', N3, dict(order=4), 'fire/flames')
for q, base in (('pit_log', dict(firelit=2.6)), ('pit_coal', dict(coal=1.0, ember_energy=1.7, ashen=.15, ashen_edge=.85))): tres(q, 'ShaderMaterial', CH, base, 'fire/fire_log')
tres('pit_flames', 'ShaderMaterial', N3, dict(order=4, half_size='Vector3(0.7, 0.85, 0.7)', open_edges=1.0, brightness=10.0, smoke_density=7.0), 'fire/flames'); tres('pit_brick', 'ShaderMaterial', dict(diff_tex='pbr/worn_rock_natural_01_diff.jpg', nor_tex='pbr/worn_rock_natural_01_nor.jpg', **N3), {}, 'fire/firebrick')
tres('firebrick', 'ShaderMaterial', dict(diff_tex='pbr/worn_rock_natural_01_diff.jpg', nor_tex='pbr/worn_rock_natural_01_nor.jpg', **N3), {}, 'fire/firebrick'); tres('ember', 'ShaderMaterial', {}, dict(order=5), 'fire/ember'); tres('ash_flake', 'ShaderMaterial', {}, dict(order=5, ash=1.0, energy=4.0), 'fire/ember')
tres('droplet', 'StandardMaterial3D', dict(albedo_texture='water/drop.png'), dict(transparency=1, cull_mode=2, vertex_color_use_as_albedo='true', roughness=.15, metallic_specular=.6, diffuse_mode=1, backlight_enabled='true', backlight=col((.6, .75, .75)), render_priority=1))
tres('terrain', 'ShaderMaterial', dict(mask_tex='terrain/mask.png', grass_d='pbr/rocky_terrain_02_diff.jpg', grass_n='pbr/rocky_terrain_02_nor.jpg', forest_d='pbr/forest_leaves_02_diff.jpg', forest_n='pbr/forest_leaves_02_nor.jpg', soil_d='pbr/forest_ground_04_diff.jpg', soil_n='pbr/forest_ground_04_nor.jpg', path_d='pbr/stone_pathway_diff.jpg', path_n='pbr/stone_pathway_nor.jpg', path_arm='pbr/stone_pathway_arm.jpg', rock_d='pbr/rock_face_03_diff.jpg', noise_tex=N), dict(mask_rect='Vector4(-45, -35, 0.0111111, 0.0111111)', path_tint=col((1.12, 1.0, .88)), grass_tint=col((.50, .74, .34))), 'terrain')
tres('mountains', 'ShaderMaterial', dict(noise_tex=N), {}, 'mountains'); tres('mist', 'ShaderMaterial', dict(noise_tex=N), {}, 'mist'); tres('sky', 'ShaderMaterial', dict(panorama='sky/dusk_panorama.png', moon_tex='sky/moon.png'), {}, 'sky')
def leaf(name, atlas, nor, a, b, **kw): tres(name, 'ShaderMaterial', dict(albedo_tex=f'foliage/{atlas}_diff.png', **({'normal_tex': f'foliage/{nor}_nor.jpg'} if nor else {})), dict(tint=col(a), tint_b=col(b), **kw), 'plants/leaf')
leaf('fir', 'fir', 'fir', (.70, .85, .72), (.95, 1.0, .80), brightness=1.0, bough_amp=.13, leaf_amp=.03, underside=.15, translucency=.2); leaf('fir_far', 'fir_card', None, (.78, .92, .86), (.95, 1.05, .92), brightness=1.15, cutoff=.4)
WIDE, TALL = (5.894 / 15, 4.776 / 11, 4.105 / 7, 3.644 / 13), (15.377 / 15, 11.277 / 11, 7.176 / 7, 11.029 / 13)   # as impostor.sheets() reports them, over each tree's height
FIR = dict(tint=col((.62, .92, .95)), tint_b=col((.90, 1.0, .88)))
tres('fir_fine', 'ShaderMaterial', dict(albedo_tex='foliage/fir_diff.png', normal_tex='foliage/fir_nor.jpg'), dict(FIR, brightness=2.2, bough_amp=.13, leaf_amp=.03), 'plants/fir_fine')
tres('fir_turn', 'ShaderMaterial', dict(albedo_tex='foliage/fir_turn_diff.png', form_tex='foliage/fir_turn_form.png'), dict(FIR, brightness=2.2, wide='Vector4(%.4f, %.4f, %.4f, %.4f)' % WIDE, tall='Vector4(%.4f, %.4f, %.4f, %.4f)' % TALL), 'plants/fir_turn')
tres('wood_mist', 'ShaderMaterial', dict(noise_tex=N), dict(turns='true', soft=2.5, near='Vector2(9.0, 24.0)', density=.42), 'mist')
leaf('leaf_warm', 'leaves', 'leaves', (.80, .85, .60), (1.1, 1.0, .62), brightness=.95, bough_amp=.20, leaf_amp=.045, translucency=.5); leaf('leaf_green', 'leaves', 'leaves', (.85, 1.0, .8), (1.15, 1.1, .8), brightness=1.25, bough_amp=.022, leaf_amp=.016, gloss=.30, translucency=.4); leaf('lavender', 'lavender', None, (.80, .82, .70), (.72, .76, .74), brightness=.62, bough_amp=.030, leaf_amp=.010, underside=0., translucency=.4)
tres('rose', 'ShaderMaterial', {}, dict(petal='true', whole='true', tint=col((.92, .27, .33)), tint_b=col((.98, .44, .42)), brightness=.72, translucency=.45, bough_amp=.030), 'plants/solid'); tres('grass_blade', 'ShaderMaterial', {}, dict(tint=col((.050, .092, .022)), tint_b=col((.095, .135, .036)), brightness=1.0, translucency=.22, bough_amp=.008), 'plants/solid')
# Houseplants: every leaf comes from one sheet
HL = dict(albedo_tex='foliage/house_diff.png', normal_tex='foliage/house_nor.jpg')
for n, kw in (('house_leaf', dict(gloss=.62, translucency=.55, normal_depth=.8)), ('house_soft', dict(gloss=.18, translucency=.50, normal_depth=1.))): tres(n, 'ShaderMaterial', HL, dict(tint=col((1.04, .97, .92)), tint_b=col((1.14, 1.0, .84)), brightness=1.40, bough_amp=.030, leaf_amp=.020, **kw), 'plants/leaf')
tres('cabbage_leaf', 'ShaderMaterial', HL, dict(tint=col((1.9, 1.35, 2.1)), tint_b=col((2.6, 1.6, 2.4)), brightness=2.8, bough_amp=.006, leaf_amp=.004, gloss=.35, translucency=.35), 'plants/leaf')
tres('house_hang', 'ShaderMaterial', {}, dict(rigid='true', rough=.55), 'plants/solid')
# Trunks that move with their leaves, and planted boxes whose colours are painted on
for n, t, c, d in (('trunk_oak', 'bark_brown_02', (.72, .62, .54), 1.5), ('trunk_pine', 'pine_bark', (.72, .60, .54), 1.2)): tres(n, 'ShaderMaterial', dict(diff_tex=f'pbr/{t}_diff.jpg', nor_tex=f'pbr/{t}_nor.jpg', arm_tex=f'pbr/{t}_arm.jpg'), dict(tint=col(c), normal_depth=d, bough_amp=.20 if n == 'trunk_oak' else .13), 'plants/bark')
tres('trunk_pine_fine', 'ShaderMaterial', dict(diff_tex='pbr/pine_bark_diff.jpg', nor_tex='pbr/pine_bark_nor.jpg', arm_tex='pbr/pine_bark_arm.jpg'), dict(tint=col((.95, .85, .80)), normal_depth=1.2, bough_amp=.13), 'plants/bark_fine')
tres('planted', 'ShaderMaterial', {}, dict(petal='true', rigged='false', bough_amp=.018, translucency=.3), 'plants/solid')
# Poly Haven models
sizes = {}
for f in sorted(glob.glob('build_ph_*.json')):
    d = json.load(open(f)); sizes.update(d['sizes'])
    for n, m in d['mats'].items():
        if not all(os.path.exists(R + 'textures/ph/' + x) for k, x in m['tex'].items() if not (k == 'arm' and n.endswith('_glass'))): continue   # source no longer used
        t = {}; p = {}; T = m['tex']; g = m.get('glass') or n.endswith('_glass')
        if 'diff' in T: t['albedo_texture'] = 'ph/' + T['diff']
        else: p['albedo_color'] = col(m.get('color', (.8, .8, .8)))
        if 'nor' in T: t['normal_texture'] = 'ph/' + T['nor']; p['normal_enabled'] = 'true'
        if 'arm' in T:
            if m.get('rough_only'): t['roughness_texture'] = 'ph/' + T['arm']
            else: t['ao_texture'] = t['roughness_texture'] = t['metallic_texture'] = 'ph/' + T['arm']; p.update(ao_enabled='true', ao_texture_channel=0, roughness_texture_channel=1, metallic_texture_channel=2, metallic=1.0)
        else: p['roughness'] = round(m.get('rough', .6), 3); p['metallic'] = round(m.get('metal', 0), 3)
        if m['alpha']: p.update(transparency=2, alpha_scissor_threshold=.45, cull_mode=2, backlight_enabled='true', backlight=col((.12, .16, .06)))
        if g: p.update(transparency=1); p['albedo_color'] = col((.30, .34, .26) if 'wine' in n else (.8, .85, .9), .72 if 'wine' in n else .12); p['roughness'] = .05; t.pop('roughness_texture', 0); t.pop('metallic_texture', 0); t.pop('ao_texture', 0); p.pop('metallic', 0); p.pop('ao_enabled', 0)
        if 'flame' in n or n.endswith('_lamp'): p.update(emission_enabled='true', emission=col((1, .55, .2)), emission_energy_multiplier=6.)
        if 'boulder' in n: p['albedo_color'] = col((.62, .60, .60))
        if 'rock_moss' in n: p['albedo_color'] = col((.72, .72, .70))
        if n == 'ph_electric_stove': p['albedo_color'] = col((.86, .84, .76))
        if n in ('ph_fern_02', 'ph_periwinkle_plant', 'ph_potted_plant_04', 'ph_potted_plant_01_leaves', 'ph_potted_plant_02_leaves'):
            k_ = 1.15 if n == 'ph_fern_02' else 1.; tres(n, 'ShaderMaterial', dict(albedo_tex=t['albedo_texture'], normal_tex=t['normal_texture']), dict(rigged='false', tint=col((k_, k_, k_)), tint_b=col((1.1 * k_, 1.03 * k_, .85 * k_)), bough_amp=.020, leaf_amp=.012, gloss=.25, underside=.2, translucency=.4, cutoff=.45), 'plants/leaf'); continue
        tres(n, 'StandardMaterial3D', t, p)
json.dump(sizes, open('build_sizes.json', 'w'))
# Import settings: Godot fills in the remaining defaults
for f in glob.glob(R + 'textures/**/*.*', recursive=True):
    if f.endswith('.import'): continue
    rel = f[len(R):]; nor = '_nor' in f; lossless = 'mask' in f or 'panorama' in f or '_field' in f
    if '3d' in f:
        if not os.path.exists(f + '.import'): open(f + '.import', 'w').write(f'[remap]\n\nimporter="3d_texture"\ntype="CompressedTexture3D"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\ncompress/mode=0\ncompress/channel_pack=1\nmipmaps/generate=false\nslices/horizontal=8\nslices/vertical=8\n')
        continue
    if not os.path.exists(f + '.import'): open(f + '.import', 'w').write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\ncompress/mode={0 if lossless else 2}\ncompress/normal_map={1 if nor else 2}\nmipmaps/generate={"false" if "panorama" in f or "_field" in f else "true"}\ndetect_3d/compress_to=0\n')
for f in glob.glob(R + 'models/**/*.glb', recursive=True):
    rel = f[len(R):]
    if not os.path.exists(f + '.import'): open(f + '.import', 'w').write(f'[remap]\n\nimporter="scene"\ntype="PackedScene"\n\n[deps]\n\nsource_file="res://{rel}"\n\n[params]\n\nmeshes/ensure_tangents=true\nmeshes/generate_lods=true\nmeshes/create_shadow_meshes=true\nmeshes/light_baking=1\nanimation/import=false\nimport_script/path="res://tools/post_import.gd"\n')
print(len(os.listdir(R + 'materials')), 'materials')
