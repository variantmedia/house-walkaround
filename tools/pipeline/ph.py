"""Converts Poly Haven models: decimates with Blender, merges by material and writes GLB plus shrunken textures."""
import bpy, sys, os, json, glob, shutil
import numpy as np, cv2
from kit import Kit
SRC = '/opt/assets/mod'
# id: (triangle budget per file, texture size, split into separate files)
SPEC = {
 'ArmChair_01': (5600, 1024, 0), 'sofa_03': (7000, 1024, 0), 'sofa_02': (2700, 1024, 0), 'dining_chair_02': (4000, 512, 0), 'round_wooden_table_01': (4000, 1024, 0), 'bar_chair_round_01': (4000, 512, 0),
 'tea_set_01': (9000, 512, 0), 'pot_enamel_01': (2500, 512, 0), 'brass_pot_01': (2500, 512, 0), 'electric_stove': (5000, 1024, 0), 'wine_bottles_01': (7000, 512, 0), 'wooden_bowl_01': (2500, 512, 0), 'food_apple_01': (900, 256, 0),
 'carrot_cake': (3000, 512, 0), 'wooden_cutting_board': (1500, 512, 0), 'potted_plant_01': (16000, 512, 0), 'potted_plant_02': (14000, 512, 0), 'potted_plant_04': (5000, 512, 0), 'planter_box_02': (3000, 512, 0),
 'planter_pot_clay': (2000, 512, 0), 'ceramic_vase_01': (1800, 256, 0), 'brass_candleholders': (12000, 512, 0), 'throw_pillows_01': (4000, 512, 0), 'wicker_basket_01': (7000, 512, 0), 'mantel_clock_01': (6000, 512, 0),
 'vintage_grandfather_clock_01': (8000, 1024, 0), 'dartboard': (3000, 512, 0), 'chess_set': (12000, 512, 0), 'fancy_picture_frame_01': (938, 512, 0), 'fancy_picture_frame_02': (5000, 512, 0), 'vintage_cabinet_01': (14000, 1024, 0),
 'side_table_01': (2700, 512, 0), 'side_table_tall_01': (3000, 512, 0), 'wooden_lantern_01': (4000, 512, 0), 'lantern_chandelier_01': (5900, 512, 0), 'Rockingchair_01': (6000, 512, 0), 'vintage_electric_kettle': (5000, 512, 0),
 'book_encyclopedia_set_01': (6000, 512, 0),
 'fern_02': (6200, 512, 1), 'shrub_03': (12000, 512, 1), 'shrub_sorrel_01': (3300, 512, 0), 'periwinkle_plant': (4500, 512, 1), 'calathea_orbifolia_01': (3400, 512, 1),
 'namaqualand_boulder_03': (4500, 1024, 0), 'namaqualand_boulder_04': (4500, 1024, 0), 'namaqualand_boulder_05': (4000, 1024, 0), 'namaqualand_boulder_06': (4500, 1024, 0), 'rock_moss_set_01': (2200, 1024, 1), 'rock_moss_set_02': (1800, 1024, 1), 'tree_stump_01': (4000, 1024, 0),
}
MATS = {}
def tex(i, m, size):
    """Copies a glTF material's textures as <material>_{diff,nor,arm}; returns the material record."""
    name = 'ph_' + m.name.split('.')[0]; ims = {}
    for n in (m.node_tree.nodes if m.node_tree else []):
        if n.type == 'TEX_IMAGE' and n.image:
            f = os.path.basename(n.image.filepath); k = 'nor' if '_nor_' in f else 'arm' if ('_arm_' in f or '_rough_' in f) else 'diff' if '_diff_' in f else None
            if k: ims[k] = bpy.path.abspath(n.image.filepath)
    rec = {'alpha': False, 'tex': {}, 'rough_only': '_rough_' in ims.get('arm', '')}; bs = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if bs: rec['color'] = list(bs.inputs['Base Color'].default_value)[:3]; rec['rough'] = bs.inputs['Roughness'].default_value; rec['metal'] = bs.inputs['Metallic'].default_value; tr = bs.inputs.get('Transmission Weight'); rec['glass'] = bool(tr and tr.default_value > .3)
    for k, p in ims.items():
        a = cv2.imread(p, 1); s = size if a.shape[0] >= size else a.shape[0]; a = cv2.resize(a, (s, s), interpolation=cv2.INTER_AREA); ext = 'jpg'
        if k == 'diff':
            stem = os.path.basename(p).split('_diff_')[0]; best = None
            for q in glob.glob(f'{SRC}/{i}/alpha/*.png'):
                key = os.path.basename(q)[:-4].lower().replace('_alpha', '').replace('alpha', '').replace('opacity', '')
                if (key and stem.lower().endswith(key)) or (not key and stem.lower() == i.lower()): best = q
            if best and ('leaves' in stem or 'label' in stem or i in ('fern_02', 'shrub_03', 'shrub_sorrel_01', 'periwinkle_plant', 'calathea_orbifolia_01')):
                al = cv2.resize(cv2.imread(best, 0), (s, s), interpolation=cv2.INTER_AREA); a = np.dstack([a, al]); ext = 'png'; rec['alpha'] = True
        cv2.imwrite(f'../../textures/ph/{name}_{k}.{ext}', a, [cv2.IMWRITE_JPEG_QUALITY, 88] if ext == 'jpg' else [cv2.IMWRITE_PNG_COMPRESSION, 9]); rec['tex'][k] = f'{name}_{k}.{ext}'
    MATS[name] = rec; return name
