"""Writes the native Godot scenes: cottage, annex, pool, garden and main.

Re-running overwrites those scenes, so after hand edits in the Godot editor
either stop using this script or carry the edits over here."""
import glob, json, math, os, struct
import numpy as np
from kit import Kit, X, Y, Z
from layout import *
from tscn import Scene, Raw, V3, col, xf, path, rot, ROOT
from botany import HOUSE
os.chdir(os.path.dirname(os.path.abspath(__file__)))
W = json.load(open('build_water.json'))
WARM, AMBER, FIRE = col(1, .80, .56), col(1, .74, .46), col(1, .52, .20)
def bounds(p):
    b = open(os.path.join(ROOT, p), 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); A = [j['accessors'][q['attributes']['POSITION']] for m in j['meshes'] for q in m['primitives']]
    return np.min([a['min'] for a in A], 0), np.max([a['max'] for a in A], 0)
def tiles(p, node):
    """Names of the pieces a node was split into."""
    b = open(os.path.join(ROOT, p), 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; return [m['name'] for m in json.loads(b[20:20 + n])['meshes'] if m['name'] == node or m['name'].startswith(node + '_')]
def has(p): return os.path.exists(os.path.join(ROOT, p))
def model(n): p = f'models/props/{n}.glb'; return p if has(p) else f'models/ph/{n.lower()}.glb'

class Set(Scene):
    """Scene with set-dressing helpers."""
    def put(s, n, pos, yaw=0, scale=1.0, parent='.', solid=None, name=None, pitch=0, roll=0):
        p = model(n); s.inst(name or n.title().replace('_', ''), p, parent, transform=xf(pos, yaw, pitch, roll, scale))
        if solid is None: solid = '/ph/' in p and s.big(p, scale)
        if solid:
            lo, hi = bounds(p); lo, hi = lo * scale, hi * scale
            if isinstance(solid, (int, float)) and not isinstance(solid, bool): hi = np.array([hi[0], solid, hi[2]])
            c = (lo + hi) / 2; B = np.array(rot(yaw)); s.block((n + 'Body'), np.array(pos) + B @ c, (hi - lo) * [.92, 1, .92], yaw, parent)
    def big(s, p, k): lo, hi = bounds(p); d = (hi - lo) * k; return max(d[0], d[2]) > .34 and d[1] > .4
    def block(s, n, c, size, yaw=0, parent='.', surface='wood'):
        b = s.node(n, 'StaticBody3D', parent, transform=xf(c, yaw)); s.nodes[-1][1]['metadata/surface'] = Raw(f'&"{surface}"'); s.node('Shape', 'CollisionShape3D', b, shape=s.make('BoxShape3D', size=V3(*size)))
    def omni(s, n, pos, energy, reach, color=WARM, parent='.', shadow=None, mask=None, spec=.4, atten=1.0, size=.05, fade=None, script=None):
        k = dict(transform=xf(pos), light_color=color, light_energy=float(energy), light_specular=float(spec), light_size=0.0, omni_range=float(reach), omni_attenuation=float(atten))
        if fade: k |= dict(distance_fade_enabled=True, distance_fade_begin=float(fade), distance_fade_length=8.0)
        if mask: k['light_cull_mask'] = mask
        if script: k['script'] = s.res(script)
        if shadow is not None:
            k |= {'shadow_bias': .06, 'shadow_blur': 1.6, 'metadata/rank': shadow}
            # From the next room nobody sees a lamp's shadows, so they stop being drawn there
            k = dict(distance_fade_enabled=True, distance_fade_begin=90.0, distance_fade_length=2.0, distance_fade_shadow=6.0) | k
            if mask == INSIDE: k['shadow_caster_mask'] = 4      # the furniture and the shell of the house, not the garden
        return s.node(n, 'OmniLight3D', parent, ['shadow_lamp'] if shadow is not None else None, **k)
    def spot(s, n, pos, energy, reach, angle, pitch=-90, yaw=0, color=WARM, shadow=None, parent='.', mask=None, atten=1.0):
        k = dict(transform=xf(pos, yaw, pitch), light_color=color, light_energy=float(energy), light_specular=.4, spot_range=float(reach), spot_attenuation=float(atten), spot_angle=float(angle), spot_angle_attenuation=.7)
        if mask: k['light_cull_mask'] = mask
        if shadow is not None: k |= {'shadow_bias': .05, 'shadow_blur': 1.4, 'metadata/rank': shadow}
        return s.node(n, 'SpotLight3D', parent, ['shadow_lamp'] if shadow is not None else None, **k)
    def area(s, n, pos, size, script, yaw=0, off=(0, 0, 0), parent='.', **props):
        a = s.node(n, 'Area3D', parent, transform=xf(pos, yaw), collision_layer=2, collision_mask=0, monitoring=False, script=s.res(script), **props)
        s.node('Shape', 'CollisionShape3D', a, transform=xf(off), shape=s.make('BoxShape3D', size=V3(*size))); return a
    def plant(s, n, pos, yaw=0, scale=1., airy=0.):
        """A houseplant. airy: how much of the garden's wind reaches it."""
        _, how, root, top, hz, damp, pot, reach = HOUSE[n]; d = s.node('Plant' + n.title().replace('_', ''), 'Node3D', transform=xf(pos, yaw, 0, 0, scale), script=s.res('scripts/world/house_plant.gd'), root_height=float(root), height=float(top - root if how == 'pot' else top), hz=float(hz / math.sqrt(scale)), damping=float(damp), hanging=how == 'hook', exposure=float(airy), spread=float(reach))
        s.inst('Model', f'models/houseplants/{n}.glb', d)
        if pot: b = s.node('Pot', 'StaticBody3D', d, transform=xf((0, pot[1] / 2, 0))); s.nodes[-1][1]['metadata/surface'] = Raw('&"stone"'); s.node('Shape', 'CollisionShape3D', b, shape=s.make('CylinderShape3D', radius=float(pot[0]), height=float(pot[1])))
        c, size = ((0, -.35 - top * .25, 0), (reach * 1.7, top * .75, reach * 1.7)) if how == 'hook' else ((0, -.10, reach * .5), (reach * 2, .75, reach * 1.3)) if how == 'trail' else ((0, (root + top) / 2, 0), (reach * 1.5, top - root, reach * 1.5))
        s.area('Leaves', c, size, 'scripts/world/plant_touch.gd', parent=d)
    def grow(s, n, pos, yaw=0, scale=1., root=.2, top=.6, hz=1.6, reach=.2, airy=0., solid=True, touch=True):
        """A prop with something growing in it, such as a vase of stems."""
        d = s.node('Plant' + n.title().replace('_', ''), 'Node3D', transform=xf(pos, yaw, 0, 0, scale), script=s.res('scripts/world/house_plant.gd'), root_height=float(root), height=float(top - root), hz=float(hz), damping=.13, exposure=float(airy), spread=float(reach)); s.inst('Model', model(n), d)
        if touch: s.area('Leaves', (0, (root + top) / 2, 0), (reach * 1.6, top - root, reach * 1.6), 'scripts/world/plant_touch.gd', parent=d)
    def lamp(s, pos, base='table_lamp', reach=4.2, energy=1.5, shadow=None, lit=True, yaw=0, mask=None):
        """Lamp base, switchable shade and light."""
        root = s.node('Lamp', 'Node3D', transform=xf(pos, yaw)); s.inst('Base', model(base), root); h = 0.96 if base == 'floor_lamp' else 0.0
        s.inst('Shade', model('lamp_shade'), root, transform=xf((0, h, 0))); s.omni('Light', (0, h + .43, 0), energy, reach, WARM, root, shadow, mask)
        a = s.area('Switch', (0, h + .3, 0), (.42, .7, .42), 'scripts/world/lamp.gd', parent=root, light_path=path('../Light'), shade_path=path('../Shade/Mesh'), lit=lit)
        s.sound('Sound', 'audio/click.wav', (0, 0, 0), -8, 6, parent=a, loop=False)
    def seat(s, pos, face, size=(.8, .9, .8), off=(0, -.45, 0), label='Sit', limit=2.2, exit=None):
        """face: yaw in degrees of the direction looked at, measured like prop yaw (0 = +Z)."""
        s.area('Seat', pos, size, 'scripts/world/seat.gd', face + 180, off, label=label, look_limit=limit, exit_offset=V3(*exit) if exit else None)
    def sound(s, n, f, pos, db, reach, bus='Effects', parent='.', unit=3.0, loop=True):
        return s.node(n, 'AudioStreamPlayer3D', parent, transform=xf(pos), stream=s.res(f), volume_db=float(db), unit_size=float(unit), max_distance=float(reach), bus=Raw(f'&"{bus}"'), autoplay=loop)
    def probe(s, n, c, size, interior=True, ambient=(1, .80, .58), energy=.16, intensity=.8):
        s.node(n, 'ReflectionProbe', transform=xf(c), size=V3(*size), interior=interior, box_projection=True, intensity=intensity, ambient_mode=2, ambient_color=col(*ambient), ambient_color_energy=energy, max_distance=30.0, mesh_lod_threshold=4.0, cull_mask=1048575, blend_distance=.35)
    def occluder(s, n, c, size): s.node(n, 'OccluderInstance3D', transform=xf(c), occluder=s.make('BoxOccluder3D', size=V3(*size)))
    def particles(s, n, pos, amount, life, box, vel, grav, scale, color, tex, mat_extra=None, parent='.', shape=1, spread=20., oneshot=False, aabb=3., damp=0., alpha=1., curve='puff', stretch=False, fps=0):
        grad = {'puff': 'PackedFloat32Array(0, 0.25, 1), PackedColorArray(1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 0)', 'drop': 'PackedFloat32Array(0, 0.7, 1), PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0.8, 1, 1, 1, 0)'}[curve]; off, cols = grad.split('), ')
        g = s.make('GradientTexture1D', gradient=s.make('Gradient', offsets=Raw(off + ')'), colors=Raw(cols)))
        pm = dict(emission_shape=3, emission_box_extents=V3(*box), direction=V3(*vel[0]), spread=float(spread), initial_velocity_min=float(vel[1]), initial_velocity_max=float(vel[2]), gravity=V3(*grav), damping_min=float(damp), damping_max=float(damp), scale_min=float(scale[0]), scale_max=float(scale[1]), angle_min=-180.0, angle_max=180.0, color=col(*color), color_ramp=g)
        soft = s.make('GradientTexture2D', gradient=s.make('Gradient', offsets=Raw('PackedFloat32Array(0, 0.45, 1)'), colors=Raw('PackedColorArray(1, 1, 1, %s, 1, 1, 1, %s, 1, 1, 1, 0)' % (alpha, round(alpha * .35, 3)))), width=64, height=64, fill=1, fill_from=Raw('Vector2(0.5, 0.5)'), fill_to=Raw('Vector2(0.5, 0)'))
        m = s.make('StandardMaterial3D', transparency=1, vertex_color_use_as_albedo=True, albedo_texture=soft, billboard_mode=3, billboard_keep_scale=True, particles_anim_h_frames=1, particles_anim_v_frames=1, particles_anim_loop=False, roughness=1.0, metallic_specular=0.0, **(mat_extra or {}))
        return s.node(n, 'GPUParticles3D', parent, transform=xf(pos), amount=amount, lifetime=float(life), one_shot=oneshot, emitting=not oneshot, explosiveness=.92 if oneshot else 0.0, preprocess=0.0 if oneshot else float(life), visibility_aabb=Raw(f'AABB({-aabb}, {-aabb}, {-aabb}, {2 * aabb}, {2 * aabb}, {2 * aabb})'), process_material=s.make('ParticleProcessMaterial', **pm), draw_pass_1=s.make('QuadMesh', material=m), cast_shadow=0)
    def drops(s, n, pos, amount, life, box, vel, size, spread, oneshot=False, reach=1.6, parent='.'):
        """Water drops, drawn as short streaks along their own path."""
        fade = s.make('GradientTexture1D', gradient=s.make('Gradient', offsets=Raw('PackedFloat32Array(0, 0.8, 1)'), colors=Raw('PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0.9, 1, 1, 1, 0)')))
        pm = dict(emission_shape=3, emission_box_extents=V3(*box), direction=V3(*vel[0]), spread=float(spread), initial_velocity_min=float(vel[1]), initial_velocity_max=float(vel[2]), gravity=V3(0, -9.81, 0), damping_min=.1, damping_max=.5, scale_min=float(size[0]), scale_max=float(size[1]), color=col(.86, .95, .96), color_ramp=fade, lifetime_randomness=.35)
        return s.node(n, 'GPUParticles3D', parent, groups=('above_water',), transform=xf(pos), amount=amount, lifetime=float(life), one_shot=oneshot, emitting=not oneshot, explosiveness=.93 if oneshot else 0.0, randomness=.6, preprocess=0.0 if oneshot else float(life), transform_align=3, visibility_aabb=Raw(f'AABB({-reach}, {-reach}, {-reach}, {2 * reach}, {2 * reach}, {2 * reach})'), process_material=s.make('ParticleProcessMaterial', **pm), draw_pass_1=s.make('QuadMesh', size=Raw('Vector2(1, 1.9)'), material=s.res('materials/droplet.tres')), cast_shadow=0)
BY_FIRE = 32          # what only the hearth casts shadows of, besides what every lamp indoors does
INSIDE = 5            # interior lights touch layers 1 and 3 (furniture); exterior stone sits on layer 2
OUTSIDE = 1048575

def lights_mesh():
    """String lights: sagging cable with bulbs, one mesh for each run."""
    k = Kit(11); at = []
    def run(pts, step=.36, sag=.035, mat='string_bulb'):
        k.node = f'Run{len(at)}'; group = []
        for a, b in zip(pts[:-1], pts[1:]):
            a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); n = max(2, int(L / step)); t = np.linspace(0, 1, n * 3 + 1)
            P = a + (b - a) * t[:, None]; P[:, 1] -= 4 * sag * L * t * (1 - t); k.tube('iron', P, .006, 5)
            for q in P[1::3]:
                k.lathe('iron', [(0, .0), (.014, 0), (.014, -.045)][::-1], q, 6); k.lathe(mat, [(0, -.135), (.026, -.127), (.041, -.098), (.034, -.066), (.013, -.045)], q, 8); group.append(q)
        at.append(np.array(group))
    zf = .30
    run([(-4.5, 2.96, .74), (-3.75, 2.96, .74), (-3.0, 2.96, .74)]); run([(-1.95, 4.05, zf), (0, 4.10, zf), (1.95, 4.05, zf)]); run([(3.0, 2.96, .74), (3.75, 2.96, .74), (4.5, 2.96, .74)])
    p = [(4.75, 8.55, -2.75), (10.75, 8.55, -2.75), (10.75, 8.55, -8.3), (4.75, 8.55, -8.3)]; run([*p, p[0]], .5, .045); m = (TABLE[0], TERR + MAST, TABLE[1]); run([p[0], m, p[2]], .5, .035); run([p[1], m, p[3]], .5, .035)
    k.node = 'Poles'
    for q in p: k.tube('iron', [(q[0], 6.0, q[2]), (q[0], 8.6, q[2])], .022, 8); k.lathe('iron', [(.07, 0), (.07, .02), (.02, .03)], (q[0], 6.0, q[2]), 12)
    k.write('../../models/string_lights.glb'); return at

