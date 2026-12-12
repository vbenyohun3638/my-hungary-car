class_name AutoSzereles
extends Node
# Az autó szerelhető részei: akkumulátor, 4 gyújtógyertya, gyújtáselosztó, 4 kerék.
# Mindegyiknek fix helye (CarSlot) van, a csavarjai (Csavar) a helyen maradnak.
# A Motorallapot alkatrész-listáját ez tartja naprakészen: egy alkatrész akkor számít
# beszereltnek, ha a helyén van és minden csavarja meg van húzva.

const DISC_R := 0.123

var car                          # Jarmu
var slots: Array = []
var akku_slot: CarSlot
var akku_leszorito: Csavar
var saruk: Array = []            # [csavar, saru-node] párok (+, -)
var kerek_slotok := {}           # VehicleWheel3D -> CarSlot
var fekek: Array = []            # [VehicleWheel3D, nyereg pivot]

var akku_saru_y := 0.212
var motor_resz_slotok: Array = []   # a motor összes helye (a gyertyák és az elosztó is)
var motor_slotok := {}
var blokk_resz: CarPart = null      # a motorblokk: a többi motorrész helye ezen van
var blokk_piv := Vector3.ZERO
var felf: Felfuggesztes = null      # a szétszerelhető felfüggesztés (felfuggesztes.gd)
var karo: KarosszeriaSzereles = null   # ajtók, motorháztető, csomagtérajtó, kormány, műszerfal, ülések (karosszeria.gd)

# a karosszéria szerelhető részei: a nyitható részek (main.gd) és a kormány (vehicle.gd) után épül
func karosszeria_epit(model: Node3D) -> void:
	karo = KarosszeriaSzereles.new()
	karo.name = "Karosszeria"
	add_child(karo)
	karo.epit(self, car, model)
	sync()

func _motor_szulo() -> Node3D:
	return blokk_resz if blokk_resz != null else car

func _motor_eltol() -> Vector3:
	return blokk_piv if blokk_resz != null else Vector3.ZERO

# a hely be van-e szerelve az autóba: rögzítve, és ha egy alkatrészen ül (a blokkon), az is
func bent(s) -> bool:
	if not s.rogzitve():
		return false
	var par = s.get_parent()
	if par is CarPart:
		return par.mounted_slot != null and bent(par.mounted_slot)
	return true           # alkatrész-azonosító -> CarSlot (a szétszerelhető motor)

func epit(p_car, model: Node3D) -> void:
	car = p_car
	Motorter.epit(car, model)
	_akkumulator(model)
	_huto(model)
	_motor(model)
	_gyertyak(model)
	_eloszto()
	_fuggosegek()
	for w in car.front + car.rear:
		_kerek(w)
	felf = Felfuggesztes.new()
	felf.name = "Felfuggesztes"
	add_child(felf)
	felf.epit(self, model)
	for sl in slots:
		if sl.mounted != null:
			sl.set_meta("eredeti", sl.mounted)
		if motor_slotok.values().has(sl) or sl.part_id in ["gyujtogyertya", "gyujtoeloszto"]:
			motor_resz_slotok.append(sl)
	sync()

# ---------------------------------------------------------------- fejlesztői segédek (N menü)

# szerelési sorrend: előbb az, amire épül (kell), és előbb az, amit valami eltakar
func _sorrend(lista: Array) -> Array:
	var mely := {}
	for sl in lista:
		mely[sl] = 0
	for _i in range(60):
		var valtozott := false
		for sl in lista:
			var d: int = mely[sl]
			for k in sl.kell:
				if mely.has(k):
					d = max(d, mely[k] + 1)
			for t in sl.takaro:
				if mely.has(t) and mely[t] <= d:
					mely[t] = d + 1
					valtozott = true
			if d != mely[sl]:
				mely[sl] = d
				valtozott = true
		if not valtozott:
			break
	var out := lista.duplicate()
	out.sort_custom(func(a, b): return mely[a] < mely[b])
	return out

# minden hely: a saját (vagy egy ugyanolyan, szabad) alkatrész a helyére, minden csavar meghúzva
func osszerak(csak_motor := false) -> int:
	var n := 0
	var lista := motor_resz_slotok if csak_motor else slots
	for sl in _sorrend(lista):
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
	sync()
	return n

