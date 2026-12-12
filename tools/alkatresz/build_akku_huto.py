# Az új akkumulátor és hűtő modellje (Sketchfab, CC-BY-4.0, ld. docs/KREDITEK.txt).
# Használat: python build_akku_huto.py <akku scene.gltf> <huto scene.gltf> <kimeneti mappa (models)>
# Az akku: talpa közepén az origó, +x felé a negatív pólus (az autóban a pozitív a -x oldalon).
# A gyári márkacímke helyére saját (kitalált) címke kerül.
# A hűtő: autó-koordinátában, a középpontja az origó (a hely: 0, 0.45, -1.635).
import sys, os, numpy as np, trimesh
from PIL import Image, ImageDraw, ImageFont
from trimesh.visual.material import PBRMaterial
from trimesh.visual import TextureVisuals

akku_src, huto_src, out = sys.argv[1:4]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

def font(sz):
    return ImageFont.truetype(FONT, sz)

# ------------------------------------------------------------ akkumulátor
AK = 0.0255
s = trimesh.load(akku_src)
m = s.to_geometry()
mat = m.visual.material
base = mat.baseColorTexture.convert("RGB")
d = ImageDraw.Draw(base)
d.rectangle((70, 30, 845, 385), fill=(14, 14, 15))      # a régi címke helye (fekete)
mat.baseColorTexture = base.resize((1024, 1024))
for k in ("normalTexture", "metallicRoughnessTexture", "occlusionTexture"):
    t = getattr(mat, k, None)
    if t is not None:
        setattr(mat, k, t.resize((1024, 1024)))
T = np.eye(4)
T[:3, :3] = np.diag([-1.0, 1.0, -1.0]) * AK                # 180°-kal elforgatva
T[:3, 3] = [0.0, 2.688 * AK, 0.0]
m.apply_transform(T)
m.visual.material = mat
# az új címke a ház elején (a forgatás után a -z oldal)
W, H = 1024, 432
lab = Image.new("RGB", (W, H), (18, 18, 20))
d = ImageDraw.Draw(lab)
d.rectangle((0, 40, 700, 392), fill=(222, 168, 22))
d.rectangle((0, 120, 700, 312), fill=(36, 70, 140))
d.text((30, 128), "BALATON", font=font(118), fill=(255, 255, 255))
d.text((34, 52), "AKKU  ·  SZÉNÁSI MŰVEK", font=font(46), fill=(20, 20, 20))
d.text((34, 322), "INDÍTÓAKKUMULÁTOR", font=font(50), fill=(20, 20, 20))
d.rectangle((730, 40, 1000, 392), fill=(40, 40, 44))
d.text((760, 60), "12V", font=font(84), fill=(240, 240, 240))
d.text((760, 160), "45Ah", font=font(84), fill=(240, 240, 240))
d.text((760, 268), "360A EN", font=font(48), fill=(222, 168, 22))
lw, lh = 6.68 * AK, 2.82 * AK
zf = -2.536 * AK
yc = 2.688 * AK
v = np.array([[lw/2, yc-lh/2, zf], [-lw/2, yc-lh/2, zf], [-lw/2, yc+lh/2, zf], [lw/2, yc+lh/2, zf]])
uv = np.array([[0, 0], [1, 0], [1, 1], [0, 1]], float)
f = np.array([[0, 1, 2], [0, 2, 3]])
q = trimesh.Trimesh(v, f, process=False)
lm = PBRMaterial(name="akku_cimke", baseColorTexture=lab, roughnessFactor=0.55, metallicFactor=0.0)
q.visual = TextureVisuals(uv=uv, material=lm)
os.makedirs(os.path.join(out, "akku"), exist_ok=True)
sc = trimesh.Scene()
sc.add_geometry(m, node_name="akku_test", geom_name="akku_test")
sc.add_geometry(q, node_name="akku_cimke", geom_name="akku_cimke")
sc.export(os.path.join(out, "akku", "akku.glb"))
print("akku", m.bounds.round(4).tolist())

# ------------------------------------------------------------ hűtő
s = trimesh.load(huto_src)
sc = trimesh.Scene()
SX, SY, SZ = 0.185, 0.1227, 0.143
R = np.array([[0, 0, -SX], [0, SY, 0], [SZ, 0, 0]])
c = np.array([0.118, 0.06, -0.04])
for n in s.graph.nodes_geometry:
    Tn, g = s.graph[n]
    g2 = s.geometry[g].copy()
    g2.apply_transform(Tn)
    Tm = np.eye(4)
    Tm[:3, :3] = R
    Tm[:3, 3] = -R @ c
    g2.apply_transform(Tm)
    tex = g2.visual.material.baseColorTexture
    if tex is not None and max(tex.size) > 1024:
        g2.visual.material.baseColorTexture = tex.convert("RGB").resize((1024, 1024))
    nev = "huto_mag" if g2.visual.material.name == "Material" else "huto_keret"
    g2.visual.material.name = nev
    sc.add_geometry(g2, node_name=nev, geom_name=nev)
    print("huto", g2.bounds.round(4).tolist())
os.makedirs(os.path.join(out, "huto"), exist_ok=True)
sc.export(os.path.join(out, "huto", "huto.glb"))