def cottage_occluders(s):
    """The shell of the house with the real window and door openings cut out: once, set well inside the roof, to hide what
    lies behind it, and once within the thickness of the roof boards, to cast its shadow."""
    V, I = shell_mesh(.3, .1); s.node('Occluder', 'OccluderInstance3D', occluder=s.make('ArrayOccluder3D', vertices=Raw('PackedVector3Array(%s)' % ', '.join('%.3f, %.3f, %.3f' % tuple(v) for v in V)), indices=Raw('PackedInt32Array(%s)' % ', '.join(map(str, I)))))
    V, I = shell_mesh(-.09, .0); k = Kit(1); k.node = 'Shell'; k.add('mortar', V, I); k.add('mortar', V, np.array(I).reshape(-1, 3)[:, ::-1]); k.write('../../models/cottage_shadow.glb')
    c = s.inst('ShadowShell', 'models/cottage_shadow.glb'); s.tweak('Shell', c, cast_shadow=3, layers=7)
def shell_mesh(o, e):
    """o: how far the roof lies below the real one; e: how far the walls stop short of it."""
    from kit import Frame, earcut
    F = Frame((0, 0, 0), X, Y); B = Frame((CX, 0, -CZ), -X, Y); R = Frame((CX, 0, 0), -Z, Y); L = Frame((-CX, 0, -CZ), Z, Y); xb = (GPEAK - .12 - EAVE) / GPITCH; V, I = [], []
    def add(f, poly, d):
        for g in getattr(poly, 'geoms', [poly]):
            rings = [np.array(r.coords)[:-1] for r in [g.exterior, *g.interiors]]; P = np.concatenate(rings); T = earcut.triangulate_float64(P, np.cumsum([len(r) for r in rings]).astype(np.uint32)); I.extend((T + len(V)).tolist()); V.extend(f.p(P[:, 0], P[:, 1], d).tolist())
    m = .04; w = lambda x: sbox(x - WIN_W / 2 - m, WIN_Y0 - m, x + WIN_W / 2 + m, WIN_Y1 + m); gable = Polygon([(-.99, 4.28), (.99, 4.28), (.99, 5.54), (0, 6.84), (-.99, 5.54)])
    front = Polygon([(-CX, 0), (CX, 0), (CX, EAVE - e), (xb, EAVE - e), (0, GPEAK - o), (-xb, EAVE - e), (-CX, EAVE - e)]).difference(unary_union([w(-WIN_X), w(WIN_X), sbox(-DOOR_W / 2 - .12, .5, DOOR_W / 2 + .12, FLOOR + DOOR_H + .12), gable]))
    side = Polygon([(0, 0), (CZ, 0), (CZ, EAVE - 2 * e), (3.5, RIDGE - o), (0, EAVE - 2 * e)]); a = -SIDE_DOOR_Z
    add(F, front, -.17); add(B, sbox(0, 0, 2 * CX, EAVE - 2 * e).difference(sbox(CX + .46, 1.6, CX + 1.84, 2.8)), -.17); add(R, side.difference(sbox(a - .54, .5, a + .54, FLOOR + 2.1)), -.17); add(L, side.difference(unary_union([sbox(4.96, 1.4, 6.24, 2.8), sbox(2.96, 4.55, 4.04, 5.85)])), -.17)
    q = lambda *p: (I.extend([len(V) + i for i in (0, 1, 2, 0, 2, 3)]), V.extend(p))
    yr, ye = RIDGE - o, EAVE - o; q((-CX, ye, -7), (CX, ye, -7), (CX, yr, -3.5), (-CX, yr, -3.5)); q((-2.9, 3.4, -6.7), (3.9, 3.4, -6.7), (3.9, 3.4, -.3), (-2.9, 3.4, -.3))
    if o > 0:
        q((-CX, ye, 0), (-xb, ye, 0), (-xb, yr, -3.5), (-CX, yr, -3.5)); q((xb, ye, 0), (CX, ye, 0), (CX, yr, -3.5), (xb, yr, -3.5))
    else:       # the whole front slope, with the front gable's own roof running back into it
        t = lambda *p: (I.extend([len(V) + i for i in range(3)]), V.extend(p)); zv = -(GPEAK - EAVE) / PITCH; xg = (GPEAK - EAVE) / GPITCH; yp = GPEAK - o
        for g in (-1, 1): q((g * CX, ye, 0), (g * xg, ye, 0), (0, yp, zv), (g * CX, yp, zv)); t((g * xg, ye, 0), (0, yp, 0), (0, yp, zv))
        q((-CX, yp, zv), (CX, yp, zv), (CX, yr, -3.5), (-CX, yr, -3.5))
    return V, I