def grab(objs, k, budget, center):
    total = 0; P0 = []
    dg = lambda: bpy.context.evaluated_depsgraph_get()
    for o in objs: o.data.calc_loop_triangles(); total += len(o.data.loop_triangles)
    ratio = min(1, budget / max(total, 1))
    if ratio < .97:
        for o in objs: md = o.modifiers.new('d', 'DECIMATE'); md.ratio = ratio; md.use_collapse_triangulate = True
    data = []
    for o in objs:
        e = o.evaluated_get(dg()); me = e.to_mesh(); me.calc_loop_triangles(); n = len(me.loops)
        if not len(me.loop_triangles): continue
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); M = np.array(o.matrix_world); co = co @ M[:3, :3].T + M[:3, 3]
        lv = np.empty(n, np.int32); me.loops.foreach_get('vertex_index', lv); nr = np.empty(n * 3, np.float32); me.corner_normals.foreach_get('vector', nr); nr = nr.reshape(-1, 3) @ np.linalg.inv(M[:3, :3])
        uv = np.zeros(n * 2, np.float32); me.uv_layers and me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2) * [1, -1] + [0, 1]
        T = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get('loops', T); mi = np.empty(len(me.loop_triangles), np.int32); me.loop_triangles.foreach_get('material_index', mi); T = T.reshape(-1, 3)
        V = co[lv]; sw = lambda a: np.c_[a[:, 0], a[:, 2], -a[:, 1]]; data.append((sw(V), sw(nr), uv, T, mi, [s.material.name for s in o.material_slots]))
    allv = np.concatenate([d[0] for d in data]); off = np.array([(allv[:, 0].min() + allv[:, 0].max()) / 2, allv[:, 1].min(), (allv[:, 2].min() + allv[:, 2].max()) / 2]) if center else np.zeros(3)
    for V, N, UV, T, mi, names in data:
        for m in np.unique(mi):
            f = T[mi == m]; key = np.round(np.c_[V, N, UV][f.ravel()], 4); u, ix, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); src = f.ravel()[ix]
            k.add('ph_' + names[m].split('.')[0], V[src] - off, inv.reshape(-1, 3), N[src], UV[src])
    return allv.max(0) - allv.min(0)
def convert(i):
    budget, size, split = SPEC[i]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{SRC}/{i}/{i}.gltf'); obs = [o for o in bpy.data.objects if o.type == 'MESH']
    for m in bpy.data.materials: tex(i, m, size)
    out = []
    for n, g in ([(f'_{chr(97 + a)}', [o]) for a, o in enumerate(sorted(obs, key=lambda o: o.name))] if split else [('', obs)]):
        k = Kit(1); k.node = 'Mesh'; d = grab(g, k, budget, True); k.write(f'../../models/ph/{i.lower()}{n}.glb'); out.append((i.lower() + n, [round(float(x), 3) for x in d]))
    return out
if __name__ == '__main__':
    os.makedirs('../../models/ph', exist_ok=True); os.makedirs('../../textures/ph', exist_ok=True); part, of = int(sys.argv[1]), int(sys.argv[2]); sizes = {}
    from fetch_assets import MODELS
    ids = [i for i in SPEC if i in MODELS]
    for i in ids[part::of]: sizes.update(convert(i))
    json.dump(dict(mats=MATS, sizes=sizes), open(f'build_ph_{part}.json', 'w'))
