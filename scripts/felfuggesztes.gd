class_name Felfuggesztes
extends Node
# Szétszerelhető első és hátsó felfüggesztés (My Summer Car módra).
# Első: segédkeret (a kormányművel), alsó lengőkarok, csonkállványok, gólyalábak, rövid rugók,
#       lengéscsillapítók, kormányösszekötő rudak, féktárcsák, féknyergek, féltengelyek.
# Hátsó: hosszlengőkarok, rugók, lengéscsillapítók, dobfékek.
# Modellek (CC-BY-4.0, ld. docs/KREDITEK.txt): "Suzuki Cappuccino Front Subframe" by Williamdavies,
# "MACHPERSON SUSPENSION (STRUD)" és "COIL SPRING" by VR DESIGNER,
# "Low Poly Brakes" by themodel_finder (mind Sketchfab).
# A modellek: models/felfuggesztes/felfuggesztes.glb (tools/felfuggesztes/build.py), a helyek és
# csavarok: FelfuggesztesAdatok. A féktárcsa, a féknyereg és a féltengely a meglévő modellből jön.
#
# Hatás a vezetésre: rugó nélkül leül az a sarok, csillapító nélkül pattog, kormányrúd nélkül az a
# kerék nem kormányoz, féknyereg / dobfék nélkül nem fékez, bármelyik féltengely nélkül nem hajt
# (nyitott differenciálmű), laza csavarral csúszkál a kerék. Ahol nincs tartó rész (lengőkar,
# segédkeret), ott az autó egy bakon áll. Hiányzó kerék vagy bak esetén az autót a fizika nem
# hagyja elgurulni (_tart_helyben).

const GLB := "res://models/felfuggesztes/felfuggesztes.glb"
const KEREK_Y := 0.292
# a régi, egyszerű felfüggesztés az autó modelljében (ezeket az új váltja)
const REGI := ["elso_felfuggesztes_", "elso_segedkeret", "hatso_felfuggesztes", "kormanymu"]

var asm                          # AutoSzereles
var car                          # Jarmu
var helyek := {}                 # azonosító -> CarSlot
var anyag_szkenn: StandardMaterial3D
var allapot := {}                # VehicleWheel3D -> {rugo, csill, kormany, fek, hordoz, kesz}
var hajt := true
var anyagok := {}                # anyagnév (a mesh nevének vége) -> StandardMaterial3D
var bakok := {}                  # VehicleWheel3D -> bak (Node3D)
var agyak := {}                  # VehicleWheel3D -> a kerékagy hálói (csak a csonkállvánnyal / lengőkarral látszanak)
var horgony := Vector3.ZERO      # ahol az álló autót tartjuk (_tart_helyben)
var horgony_elore := Vector3.FORWARD
var horgony_van := false

# a modell anyagai: [érdesség, fémesség]; a szín a csúcsszínben van (build.py ANYAG)
const ANYAG := {"festek": [0.42, 0.35], "ontvas": [0.7, 0.45], "acel": [0.32, 0.85],
		"krom": [0.12, 1.0], "gumi": [0.9, 0.0], "rugo": [0.38, 0.2]}
# a kiterítés helye a garázs padlóján (a munkapad és az autó között) és a kerekek oszlopa
# a szétszedett elemek helye a padlón: a nyugati fal kannái és az autó között, a hátsó fal mentén
const FOLD_X0 := 10.98
const FOLD_X1 := 12.95
const FOLD_Z0 := 0.28
const FOLD_Z1 := 2.05
const KEREK_OSZLOP := Vector3(10.55, 0.03, 1.0)