def cottage():
    s = Set('Cottage'); s.nodes[0][1]['script'] = s.res('scripts/world/furnished.gd'); b = s.inst('Structure', 'models/cottage.glb'); [s.tweak(n, b, layers=2, cast_shadow=0) for n in tiles('models/cottage.glb', 'Stones')]; [s.tweak(n, b, cast_shadow=0) for n in (*tiles('models/cottage.glb', 'Walls'), 'Roof')]; [s.tweak(n, b, layers=4, **({'cast_shadow': 0} if m.startswith('Boards') else {})) for m in ('Interior', 'Stairs', 'BoardsGround', 'BoardsAttic') for n in tiles('models/cottage.glb', m)]; s.tweak('Trim', b, layers=1 + BY_FIRE); s.inst('Climbers', 'models/climbers.glb')
    for n, g, pos, w, ang, yaw in (('FrontDoor', 'door_front', (-.55, FLOOR, -.17), 1.1, 1.75, 0), ('SideDoor', 'door_side', (4.10, FLOOR, -5.48), .84, 1.42, 90)):
        d = s.node(n, 'AnimatableBody3D', transform=xf(pos, yaw), script=s.res('scripts/world/door.gd'), open_angle=ang); s.nodes[-1][1]['metadata/surface'] = Raw('&"wood"'); s.nodes[-1][1]['is_open'] = n == 'SideDoor'
        s.inst('Leaf', f'models/{g}.glb', d); s.node('Shape', 'CollisionShape3D', d, transform=xf((w / 2, 1.04, 0)), shape=s.make('BoxShape3D', size=V3(w - .02, 2.08, .06))); s.sound('Sound', 'audio/door.wav', (w / 2, 1, 0), -4, 14, parent=d, loop=False)
    f = FLOOR
    # Kitchen
    s.put('kitchen', (-2.3, f, -6.65)); s.put('electric_stove', (.175, f, -6.3)); s.put('vintage_electric_kettle', (.05, f + .86, -6.42), 150); s.put('pot_enamel_01', (.30, f + .87, -6.2), 20)
    for n, x, z, y, k in (('wooden_cutting_board', -1.75, -6.42, 12, 1), ('wooden_bowl_01', -.35, -6.35, 0, 1), ('carrot_cake', 1.05, -6.38, 0, 1), ('wicker_basket_01', 1.42, -6.4, 25, 1), ('ceramic_vase_01', -2.12, -6.48, 0, .8), ('coffee_maker', -.78, -6.42, 0, 1)): s.put(n, (x, f + .902, z), y, k, solid=False)
    for x, z, h in ((-.38, -6.33, .03), (-.30, -6.36, .03), (-.35, -6.40, .035), (-.34, -6.34, .085)): s.put('food_apple_01', (x, f + .902 + h, z), x * 900)
    s.put('kitchen_touches', (-2.3, f, -6.65), solid=False); s.put('yarn', (-.86, f + .20, -3.9), 90, 1.25); s.put('steam_wisp', (.19, f + 1.085, -6.34), 0, .8); s.omni('ShelfStrip', (1.17, f + 1.52, -6.52), .38, 1.5, WARM, mask=INSIDE, fade=14)
    s.grow('potted_plant_04', (-2.02, f + .902, -6.44), 0, .9, .08, .22, 2.6, .09); s.put('rug_runner', (-1.0, f, -5.68))
    s.inst('Joinery', 'models/joinery.glb')
    # Dining corner: open floor round the table, with the low sideboard where a tall dresser used to loom
    dx, dz = -2.45, -1.62; s.put('rug_round', (dx, f, dz)); s.put('round_wooden_table_01', (dx, f, dz), 0, .76); [s.put('dining_chair_02', (dx + .80 * math.sin(math.radians(a)), f, dz + .80 * math.cos(math.radians(a))), a + 180, solid=.46) for a in (50, 140, 230, 320)]
    for a in (50, 140): s.seat((dx + .76 * math.sin(math.radians(a)), f + 1.18, dz + .76 * math.cos(math.radians(a))), a + 180, (.6, 1.1, .6), (0, -.55, 0))
    s.grow('vase_stems', (dx, f + .765, dz), 0, 1., .22, .76, 1.7, .22); s.put('lantern_chandelier_01', (dx, CEIL - .88, dz), 0, 1.0, solid=False); s.omni('DiningLight', (dx, CEIL - .72, dz), 2.2, 5.0, WARM, shadow=5, mask=INSIDE)
    s.put('dining_touches', (dx, f + .762, dz)); s.put('steam_wisp', (-2.72, f + .94, -3.35), 0, .8)
    for n, z, y in (('print_robin', -5.05, 2.48), ('print_lake', -4.38, 3.18), ('print_poppies', -3.72, 3.66)): s.put(n, (-3.898, y, z), 90)
    s.put('sideboard', (-2.75, f, -3.52), 90); s.put('print_hills', (-2.965, f + 1.02, -3.18), 90); s.lamp((-2.76, f + .815, -4.12), yaw=90, energy=1.3, reach=4.0, mask=INSIDE); s.put('tea_set_01', (-2.72, f + .815, -3.35), 100, .7); s.put('book_stack', (-2.76, f + .815, -2.84), 80)
    s.put('potted_plant_01', (-3.5, f, -.74), 40, .95)
    # Houseplants: a palm in the front window, a monstera at the end of the sofa, a fern on a stand below the stairs, herbs and a trailing pothos by the sink
    for n, x, y, z, a, k in (('palm', 2.40, f, -.86, 20, .86), ('monstera', -.66, f, -2.66, 200, .92), ('fern_stand', -2.62, f, -4.86, 0, 1), ('snake_plant', -1.66, f, -.56, 30, .92), ('pothos_hanging', -2.12, CEIL - .005, -6.30, 0, 1), ('herbs', -1.22, f + .902, -6.50, 4, .92), ('violet', -2.74, f + .815, -3.80, 0, 1), ('ivy_shelf', 2.58, FLOOR + 1.68, -3.42, -90, .9)): s.plant(n, (x, y, z), a, k)
    # Hall: somewhere to sit and hang a coat, a mirror and a lamp by the door
    s.put('rug_runner', (0, f, -1.55), 90, .9); s.put('entry_bench', (1.12, f, -.352), 180); s.put('wicker_basket_01', (.94, f + .06, -.53), 180, .8); s.put('blanket', (1.36, f + .53, -.54), 170, .62)
    s.put('side_table_tall_01', (-1.18, f, -.58)); s.lamp((-1.18, f + .76, -.58), yaw=200, energy=1.1, reach=3.6, mask=INSIDE); s.put('mirror_round', (-1.18, f + 1.32, -.355), 180); s.put('hall_touches', (1.12, f, -.352), 180)
    # Living room, gathered round the fire
    s.put('rug_wool', (.98, f, -4.2), 90); s.put('sofa_03', (-.25, f, -4.2), 90, .8, solid=.4); [s.seat((-.18, f + 1.14, z), 90, (.75, 1.1, .75), (0, -.55, 0)) for z in (-4.65, -3.75)]
    s.put('throw_pillows_01', (-.26, f + .42, -3.55), 95, .7, pitch=0); s.put('pillow_sage', (-.33, f + .40, -5.02), 78, .95, pitch=-14)
    s.put('console', (-.86, f, -4.2), 90); s.lamp((-.86, f + .74, -4.72), yaw=-90, shadow=7, energy=1.5, reach=4.5, mask=INSIDE); s.grow('vase_stems', (-.86, f + .74, -3.66), 70, .85, .22, .76, 1.7, .22); s.put('book_stack_d', (-.86, f + .74, -4.18), 90); [s.put('wicker_basket_01', (-.86, f + .185, z), 90, 1.25) for z in (-4.5, -3.9)]
    s.put('coffee_table', (.86, f, -4.2), 90); s.put('tray', (.99, f + .42, -4.02), 0, .8); s.put('book_stack_b', (1.02, f + .42, -4.52), 75)
    s.put('armchair_01', (1.98, f, -2.42), 222, solid=.45); s.seat((1.96, f + 1.12, -2.45), 222, (.75, 1.1, .75), (0, -.55, 0)); s.put('pouf', (1.0, f, -2.72)); s.put('blanket', (1.0, f + .39, -2.72), 20, .85)
    for z in (-2.0, -1.2): s.seat((3.30, f + 1.18, z), -90, (.7, .9, .75), (.1, -.5, 0))
    s.put('vintage_grandfather_clock_01', (2.32, f, -6.42))
    m = FLOOR + 1.68; s.put('print_moon', (2.835, m + .02, -4.3), -90, 1.05); s.put('mantel_clock_01', (2.66, m, -3.86), -90, 1); s.put('brass_candleholders', (2.66, m, -4.98), -90, .42);
    s.put('print_cottage', (3.42, f + 1.25, -6.648)); s.put('print_lavender', (3.33, f + 1.22, -2.555)); s.omni('PassageLight', (3.42, f + 1.95, -6.0), .7, 2.4, AMBER, mask=INSIDE, fade=20); s.omni('DaybedLight', (3.36, f + 1.22, -1.55), .75, 2.3, WARM, mask=INSIDE, fade=20)
    s.inst('Hearth', 'scenes/world/hearth.tscn', transform=xf(HEARTH))
    h = STEAM['smoke_chimney']['half_size']; s.node('ChimneySmoke', 'MeshInstance3D', transform=xf((3.575, 9.72 + h[1], -4.3)), mesh=s.make('BoxMesh', size=V3(*[2 * q for q in h]), material=s.res('materials/smoke_chimney.tres')), cast_shadow=0, gi_mode=0, visibility_range_end=60.0)
    s.omni('LivingLight', (1.1, CEIL - .5, -3.3), 1.9, 6.0, WARM, shadow=0, mask=INSIDE); s.omni('KitchenLight', (-.6, CEIL - .55, -5.6), 2.0, 5.2, WARM, shadow=8, mask=INSIDE)
    s.put('lantern_chandelier_01', (1.1, CEIL - .88, -3.3), 45, 1, solid=False); s.put('lantern_chandelier_01', (-.6, CEIL - .8, -5.6), 20, .9, solid=False)
    # Attic reading nook, seen from outside through the gable window
    a = ATTIC; q = a + .34; s.put('armchair_01', (.42, q, -1.25), -28, solid=.45); s.put('throw', (.73, q + .66, -1.02), -28); s.seat((.42, q + 1.12, -1.23), -14, (.75, 1.1, .75), (0, -.55, 0))
    s.put('side_table_01', (-.42, q, -1.45), 0, .95); s.lamp((-.42, q + .53, -1.45), yaw=120, shadow=1, energy=3.2, reach=5.6, mask=INSIDE); s.put('attic_shelves', (-1.75, a, -1.3), 90); s.put('attic_shelves_b', (1.75, a, -2.45), -90); s.put('attic_shelves_c', (1.75, a, -1.35), 90); [s.put(n, p, y) for n, p, y in (('attic_low', (-2.34, a, -.985), 180), ('attic_low_b', (3.86, a, -.985), 180))]; s.put('table_lantern', (-2.62, a + .89, -1.13), 20); s.omni('ShelfLantern', (-2.62, a + 1.12, -1.20), .75, 3.2, AMBER, mask=INSIDE, fade=18); s.put('potted_plant_04', (-3.62, a + .89, -1.12), 40, .9, solid=False); s.put('table_lantern', (3.50, a + .89, -1.13), 50); s.omni('ShelfLantern', (3.50, a + 1.12, -1.20), .75, 3.2, AMBER, mask=INSIDE, fade=18); s.plant('heart_shelf', (2.72, a + .89, -1.12), 180, .9); s.put('rug_small', (.05, q + .004, -1.25), 0, 1.0)
    s.plant('fern_pot', (-1.18, a, -.70), 0, .9); s.plant('spider_hanging', (1.16, a + 2.12, -.72), 0, .95); s.plant('fiddle_small', (-2.30, a, -5.30), 40, .95); s.plant('snake_plant', (3.30, a, -5.45), 0, 1.); s.plant('calathea', (1.05, a, -.66), 10, .85); s.omni('AtticLantern', (0, a + 2.35, -1.0), 2.4, 4.8, WARM, mask=INSIDE); s.put('hanging_lantern', (0, a + 2.85, -1.0), 0, .8); s.omni('StairLight', (-3.4, a + 1.6, -3.4), .7, 3.6, WARM, mask=INSIDE)
    # Sleeping loft under the back slope, with a warm corner against the chimney
    s.put('rug_large', (-.35, a, -4.35), 0, 1.0); s.put('bed', (-.35, a, -4.98)); s.put('side_table_01', (-1.50, a, -5.68)); s.put('side_table_01', (.80, a, -5.68)); s.lamp((-1.50, a + .55, -5.70), yaw=45, energy=1.2, reach=3.8, mask=INSIDE); s.put('book_stack_c', (.72, a + .55, -5.68), 20); s.put('ceramic_vase_01', (.92, a + .55, -5.72), 0, .6)
    s.put('console', (2.12, a, -5.84)); s.put('coffee_maker', (1.72, a + .74, -5.86), 8, .9); s.put('tea_set_01', (2.35, a + .74, -5.83), 0, .7); [s.put('wicker_basket_01', (x, a + .185, -5.84), 0, 1.25) for x in (1.8, 2.42)]
    s.put('rug_round', (2.05, a, -3.95), 0, .82); s.put('rockingchair_01', (2.35, a, -4.72), -32, solid=.45); s.seat((2.35, a + 1.12, -4.72), -32, (.7, 1.1, .7), (0, -.55, 0)); s.put('beanbag', (2.35, a, -3.28), -118); s.seat((2.35, a + .95, -3.28), -118, (.8, .9, .8), (0, -.45, 0)); s.seat((.19, a + 1.22, -4.62), 90, (.7, 1.1, .8), (0, -.55, 0))      # the last: the edge of the bed
    s.put('coffee_table', (1.78, a, -4.02), 90, .62); s.put('tray_b', (1.68, a + .26, -4.02), 0, .8); s.lamp((2.85, a, -3.55), 'floor_lamp', yaw=-90, energy=1.3, reach=4.2, mask=INSIDE)
    s.put('fairy_lights', (0, 0, 0)); s.put('slippers', (.62, a, -4.32), 205); s.put('steam_wisp', (2.35, a + .87, -5.83), 0, .7)
    for n, z, y in (('print_stars', -2.72, 1.30), ('print_toadstools', -2.12, 1.30), ('print_balloon', -1.52, 1.30)): s.put(n, (3.898, a + y, z), -90)
    s.put('motes_living', (0, 0, 0)); s.put('motes_attic', (0, 0, 0))
    s.probe('GroundProbe', (0, 1.95, -3.5), (8.0, 2.75, 7.1)); s.probe('AtticProbe', (0, 5.3, -3.5), (7.6, 3.7, 6.6))
    # Porch
    s.put('hanging_lantern', (0, 3.10, .75)); s.omni('PorchLight', (0, 2.72, .75), 1.9, 5.5, AMBER, shadow=2)
    cottage_occluders(s)
    s.node('Curtains', 'Node', script=s.res('scripts/world/curtains.gd'), panels=Raw('PackedVector3Array(%s)' % ', '.join('%g, %g, %g' % (x + sd * .615, FLOOR + .45, -WALL - .082) for x in (-WIN_X, WIN_X) for sd in (-1, 1))), material=s.res('materials/curtain.tres'), room=V3(0, 0, -1))
    s.write('scenes/world/cottage.tscn')

