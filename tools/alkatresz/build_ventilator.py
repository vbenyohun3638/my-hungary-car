# Elektromos hűtőventilátor a "Dual-flow Radiator" modellből (Steven Samuel, Sketchfab, CC-BY-4.0).
# Csak a ventilátor (lapátok + keret) kell belőle, a hűtő marad a régi.
# Használat: python build_ventilator.py <kicsomagolt_zip_mappa> <projekt_mappa>
# Kimenet: models/huto/ventilator.glb: közepe az origóban, tengelye +Z (a motor felőli oldal), 36 cm átmérő
import sys, os, numpy as np, trimesh
SRC, PROJ = sys.argv[1], sys.argv[2]
sc = trimesh.load(os.path.join(SRC, "scene.gltf"), force="scene")
T, g = sc.graph["Object_14"]          # a ventilátor (a többi a hűtő maga)
m = sc.geometry[g].copy(); m.apply_transform(T)
m.apply_scale(0.001)                   # mm -> m
lo, hi = m.bounds
ctr = (lo + hi) / 2
m.apply_translation(-ctr)
# a motor (agy) melyik oldalon dudorodik ki: arra legyen a +Z
v = m.vertices
r = np.hypot(v[:, 0], v[:, 1])
agy = v[r < 0.04]
if agy[:, 2].mean() < 0:
    m.apply_transform(trimesh.transformations.rotation_matrix(np.pi, [0, 1, 0]))
d = max(m.extents[0], m.extents[1])
m.apply_scale(0.36 / d)
m.visual = trimesh.visual.ColorVisuals(m, face_colors=[22, 22, 23, 255])
print("méret:", m.extents.round(3), "háromszög:", len(m.faces))
os.makedirs(os.path.join(PROJ, "models", "huto"), exist_ok=True)
s = trimesh.Scene(); s.add_geometry(m, node_name="ventilator", geom_name="ventilator")
s.export(os.path.join(PROJ, "models", "huto", "ventilator.glb"))
