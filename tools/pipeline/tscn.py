"""Minimal writer for native Godot text scenes."""
import math, os, re
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
KIND = {'.gdshader': 'Shader', '.gd': 'Script', '.tscn': 'PackedScene', '.scn': 'PackedScene', '.glb': 'PackedScene', '.tres': 'Material', '.wav': 'AudioStream', '.png': 'Texture2D', '.jpg': 'Texture2D'}
class Raw(str): pass
def num(x): return repr(round(float(x), 5)).rstrip('0').rstrip('.') if isinstance(x, float) else str(x)
def V3(*a): return Raw('Vector3(%s)' % ', '.join(num(float(x)) for x in a))
def col(*a): a = list(a) + [1.0] * (4 - len(a)); return Raw('Color(%s)' % ', '.join(num(float(x)) for x in a))
def path(p): return Raw(f'NodePath("{p}")')
def names(*a): return Raw('[%s]' % ', '.join(f'"{x}"' for x in a))
def lit(v):
    if isinstance(v, Raw): return str(v)
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, str): return '"%s"' % v
    return num(v)
def rot(yaw=0, pitch=0, roll=0, s=1.0):
    """Row-major basis for YXZ Euler angles in degrees, with uniform or per-axis scale."""
    y, p, r = (math.radians(a) for a in (yaw, pitch, roll)); cy, sy, cp, sp, cr, sr = math.cos(y), math.sin(y), math.cos(p), math.sin(p), math.cos(r), math.sin(r)
    M = [[cy * cr + sy * sp * sr, -cy * sr + sy * sp * cr, sy * cp], [cp * sr, cp * cr, -sp], [-sy * cr + cy * sp * sr, sy * sr + cy * sp * cr, cy * cp]]
    S = (s, s, s) if isinstance(s, (int, float)) else s
    return [[M[i][j] * S[j] for j in range(3)] for i in range(3)]
def xf(pos=(0, 0, 0), yaw=0, pitch=0, roll=0, s=1.0):
    B = rot(yaw, pitch, roll, s); return Raw('Transform3D(%s)' % ', '.join(num(float(v)) for v in [*B[0], *B[1], *B[2], *pos]))
class Scene:
    def __init__(s, root, kind='Node3D', **props): s.ext, s.sub, s.nodes, s.used, s.root, s.conn = {}, [], [], {}, root, []; s.nodes.append((f'[node name="{root}" type="{kind}"]', props))
    def res(s, p, kind=None):
        if p not in s.ext:
            assert os.path.exists(os.path.join(ROOT, p)), p
            s.ext[p] = (f'{len(s.ext) + 1}', kind or KIND[os.path.splitext(p)[1]])
        return Raw(f'ExtResource("{s.ext[p][0]}")')
    def make(s, kind, **props):
        body = '\n'.join(f'{k} = {lit(v)}' for k, v in props.items()); key = (kind, body)
        for i, b in s.sub:
            if b == key: return Raw(f'SubResource("{i}")')
        i = f'r{len(s.sub)}'; s.sub.append((i, key)); return Raw(f'SubResource("{i}")')
    def name(s, n, parent):
        n = re.sub(r'[^A-Za-z0-9_]', '', n); k = (parent, n); c = s.used.get(k, 0) + 1; s.used[k] = c; return n if c == 1 else f'{n}{c}'
    def node(s, n, kind, parent='.', groups=None, refs=(), **props):
        n = s.name(n, parent); g = (' node_paths=PackedStringArray(%s)' % ', '.join(f'"{r}"' for r in refs) if refs else '') + (f' groups={names(*groups)}' if groups else ''); s.nodes.append((f'[node name="{n}" type="{kind}" parent="{parent}"{g}]', props)); return n if parent == '.' else f'{parent}/{n}'
    def inst(s, n, p, parent='.', **props):
        n = s.name(n, parent); s.nodes.append((f'[node name="{n}" parent="{parent}" instance={s.res(p)}]', props)); return n if parent == '.' else f'{parent}/{n}'
    def tweak(s, n, parent, **props): s.nodes.append((f'[node name="{n}" parent="{parent}"]', props))
    def write(s, p):
        out = [f'[gd_scene load_steps={len(s.ext) + len(s.sub) + 1} format=3]', '']
        out += [f'[ext_resource type="{k}" path="res://{q}" id="{i}"]' for q, (i, k) in s.ext.items()] + ['']
        for i, (k, b) in s.sub: out += [f'[sub_resource type="{k}" id="{i}"]', b, '']
        for h, props in s.nodes: out += [h] + [f'{k} = {lit(v)}' for k, v in props.items() if v is not None] + ['']
        out += s.conn; f = os.path.join(ROOT, p); os.makedirs(os.path.dirname(f), exist_ok=True); open(f, 'w').write('\n'.join(out).rstrip() + '\n')