HEARTH_FIRE = dict(name='Hearth', model='hearth', script='fireplace', pre='', brick='firebrick', log='fire_log', coal='fire_coal', logs=FIRE_LOGS, origin=(-.02, .06, -.8), size=(1.2, 1.7, 1.6), amounts=(220, 360, 130), weights=(7., 1.7), lives=(2.6, 2.2, 5.0), cooling=(.75, .85), heft=(1., 1., .16), sizes=(.0019, .0024, .0042), aabb='AABB(-2, -0.2, -1.8, 3.4, 2.6, 3.6)',
    light=((-.10, .8, 0), 1.7, 7.5), low=((-.34, .30, 0), .35), mask=INSIDE, top=.80, roar=-5, reach=14, poker=((-.05, .75, 0), (.5, 1.3, 1.6)), more={})
PIT_FIRE = dict(name='FirePit', model='firepit', script='campfire', pre='pit_', brick='pit_brick', log='pit_log', coal='pit_coal', logs=PIT_LOGS, origin=(-.7, .22, -.7), size=(1.4, 1.7, 1.4), amounts=(260, 360, 90), weights=(6., 1.7), lives=(4.2, 3.4, 6.0), cooling=(.34, .42), heft=(.10, .55, .60), sizes=(.0036, .0036, .0042), aabb='AABB(-3.5, -0.2, -3.5, 7, 7, 7)',
    light=((0, .9, 0), 2.5, 8.5), low=((0, .55, 0), .5), mask=OUTSIDE - 16, top=1.25, roar=-7, reach=20, poker=((0, .55, 0), (1.75, 1.0, 1.75)), more=dict(vent_lean=V3(0, .55, 0), spark_floor=.27, inlet=V3(0, .36, 0), inlet_across=V3(.4, 0, 0), light_home=V3(0, 0, 0), light_heights=Raw('Vector2(0.75, 1.35)'), middle=V3(0, .7, 0), fullness=1.35))
def fire_scene(c):
    """A simulated fire as a scene of its own, so other houses can have one."""
    s = Set(c['name']); mid = tuple(o + q / 2 for o, q in zip(c['origin'], c['size'])); refs = ('sim', 'flames', 'sparks', 'burst_sparks', 'ash', 'light', 'low_light', 'roar', 'pops', 'crackles', 'hiss', 'view_check')
    snd = lambda *n: Raw('Array[AudioStream]([%s])' % ', '.join(str(s.res(f'audio/{q}.wav')) for q in n)); mats = Raw('Array[ShaderMaterial]([%s])' % ', '.join(str(s.res(f'materials/{q}.tres')) for q in (c['log'], c['coal'], c['brick'], c['pre'] + 'flames')) )
    b = s.inst('Structure', f"models/{c['model']}.glb")
    parts = {}
    for n, amount, life, size, extra, mat in (('Sparks', c['amounts'][0], c['lives'][0], c['sizes'][0], dict(weight=c['weights'][0], cooling=c['cooling'][0], heft=c['heft'][0], survive=c['heft'][2]), 'ember'), ('BurstSparks', c['amounts'][1], c['lives'][1], c['sizes'][1], dict(weight=c['weights'][1], cooling=c['cooling'][1], manual=1., heft=c['heft'][1]), 'ember'), ('Ash', c['amounts'][2], c['lives'][2], c['sizes'][2], dict(weight=9., cooling=1.5, ash=1.), 'ash_flake')):
        parts[n] = s.make('ShaderMaterial', shader=s.res('shaders/fire/sparks.gdshader'), **{'shader_parameter/noise_tex': s.res('textures/water/noise3d.png'), 'shader_parameter/size': size, **{f'shader_parameter/{k}': v for k, v in extra.items()}})
        s.node(n, 'GPUParticles3D', amount=amount, lifetime=life, randomness=1.0, local_coords=False, interpolate=True, fixed_fps=60, visibility_aabb=Raw(c['aabb']), process_material=parts[n], draw_pass_1=s.make('QuadMesh', size=Raw('Vector2(2, 2)'), material=s.res(f'materials/{mat}.tres')), cast_shadow=0, gi_mode=0)
    s.node('Sim', 'Node3D', script=s.res('scripts/world/fire_sim.gd'), origin=V3(*c['origin']), extent=V3(*c['size']), rim=PIT_RIM if c is PIT_FIRE else 0.0, grate=0.0 if c is PIT_FIRE else .235, flame_top=c['top'], logs=Raw('PackedVector4Array(%s)' % ', '.join('%g' % v for p, r in c['logs'] for v in (*p, r))), materials=Raw(str(mats)[:-2] + ', %s])' % ', '.join(str(m) for m in parts.values())))
    s.node('Flames', 'MeshInstance3D', transform=xf(mid), mesh=s.make('BoxMesh', size=V3(*c['size']), material=s.res(f"materials/{c['pre']}flames.tres")), cast_shadow=0, gi_mode=0, visibility_range_end=26.0)
    s.omni('Light', *c['light'], col(1, .60, .28), mask=c['mask'], atten=1.1); s.nodes[-1][1].update(shadow_bias=.06, shadow_blur=2.2)
    # It moves with the flames, so its shadows are drawn on every frame: only of the room, not of the trees beyond the walls.
    if c is HEARTH_FIRE: s.nodes[-1][1]['shadow_caster_mask'] = 4 + BY_FIRE; [s.tweak(n, b, layers=1 + BY_FIRE) for n in ('Logs', 'Masonry', 'Iron')]
    s.omni('LowLight', *c['low'], 3.0, col(1, .50, .20), mask=c['mask'])
    s.sound('Roar', 'audio/fire.wav', (0, .5, 0) if c is PIT_FIRE else (.2, .5, 0), c['roar'], c['reach'], 'Ambience', unit=2.4)
    for n, f, db in (('Pops', 'pop_0', 9), ('Crackles', 'crackle_0', 6), ('Hiss', 'hiss', 0)): s.sound(n, f'audio/{f}.wav', (0, .4, 0) if c is PIT_FIRE else (.3, .4, 0), db, c['reach'], unit=2.6, loop=False); s.nodes[-1][1]['attenuation_filter_cutoff_hz'] = 20500.0
    s.node('ViewCheck', 'VisibleOnScreenNotifier3D', transform=xf(mid), aabb=Raw('AABB(-0.8, -0.9, -0.9, 1.6, 1.8, 1.8)'))
    s.area('Poker', *c['poker'], 'scripts/world/poker.gd', fireplace=path('..')); s.nodes[-2] = (s.nodes[-2][0].replace(' parent=', ' node_paths=PackedStringArray("fireplace") parent='), s.nodes[-2][1])
    s.nodes[0][1].update(script=s.res(f"scripts/world/{c['script']}.gd"), **c['more'], sim=path('Sim'), flames=path('Flames'), sparks=path('Sparks'), burst_sparks=path('BurstSparks'), ash=path('Ash'), light=path('Light'), low_light=path('LowLight'), roar=path('Roar'), pops=path('Pops'), crackles=path('Crackles'), hiss=path('Hiss'), view_check=path('ViewCheck'), pop_sounds=snd('pop_0', 'pop_1', 'pop_2', 'pop_3'), crackle_sounds=snd(*[f'crackle_{i}' for i in range(6)]))
    s.nodes[0] = (s.nodes[0][0][:-1] + ' node_paths=PackedStringArray(%s)]' % ', '.join(f'"{r}"' for r in refs), s.nodes[0][1])
    if c is PIT_FIRE:
        s.tweak('Logs', b, cast_shadow=0, layers=16); s.tweak('Coals', b, cast_shadow=0, layers=16)   # lit by the simulation, not by the lamp in their midst
        s.node('FarFlames', 'MeshInstance3D', transform=xf((0, 1.0, 0)), mesh=s.make('BoxMesh', size=V3(1.24, 1.5, 1.24), material=s.res('materials/campfire.tres')), cast_shadow=0, gi_mode=0, visibility_range_end=70.0)
        q = STEAM['smoke_pit']['half_size']; s.node('Plume', 'MeshInstance3D', transform=xf((0, 1.05 + q[1], 0)), mesh=s.make('BoxMesh', size=V3(*[2 * a for a in q]), material=s.res('materials/smoke_pit.tres')), cast_shadow=0, gi_mode=0, sorting_offset=1.0)   # after the flames, whose view of what lies behind has no smoke in it
        s.nodes[0][1].update(far_flames=path('FarFlames'), plume=path('Plume')); s.nodes[0] = (s.nodes[0][0].replace('"view_check"', '"view_check", "far_flames", "plume"'), s.nodes[0][1])
    s.write(f"scenes/world/{c['model']}.tscn")