func epit(p_asm, model: Node3D) -> void:
	asm = p_asm
	car = asm.car
	anyag_szkenn = StandardMaterial3D.new()
	anyag_szkenn.vertex_color_use_as_albedo = true
	anyag_szkenn.vertex_color_is_srgb = true
	anyag_szkenn.roughness = 0.8
	anyag_szkenn.metallic = 0.25
	anyag_szkenn.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in ANYAG:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = ANYAG[k][0]
		m.metallic = ANYAG[k][1]
		m.metallic_specular = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		anyagok[k] = m
	for n in model.get_children():
		var nm := String(n.name)
		for r in REGI:
			if nm.begins_with(r):
				n.queue_free()
				break
	# a motortér alján lévő nagy fehér lap (a régi beltér része) eltakarta a segédkeretet
	var lap := model.get_node_or_null("belso__sw_inner_2") as MeshInstance3D
	if lap != null:
		_kivag(lap, AABB(Vector3(-0.47, 0.265, -1.46), Vector3(0.94, 0.045, 0.57)))
	# a ferde gólyalábaknak lyuk a kerékjárat belső falán
	for l in FelfuggesztesAdatok.ADAT.get("lyukak", []):
		var mi := model.get_node_or_null(String(l[0])) as MeshInstance3D
		if mi != null:
			var lo := _v3(l[1])
			_kivag(mi, AABB(lo, _v3(l[2]) - lo))
	if not ResourceLoader.exists(GLB):
		push_warning("Nincs meg a felfüggesztés modellje: " + GLB)
		return
	var sc: Node3D = (load(GLB) as PackedScene).instantiate()
	var meshek := {}
	var utkozok := {}
	for n in sc.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if not nm.begins_with("felf_"):
			continue
		var id := nm.trim_prefix("felf_").get_slice("__", 0)
		if nm.ends_with("__utkozo"):
			utkozok[id] = n
		else:
			if not meshek.has(id):
				meshek[id] = []
			meshek[id].append(n)
	for a in FelfuggesztesAdatok.ADAT["alkatreszek"]:
		if a["id"] == "dobfek":
			continue
		_szkenn_resz(a, meshek.get(a["id"], []), utkozok.get(a["id"]))
	for w in car.front:
		_tarcsa(w)
		_nyereg(w)
		_felteng(w)
	for w in car.rear:
		_dob(w, meshek.get("dobfek", []))
	sc.queue_free()
	_fuggosegek()
	for w in car.front + car.rear:
		_bak(w)
		agyak[w] = []
		for n in w.get_children():
			if n is MeshInstance3D and not String(n.name).begins_with("kerek_"):
				agyak[w].append(n)
	for w in car.front + car.rear:
		allapot[w] = {}
	sync()

# ---------------------------------------------------------------- segédek

static func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _oldal(w: VehicleWheel3D) -> String:
	return "bal" if String(w.name).ends_with("bal") else "jobb"

func _anyag(mi: MeshInstance3D) -> Material:
	var k := String(mi.name).get_slice("__", String(mi.name).get_slice_count("__") - 1)
	return anyagok.get(k, anyag_szkenn)

