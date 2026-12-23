"""Fails if any scene, material, script or import points at a missing res:// file."""
import glob, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
bad = 0
for f in [p for e in ('tscn', 'tres', 'gd', 'gdshader', 'godot', 'cfg') for p in glob.glob(f'**/*.{e}', recursive=True)]:
    for r in set(re.findall(r'"\*?res://([^"%]+\.[a-z0-9]+)"', open(f).read())):
        if not r.startswith('.godot') and not os.path.exists(r): bad += 1; print(f, '->', r)
print(bad, 'missing references'); sys.exit(bad > 0)