def annex():
    s = Set('Annex'); s.nodes[0][1]['script'] = s.res('scripts/world/furnished.gd'); b = s.inst('Structure', 'models/annex.glb'); [s.tweak(n, b, layers=2, cast_shadow=0) for n in tiles('models/annex.glb', 'Stones')]; [s.tweak(n, b, cast_shadow=0) for n in tiles('models/annex.glb', 'Railings')]
    # Library patio
    s.put('library_shelves', (5.5, 0, -8.8)); s.put('rug_large', (8.15, .012, -5.0), 0, 1.35); s.put('beanbag', (7.05, 0, -4.98), 40, 1.12); s.put('beanbag', (9.28, 0, -4.93), -38, 1.12); s.seat((7.05, 1.0, -4.98), 40, (.95, .95, .95), (0, -.5, 0)); s.seat((9.28, 1.0, -4.93), -38, (.95, .95, .95), (0, -.5, 0))
    s.put('drum_table', (8.15, 0, -4.6)); s.put('table_lantern', (8.05, .43, -4.65)); s.omni('DrumLight', (8.05, .75, -4.62), .55, 2.6, AMBER, fade=26)
    s.put('rug_round', (9.25, .004, -7.2), 0, 1.0); s.put('side_table_01', (9.25, 0, -8.0), 0, .9); s.lamp((9.25, .5, -8.0), energy=1.1, reach=3.4)
    for x, y in ((10.05, -35), (8.45, 35)): s.put('armchair_01', (x, 0, -7.45), y, solid=.45); s.seat((x, 1.12, -7.45), y, (.75, 1.1, .75), (0, -.55, 0))
    s.put('pouf', (9.25, 0, -6.75)); s.put('console', (10.50, 0, -5.75), -90); s.put('table_lantern', (10.50, .74, -6.2)); s.plant('calathea', (10.48, .74, -5.28), 0, .9, .2); s.put('book_stack_f', (10.50, .74, -5.75), 90); [s.put('wicker_basket_01', (10.50, .185, z), 90, 1.25) for z in (-6.05, -5.45)]
    for n, z, y in (('print_fern', -6.32, 1.12), ('print_moon', -5.65, 1.02), ('print_water', -4.98, 1.12)): s.put(n, (10.685, y, z), -90)
    s.lamp((8.15, .60, -8.62), energy=.8, reach=2.6); s.put('fancy_picture_frame_01', (8.45, 1.45, -8.76)); s.put('lantern_chandelier_01', (8.15, 1.72, -5.5), 0, 1.25, solid=False); s.omni('LibraryLight', (8.15, 2.1, -5.5), 2.8, 6.0, WARM, shadow=4); s.omni('ShelfLight', (6.9, 2.2, -8.0), .9, 3.4, WARM)
    s.plant('fiddle', (4.98, 0, -3.55), 0, 1., .22); s.plant('palm_tall', (10.42, 0, -8.02), 50, .86, .08); s.plant('pothos_shelf', (5.86, 2.352, -8.56), 0, 1., .06); s.plant('heart_shelf', (9.72, 2.352, -8.54), 0, 1.1, .06); s.plant('monstera', (4.86, 0, -4.75), 80, .85, .12); [s.put('floor_lantern', (x, 0, -2.15)) for x in (4.75, 10.55)]; [s.omni('PlinthLight', (x, .28, -1.95), .8, 2.8, AMBER, fade=30) for x in (4.75, 10.55)]
    s.put('library_ladder', (5.5, 0, -8.8)); s.put('motes_library', (0, 0, 0)); s.put('motes_game', (0, 0, 0))
    # Game room
    g = GAME; s.put('games', (8.35, g, -4.45)); s.put('darts', (4.31, g + 1.725, -3.2), 90); s.omni('DartLight', (4.62, g + 2.18, -3.2), .42, 1.7, WARM, fade=16); s.put('pool_table', (8.35, g, -4.45)); s.put('tv_shelves', (7.46, g, -8.8)); s.put('television', (7.46, g + .62, -8.55)); s.omni('ScreenGlow', (7.46, g + 1.1, -7.9), .35, 2.6, col(.55, .62, 1), fade=20)
    s.put('sofa_02', (7.46, g, -6.75), 180, solid=.4); [s.seat((x, g + 1.12, -6.8), 180, (.8, 1.1, .8), (0, -.55, 0)) for x in (7.0, 7.9)]; s.put('armchair_01', (9.35, g, -6.95), 200, solid=.45); s.seat((9.35, g + 1.12, -7.0), 200, (.75, 1.1, .75), (0, -.55, 0)); s.put('coffee_table', (7.46, g, -7.56), 0, .85); s.put('chess_set', (7.46, g + .36, -7.60), 15, .75)
    bz = -4.98; s.put('bar', (5.66, g, bz), 90); s.put('bar_shelf', (4.302, g, bz), 90); s.put('table_lantern', (5.76, g + 1.082, bz - .98), 20)
    for z in (bz - .62, bz, bz + .62): s.put('bar_chair_round_01', (6.29, g, z), 0); s.seat((6.29, g + 1.45, z), -90, (.5, 1.4, .5), (0, -.75, 0))
    s.omni('BackBarLight', (4.66, g + 1.50, bz), .17, 1.7, AMBER, fade=16, spec=.25); [s.omni('BackBarLight', (4.62, g + 1.18, bz + q), .12, 1.2, AMBER, fade=14, spec=.25) for q in (-.77, .77)]
    s.put('dartboard', (4.33, g + 1.5, -3.2), 90); s.put('cue_rack', (10.76, g, -7.45), -90); s.put('lantern_chandelier_01', (8.35, g + 1.86, -4.45), 0, 1.05, solid=False); s.omni('TableLight', (8.35, g + 2.15, -4.45), 3.4, 5.4, WARM, shadow=6); s.omni('LoungeLight', (7.4, g + 2.35, -7.2), 2.2, 5.0, WARM); s.omni('BarLight', (5.45, g + 2.3, -5.1), 1.0, 3.2, AMBER); s.put('ceramic_vase_01', (9.05, g + 1.09, -8.62), 0, .75)
    s.plant('snake_plant', (4.62, g, -6.55), 0, 1.05, .05); s.plant('pothos_shelf', (9.10, g + 2.252, -8.56), 0, .95, .05)
    s.put('rug_wool', (7.6, g, -7.35), 0, .84); s.put('pillow_rust', (6.82, g + .40, -6.68), 160, .9, pitch=-14); s.put('pillow_sage', (8.10, g + .40, -6.68), 200, .9, pitch=-14); s.put('console', (7.72, g, -6.10), 0, .86); s.lamp((7.27, g + .637, -6.10), energy=.9, reach=3.0); s.put('book_stack_e', (7.68, g + .637, -6.10), 10); s.put('vase_stems', (8.14, g + .637, -6.10), 0, .8); [s.put('hanging_lantern', (5.70, g + 2.5, z), 0, .9) for z in (-5.53, -4.43)]
    e = s.node('SlideEntry', 'Area3D', transform=xf((11.36, g + .85, -4.6)), collision_layer=2, collision_mask=4, script=s.res('scripts/world/slide_entry.gd'), slide_path=path('../../Pool/Waterslide')); s.node('Shape', 'CollisionShape3D', e, shape=s.make('BoxShape3D', size=V3(.48, 1.7, 1.2)))
    # Terrace
    t = TERR; (tx, tz), top = TABLE, t + TABLE_SIZE[2]; at = lambda x, y, z: (tx + x, t + y, tz + z)
    for n in ('dining_terrace', 'terrace_setting', 'umbrella'): s.put(n, (tx, t, tz))
    for x, z, y in CHAIRS: s.seat(at(x, 1.20, z), y, (.55, 1.1, .55), (0, -.55, 0))
    for x in (-.98, .98): s.put('hanging_lantern', at(x, 2.50, 0), 20 + 30 * x); s.omni('TerraceTable', at(x, 1.88, 0), 1.0, 3.6, AMBER, fade=36)
    s.omni('Candles', at(0, 1.02, 0), .55, 2.6, AMBER, fade=26)
    for x, z, a in ((4.84, -6.62, 0), (10.42, -8.62, 130)): s.plant('lemon_tree', (x, t, z), a, 1., 1.)
    # A small lounge corner by the west rail, looking over the table to the hills
    s.put('rug_round', (5.62, t + .004, -7.95), 0, .82); s.put('loveseat', (4.86, t, -7.98), 90); [s.seat((4.86, t + 1.10, -7.98 + o), 90, (.7, 1.0, .66), (0, -.5, 0)) for o in (-.36, .36)]; s.put('drum_table', (5.82, t, -7.98), 0, .8); s.put('table_lantern', (5.92, t + .345, -7.98), 30); s.omni('LoungeLight', (5.75, t + .85, -7.95), .75, 3.0, AMBER, fade=26)
    s.put('adirondack', (6.84, t, -8.04), -70); s.seat((6.84, t + 1.08, -8.04), -70, (.8, 1.0, .8), (0, -.5, 0))
    for x, z, y in ((5.6, -2.60, 0), (10.72, -7.89, 90)): s.put('planter_box_02', (x, t, z), y); s.grow('planting', (x, t, z), y, 1., .36, .84, 1.4, .5, 1., touch=False)
    for x in (5.55, 10.62): s.put('planter_box_02', (x, t + .58, -2.16), 0, .85, solid=False); s.grow('planting', (x, t + .58, -2.16), 180, .85, .36, .84, 1.4, .5, 1., touch=False)
    for x, z in ((4.62, -2.36), (10.9, -2.36), (10.9, -5.6)): s.put('post_lantern', (x, t + 1.12, z)); s.omni('RailLight', (x, t + 1.42, z), .75, 3.2, AMBER, fade=34)
    for x, z in ((6.3, -2.75), (10.3, -3.4)): s.put('floor_lantern', (x, t, z)); s.omni('DeckLight', (x, t + .3, z), .5, 2.4, AMBER, fade=26)
    for x, z in ((6.4, -3.6), (9.9, -6.2)): s.omni('StringGlow', (x, t + 2.35, z), .8, 5.5, AMBER, fade=40)
    s.omni('StairLightLow', (7.3, 2.1, -9.4), .7, 3.6, WARM); s.omni('StairLightHigh', (7.3, g + 2.1, -9.4), .7, 3.6, WARM)
    l = LADDER; d = s.node('Ladder', 'Node3D', transform=xf((l['x'], 0, l['z']), 90), script=s.res('scripts/world/ladder.gd'), rungs=l['rungs'], step=l['step']); s.inst('Structure', 'models/ladder.glb', d); s.area('Foot', (0, 1.1, 0), (.7, 1.6, .5), 'scripts/world/ladder_end.gd', parent=d); s.area('Head', (0, l['rungs'] * l['step'] + .7, -.16), (.75, 1.4, .5), 'scripts/world/ladder_end.gd', parent=d, top=True)
    s.probe('LibraryProbe', (7.75, 1.4, -5.9), (6.2, 2.7, 6.0), False, energy=.10); s.probe('GameProbe', (7.75, g + 1.4, -5.9), (6.2, 2.7, 6.0), False, energy=.10)
    s.occluder('OccludeBackWall', (7.6, 2.0, -9.95), (6.4, 3.6, .08)); s.occluder('OccludeGame', (7.6, 2.86, -5.8), (6.2, .1, 5.6)); s.occluder('OccludeTerrace', (7.6, 5.86, -5.8), (6.2, .1, 5.6))
    s.write('scenes/world/annex.tscn')