# a háló azon háromszögeinek törlése, amelyek közepe a dobozban van (autó-koordinátában)
static func _kivag(mi: MeshInstance3D, box: AABB) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null:
		return
	var uj := ArrayMesh.new()
	for si in range(src.get_surface_count()):
		var arr := src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx.resize(v.size())
			for i in range(v.size()):
				idx[i] = i
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c := mi.transform * ((v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0)
			if box.has_point(c):
				continue
			keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
		arr[Mesh.ARRAY_INDEX] = keep
		uj.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		uj.surface_set_material(uj.get_surface_count() - 1, src.surface_get_material(si))
	mi.mesh = uj

func _kerek_kozep(w: VehicleWheel3D) -> Vector3:
	return Vector3(w.position.x, KEREK_Y, w.position.z)

func _kerek_slot(w: VehicleWheel3D) -> CarSlot:
	return asm.kerek_slotok.get(w)

func _nyereg_piv(w: VehicleWheel3D) -> Node3D:
	for f in asm.fekek:
		if f[0] == w:
			return f[1]
	return null

func _slot(parent: Node3D, pos: Vector3, id: String, tipus: String, nev: String, sugar: float) -> CarSlot:
	var s := CarSlot.new()
	s.name = "Hely_" + id
	s.part_id = tipus
	s.slot_name = nev + " helye"
	s.position = pos
	s.sugar = sugar
	s.on_change = asm._slot_valtozott
	parent.add_child(s)
	asm.slots.append(s)
	helyek[id] = s
	return s

func _csavar(s: CarSlot, pos: Vector3, nev: String, meret: int, ax: Vector3, ut: float) -> Csavar:
	var c: Csavar = asm._csavar(s, pos, nev, meret, ax, ut, 0.016)
	AutoSzereles.hatlap(c.forgo, Vector3.ZERO, meret, meret * 0.0007, ax)
	AutoSzereles.henger(c.forgo, -ax * 0.008, meret * 0.0004, 0.016, AutoSzereles.anyag(Color(0.5, 0.5, 0.5), 0.4, 0.8), AutoSzereles._tengely_rot(ax), 8)
	return c

func _doboz_alak(p: CarPart, lo: Vector3, hi: Vector3) -> CollisionShape3D:
	var bs := BoxShape3D.new()
	bs.size = (hi - lo).max(Vector3(0.03, 0.03, 0.03))
	var cs := CollisionShape3D.new()
	cs.shape = bs
	cs.position = (lo + hi) / 2.0
	p.add_child(cs)
	return cs

# ---------------------------------------------------------------- a szkennből és a többi modellből épülő részek

func _szkenn_resz(a: Dictionary, ms: Array, utk) -> void:
	var id: String = a["id"]
	var piv := _v3(a["pivot"])
	var parent: Node3D = car
	var spos := piv
	if a["szulo"] == "kerek":
		# a csonkállvány a kerékkel kormányoz és rugózik: a féknyereg forgópontjára kerül
		var w: VehicleWheel3D = car.get_node("Kerek_elso_" + id.get_slice("_", 1))
		parent = _nyereg_piv(w)
		spos = piv - _kerek_kozep(w)
	var s := _slot(parent, spos, id, a["tipus"], a["nev"], a["sugar"])
	var p: CarPart = asm._uj_resz(a["tipus"], a["nev"], a["tomeg"])
	# a két oldalon közös alkatrész (rugó, csillapító) a másik oldalon 180°-kal elfordítva ül
	s.oldal = int(a.get("oldal", 0))
	p.oldal = s.oldal
	for mi in ms:
		mi.owner = null
		mi.reparent(p, false)
		mi.position -= piv
		(mi as MeshInstance3D).material_override = _anyag(mi)
	var laza := _doboz_alak(p, _v3(a["aabb"][0]) - piv, _v3(a["aabb"][1]) - piv)
	if utk != null:
		var faces: PackedVector3Array = (utk as MeshInstance3D).mesh.get_faces()
		for i in range(faces.size()):
			faces[i] = (utk as MeshInstance3D).transform * faces[i] - piv
		var cps := ConcavePolygonShape3D.new()
		cps.set_faces(faces)
		cps.backface_collision = true
		var fix := CollisionShape3D.new()
		fix.shape = cps
		p.add_child(fix)
		p.fix_alak = fix
		p.laza_alak = laza
	for cs in a["csavarok"]:
		_csavar(s, _v3(cs["pos"]) - piv, cs["nev"], int(cs["meret"]), _v3(cs["tengely"]), cs["ut"])
	s.felszerel(p, true)

# féktárcsa: a meglévő tárcsa-mesh a kerékről (a kerékkel forog), két 10-es rögzítőcsavarral
func _tarcsa(w: VehicleWheel3D) -> void:
	var o := _oldal(w)
	var grp := "kerek_" + String(w.name).trim_prefix("Kerek_")
	var ms: Array = []
	for n in w.get_children():
		if String(n.name).begins_with(grp + "__") and String(n.name).contains("fektarcsa"):
			ms.append(n)
	if ms.is_empty():
		return
	var aabb := AABB()
	for i in range(ms.size()):
		var b: AABB = ms[i].transform * (ms[i] as MeshInstance3D).get_aabb()
		aabb = b if i == 0 else aabb.merge(b)
	var kp := aabb.get_center()
	var s := _slot(w, kp, "fektarcsa_" + o, "fektarcsa", "Féktárcsa", 0.18)
	s.oldal = -1 if o == "bal" else 1
	var p: CarPart = asm._uj_resz("fektarcsa", "Féktárcsa", 4.0)
	p.oldal = s.oldal
	for mi in ms:
		var t: Transform3D = mi.transform
		mi.owner = null
		mi.reparent(p, false)
		mi.transform = Transform3D(t.basis, t.origin - kp)
	var cyl := CylinderShape3D.new()
	cyl.radius = asm.DISC_R
	cyl.height = 0.03
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	cs.rotation_degrees = Vector3(0, 0, 90)
	p.add_child(cs)
	var kifele := Vector3.LEFT if o == "bal" else Vector3.RIGHT
	for yz in [Vector2(0.0, 0.05), Vector2(0.0, -0.05)]:
		_csavar(s, kifele * 0.012 + Vector3(0, yz.x, yz.y) + Vector3(0, 0.0, 0), "tárcsa rögzítő", 10, kifele, 0.01)
	s.felszerel(p, true)

# féknyereg: a meglévő nyereg (_fek) a féknyereg-forgóponton; két 14-es csavar a csonkállványhoz
func _nyereg(w: VehicleWheel3D) -> void:
	var o := _oldal(w)
	var piv := _nyereg_piv(w)
	if piv == null or piv.get_child_count() == 0:
		return
	var tarto: Node3D = piv.get_child(0)
	var s := _slot(piv, Vector3.ZERO, "feknyereg_" + o, "feknyereg", "Féknyereg", 0.15)
	s.transform = tarto.transform
	s.oldal = -1 if o == "bal" else 1
	var p: CarPart = asm._uj_resz("feknyereg", "Féknyereg", 2.5)
	p.oldal = s.oldal
	for n in tarto.get_children():
		n.reparent(p, false)
	tarto.queue_free()
	var sg := 1.0 if o == "bal" else -1.0
	var xd := 0.0365 * sg
	var x1 := xd - 0.02 * sg
	var x2 := xd + 0.05 * sg
	_doboz_alak(p, Vector3(minf(x1, x2), 0.075, -0.04), Vector3(maxf(x1, x2), 0.14, 0.04))
	var befele := Vector3.RIGHT * sg
	for z in [-0.03, 0.03]:
		_csavar(s, Vector3(xd + sg * 0.05, 0.105, z), "féknyereg csavar", 14, befele, 0.02)
	s.felszerel(p, true)

# féltengely: a motor modelljének "statikus" féltengelye; kerékagyanya (19) és két 14-es a hajtóműnél
func _felteng(w: VehicleWheel3D) -> void:
	var o := _oldal(w)
	var mi: MeshInstance3D = car.get_node_or_null("statikus_felteng_" + o)
	if mi == null:
		return
	var b: AABB = mi.transform * mi.get_aabb()
	var kp := b.get_center()
	var s := _slot(car, kp, "felteng_" + o, "felteng_" + o, "Féltengely", 0.2)
	var p: CarPart = asm._uj_resz("felteng_" + o, "Féltengely", 3.0)
	var t := mi.transform
	mi.owner = null
	mi.reparent(p, false)
	mi.transform = Transform3D(t.basis, t.origin - kp)
	_doboz_alak(p, b.position - kp, b.end - kp)
	var sx := -1.0 if o == "bal" else 1.0
	var kulso := Vector3(b.end.x if sx > 0 else b.position.x, KEREK_Y, _kerek_kozep(w).z)
	_csavar(s, kulso - kp + Vector3(sx * 0.012, 0, 0), "kerékagyanya", 19, Vector3(sx, 0, 0), 0.02)
	var belso := Vector3(b.position.x if sx > 0 else b.end.x, b.get_center().y, b.get_center().z)
	for dy in [-0.022, 0.022]:
		_csavar(s, belso - kp + Vector3(0, dy, 0), "féltengely csavar", 14, Vector3(-sx, 0, 0), 0.015)
	s.felszerel(p, true)

# dobfék: a hátsó kerékagyon (a kerékkel forog), két 10-es rögzítőcsavar; a régi hátsó tárcsa és nyereg törlődik
func _dob(w: VehicleWheel3D, ms: Array) -> void:
	var o := _oldal(w)
	var grp := "kerek_" + String(w.name).trim_prefix("Kerek_")
	for n in w.get_children():
		if String(n.name).begins_with(grp + "__") and String(n.name).contains("fektarcsa"):
			n.queue_free()
	var piv := _nyereg_piv(w)
	if piv != null:
		for n in piv.get_children():
			n.queue_free()
	var s := _slot(w, Vector3.ZERO, "dobfek_" + o, "dobfek", "Dobfék", 0.2)
	s.oldal = -1 if o == "bal" else 1
	var p: CarPart = asm._uj_resz("dobfek", "Dobfék", 4.0)
	p.oldal = -1                    # a modell bal oldali állásban készült, a jobb oldalon a hely megfordítja
	for mi in ms:
		var uj: MeshInstance3D = (mi as MeshInstance3D).duplicate()
		uj.material_override = _anyag(mi)
		p.add_child(uj)
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.11
	cyl.height = 0.07
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	cs.rotation_degrees = Vector3(0, 0, 90)
	p.add_child(cs)
	var kifele := Vector3.LEFT if o == "bal" else Vector3.RIGHT
	for z in [-0.05, 0.05]:
		_csavar(s, kifele * 0.034 + Vector3(0, 0.0, z), "dob rögzítő", 10, kifele, 0.01)
	s.felszerel(p, true)

# ---------------------------------------------------------------- sorrend

func _kell(id: String, kell_id: String) -> void:
	if helyek.has(id) and helyek.has(kell_id):
		helyek[id].kell.append(helyek[kell_id])

func _takar(id: String, s2: CarSlot) -> void:
	if helyek.has(id) and s2 != null:
		helyek[id].takaro.append(s2)

func _fuggosegek() -> void:
	for a in FelfuggesztesAdatok.ADAT["alkatreszek"]:
		if a["id"] == "dobfek":
			continue
		for k in a["kell"]:
			_kell(a["id"], k)
	for w in car.front:
		var o := _oldal(w)
		var ks := _kerek_slot(w)
		_kell("fektarcsa_" + o, "csonkallvany_" + o)
		_kell("feknyereg_" + o, "fektarcsa_" + o)
		_kell("felteng_" + o, "csonkallvany_" + o)
		_takar("feknyereg_" + o, ks)              # a kerék mögött van
		_takar("felteng_" + o, ks)                # a kerékagyanya a kerék alatt
		_takar("fektarcsa_" + o, ks)
		if ks != null and helyek.has("fektarcsa_" + o):
			ks.kell.append(helyek["fektarcsa_" + o])
	for w in car.rear:
		var o := _oldal(w)
		var ks := _kerek_slot(w)
		_kell("dobfek_" + o, "hosszlengokar_" + o)
		_takar("dobfek_" + o, ks)
		if ks != null and helyek.has("dobfek_" + o):
			ks.kell.append(helyek["dobfek_" + o])
	for s in asm.slots:
		for k in s.kell:
			if not s in k.fuggok:
				k.fuggok.append(s)
	for s in asm.slots:
		for c in s.csavarok:
			c.reteg()

# ---------------------------------------------------------------- hatás a vezetésre

func _bent(id: String) -> bool:
	var s: CarSlot = helyek.get(id)
	return s == null or asm.bent(s)

func _van(id: String) -> bool:
	var s: CarSlot = helyek.get(id)
	return s == null or s.mounted != null

# a felszerelés állapota alapján a kerekek beállítása (az AutoSzereles.sync() után hívódik)
func sync() -> void:
	if car == null or allapot.is_empty():
		return
	var elol_hordoz := _van("segedkeret")
	hajt = _bent("felteng_bal") and _bent("felteng_jobb")
	for w in car.front + car.rear:
		var o := _oldal(w)
		var vw := w as VehicleWheel3D
		var st := {}
		if w in car.front:
			st["hordoz"] = elol_hordoz and _van("lengokar_" + o) and _van("csonkallvany_" + o)
			st["rugo"] = _van("golyalab_" + o) and _van("elso_rugo_" + o)
			st["csill"] = _bent("elso_csillapito_" + o)
			st["kormany"] = _bent("kormanyrud_" + o)
			st["fek"] = _bent("feknyereg_" + o) and _bent("fektarcsa_" + o)
			st["agy"] = _van("fektarcsa_" + o)
			st["kesz"] = _bent("segedkeret") and _bent("lengokar_" + o) and _bent("csonkallvany_" + o) and _bent("golyalab_" + o) and _bent("elso_rugo_" + o)
		else:
			st["hordoz"] = _van("hosszlengokar_" + o)
			st["rugo"] = _van("hatso_rugo_" + o)
			st["csill"] = _bent("hatso_csillapito_" + o)
			st["kormany"] = true
			st["fek"] = _bent("dobfek_" + o)
			st["agy"] = _van("dobfek_" + o)
			st["kesz"] = _bent("hosszlengokar_" + o) and _bent("hatso_rugo_" + o)
		allapot[w] = st
		var kerek_fent: bool = _kerek_slot(w) != null and _kerek_slot(w).mounted != null
		st["kerek"] = kerek_fent
		# ha nincs alatta tartó rész vagy nincs rajta kerék, az a sarok egy bakon áll, a rendes magasságban
		# (mintha felemelték volna), így a leszerelt kerék helyén nem süllyed a padlóba a felfüggesztés
		st["bak"] = not st["hordoz"] or not kerek_fent
		for mi in agyak.get(w, []):
			mi.visible = _van(("csonkallvany_" if w in car.front else "hosszlengokar_") + o)
		if bakok.has(w):
			bakok[w].visible = st["bak"]
		if st["bak"]:
			vw.wheel_radius = Jarmu.WHEEL_R + 0.045
			vw.suspension_stiffness = 60.0
			vw.damping_compression = 4.0
			vw.damping_relaxation = 5.0
			continue
		elif not kerek_fent and not st["agy"]:
			vw.wheel_radius = 0.075 + 0.045           # a kerékagyon áll
		vw.suspension_stiffness = 40.0 if st["rugo"] else 5.0
		vw.damping_compression = 2.2 if st["csill"] else 0.25
		vw.damping_relaxation = 3.2 if st["csill"] else 0.3
		if w in car.front:
			vw.use_as_steering = st["kormany"]
		if kerek_fent and not st["kesz"]:
			vw.wheel_friction_slip = vw.wheel_friction_slip * 0.45     # laza felfüggesztés: csúszkál

func _physics_process(delta: float) -> void:
	if allapot.is_empty():
		return
	_emeles(delta)
	var hianyos := false
	for w in car.front + car.rear:
		var st: Dictionary = allapot.get(w, {})
		if st.is_empty():
			continue
		if not st["fek"] or st["bak"]:
			(w as VehicleWheel3D).brake = 0.0
		if (w in car.front and not hajt) or st["bak"] or not st["kerek"]:
			(w as VehicleWheel3D).engine_force = 0.0
		if st["bak"] or not st["kerek"]:
			hianyos = true
	if hianyos or car.driver == null:
		_tart_helyben(delta, hianyos)
	else:
		horgony_van = false

# Az autó ne guruljon el magától: vezető nélkül (vagy ha bakon áll / hiányzik egy kereke) a talajjal
# párhuzamos mozgását és a függőleges tengely körüli forgását visszafogjuk, és egy "horgonyhoz"
# (ahol megállt) húzzuk vissza, így lassan sem kúszik el. A rugózáshoz nem nyúl. Egy nagy lökés
# (ütközés) még elmozdíthatja: ilyenkor az új helyén áll meg.
func _tart_helyben(delta: float, eros: bool) -> void:
	var up: Vector3 = car.global_basis.y.normalized()
	var v: Vector3 = car.linear_velocity
	var hv := v - up * up.dot(v)
	var wy: float = up.dot(car.angular_velocity)
	var hatar: float = car.mass * 9.8 * (1.2 if eros else 0.8)
	if hv.length() > (3.0 if eros else 1.5):
		horgony_van = false
		if not eros:
			return
	var pos: Vector3 = car.global_position
	var elore: Vector3 = -car.global_basis.z
	if not horgony_van or (pos - horgony).length() > 0.25:
		horgony = pos
		horgony_elore = elore
		horgony_van = hv.length() < 0.5
	var elt := pos - horgony
	elt -= up * up.dot(elt)
	var f: Vector3 = (-hv * car.mass / delta * 0.5 - elt * car.mass * 60.0).limit_length(hatar)
	car.apply_central_force(f)
	var szog := horgony_elore.signed_angle_to(elore, up) if horgony_van else 0.0
	if eros or absf(wy) < 1.0:
		var tq := clampf((-wy / delta * 0.5 - szog * 60.0) * 1100.0, -8000.0, 8000.0)
		car.apply_torque(up * tq)

# ---------------------------------------------------------------- krokodilemelő

var emelve := {}         # kerék -> mennyivel van az a sarok megemelve (m)
var _r_alk := {}         # kerék -> az alkalmazott emelés
var _r_var := {}         # kerék -> az a sugár, amit utoljára beállítottunk

# az emelési pontok (autó-koordinátában): a küszöb a kerék előtt/mögött és a lengőkar a kerék mellett
func _emelopontok(w: VehicleWheel3D) -> Array:
	var sx := -1.0 if _oldal(w) == "bal" else 1.0
	if w in car.front:
		return [Vector3(sx * 0.58, 0.19, -0.80), Vector3(sx * 0.45, 0.20, -1.25)]
	return [Vector3(sx * 0.58, 0.19, 0.76), Vector3(sx * 0.50, 0.12, 1.05)]

# ha egy krokodilemelő nyerge egy sarok emelési pontja alatt van és feljebb ér, az a sarok vele emelkedik:
# a kerék rugózási sugarát növeljük (a kerék a levegőbe kerül, a karosszéria a nyergen ül)
func _emeles(delta: float) -> void:
	var emelok: Array = car.get_tree().get_nodes_in_group("krokodilemelo")
	for w in car.front + car.rear:
		var vw := w as VehicleWheel3D
		var cel := -1.0
		for j in emelok:
			var np: Vector3 = j.nyereg_pont()
			for pt in _emelopontok(vw):
				var g: Vector3 = car.to_global(pt)
				var d := Vector2(np.x - g.x, np.z - g.z).length()
				if d < 0.22:
					cel = maxf(cel, np.y - g.y)
		var e: float = emelve.get(w, 0.0)
		if cel > -0.5:
			e = clampf(e + clampf(cel, -0.02, 0.02) * 0.6, 0.0, 0.40)
		else:
			e = move_toward(e, 0.0, delta * 0.6)       # nincs alatta emelő: visszaereszkedik
		emelve[w] = e
		var alk: float = _r_alk.get(w, 0.0)
		var alap := vw.wheel_radius - alk
		if not is_equal_approx(vw.wheel_radius, _r_var.get(w, -1.0)):
			alap = vw.wheel_radius        # közben valaki (sync) új sugarat adott
		vw.wheel_radius = alap + e
		_r_var[w] = vw.wheel_radius
		_r_alk[w] = e
		if bakok.has(w):
			var st: Dictionary = allapot.get(w, {})
			bakok[w].visible = st.get("bak", false) and e < 0.03

# ---------------------------------------------------------------- bakok

# egyszerű piros bak a küszöb alatt, a kerék mellett; csak akkor látszik, ha azon a sarkon nincs tartó rész
func _bak(w: VehicleWheel3D) -> void:
	var sx := -1.0 if _oldal(w) == "bal" else 1.0
	var z := -0.76 if w in car.front else 0.74
	var b := Node3D.new()
	b.name = "Bak_" + String(w.name).trim_prefix("Kerek_")
	b.position = Vector3(sx * 0.62, 0.0, z)
	car.add_child(b)
	var piros := AutoSzereles.anyag(Color(0.72, 0.08, 0.05), 0.45, 0.4)
	var acel := AutoSzereles.anyag(Color(0.55, 0.56, 0.58), 0.35, 0.8)
	var fekete := AutoSzereles.anyag(Color(0.08, 0.08, 0.08), 0.6, 0.3)
	# négy ferde láb gúla alakban, középen az állítható oszlop, felül a nyereg
	for k in range(4):
		var a := PI / 4.0 + k * PI / 2.0
		var lab := Vector3(cos(a), 0, sin(a)) * 0.1
		var csucs := Vector3(0, 0.15, 0)
		var mi := AutoSzereles.henger(b, (lab + csucs) / 2.0, 0.008, lab.distance_to(csucs), piros)
		mi.basis = Basis(Quaternion(Vector3.UP, (csucs - lab).normalized()))
	AutoSzereles.henger(b, Vector3(0, 0.12, 0), 0.016, 0.09, piros)
	AutoSzereles.henger(b, Vector3(0, 0.185, 0), 0.011, 0.07, acel)
	AutoSzereles.doboz(b, Vector3(0, 0.218, 0), Vector3(0.05, 0.012, 0.06), fekete)
	for k in range(4):
		var a := PI / 4.0 + k * PI / 2.0
		AutoSzereles.doboz(b, Vector3(cos(a), 0, sin(a)) * 0.1 + Vector3(0, 0.004, 0), Vector3(0.03, 0.008, 0.03), piros)
	b.visible = false
	bakok[w] = b

# ---------------------------------------------------------------- fejlesztői segédek (N menü, kezdőállapot)

func osszes_hely() -> Array:
	var l: Array = helyek.values()
	for w in car.front + car.rear:
		var ks := _kerek_slot(w)
		if ks != null:
			l.append(ks)
	return l

# a felfüggesztés és a kerekek minden része a helyére, minden csavar meghúzva
func osszerak() -> int:
	var n := 0
	for sl in asm._sorrend(osszes_hely()):
		if sl.mounted == null:
			var p = sl.get_meta("eredeti") if sl.has_meta("eredeti") else null
			if p == null or not is_instance_valid(p) or p.mounted_slot != null:
				p = null
				for cand in car.get_tree().root.find_children("*", "RigidBody3D", true, false):
					if cand is CarPart and cand.part_id == sl.part_id and cand.mounted_slot == null and is_instance_valid(cand):
						p = cand
						break
			if p == null:
				continue
			(p as CarPart).freeze = false
			sl.felszerel(p, true)
			n += 1
		else:
			for c in sl.csavarok:
				if c.allas != Csavar.LEPES:
					c.allas = Csavar.LEPES
					c.frissit()
					n += 1
	asm.sync()
	return n

# minden felfüggesztés-elemet és a kerekeket leszereli: az elemek a garázs padlójára kerülnek
# (a munkapad és az autó közé), a kerekek a nyugati falnál egy oszlopba
func szetszed() -> void:
	var lista: Array = asm._sorrend(osszes_hely())
	lista.reverse()
	var reszek := []
	for sl in lista:
		if sl.mounted != null:
			var p: CarPart = sl.leszerel()
			p.set_felszerelve(false)
			reszek.append(p)
	var kerekek := []
	var tobbi := []
	for p in reszek:
		if p.part_id == "kerek":
			kerekek.append(p)
		else:
			tobbi.append(p)
	var szulo: Node = car.get_parent()
	for i in range(kerekek.size()):
		# fekve, egymáson (a kerék tengelye a helyi X)
		var t := Transform3D(Basis(Vector3.FORWARD, PI / 2.0), KEREK_OSZLOP + Vector3(0, 0.088 + i * 0.178, 0))
		_lerak(kerekek[i], szulo, t)
	_kiterit(tobbi, szulo)
	asm.sync()

func _lerak(p: CarPart, szulo: Node, t: Transform3D) -> void:
	if p.get_parent() != szulo:
		if p.get_parent():
			p.reparent(szulo, false)
		else:
			szulo.add_child(p)
	p.mounted_slot = null
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	p.collision_layer = 1
	p.collision_mask = 1
	if p.fix_alak != null and p.laza_alak != null:
		p.fix_alak.disabled = true
		p.laza_alak.disabled = false
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.global_transform = t

# sorokba rakja a padlón: a legkisebb kiterjedése legyen függőleges, a leghosszabb a z mentén
func _kiterit(reszek: Array, szulo: Node) -> void:
	var lista := reszek.duplicate()
	lista.sort_custom(func(a, b): return a.mass > b.mass)
	var x := FOLD_X0
	var z := FOLD_Z0
	var sor_szel := 0.0
	for p in lista:
		var b := Alkatreszpolc.helyi_doboz(p)
		var bas := Basis()
		var legjobb := INF
		for jelolt in [Basis(), Basis(Vector3.RIGHT, PI / 2.0), Basis(Vector3.FORWARD, PI / 2.0)]:
			var h: float = (Transform3D(jelolt, Vector3.ZERO) * b).size.y
			if h < legjobb - 0.01:
				legjobb = h
				bas = jelolt
		var bw: AABB = Transform3D(bas, Vector3.ZERO) * b
		if bw.size.x > bw.size.z:
			bas = Basis(Vector3.UP, PI / 2.0) * bas
			bw = Transform3D(bas, Vector3.ZERO) * b
		if z + bw.size.z > FOLD_Z1 and z > FOLD_Z0:
			z = FOLD_Z0
			x += sor_szel + 0.07
			sor_szel = 0.0
		var hova := Vector3(x + bw.size.x / 2.0, 0.03, z + bw.size.z / 2.0)
		z += bw.size.z + 0.07
		sor_szel = maxf(sor_szel, bw.size.x)
		var kozep := bw.get_center()
		var talp := Vector3(kozep.x, bw.position.y, kozep.z)
		_lerak(p, szulo, Transform3D(bas, hova + Vector3(0, 0.002, 0) - talp))
		if x + bw.size.x > FOLD_X1 + 0.01:
			push_warning("A felfüggesztés elemei nem férnek el a kijelölt helyen: %s" % p.part_name)
