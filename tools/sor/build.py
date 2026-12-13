# A sörös rekesz modellje: "Duff Beer Pack" (quentin.cdt, Sketchfab, CC-BY-4.0, kredit: docs/KREDITEK.txt).
# A rajzfilmes márkanevet és logót lecseréljük egy kitalált magyar sörre ("Balatoni Világos"):
#   - új címke és nyakcímke a palack textúráján, új rekesz-textúra,
#   - a normal map és a metal/rough textúra kimarad (abban dombornyomva benne volt a régi felirat),
#   - csak a rekesz és a 12 palack marad (a stúdió-háttér, a bemutató palack és kupakok kimaradnak).
# Használat: python build.py <a kicsomagolt zip mappája> <kimeneti mappa, pl. models/sor>
import json, os, shutil, sys
from PIL import Image, ImageDraw, ImageFont

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FS = "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
KREM = (240, 228, 196)
ZOLD = (24, 78, 46)
ARANY = (196, 158, 64)
SOTET = (30, 24, 18)

def kozep(d, xy, t, f, c):
    b = d.textbbox((0, 0), t, font=f)
    d.text((xy[0] - (b[2] - b[0]) / 2 - b[0], xy[1] - (b[3] - b[1]) / 2 - b[1]), t, font=f, fill=c)

def hullam(d, x0, x1, y, amp, c, w):
    import math
    pts = [(x, y + amp * math.sin((x - x0) / (x1 - x0) * 6.28 * 2)) for x in range(int(x0), int(x1), 4)]
    d.line(pts, fill=c, width=w)

def cimke(d, x0, y0, x1, y1, s):
    # krémszínű címke zöld kerettel, arany csíkkal, "BALATONI / Világos sör"
    d.rectangle([x0, y0, x1, y1], fill=KREM)
    d.rectangle([x0, y0, x1, y0 + (y1 - y0) * 0.14], fill=ZOLD)
    d.rectangle([x0 + 8 * s, y0 + 8 * s, x1 - 8 * s, y1 - 8 * s], outline=ZOLD, width=int(5 * s))
    d.line([(x0, y0 + (y1 - y0) * 0.14), (x1, y0 + (y1 - y0) * 0.14)], fill=ARANY, width=int(6 * s))
    cx = (x0 + x1) / 2
    h = y1 - y0
    kozep(d, (cx, y0 + h * 0.07), "ALAPÍTVA 1926", ImageFont.truetype(FB, int(h * 0.05)), KREM)
    kozep(d, (cx, y0 + h * 0.36), "BALATONI", ImageFont.truetype(FS, int(h * 0.17)), ZOLD)
    hullam(d, x0 + (x1 - x0) * 0.15, x1 - (x1 - x0) * 0.15, y0 + h * 0.52, h * 0.02, (40, 110, 160), int(6 * s))
    kozep(d, (cx, y0 + h * 0.66), "Világos sör", ImageFont.truetype(FS, int(h * 0.11)), SOTET)
    kozep(d, (cx, y0 + h * 0.85), "0,5 l  •  4,5% alk.", ImageFont.truetype(FB, int(h * 0.055)), SOTET)

# ---- palack
im = Image.open(os.path.join(src, "textures/lambert2_baseColor.png")).convert("RGBA").resize((2048, 2048), Image.LANCZOS)
d = ImageDraw.Draw(im)
s = 2048 / 768
cimke(d, 306 * s, 470 * s, 572 * s, 703 * s, s)
# nyakcímke: a régi kerek logó helyére saját (zöld kör, krém B betű, arany perem)
cx, cy, r = 710 * s, 377 * s, 46 * s
d.ellipse([cx - r - 6 * s, cy - r - 6 * s, cx + r + 6 * s, cy + r + 6 * s], fill=ARANY)
d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=ZOLD)
kozep(d, (cx, cy), "B", ImageFont.truetype(FS, int(r * 1.3)), KREM)
im.save(os.path.join(out, "sor_palack.png"))

# ---- rekesz: sötétzöld, közepén a címke
lg = Image.new("RGB", (1024, 1024), (30, 92, 52))
d = ImageDraw.Draw(lg)
for y in range(0, 1024, 32):
    d.line([(0, y), (1024, y)], fill=(26, 84, 47), width=2)
cimke(d, 262, 300, 762, 700, 1.0)
lg.save(os.path.join(out, "sor_rekesz.png"))

# ---- glTF: csak a rekesz (Object_81, Object_82) és a 12 palack, új textúrákkal
g = json.load(open(os.path.join(src, "scene.gltf")))
g["images"] = [{"uri": "sor_palack.png"}, {"uri": "sor_rekesz.png"}]
g["textures"] = [{"sampler": 0, "source": 0}, {"sampler": 0, "source": 1}]
for m in g["materials"]:
    pbr = m.setdefault("pbrMetallicRoughness", {})
    m.pop("normalTexture", None)
    pbr.pop("metallicRoughnessTexture", None)
    if m["name"] == "lambert2":
        pbr["baseColorTexture"] = {"index": 0}
        pbr["metallicFactor"] = 0.0
        pbr["roughnessFactor"] = 0.18
    elif m["name"] in ("logo", "boite"):
        pbr["baseColorTexture"] = {"index": 1}
        pbr["roughnessFactor"] = 0.55
kidob = {"duff_beer_7", "Plane_9", "Bottle_low_part_10", "Bottle_hupper_part_11"}
root = g["nodes"][2]
root["children"] = [c for c in root["children"] if g["nodes"][c].get("name") not in kidob]
g["asset"]["extras"] = {"credit": "Based on 'Duff Beer Pack' by quentin.cdt (Sketchfab), CC-BY-4.0; retextured"}
json.dump(g, open(os.path.join(out, "sor.gltf"), "w"))
shutil.copy(os.path.join(src, "scene.bin"), os.path.join(out, "scene.bin"))
print("kész:", out)