def pool():
    DX = json.load(open('build_waterfields.json'))['dx']
    s = Set('Pool'); s.inst('Structure', 'models/pool.glb'); s.inst('Slide', 'models/slide.glb'); s.inst('Surfaces', 'models/water_surfaces.glb')
    P = W['slide']['points']; pts = ', '.join('0, 0, 0, 0, 0, 0, %g, %g, %g' % tuple(p) for p in P)
    curve = s.make('Curve3D', _data=Raw('{\n"points": PackedVector3Array(%s),\n"tilts": PackedFloat32Array(%s)\n}' % (pts, ', '.join('0' for _ in P))), point_count=len(P)); s.node('Waterslide', 'Path3D', curve=curve, script=s.res('scripts/world/waterslide.gd'), banking=Raw('PackedFloat32Array(%s)' % ', '.join('%g' % b for b in W['slide']['banking'])))
    ol = ', '.join('%g, %g' % tuple(p) for p in W['outline']); s.node('PoolWater', 'Node3D', transform=xf((0, WATER_Y, 0)), script=s.res('scripts/world/water_volume.gd'), outline=Raw(f'PackedVector2Array({ol})'), depth=2.9)
    r = TUB_R - .34; ring = ', '.join('%g, %g' % (TUB[0] + r * math.cos(a), TUB[1] + r * math.sin(a)) for a in np.linspace(0, 2 * np.pi, 24, endpoint=False)); ty = TUB_H - .07
    s.node('TubWater', 'Node3D', transform=xf((0, ty, 0)), script=s.res('scripts/world/water_volume.gd'), outline=Raw(f'PackedVector2Array({ring})'), depth=.98)
    for a, lab in ((180, 'Sit in the hot tub'), (128, 'Sit in the hot tub'), (232, 'Sit in the hot tub')):
        c, d = math.cos(math.radians(a)), math.sin(math.radians(a)); s.seat((TUB[0] + .86 * c, .94, TUB[1] + .86 * d), math.degrees(math.atan2(-c, -d)), (.95, .7, .9), (0, -.45, .1), lab, 3.2, (0, -.90, 1.22))
    for i, p in enumerate(W['pool_lights']): s.omni('PoolLight', (p[0], p[1], p[2]), 1.15, 5.2, col(.86, 1, .90), atten=1.1, fade=45)
    for x, z in ((9.0, 3.0), (13.2, 2.4)): s.omni('PoolGlow', (x, -.75, z), .9, 6.0, col(.35, .95, .92), atten=.8, fade=55)
    s.omni('TubLight', (TUB[0], .1, TUB[1]), 1.6, 2.6, col(.75, 1, .88)); s.omni('SlideGlow', (13.6, .6, -2.4), .7, 4.5, AMBER, fade=35)
    for i in (32, 64, 98, 134): q = P[i]; s.omni('FlumeLight', (q[0], q[1] + .62, q[2]), .30, 2.2, col(.78, 1, .95), spec=.5, fade=38)
    white = (.80, .88, .92); fx, fy, fz = W['fall']
    lx, ly, lz = W['slide']['lands']
    s.drops('TubPops', (TUB[0], ty + .01, TUB[1]), 200, .32, (.8, .01, .8), ((0, 1, 0), .35, 1.0), (.004, .009), 16)
    s.drops('FallSpray', (fx, WATER_Y + .02, fz), 420, .60, (.07, .01, .42), ((.35, 1, 0), .5, 2.1), (.004, .012), 42); s.drops('FallStrands', (fx - .10, .30, fz), 90, .30, (.05, .10, .43), ((.35, -1, 0), 1.2, 2.2), (.004, .010), 9)
    s.drops('SlideSpray', (lx, WATER_Y + .02, lz), 380, .60, (.34, .01, .16), ((.05, .9, .55), .6, 2.4), (.004, .012), 38); s.drops('LipSpray', (12.0, .20, 1.3), 60, .30, (.34, .03, .04), ((0, .25, 1), 1.6, 2.7), (.004, .009), 12)
    import slidestart as SS
    for i, (p, (o, d)) in enumerate(zip(SS.LANDS, map(SS.nozzle, (0, 1)))):
        s.drops('JetSpray', (p[0], SS.LEVEL + .012, p[2]), 70, .30, (.05, .004, .05), ((d[0] * .5, 1, d[2] * .5), .35, 1.15), (.002, .006), 38)
        s.drops('JetStrands', (o + (p - o) * .35 + (0, .012, 0)).tolist(), 26, .13, (.02, .01, .02), (tuple(d), 1.3, 2.0), (.002, .005), 9)
    s.drops('WeirDrops', (SS.XL + .30, SS.LEVEL - .03, SS.ZC), 26, .24, (.10, .004, .16), ((1, .45, 0), .8, 1.5), (.002, .005), 16)
    s.omni('StartGlow', (11.72, SS.LEVEL + .28, SS.ZC), .32, 1.7, col(.70, 1, .95), spec=.4, fade=30)
    for n, p in (('TubSteam', (TUB[0] + .05, ty, TUB[1])), ('FallMist', (fx + .18, WATER_Y, fz)), ('SlideMist', (lx, WATER_Y, lz + .15))):
        key = {'TubSteam': 'steam_tub', 'FallMist': 'steam_fall', 'SlideMist': 'steam_slide'}[n]; h = STEAM[key]['half_size']; s.node(n, 'MeshInstance3D', groups=('above_water',), transform=xf((p[0], p[1] + h[1], p[2])), mesh=s.make('BoxMesh', size=V3(*[2 * q for q in h]), material=s.res(f'materials/{key}.tres')), cast_shadow=0, gi_mode=0, sorting_offset=1.5, visibility_range_end=60.0 if n == 'TubSteam' else 30.0)
    sp = s.drops('Splash', (10, WATER_Y, 3), 420, 1.0, (.22, .02, .22), ((0, 1, 0), 1.2, 5.0), (.006, .022), 30, oneshot=True, reach=4.)
    WF = json.load(open('build_waterfields.json')); M = lambda *n: Raw('Array[ShaderMaterial]([%s])' % ', '.join(str(s.res(f'materials/{q}.tres')) for q in n)); V2i = lambda q: Raw('Vector2i(%d, %d)' % tuple(q)); V2 = lambda q: Raw('Vector2(%.5f, %.5f)' % tuple(q)); Q = lambda rows: Raw('PackedVector4Array(%s)' % ', '.join('%g' % v for r in rows for v in r))
    q = math.pi / 2; s.node('PoolSim', 'Node', script=s.res('scripts/world/water_sim.gd'), field=s.res('textures/water/pool_field.png'), origin=V2(WF['pool']['origin']), cells=V2i(WF['pool']['size']), cell_size=DX, materials=M('pool_water', 'pool_tile'), prefix='pool', foam_life=2.7,
        sources=Q([(fx, fz, .42, q), (.022, .55, .075, 95), (fx + .14, fz, .46, q), (.009, .26, .12, 40), (lx, lz, .33, 0), (.024, .50, .085, 90), (lx, lz + .1, .40, 0), (.009, .26, .13, 40)]))
    jets = [(TUB[0] + .78 * math.cos(math.radians(a)), TUB[1] + .78 * math.sin(math.radians(a)), math.radians(a)) for a in (60, 120, 180, 240, 300)]
    s.node('TubSim', 'Node', script=s.res('scripts/world/water_sim.gd'), field=s.res('textures/water/tub_field.png'), origin=V2(WF['tub']['origin']), cells=V2i(WF['tub']['size']), cell_size=DX, materials=M('tub_water', 'pool_tile'), prefix='tub', wave_speed=.85, damping=.985, foam_life=2.4, swell=.35, caustic_reach=.20, caustic_scale=3,
        sources=Q([r for x, z, a in jets for r in ((x, z, .16, a), (.0085, .42, .080, 38))] + [(TUB[0], TUB[1], .45, 0), (.005, .22, .08, 26)]))
    s.sound('SplashSound', 'audio/splash.wav', (10, 0, 3), 0, 45, 'Water', unit=6, loop=False); s.sound('StrokeSound', 'audio/stroke.wav', (10, 0, 3), -12, 20, 'Water', loop=False)
    s.sound('WaterfallSound', 'audio/waterfall.wav', (fx, 0, fz), -9, 34, 'Water', unit=2.6); s.sound('TubSound', 'audio/tub.wav', (TUB[0], .5, TUB[1]), -12, 16, 'Water', unit=1.8); s.sound('SlideSound', 'audio/slide_flow.wav', (12.6, .8, -.8), -13, 26, 'Water', unit=2.4)
    s.sound('InletSound', 'audio/slide_inlet.wav', (11.72, SS.LEVEL, SS.ZC), -11, 15, 'Water', unit=1.5)
    for x, z in ((8, 6.6), (15.5, 3.2)): s.sound('LapSound', 'audio/pool_lap.wav', (x, 0, z), -15, 20, 'Water', unit=2.6)
    s.node('WaterFx', 'Node3D', refs=('pool', 'tub', 'pool_sim', 'tub_sim', 'splash', 'splash_sound', 'stroke_sound'), script=s.res('scripts/world/water_fx.gd'), pool=path('../PoolWater'), tub=path('../TubWater'), pool_sim=path('../PoolSim'), tub_sim=path('../TubSim'), splash=path('../Splash'), splash_sound=path('../SplashSound'), stroke_sound=path('../StrokeSound'))
    s.write('scenes/world/pool.tscn')

def side_of_path(z, off):
    i = int(np.argmin(np.abs(PATH[:, 1] - z))); a, b = PATH[max(i - 1, 0)], PATH[min(i + 1, len(PATH) - 1)]; d = (b - a) / np.linalg.norm(b - a); n = np.array([-d[1], d[0]]); p = PATH[i] + n * off; return float(p[0]), float(p[1])