# a motor minden részét leszereli és a polcra rakja
func szetszed(polc) -> void:
	var reszek := []
	for sl in _sorrend(motor_resz_slotok):
		if sl.has_meta("eredeti") and is_instance_valid(sl.get_meta("eredeti")):
			reszek.append(sl.get_meta("eredeti"))
	var rev := _sorrend(motor_resz_slotok)
	rev.reverse()
	for sl in rev:
		if sl.mounted != null:
			var p: CarPart = sl.leszerel()
			p.set_felszerelve(false)
			if not p in reszek:
				reszek.append(p)
	# ami nincs felszerelve (a földön, kézben), az is a polcra kerül
	var kirakni := []
	for p in reszek:
		if p.mounted_slot == null:
			kirakni.append(p)
	polc.kirak(kirakni)
	sync()

# ---------------------------------------------------------------- segédek

static func anyag(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func henger(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, sides := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func doboz(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

# hatlapú csavarfej / anya a megadott tengellyel (a tengely mentén h vastag)
static func hatlap(parent: Node3D, pos: Vector3, meret_mm: int, h: float, tengely: Vector3) -> MeshInstance3D:
	var r := meret_mm * 0.001 / 2.0 / cos(PI / 6.0)
	var mi := henger(parent, pos, r, h, anyag(Color(0.55, 0.56, 0.58), 0.35, 0.9), Vector3.ZERO, 6)
	var b := Basis()
	if tengely.normalized().abs().is_equal_approx(Vector3.RIGHT):
		b = Basis(Vector3.BACK, PI / 2.0)
	elif tengely.normalized().abs().is_equal_approx(Vector3.BACK):
		b = Basis(Vector3.RIGHT, PI / 2.0)
	mi.basis = b
	return mi

func _uj_slot(parent: Node3D, pos: Vector3, part_id: String, nev: String, motor_id: String) -> CarSlot:
	var s := CarSlot.new()
	s.name = "Hely_" + (motor_id if motor_id != "" else part_id)
	s.part_id = part_id
	s.slot_name = nev
	s.motor_id = motor_id
	s.position = pos
	s.on_change = _slot_valtozott
	parent.add_child(s)
	slots.append(s)
	return s

func _uj_resz(part_id: String, nev: String, tomeg: float) -> CarPart:
	var p := CarPart.new()
	p.name = nev.replace(" ", "_")
	p.part_id = part_id
	p.part_name = nev
	p.mass = tomeg
	p.continuous_cd = true
	return p

func _alakzat(p: Node3D, sh: Shape3D, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.position = pos
	cs.rotation_degrees = rot
	p.add_child(cs)

# a modell egy mesh-ét az új szülőbe teszi úgy, hogy a helye ne változzon
func _atvesz(n: Node3D, uj_szulo: Node3D, eltolas: Vector3) -> void:
	var t := n.transform
	n.owner = null
	n.reparent(uj_szulo, false)
	n.transform = Transform3D(t.basis, t.origin - eltolas)

func _csavar(slot: CarSlot, pos: Vector3, nev: String, meret: int, tengely: Vector3, ut: float, sugar := 0.018) -> Csavar:
	var c := Csavar.new()
	c.name = "Csavar_" + nev.replace(" ", "_")
	c.setup(nev, meret, tengely, ut, sugar)
	c.position = pos
	slot.add_csavar(c)
	return c

# ---------------------------------------------------------------- akkumulátor

const AKKU_GLB := "res://models/akku/akku.glb"
const HUTO_GLB := "res://models/huto/huto.glb"

# egy külön modellfájl összes mesh-ét az alkatrészbe teszi (a modell origója az alkatrész origója)
func _modellbol(p: CarPart, path: String, eltolas := Vector3.ZERO) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var sc: Node3D = (load(path) as PackedScene).instantiate()
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = (mi as Node3D).global_transform if mi.is_inside_tree() else _helyi(mi, sc)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		p.add_child(mi)
		mi.transform = Transform3D(t.basis, t.origin - eltolas)
	sc.queue_free()
	return true

static func _helyi(n: Node3D, gyoker: Node3D) -> Transform3D:
	var t := n.transform
	var q := n.get_parent()
	while q != null and q != gyoker and q is Node3D:
		t = (q as Node3D).transform * t
		q = q.get_parent()
	return t

func _akkumulator(model: Node3D) -> void:
	var hely := Vector3(0.52, 0.445, -1.47)
	akku_slot = _uj_slot(car, hely, "akkumulator", "Akkumulátor helye", "akkumulator")
	var p := _uj_resz("akkumulator", "Akkumulátor", 11.0)
	# a pólusok helye az akku talpához képest (x: a pozitív a -x oldalon)
	var sx := 0.07
	var sy := 0.212
	var sz := 0.0
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.24, 0.19, 0.17)
	var uj := _modellbol(p, AKKU_GLB)
	for n in model.get_children():
		var nm := String(n.name)
		if nm == "akkumulator" or nm.begins_with("akkumulator__akku_sark"):
			if uj:
				n.queue_free()
			else:
				_atvesz(n, p, hely)
		elif nm == "huto__hutoviz_tarto" and uj:
			n.queue_free()          # a régi modellben az akku belsejében ült (az új akku teteje kilógna belőle)
	if uj:
		# új akku (Sketchfab "Car Battery", NatharaQuetzl, CC-BY-4.0): 24 x 15,5 x 14 cm
		sx = 0.085
		sy = 0.149
		sz = -0.0315
		bs.size = Vector3(0.24, 0.155, 0.14)
	_alakzat(p, bs, Vector3(0, bs.size.y / 2.0, 0))
	# leszorító: kis acél fül az akku talpán, 12-es csavarral (a csavarral együtt jön le)
	akku_leszorito = _csavar(akku_slot, Vector3(0, 0.026, bs.size.z / 2.0 + 0.012), "akku leszorító", 12, Vector3.UP, 0.02)
	var acel := anyag(Color(0.16, 0.16, 0.17), 0.5, 0.6)
	doboz(akku_leszorito.forgo, Vector3(0, -0.008, -0.004), Vector3(0.05, 0.005, 0.03), acel)
	hatlap(akku_leszorito.forgo, Vector3(0, -0.002, 0), 12, 0.007, Vector3.UP)
	# saruk a pólusokon a kábelekkel (az autón maradnak, a 10-es anyát kell meglazítani)
	var olom := anyag(Color(0.55, 0.55, 0.53), 0.5, 0.5)
	akku_saru_y = sy
	for spec in [[-sx, Color(0.6, 0.06, 0.05), "pozitív saru"], [sx, Color(0.05, 0.05, 0.05), "negatív saru"]]:
		var x: float = spec[0]
		var saru := Node3D.new()
		saru.name = "Saru"
		saru.position = hely + Vector3(x, sy, sz)
		car.add_child(saru)
		henger(saru, Vector3.ZERO, 0.017, 0.016, olom)
		doboz(saru, Vector3(0, 0, 0.022), Vector3(0.02, 0.014, 0.022), olom)
		# kábel a motor felé
		var kab := anyag(spec[1], 0.7)
		henger(saru, Vector3(0, 0, 0.075), 0.0075, 0.085, kab, Vector3(90, 0, 0), 10)
		henger(saru, Vector3(0, -0.006, 0.12), 0.0085, 0.02, kab, Vector3(-60, 0, 0), 10)
		henger(saru, Vector3(0, -0.06, 0.13), 0.0075, 0.1, kab, Vector3.ZERO, 10)
		var c := _csavar(akku_slot, Vector3(x, sy, sz + 0.026), spec[2], 10, Vector3.BACK, 0.006, 0.014)
		c.rejtve_ha_kint = false
		hatlap(c.forgo, Vector3.ZERO, 10, 0.008, Vector3.BACK)
		saruk.append([c, saru])
	akku_slot.felszerel(p, true)

# ---------------------------------------------------------------- hűtő
# Sketchfab "Car radiator" (flow3d, CC-BY-4.0): a régi hűtőmag és tartályok helyén,
# két 10-es csavarral a felső füleinél. A ventilátor, a burkolat és a csövek az autón maradnak.

const VENT_GLB := "res://models/huto/ventilator.glb"
const VENT_Z := 0.068         # a ventilátor közepe a hűtő mögött (a motor felé)

# elektromos ventilátor a hűtő motor felőli oldalán ("Dual-flow Radiator", Steven Samuel, CC-BY-4.0):
# a hűtővel együtt jön le. A lapátok a motor járásakor forognak (ld. _process).
var ventilator: Node3D = null
var _vent_szog := 0.0

func _ventilator(p: CarPart) -> void:
	if not ResourceLoader.exists(VENT_GLB):
		return
	var tarto := Node3D.new()
	tarto.name = "Ventilator"
	tarto.position = Vector3(0.0, -0.005, VENT_Z)
	p.add_child(tarto)
	var sc: Node3D = (load(VENT_GLB) as PackedScene).instantiate()
	var m := anyag(Color(0.035, 0.035, 0.038), 0.55, 0.0)
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var t := _helyi(mi, sc)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		tarto.add_child(mi)
		mi.transform = t
		(mi as MeshInstance3D).material_override = m
	sc.queue_free()
	# négy rögzítőfül a ventilátor keretétől a hűtő oldaláig
	var fem := anyag(Color(0.08, 0.08, 0.085), 0.5, 0.4)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			doboz(p, Vector3(sx * 0.205, sy * 0.13, 0.04), Vector3(0.07, 0.018, 0.004), fem)
	ventilator = tarto

func _huto(model: Node3D) -> void:
	if not ResourceLoader.exists(HUTO_GLB):
		return
	for n in model.get_children():
		var nm := String(n.name)
		if nm == "huto" or nm.begins_with("huto__huto_borda") or nm.ends_with("_tartaly"):
			n.queue_free()
		elif nm.begins_with("huto__huto_ventilator") or nm == "huto__huto_burkolat":
			n.queue_free()          # a régi ventilátor és burkolata: helyette az új elektromos ventilátor
	var hely := Vector3(0.0, 0.45, -1.635)
	var s := _uj_slot(car, hely, "huto", "Hűtő helye", "huto")
	s.sugar = 0.2
	var p := _uj_resz("huto", "Hűtő", 4.5)
	_modellbol(p, HUTO_GLB)
	_ventilator(p)
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.62, 0.40, 0.05)
	_alakzat(p, bs)
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(0.36, 0.36, 0.07)
	_alakzat(p, bs2, Vector3(0, 0, VENT_Z))
	car.motor.motor_reszek["huto"] = "Hűtő"
	car.motor.alkatreszek["huto"] = true
	# a felső tartály két végén egy-egy fül, felülről csavarozva
	var fekete := anyag(Color(0.05, 0.05, 0.05), 0.6)
	for x in [-0.27, 0.27]:
		doboz(p, Vector3(x, 0.172, 0.035), Vector3(0.04, 0.004, 0.05), fekete)
		var c := _csavar(s, Vector3(x, 0.176, 0.045), "hűtő rögzítő", 10, Vector3.UP, 0.015, 0.016)
		hatlap(c.forgo, Vector3.ZERO, 10, 0.007, Vector3.UP)
		henger(c.forgo, -Vector3.UP * 0.006, 0.004, 0.012, anyag(Color(0.5, 0.5, 0.5), 0.4, 0.8), Vector3.ZERO, 8)
	s.felszerel(p, true)

# ---------------------------------------------------------------- szétszerelhető motor
# A motor (models/motor/motor.glb) a Toyota 1ZZ-FE scanből és a belső mechanikából készült
# (tools/motor/build.py). Minden alkatrésze külön CarPart, fix hellyel és csavarokkal;
# a szerelési sorrendet a "kell" (ami alá kerül) és a "takaro" (ami eltakarja) listák adják.

const MOTOR_GLB := "res://models/motor/motor.glb"
# a régi, egyszerű motor részei az autó modelljében: ezeket az új motor váltja
const REGI_MOTOR := ["motor__", "valto__", "kipufogo__", "legszuro__", "gyujtas__gyujtokabel", "elso_felteng_"]

func _motor(model: Node3D) -> void:
	for n in model.get_children():
		var nm := String(n.name)
		for r in REGI_MOTOR:
			if nm.begins_with(r):
				n.queue_free()
				break
	# a karosszéria motortér-"fedele" (a Metro modellben a motortér tetején egy ív zárta le):
	# a motor körül kivágjuk, hogy az egész motor látsszon és elférjen
	for n in model.get_children():
		var nm := String(n.name)
		if nm.begins_with("karosszeria__lemez_") and nm.ends_with("_3") and n is MeshInstance3D:
			_kivag(n, AABB(Vector3(-0.56, 0.45, -1.62), Vector3(1.12, 0.5, 0.82)))
	if not ResourceLoader.exists(MOTOR_GLB):
		push_warning("Nincs meg a motor modellje: " + MOTOR_GLB)
		return
	var mot: Node3D = (load(MOTOR_GLB) as PackedScene).instantiate()
	var meshek := {}                 # id -> [MeshInstance3D]
	var utkozok := {}
	for n in mot.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("statikus_"):
			n.owner = null
			n.reparent(car, false)
			continue
		if not nm.begins_with("motor_"):
			continue
		var id := nm.trim_prefix("motor_").get_slice("__", 0)
		if nm.ends_with("__utkozo"):
			utkozok[id] = n
		else:
			if not meshek.has(id):
				meshek[id] = []
			meshek[id].append(n)
	# a blokk az első: minden más rész a blokkon ül (vele együtt mozog), így a motort a földön
	# is össze lehet rakni, és egyben kerül be az autóba
	var lista: Array = MotorAdatok.ADAT["alkatreszek"].duplicate()
	lista.sort_custom(func(x, y): return x["id"] == "blokk" and y["id"] != "blokk")
	for a in lista:
		var id: String = a["id"]
		car.motor.motor_reszek[a["motor_id"]] = a["nev"]
		car.motor.alkatreszek[a["motor_id"]] = true
		var piv := _v3(a["pivot"])
		var s: CarSlot
		if id == "blokk" or blokk_resz == null:
			s = _uj_slot(car, piv, a["tipus"], a["nev"] + " helye", a["motor_id"])
		else:
			s = _uj_slot(blokk_resz, piv - blokk_piv, a["tipus"], a["nev"] + " helye", a["motor_id"])
		s.sugar = a["sugar"]
		motor_slotok[id] = s
		var p := _uj_resz(a["tipus"], a["nev"], a["tomeg"])
		if id == "blokk":
			s.csak_emelovel = true
			s.csak_teljes = true
			blokk_resz = p
			blokk_piv = piv
			p.set_meta("hordozo", true)
			p.add_to_group("motorblokk")
		for mi in meshek.get(id, []):
			mi.owner = null
			mi.reparent(p, false)
			mi.position -= piv
		var lo := _v3(a["aabb"][0]) - piv
		var hi := _v3(a["aabb"][1]) - piv
		var bs := BoxShape3D.new()
		bs.size = (hi - lo).max(Vector3(0.02, 0.02, 0.02))
		var laza := CollisionShape3D.new()
		laza.shape = bs
		laza.position = (lo + hi) / 2.0
		p.add_child(laza)
		if utkozok.has(id):
			var um: MeshInstance3D = utkozok[id]
			var faces := um.mesh.get_faces()
			for i in range(faces.size()):
				faces[i] = um.transform * faces[i] - piv
			var cps := ConcavePolygonShape3D.new()
			cps.set_faces(faces)
			cps.backface_collision = true
			var fix := CollisionShape3D.new()
			fix.shape = cps
			p.add_child(fix)
			p.fix_alak = fix
			p.laza_alak = laza
		for cs in a["csavarok"]:
			var cp := _v3(cs["pos"]) - piv
			var ax := _v3(cs["tengely"])
			var c := _csavar(s, cp, cs["nev"], int(cs["meret"]), ax, cs["ut"], 0.014)
			if cs.get("a_resz", false):
				c.a_resz = true
				c.rejtve_ha_kint = false
			elif cs.get("fej", true):
				var mm: int = int(cs["meret"])
				hatlap(c.forgo, Vector3.ZERO, mm, mm * 0.0007, ax)
				henger(c.forgo, -ax * 0.006, mm * 0.0004, 0.012, anyag(Color(0.5, 0.5, 0.5), 0.4, 0.8), _tengely_rot(ax), 8)
		s.felszerel(p, true)
	mot.queue_free()

# a dobozba eső, nagyjából vízszintes háromszögeket kiveszi a mesh-ből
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
			var a := mi.transform * v[idx[t]]
			var b := mi.transform * v[idx[t + 1]]
			var c := mi.transform * v[idx[t + 2]]
			var nrm := (b - a).cross(c - a).normalized()
			if box.has_point((a + b + c) / 3.0) and absf(nrm.y) > 0.5:
				continue
			keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
		arr[Mesh.ARRAY_INDEX] = keep
		uj.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		uj.surface_set_material(uj.get_surface_count() - 1, src.surface_get_material(si))
	mi.mesh = uj

static func _v3(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _tengely_rot(ax: Vector3) -> Vector3:
	if absf(ax.x) > 0.5:
		return Vector3(0, 0, 90)
	if absf(ax.z) > 0.5:
		return Vector3(90, 0, 0)
	return Vector3.ZERO

# a kell / takaro azonosítókból CarSlot-hivatkozások, és a fordított (ráépülő) lista
func _fuggosegek() -> void:
	for a in MotorAdatok.ADAT["alkatreszek"]:
		var s: CarSlot = motor_slotok[a["id"]]
		for k in a["kell"]:
			if motor_slotok.has(k):
				s.kell.append(motor_slotok[k])
		for k in a["takaro"]:
			if motor_slotok.has(k):
				s.takaro.append(motor_slotok[k])
	for s in slots:
		for k in s.kell:
			if not s in k.fuggok:
				k.fuggok.append(s)
	for s in slots:
		for c in s.csavarok:
			c.reteg()

# ---------------------------------------------------------------- gyújtógyertyák

func _gyertyak(model: Node3D) -> void:
	var fem := anyag(Color(0.62, 0.62, 0.64), 0.35, 0.9)
	var menet := anyag(Color(0.5, 0.5, 0.48), 0.45, 0.85)
	var kozepek := [-0.01, 0.075, 0.165, 0.25]
	for i in range(4):
		var regi := Vector3(kozepek[i], 0.685, -1.30)      # a gyertya helye a régi motoron (a modellben)
		var hely := _v3(MotorAdatok.ADAT["gyertyak"][i]) - Vector3(0, 0.03, 0)
		var s := _uj_slot(_motor_szulo(), hely - _motor_eltol(), "gyujtogyertya", "%d. gyertya helye" % (i + 1), "gyujtogyertya_%d" % (i + 1))
		var p := _uj_resz("gyujtogyertya", "Gyújtógyertya", 0.08)
		for n in model.get_children():
			if String(n.name).begins_with("gyujtas__gyujtogyertya%d_" % i):
				_atvesz(n, p, regi)
		# a hengerfejben lévő rész (csak kiszerelve látszik): hatlap, menet, elektróda
		henger(p, Vector3(0, -0.006, 0), 0.0105, 0.012, fem, Vector3.ZERO, 6)
		henger(p, Vector3(0, -0.0215, 0), 0.007, 0.019, menet, Vector3.ZERO, 12)
		doboz(p, Vector3(0, -0.0325, 0.002), Vector3(0.002, 0.003, 0.006), fem)
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.022, 0.07, 0.022)
		_alakzat(p, bs, Vector3(0, 0.0, 0))
		var c := _csavar(s, Vector3(0, 0.03, 0), "gyújtógyertya", 21, Vector3.UP, 0.03, 0.016)
		c.a_resz = true
		c.rejtve_ha_kint = false
		s.sugar = 0.06
		if motor_slotok.has("hengerfej"):
			s.kell.append(motor_slotok["hengerfej"])
		s.felszerel(p, true)

# ---------------------------------------------------------------- gyújtáselosztó

func _eloszto() -> void:
	# a hengerfej bal végén, a vezérműtengely végén ül, a fedele a bal sárvédő felé néz
	var hely := _v3(MotorAdatok.ADAT["eloszto"])
	var s := _uj_slot(_motor_szulo(), hely - _motor_eltol(), "gyujtoeloszto", "Gyújtáselosztó helye", "gyujtoeloszto")
	s.sugar = 0.1
	for k in ["hengerfej", "vezermutengely"]:
		if motor_slotok.has(k):
			s.kell.append(motor_slotok[k])
	var p := _uj_resz("gyujtoeloszto", "Gyújtáselosztó", 1.3)
	var alu := anyag(Color(0.62, 0.63, 0.64), 0.45, 0.7)
	var fekete := anyag(Color(0.06, 0.06, 0.06), 0.5)
	henger(p, Vector3(-0.004, 0, 0), 0.04, 0.008, alu, Vector3(0, 0, 90), 20)        # karima
	henger(p, Vector3(-0.042, 0, 0), 0.031, 0.07, alu, Vector3(0, 0, 90), 20)        # ház
	henger(p, Vector3(-0.095, 0, 0), 0.046, 0.036, fekete, Vector3(0, 0, 90), 24)    # elosztófedél
	henger(p, Vector3(-0.115, 0, 0), 0.03, 0.008, fekete, Vector3(0, 0, 90), 24)
	for k in range(5):
		var a := TAU * k / 5.0
		var r := 0.0 if k == 4 else 0.03
		var pos := Vector3(-0.122, cos(a) * r, sin(a) * r)
		if k == 4:
			pos = Vector3(-0.124, 0, 0)
		henger(p, pos, 0.0075, 0.016, fekete, Vector3(0, 0, 90), 10)                 # kábelcsonkok
	# a kábelköteg a gyertyák felé
	var kabel := henger(p, Vector3.ZERO, 0.006, 0.2, fekete, Vector3.ZERO, 8)
	var a0 := Vector3(-0.124, 0.0, 0.0)
	var b0 := _v3(MotorAdatok.ADAT["gyertyak"][0]) + Vector3(0.0, 0.01, -0.03) - hely
	kabel.position = (a0 + b0) / 2.0
	kabel.basis = Basis(Quaternion(Vector3.UP, (b0 - a0).normalized()))
	(kabel.mesh as CylinderMesh).height = (b0 - a0).length()
	# rögzítő fül a karima tetején, 12-es csavarral
	doboz(p, Vector3(-0.004, 0.045, 0), Vector3(0.008, 0.018, 0.024), alu)
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.13, 0.095, 0.095)
	_alakzat(p, bs, Vector3(-0.065, 0, 0))
	var c := _csavar(s, Vector3(-0.012, 0.047, 0), "elosztó rögzítő", 12, Vector3.LEFT, 0.018, 0.015)
	hatlap(c.forgo, Vector3.ZERO, 12, 0.007, Vector3.LEFT)
	s.felszerel(p, true)

# ---------------------------------------------------------------- kerekek, fékek

func _kerek(w: VehicleWheel3D) -> void:
	var grp := "kerek_" + String(w.name).trim_prefix("Kerek_")
	var bal := grp.ends_with("bal")
	var s := _uj_slot(w, Vector3.ZERO, "kerek", "Kerék helye", grp)
	s.oldal = -1 if bal else 1
	s.sugar = 0.2
	kerek_slotok[w] = s
	var p := _uj_resz("kerek", "Kerék", 14.0)
	p.oldal = s.oldal
	var kifele := Vector3.LEFT if bal else Vector3.RIGHT
	var anyak: Array = []
	for n in w.get_children():
		var nm := String(n.name)
		if not nm.begins_with(grp + "__"):
			continue
		if nm.contains("fektarcsa"):
			continue                                  # a féktárcsa az autón marad
		if nm.contains("vasfelni_anya"):
			anyak.append(n)
		else:
			_atvesz(n, p, Vector3.ZERO)
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.287
	cyl.height = 0.17
	_alakzat(p, cyl, Vector3.ZERO, Vector3(0, 0, 90))
	# kerékanyák (19-es): a mesh-ük a csavarral együtt forog és jön ki
	for i in range(anyak.size()):
		var mi := anyak[i] as MeshInstance3D
		var kp: Vector3 = mi.transform * mi.get_aabb().get_center()
		var c := _csavar(s, kp, "kerékanya", 19, kifele, 0.022, 0.016)
		var t := mi.transform
		mi.owner = null
		mi.reparent(c.forgo, false)
		mi.transform = Transform3D(t.basis, t.origin - kp)
	_fek(w, bal)
	s.felszerel(p, true)

func _fek(w: VehicleWheel3D, bal: bool) -> void:
	var sg := 1.0 if bal else -1.0              # befelé mutató irány előjele (helyi X)
	var xd := 0.0365 * sg                       # a tárcsa közepe
	var acel := anyag(Color(0.42, 0.42, 0.43), 0.45, 0.8)
	# kerékagy, agykarima és kerékcsavarok (kerék nélkül látszanak)
	henger(w, Vector3(-0.0025 * sg, 0, 0), 0.03, 0.065, acel, Vector3(0, 0, 90), 20)
	henger(w, Vector3(-0.036 * sg, 0, 0), 0.062, 0.008, acel, Vector3(0, 0, 90), 24)
	for yz in [Vector2(0.035, 0.035), Vector2(0.035, -0.035), Vector2(-0.035, 0.035), Vector2(-0.035, -0.035)]:
		henger(w, Vector3(-0.0625 * sg, yz.x, yz.y), 0.0055, 0.045, acel, Vector3(0, 0, 90), 10)
	# féknyereg fékbetétekkel: nem forog a kerékkel (ld. _process)
	var piv := Node3D.new()
	piv.name = "Feknyereg"
	w.add_child(piv)
	var tarto := Node3D.new()
	tarto.rotation_degrees = Vector3(50.0, 0, 0)    # hátul, fent
	piv.add_child(tarto)
	var ontvas := anyag(Color(0.33, 0.31, 0.29), 0.8, 0.3)
	var betet := anyag(Color(0.17, 0.15, 0.13), 0.95)
	var lap := anyag(Color(0.5, 0.5, 0.5), 0.5, 0.7)
	doboz(tarto, Vector3(xd + sg * 0.0205, 0.105, 0), Vector3(0.026, 0.05, 0.075), ontvas)    # dugattyúház (belül)
	henger(tarto, Vector3(xd + sg * 0.036, 0.105, 0), 0.02, 0.012, ontvas, Vector3(0, 0, 90))
	doboz(tarto, Vector3(xd - sg * 0.0125, 0.108, 0), Vector3(0.01, 0.044, 0.06), ontvas)     # külső "ujj"
	doboz(tarto, Vector3(xd + sg * 0.004, 0.132, 0), Vector3(0.046, 0.012, 0.06), ontvas)     # híd a tárcsa fölött
	for side in [1.0, -1.0]:
		doboz(tarto, Vector3(xd + side * 0.0095, 0.104, 0), Vector3(0.005, 0.034, 0.056), betet)  # fékbetét
		doboz(tarto, Vector3(xd + side * 0.0128, 0.104, 0), Vector3(0.0016, 0.036, 0.058), lap)   # hátlap
	fekek.append([w, piv])

func _physics_process(_delta: float) -> void:
	_tart()

# A felszerelt (fagyasztott) alkatrészeket a helyükön tartjuk. A fizika minden lépés után
# visszaírja a testek helyzetét; ha egy alkatrész ezt az autó után kapja meg, a régi
# (világbeli) helyére ugrana vissza, és ott maradna, amikor az autó elmozdul.
func _tart() -> void:
	for s in slots:
		var p: CarPart = s.mounted
		if p == null or p.get_parent() != s.get_parent():
			continue
		var want: Transform3D = s.felszerelt_transform(p)
		for c in s.csavarok:
			if c.a_resz:
				want = want * c.forgo.transform
		if not p.transform.is_equal_approx(want):
			p.transform = want

func _process(_delta: float) -> void:
	_tart()
	# a féknyereg együtt kormányoz és rugózik a kerékkel, de nem forog vele
	for f in fekek:
		var w: VehicleWheel3D = f[0]
		var piv: Node3D = f[1]
		var steer: float = car.steering if w.use_as_steering else 0.0
		piv.global_basis = car.global_basis * Basis(Vector3.UP, steer)

# ---------------------------------------------------------------- állapot

func _slot_valtozott(_s) -> void:
	sync()

func sync() -> void:
	if car == null:
		return
	var m: Motorallapot = car.motor
	for s in slots:
		for c in s.csavarok:
			c.reteg()
	for s in slots:
		if s == akku_slot:
			continue
		if s.motor_id != "":
			if bent(s):
				m.beszerel(s.motor_id)
			else:
				m.kiszerel(s.motor_id)
	# akku: a helyén van és le van szorítva; a saruk: mindkettő meg van húzva
	if akku_slot != null:
		var bent: bool = akku_slot.mounted != null and akku_leszorito.allas == Csavar.LEPES
		if bent:
			m.beszerel("akkumulator")
		else:
			m.kiszerel("akkumulator")
		var bekotve: bool = akku_slot.mounted != null
		for pr in saruk:
			var c: Csavar = pr[0]
			var saru: Node3D = pr[1]
			if c.allas < Csavar.LEPES:
				bekotve = false
			# laza saru: lecsúszik a pólusról (kicsit felemelve, oldalra billentve)
			var laza := akku_slot.mounted == null or c.allas == 0
			saru.position.y = akku_slot.position.y + akku_saru_y + (0.03 if laza else 0.0)
			saru.rotation_degrees.x = 12.0 if laza else 0.0
		if bekotve:
			m.beszerel("akku_saruk")
		else:
			m.kiszerel("akku_saruk")
	# kerék nélkül a tárcsán áll az autó
	for w in kerek_slotok:
		var s: CarSlot = kerek_slotok[w]
		var van := s.mounted != null
		(w as VehicleWheel3D).wheel_radius = (Jarmu.WHEEL_R if van else DISC_R) + 0.045
		(w as VehicleWheel3D).wheel_friction_slip = (1.15 if w.use_as_steering else 1.2) if van else 0.3
	if felf != null:
		felf.sync()
	if karo != null:
		karo.frissit()