def grounds(s):
    """Everything past the front lawn: see the grounds section of docs/PROGRESS.md."""
    from place import arbors
    s.inst('Grounds', 'models/grounds.glb'); g = lambda x, z: float(height(x, z)); (fx, fz) = FIREPIT
    # Fire terrace, looking out over the valley
    s.inst('FirePit', 'scenes/world/firepit.tscn', transform=xf((fx, 0, fz)))
    for a in (140, 180, 220):
        q = math.radians(a); x, z = fx + 1.95 * math.cos(q), fz + 1.95 * math.sin(q); y = math.degrees(math.atan2(fx - x, fz - z)); s.put('adirondack', (x, .012, z), y); s.seat((x, 1.08, z), y, (.8, 1.0, .8), (0, -.5, 0), 'Sit by the fire')
    for a in (-50, 0, 50): q = math.radians(a); x, z = fx + (FIRE_R - .22) * math.cos(q), fz + (FIRE_R - .22) * math.sin(q); s.seat((x, 1.16, z), math.degrees(math.atan2(fx - x, fz - z)), (.8, .9, .8), (0, -.6, 0), 'Sit by the fire')
    for a in (-72, 72, 26): q = math.radians(a); p = (fx + (FIRE_R - .22) * math.cos(q), .425, fz + (FIRE_R - .22) * math.sin(q)); s.put('floor_lantern', p, a, .8, solid=False); s.omni('WallLantern', (p[0], .8, p[2]), .5, 2.6, AMBER, fade=30)
    for a, c in ((-38, 'pillow_rust'), (12, 'pillow_sage')): q = math.radians(a); s.put(c, (fx + (FIRE_R - .24) * math.cos(q), .45, fz + (FIRE_R - .24) * math.sin(q)), 200 - a, .85, pitch=-86)
    q = math.radians(205); s.put('blanket', (fx + (FIRE_R - .22) * math.cos(math.radians(-22)), .425, fz + (FIRE_R - .22) * math.sin(math.radians(-22))), 100, .9); s.put('drum_table', (fx + 2.1 * math.cos(q) - .15, .012, fz + 2.1 * math.sin(q) - .15), 0, .62); s.put('tea_set_01', (fx + 2.1 * math.cos(q) - .15, .275, fz + 2.1 * math.sin(q) - .15), 40, .5)
    x, z = fx - .75, fz + 2.75; s.put('floor_lantern', (x, .012, z), 35); s.omni('TerraceLantern', (x, .55, z), .9, 4.2, AMBER, fade=30)
    s.omni('TerraceFill', (fx - 1.9, 2.4, fz - .4), .55, 5.5, AMBER, spec=.1, fade=36)
    # Arbors
    for i, ((x, z), yaw, k) in enumerate(arbors()): s.put('arbor', (x, g(x, z), z), math.degrees(yaw), k); s.put('hanging_lantern', (x, g(x, z) + 2.72 * k, z), 0, .85); s.omni('ArborLight', (x, g(x, z) + 2.3 * k, z), 1.3, 4.6, AMBER, shadow=8 if i == 0 else None, fade=42)
    # Kitchen garden
    s.put('potting_bench', (-6.5, .01, -4.12)); s.put('table_lantern', (-6.72, .87, -4.05)); s.omni('PottingLight', (-6.7, 1.3, -3.85), .8, 3.4, AMBER, fade=30); s.put('wicker_basket_01', (-6.25, .01, -3.55), 30, 1.3)
    for x, z in ((-10.35, -4.2), (-10.35, 1.2), (-5.95, 1.2)): s.put('floor_lantern', (x, .01, z), 20); s.omni('CourtLight', (x, .75, z), 1.3, 5.2, AMBER, fade=30)
    s.put('birdbath', (-2.6, g(-2.6, 6.6), 6.6)); sx, sz, sa = SWING; y = g(sx, sz); s.put('garden_swing', (sx, y, sz), sa)
    for d in (-.38, .38): q = math.radians(sa); s.seat((sx + d * math.cos(q), y + 1.22, sz - d * math.sin(q)), sa, (.75, 1.0, .8), (0, -.55, 0), 'Sit on the swing')
    s.put('hanging_lantern', (sx, y + 2.1, sz), 0, .8); s.omni('SwingLight', (sx, y + 1.75, sz), 1.5, 5.0, AMBER, fade=34)
    s.omni('SlideBed', (15.0, .5, -3.6), 1.1, 4.4, AMBER, fade=34); s.put('path_lantern', (13.75, g(13.75, -3.6), -3.6), 10); s.put('path_lantern', (15.75, g(15.75, -8.0), -8.0), 50); s.omni('LoopLight', (15.75, g(15.75, -8.0) + .74, -8.0), 1.25, 4.6, AMBER, fade=30)
    # Lanterns on the front half of the loop
    L = np.array(LOOP); S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]
    def beside(a, off):
        """A point off metres to the outside (-) or the house side (+) of the loop, a metres along it, and the yaw towards the path."""
        p = np.array([np.interp(a, S, L[:, 0]), np.interp(a, S, L[:, 1])]); q = np.array([np.interp(a + .2, S, L[:, 0]), np.interp(a + .2, S, L[:, 1])]) - p; n = np.array([-q[1], q[0]]) / np.linalg.norm(q); return (*(p + n * off), math.degrees(math.atan2(-n[0] * np.sign(off), -n[1] * np.sign(off))))
    def post(x, z, yaw, e=1.25): s.put('path_lantern', (x, g(x, z), z), yaw); s.omni('LoopLight', (x, g(x, z) + .74, z), e, 4.6, AMBER, fade=30)
    for i, a in enumerate((3.2, 7.2)): x, z, _ = beside(a, .72 if i % 2 else -.72); post(x, z, i * 31)
    post(18.85, -2.6, 75)
    lit_garden(s, g, beside, post)

def lit_garden(s, g, beside, post):
    """Behind the house: path lanterns, tall crooks, lanterns on the walls and on stones, and low light on stone, shrubs and trees.
    Pools of light every few steps with darkness between them, thinning out towards the trees."""
    far = dict(distance_fade_enabled=True, distance_fade_begin=30.0, distance_fade_length=8.0)
    def stake(n, x, z, tx, tz, up, energy, reach, angle, colour=WARM, fade=30.):
        """A garden spotlight on the ground at x, z, turned towards tx, tz and tipped up."""
        d = math.degrees(math.atan2(x - tx, z - tz)); y = g(x, z); s.put('spot_stake', (x, y, z), d); s.spot(n, (x, y + .17, z), energy, reach, angle, up, d, colour); s.nodes[-1][1].update(far | dict(distance_fade_begin=fade))
    def crook(a, off, e=1.5):
        x, z, yaw = beside(a, off); s.put('crook_lamp', (x, g(x, z), z), yaw - 90); q = math.radians(yaw); s.omni('CrookLight', (x + .4 * math.sin(q), g(x, z) + 1.70, z + .4 * math.cos(q)), e, 5.6, AMBER, fade=32)
    def ground(x, z, k, yaw, e=.8, reach=3.2): s.put('floor_lantern', (x, g(x, z), z), yaw, k); s.omni('GroundLight', (x, g(x, z) + .42 * k + .06, z), e, reach, AMBER, fade=28)
    # Path lanterns, on whichever side the curve opens towards
    for i, (a, o) in enumerate(((15.9, -.72), (20.3, .72), (24.9, -.74), (29.6, .72), (34.0, -.72))): x, z, _ = beside(a, o); post(x, z, 40 + i * 31)
    # Tall crooks mark the turns
    for a, o in ((17.9, -.95), (27.3, -.95), (36.5, -1.0), (41.0, -.95)): crook(a, o)
    # Lanterns on the annex's back wall and beside its corner; candle lanterns grouped in the nook and on the bends
    for x in (5.25, 9.95): s.put('wall_lantern', (x, 2.02, -10.03), 180); s.omni('BracketLight', (x, 1.88, -10.42), .55, 3.4, AMBER, fade=30)
    ground(3.70, -8.45, 1.1, 20); s.put('floor_lantern', (3.36, g(3.36, -8.62), -8.62), 65, .78)
    x, z, _ = beside(22.6, .85); ground(x, z, .9, 15); x, z, _ = beside(32.0, .8); ground(x, z, .85, 50, .7); ground(11.95, -10.75, 1.0, 30, .7, 2.8)
    # Light grazing up the walls
    for x, z, d, e in ((-4.75, -1.0, -90, 1.9), (-4.75, -5.2, -90, 1.6), (-1.9, -7.5, 180, 1.7), (2.2, -7.5, 180, 1.4), (7.6, -10.5, 180, 1.5), (12.0, -6.4, 90, 1.7), (12.0, -8.9, 90, .9)):
        q = math.radians(d); stake('WallWash', x, z, x - math.sin(q), z - math.cos(q), 62, e, 4.8, 60)
    # Shrubs, boulders and the first row of trees
    for x, z, tx, tz, up, e, r, w in SPOTS: stake('PlantLight', x, z, tx, tz, up, e, r, w, fade=34.)
    for x, z, tx, tz in ((-7.3, 5.9, -8.3, 5.7), (-12.2, -1.2, -13.2, -1.4)): stake('TreeWash', x, z, tx, tz, 72, 2.4, 8.0, 42, fade=45.)
# x, z, target x, target z, tilt, energy, reach, cone. Trees take a narrow beam up the trunk; shrubs a wide low one
SPOTS = [(-9.1, -10.9, -9.8, -11.8, 66, 5.0, 10.0, 34), (-2.75, -12.7, -3.2, -13.9, 64, 5.0, 10.0, 34), (3.9, -13.9, 3.6, -15.2, 62, 5.0, 10.0, 40), (9.7, -14.3, 10.1, -15.4, 63, 4.6, 10.0, 40), (15.7, -11.9, 16.5, -12.8, 66, 5.0, 10.0, 34)]

def garden():
    s = Set('Garden'); runs = lights_mesh(); s.inst('StringLights', 'models/string_lights.glb')
    for q in [r[len(r) // 2] for r in runs[0:3:2]] + [runs[1][1], runs[1][-2]]: s.omni('EaveGlow', (q[0], q[1] - .1, q[2] + .28), .95, 3.0, AMBER, fade=34)
    left, right = 1.22, -1.22
    for i, (z, o) in enumerate(((2.45, left), (2.45, right), (5.3, left), (7.0, right), (8.4, left), (10.4, right), (12.3, left), (15.2, right), (18.2, left), (21.4, right), (24.6, left), (27.8, right), (31.0, left))):
        x, zz = side_of_path(z, o); y = float(height(x, zz)); s.put('path_lantern', (x, y, zz), i * 23); s.omni('PathLight', (x, y + .74, zz), 1.15, 4.2, AMBER, shadow=9 if i == 6 else None, fade=38)
    for x, z, y in ((2.45, 5.35, 58), (3.35, 4.45, 58)): s.put('lounger', (x, 0, z), y); s.put('pillow', (x - .50, .47, z - .32), y, pitch=-24); s.seat((x + .12, 1.02, z + .08), y, (.8, .8, 1.5), (0, -.45, -.2), 'Lie back')
    sx, sz, sa = SIGN; sy = float(height(sx, sz)); s.put('house_sign', (sx, sy, sz), sa)
    for d in (1, -1): q = math.radians(sa); s.omni('SignLight', (sx + .24 * d * math.sin(q), sy + 1.10, sz + .24 * d * math.cos(q)), .55, 1.5, AMBER, spec=.2, fade=32)
    grounds(s)
    # Lantern light caught in the old tree over the path
    s.omni('TreeGlow', (1.5, 3.7, 11.0), .55, 5.0, AMBER, spec=.1, fade=45); s.omni('TreeGlowHigh', (3.6, 4.3, 11.2), .9, 5.0, AMBER, spec=.1, fade=45)
    s.put('side_table', (3.35, 0, 5.62)); s.put('table_lantern', (3.35, .46, 5.62)); s.omni('LoungeLight', (3.35, .85, 5.62), .8, 3.4, AMBER); s.put('folded_towels', (3.0, 0, 3.55), 30)
    for x, z in ((14.9, 6.35), (17.9, 5.0), (3.75, 7.9), (7.4, 9.05)): y = max(float(height(x, z)), 0.0); s.put('floor_lantern', (x, y, z), x * 40); s.omni('LawnLight', (x, y + .42, z), .75, 3.2, AMBER, fade=34)
    # The night around the player
    for n, f, p, db, u in (('Crickets', 'crickets', (-9, 1, 9), -17, 9), ('Crickets', 'crickets', (9, 1, 17), -20, 8), ('Crickets', 'crickets', (-2, 3, 27), -18, 8), ('Wind', 'wind', (-9, 7, 6), -13, 14), ('Wind', 'wind', (12, 6, 24), -13, 14), ('Wind', 'wind', (20, 5, -6), -15, 14)): s.sound(n, f'audio/{f}.wav', p, db, 90, 'Ambience', unit=u)
    a = s.node('Birds', 'Node3D', script=s.res('scripts/world/ambience.gd'), calls=Raw('Array[AudioStream]([%s])' % ', '.join(str(s.res(f'audio/{n}.wav')) for n in ('owl_0', 'owl_1', 'bird_0', 'bird_1')))); s.node('Voice', 'AudioStreamPlayer3D', a, volume_db=-13.0, unit_size=10.0, max_distance=90.0, bus=Raw('&"Ambience"'))
    s.write('scenes/world/garden.tscn')

def world():
    s = Set('Main'); s.nodes[0][1]['script'] = s.res('scripts/core/main.gd')
    common = dict(tonemap_mode=4, tonemap_exposure=1.4, tonemap_white=6.0, ssao_radius=.7, ssao_intensity=1.6, ssao_power=1.4, ssr_max_steps=48, ssr_fade_in=.12, ssr_fade_out=1.6, ssr_depth_tolerance=.25, glow_enabled=True, glow_intensity=.55, glow_strength=.95, glow_bloom=.02, glow_blend_mode=1, glow_hdr_threshold=1.1, glow_hdr_scale=1.4)
    sky = s.make('Sky', sky_material=s.res('materials/sky.tres'), radiance_size=3)
    env = s.make('Environment', background_mode=2, sky=sky, background_energy_multiplier=.70, ambient_light_source=3, ambient_light_sky_contribution=1.0, ambient_light_energy=1.45, reflected_light_source=2, sdfgi_enabled=False, sdfgi_cascades=4, sdfgi_min_cell_size=.2, sdfgi_use_occlusion=True, sdfgi_energy=1.1, fog_enabled=True, fog_light_color=col(.20, .26, .40), fog_light_energy=.35, fog_density=.0016, fog_sky_affect=0.0, fog_aerial_perspective=.25, volumetric_fog_density=.006, volumetric_fog_albedo=col(.75, .82, 1), volumetric_fog_length=48.0, volumetric_fog_anisotropy=.35, volumetric_fog_ambient_inject=.15, volumetric_fog_sky_affect=0.0, adjustment_enabled=True, adjustment_contrast=1.06, adjustment_saturation=1.12, **common)
    under = s.make('Environment', background_mode=1, background_color=col(.01, .10, .13), ambient_light_source=2, ambient_light_color=col(.16, .62, .66), ambient_light_energy=.45, fog_enabled=True, fog_light_color=col(.03, .34, .40), fog_light_energy=.8, fog_density=.085, fog_sky_affect=1.0, adjustment_enabled=True, adjustment_saturation=1.1, **common)
    s.node('Environment', 'WorldEnvironment', environment=env)
    m = np.array([.468, .345, -.82]); m /= np.linalg.norm(m); yaw = math.degrees(math.atan2(m[0], m[2])); pitch = -math.degrees(math.asin(m[1]))
    s.node('Moon', 'DirectionalLight3D', transform=xf((0, 30, 0), yaw, pitch), light_color=col(.62, .74, 1), light_energy=.32, light_angular_distance=.6, shadow_caster_mask=3, shadow_enabled=True, shadow_bias=.06, shadow_blur=1.5, directional_shadow_mode=2, directional_shadow_max_distance=90.0, sky_mode=1)
    s.node('Director', 'Node', refs=('world_environment', 'moon'), script=s.res('scripts/world/graphics_director.gd'), world_environment=path('../Environment'), moon=path('../Moon'), underwater_environment=under)
    t = s.node('Terrain', 'Node3D', script=s.res('scripts/world/terrain.gd'), mask=s.res('textures/terrain/mask.png')); s.inst('Ground', 'models/terrain.glb', t); s.inst('Mountains', 'models/mountains.glb')
    s.inst('Vegetation', 'scenes/world/vegetation.scn')
    s.node('Breeze', 'Node', script=s.res('scripts/world/breeze.gd'), origin=V3(FIREPIT[0], 0, FIREPIT[1]))
    leafy = sorted(f for f in glob.glob('../../materials/*.tres') if 'shaders/plants/' in open(f).read() and '_fine' not in f and 'fir_turn' not in f)   # those come with scripts/world/woods.gd
    s.node('Greenery', 'Node', refs=('vegetation',), script=s.res('scripts/world/greenery.gd'), vegetation=path('../Vegetation'), materials=Raw('Array[ShaderMaterial]([%s])' % ', '.join(str(s.res('materials/' + os.path.basename(f))) for f in leafy)), hearth=V3(HEARTH[0], FLOOR + 1.5, HEARTH[2]))
    fx = s.node('PlantFx', 'Node3D', script=s.res('scripts/world/plant_fx.gd'))
    s.node('Petals', 'GPUParticles3D', fx, emitting=False, amount=220, lifetime=14.0, local_coords=False, interpolate=True, fixed_fps=60, visibility_aabb=Raw('AABB(-40, -4, -40, 80, 16, 80)'), process_material=s.make('ShaderMaterial', shader=s.res('shaders/plants/drift.gdshader')), draw_pass_1=s.make('PlaneMesh', size=Raw('Vector2(2, 2)'), subdivide_width=1, subdivide_depth=3, material=s.make('ShaderMaterial', shader=s.res('shaders/plants/petal.gdshader'))), cast_shadow=0, gi_mode=0)
    for n, f in (('Grass', 'rustle_grass'), ('Leaves', 'rustle_leaves'), ('Soft', 'rustle_soft')): s.sound(n, f'audio/{f}.wav', (0, 0, 0), -60, 14, parent=fx)
    s.sound('Brush', 'audio/brush.wav', (0, 0, 0), -8, 14, parent=fx, loop=False)
    s.node('Cushions', 'Node', script=s.res('scripts/world/cushions.gd')); th = s.node('Things', 'Node3D', script=s.res('scripts/world/things.gd')); s.sound('Voice', 'audio/set_cup.wav', (0, 0, 0), -12, 12, parent=th, loop=False); s.node('WetPrints', 'MultiMeshInstance3D', script=s.res('scripts/world/wet_prints.gd'), material_override=s.res('materials/wet_print.tres'))
    s.area('OldOak', (-.45, height(-.45, 11.3) + 1.3, 11.3), (1.0, 1.7, 1.0), 'scripts/world/tree_shake.gd')
    for i in range(4): s.sound(f'Canopy{i + 1}', 'audio/canopy.wav', (0, 6, 0), -40, 34, 'Ambience', fx, unit=6.0)
    q = next(i for i, e in enumerate(s.nodes) if 'name="PlantFx"' in e[0]); s.nodes[q] = (s.nodes[q][0].replace(' type=', ' type=', 1)[:-1] + ' node_paths=PackedStringArray("greenery", "petals", "rustles", "canopies", "brush")]', dict(s.nodes[q][1], greenery=path('../Greenery'), petals=path('Petals'), brush=path('Brush'), rustles=Raw('[%s]' % ', '.join(path(x) for x in ('Grass', 'Leaves', 'Soft'))), canopies=Raw('[%s]' % ', '.join(path(f'Canopy{i + 1}') for i in range(4)))))
    mist = s.node('Mist', 'Node3D')
    for x, y, z, w, h in ((210, -30, -190, 420, 60), (330, -34, -330, 640, 85), (560, -20, -620, 1000, 120), (120, -34, -260, 420, 60), (900, 10, -1100, 1900, 190), (-260, -20, -340, 520, 70)):
        s.node('Card', 'MeshInstance3D', mist, transform=xf((x, y, z), math.degrees(math.atan2(-x, 16 - z))), mesh=s.make('QuadMesh', size=Raw(f'Vector2({w}, {h})'), material=s.res('materials/mist.tres')), cast_shadow=0, gi_mode=0)
    for n in ('Cottage', 'Annex', 'Pool', 'Garden'): s.inst(n, f'scenes/world/{n.lower()}.tscn')
    y = float(height(*SPAWN)); s.inst('Player', 'scenes/player/player.tscn', transform=xf((SPAWN[0], y + .05, SPAWN[1]), 6)); s.nodes[-1] = (s.nodes[-1][0].replace(' instance=', ' groups=["player"] instance='), s.nodes[-1][1])
    for n, f in (('HUD', 'hud'), ('TouchControls', 'touch_controls'), ('PauseMenu', 'pause_menu'), ('DebugOverlay', 'debug_overlay')): s.inst(n, f'scenes/ui/{f}.tscn')
    box = lambda a, b: 'AABB(%s)' % ', '.join('%g' % v for v in (*a, *(q - p for p, q in zip(a, b))))
    s.node('LightZones', 'Node', script=s.res('scripts/world/light_zones.gd'), zones=Raw('Array[AABB]([%s])' % ', '.join(box(a, b) for a, b in ROOMS)))
    # Invisible fence so nobody can wander off the hill
    b = s.node('Fence', 'StaticBody3D', transform=xf((3, 4, 9)))
    for i in range(40):
        a = i * 2 * math.pi / 40; s.node('Side', 'CollisionShape3D', b, transform=xf((38 * math.sin(a), 0, 38 * math.cos(a)), math.degrees(a)), shape=s.make('BoxShape3D', size=V3(6.2, 40, .5)))
    s.write('scenes/main.tscn')

def wav_imports():
    for f in glob.glob('../../audio/*.wav'):
        n = os.path.basename(f); loop = not any(n.startswith(x) for x in ('step_', 'owl', 'bird', 'splash', 'stroke', 'door', 'click', 'pop', 'crackle', 'hiss', 'brush', 'set_', 'page'))
        if not os.path.exists(f + '.import'): open(f + '.import', 'w').write(f'[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[deps]\n\nsource_file="res://audio/{n}"\n\n[params]\n\nforce/8_bit=false\nforce/mono=false\nforce/max_rate=false\nforce/max_rate_hz=44100\nedit/trim=false\nedit/normalize=false\nedit/loop_mode={2 if loop else 1}\nedit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=2\n')
if __name__ == '__main__': wav_imports(); fire_scene(HEARTH_FIRE); fire_scene(PIT_FIRE); cottage(); annex(); pool(); garden(); world()
