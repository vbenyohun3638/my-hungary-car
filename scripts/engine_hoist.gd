class_name Motoremelo
extends StaticBody3D
# Piros, gurulós motoremelő (műhelydaru). A gém a helyi -Z felé néz, a végén lánc és horog.
#   [E]           tolás / elengedés (a játékos előtt gurul)
#   [görgő]       a gém emelése / süllyesztése (a hidraulikus munkahenger)
#   [T]           motor rá-/leakasztása (a horog közelében lévő motorblokk)
#   [bal klikk]   a lógó, kész motor beszerelése, ha a helye fölött zölden látszik
# A motort csak teljesen összerakva és csak emelőn lógva lehet az autóba tenni.

const MAST_Z := 0.35             # az oszlop helye (hátul)
const MAST_H := 1.42             # a gém csuklója ilyen magasan
const GEM_L := 1.5               # a gém hossza a csuklótól a horogig
const SZOG_MIN := -32.0
const SZOG_MAX := 38.0
const LANC := 0.32               # a lánc hossza a gém végétől a horogig

var szog := 10.0                 # a gém szöge (fok, + felfelé)
var motor: CarPart = null        # a lógó motor
var _akaszto := Vector3.ZERO     # a motoron az akasztási pont (a motor saját koordinátáiban)
var _motor_bas := Basis()        # a motor forgatása az emelőhöz képest

var gem: Node3D
var henger_cso: MeshInstance3D   # a munkahenger külső csöve
var henger_rud: MeshInstance3D   # a dugattyúrúd
var lanc: Node3D
var sling: Array = []            # a motorra futó két láncág
var piros: StandardMaterial3D
var fekete: StandardMaterial3D
var acel: StandardMaterial3D

func _ready() -> void:
	add_to_group("motoremelo")
	collision_layer = 1
	collision_mask = 0
	piros = _anyag(Color(0.78, 0.06, 0.04), 0.4, 0.3)
	fekete = _anyag(Color(0.05, 0.05, 0.05), 0.5, 0.3)
	acel = _anyag(Color(0.7, 0.7, 0.72), 0.3, 0.9)
	var gumi := _anyag(Color(0.06, 0.06, 0.06), 0.8, 0.0)
	# talp: hátsó keresztcső, két hosszú láb előre, kerekek
	_doboz(self, Vector3(0, 0.07, MAST_Z + 0.08), Vector3(0.95, 0.07, 0.07), piros)
	for x in [-0.44, 0.44]:
		_doboz(self, Vector3(x, 0.07, -0.25), Vector3(0.07, 0.07, 1.35), piros)
		for z in [-0.88, MAST_Z + 0.08]:
			var kz: float = z
			_henger(self, Vector3(x, 0.045, kz), 0.04, 0.03, gumi, Vector3(0, 0, 90))
			_doboz(self, Vector3(x, 0.085, kz), Vector3(0.05, 0.02, 0.05), fekete)
	# a lábak és az oszlop közti merevítő
	_doboz(self, Vector3(0, 0.07, MAST_Z - 0.12), Vector3(0.07, 0.07, 0.36), piros)
	# oszlop és támasztó
	_doboz(self, Vector3(0, MAST_H / 2.0 + 0.05, MAST_Z), Vector3(0.09, MAST_H - 0.02, 0.09), piros)
	var tam := _doboz(self, Vector3(0, 0.5, MAST_Z - 0.2), Vector3(0.06, 0.95, 0.06), piros)
	tam.rotation.x = deg_to_rad(-24.0)
	# fogantyú az oszlopon (ezt fogod toláskor)
	_doboz(self, Vector3(0, 1.0, MAST_Z + 0.12), Vector3(0.05, 0.05, 0.2), piros)
	_henger(self, Vector3(0, 1.0, MAST_Z + 0.23), 0.02, 0.4, fekete, Vector3(0, 0, 90))
	# a gém (a csuklóval együtt forog)
	gem = Node3D.new()
	gem.position = Vector3(0, MAST_H, MAST_Z)
	add_child(gem)
	_doboz(gem, Vector3(0, 0, -0.45), Vector3(0.09, 0.11, 1.0), piros)
	_doboz(gem, Vector3(0, 0, -1.15), Vector3(0.07, 0.085, 0.75), fekete)    # kihúzható fekete toldat
	_doboz(gem, Vector3(0, 0.07, -0.2), Vector3(0.02, 0.06, 0.5), piros)     # felső merevítő
	for k in range(4):                                                         # terhelés-matricák
		_doboz(gem, Vector3(0.047, 0, -0.25 - k * 0.17), Vector3(0.002, 0.04, 0.08), _anyag(Color(0.92, 0.92, 0.9), 0.6, 0.0))
	_henger(gem, Vector3(0, 0, 0), 0.03, 0.13, acel, Vector3(0, 0, 90))      # csukló
	# lánc és horog a gém végén (mindig függőleges)
	lanc = Node3D.new()
	gem.add_child(lanc)
	lanc.position = Vector3(0, -0.05, -GEM_L)
	for k in range(7):
		var sz := _henger(lanc, Vector3(0, -0.025 - k * 0.045, 0), 0.012, 0.05, acel, Vector3(0, 90 * (k % 2), 0), 8)
		(sz.mesh as CylinderMesh).top_radius = 0.016
		(sz.mesh as CylinderMesh).bottom_radius = 0.016
	var horog := _henger(lanc, Vector3(0, -LANC + 0.01, 0), 0.025, 0.05, acel, Vector3(90, 0, 0), 12)
	(horog.mesh as CylinderMesh).top_radius = 0.03
	# munkahenger: az oszlop aljáról a gémre (_frissit igazítja)
	henger_cso = _henger(self, Vector3.ZERO, 0.035, 0.5, piros, Vector3.ZERO, 14)
	henger_rud = _henger(self, Vector3.ZERO, 0.014, 0.5, acel, Vector3.ZERO, 10)
	_doboz(self, Vector3(0, 0.2, MAST_Z - 0.32), Vector3(0.1, 0.12, 0.1), piros)   # a pumpa
	_henger(self, Vector3(0.06, 0.3, MAST_Z - 0.32), 0.012, 0.35, acel, Vector3(0, 0, -30), 8)   # pumpakar
	# ütköző: csak az oszlop és a pumpa (a lábak az autó alá csúsznak)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.16, MAST_H, 0.5)
	cs.shape = bs
	cs.position = Vector3(0, MAST_H / 2.0, MAST_Z - 0.12)
	add_child(cs)
	_frissit()

func _anyag(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _doboz(par: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	par.add_child(mi)
	return mi

func _henger(par: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, sides := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = sides
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	par.add_child(mi)
	return mi

# ------------------------------------------------------------------ állapot

func horog_pont() -> Vector3:
	return lanc.global_position + Vector3(0, -LANC, 0)

func emel(d: float) -> void:
	szog = clampf(szog + d, SZOG_MIN, SZOG_MAX)
	_frissit()

func _frissit() -> void:
	gem.rotation.x = deg_to_rad(szog)
	if lanc.is_inside_tree():
		lanc.global_basis = global_basis          # a lánc függőlegesen lóg
	else:
		lanc.basis = Basis(Vector3.RIGHT, -deg_to_rad(szog))
	# munkahenger az oszlop aljától a gém 0,5 m-es pontjáig
	var a := Vector3(0, 0.26, MAST_Z - 0.3)
	var b := gem.transform * Vector3(0, -0.06, -0.5)
	var hossz := a.distance_to(b)
	var irany := (b - a).normalized()
	var bas := Basis(Quaternion(Vector3.UP, irany))
	henger_cso.transform = Transform3D(bas, a + irany * 0.28)
	(henger_cso.mesh as CylinderMesh).height = 0.56
	var rud_h := maxf(hossz - 0.5, 0.05)
	henger_rud.transform = Transform3D(bas, b - irany * rud_h / 2.0)
	(henger_rud.mesh as CylinderMesh).height = rud_h
	_motor_tart()

func _physics_process(_delta: float) -> void:
	if lanc.is_inside_tree():
		lanc.global_basis = global_basis
	_motor_tart()

# a lógó motor a horog alatt (az emelővel együtt fordul)
func _motor_tart() -> void:
	if motor == null or not is_instance_valid(motor):
		motor = null
		_sling_torol()
		return
	if motor.mounted_slot != null or not motor.freeze:
		leakaszt(false)
		return
	var bas := global_basis.orthonormalized() * _motor_bas
	motor.global_transform = Transform3D(bas, horog_pont() - bas * _akaszto)
	_sling_frissit(bas)

# ------------------------------------------------------------------ akasztás

# a horog közelében lévő motorblokk (szabadon, kézben, vagy az autóban kicsavarva)
func motor_a_horognal(kezben = null):
	var h := horog_pont()
	var best = null
	var best_d := 0.9
	for n in get_tree().get_nodes_in_group("motorblokk"):
		var p: CarPart = n
		if p == motor:
			continue
		if p.mounted_slot != null and not p.mounted_slot.szabad():
			continue
		var d := _akaszto_vilag(p).distance_to(h)
		if p == kezben:
			d = minf(d, p.global_position.distance_to(h) - 0.3)
		if d < best_d:
			best = p
			best_d = d
	return best

# az akasztási pont: a motor felső részének közepe fölött
static func akaszto_pont(p: CarPart) -> Vector3:
	var b := Alkatreszpolc.helyi_doboz(p)
	return Vector3(b.get_center().x, b.end.y + 0.32, b.get_center().z)

func _akaszto_vilag(p: CarPart) -> Vector3:
	return p.global_transform * akaszto_pont(p)

func rakaszt(p: CarPart) -> void:
	if p.mounted_slot != null:
		var sl = p.mounted_slot
		sl.leszerel()
		p.reparent(get_parent(), true)
		p.set_felszerelve(false)
	motor = p
	p.set_meta("emelo", self)
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.collision_layer = 1
	p.collision_mask = 0
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	add_collision_exception_with(p)
	for car in get_tree().get_nodes_in_group("jarmu"):
		p.add_collision_exception_with(car)
	_akaszto = akaszto_pont(p)
	# csak függőleges tengely körüli elforgatás marad meg (a motor vízszintesen lóg)
	var rel := global_basis.orthonormalized().inverse() * p.global_basis.orthonormalized()
	var fw := rel * Vector3.FORWARD
	_motor_bas = Basis(Vector3.UP, atan2(-fw.x, -fw.z))
	_motor_tart()

# leveszi a horogról; ha leejt = true, a motor a földre esik
func leakaszt(leejt := true) -> void:
	var p := motor
	motor = null
	_sling_torol()
	if p == null or not is_instance_valid(p):
		return
	p.remove_meta("emelo")
	remove_collision_exception_with(p)
	for car in get_tree().get_nodes_in_group("jarmu"):
		p.remove_collision_exception_with(car)
	if p.mounted_slot == null:
		p.collision_mask = 1
		if leejt:
			p.freeze = false

# a lógó motor beszerelhető helye (ha elég közel van hozzá), különben null
func beszerelheto_hely():
	if motor == null:
		return null
	for sl in get_tree().get_nodes_in_group("slots"):
		if sl.part_id == motor.part_id and sl.mounted == null \
				and sl.global_position.distance_to(motor.global_position) < 0.14 and sl.elfogad(motor):
			return sl
	return null

# miért nem lehet még beszerelni (szöveg a HUD-nak), "" ha semmi gond
func miert_nem() -> String:
	if motor == null:
		return ""
	var h = CarSlot.hianyos_resz(motor)
	if h != null:
		return "A motor még nincs kész: %s" % h.slot_name.trim_suffix(" helye")
	for sl in get_tree().get_nodes_in_group("slots"):
		if sl.part_id == motor.part_id and sl.mounted == null:
			var d: float = sl.global_position.distance_to(motor.global_position)
			if d < 0.6:
				var v: Vector3 = sl.global_position - motor.global_position
				if absf(v.y) > 0.05:
					return "Engedd %s a motort (%d cm)" % ["lejjebb" if v.y < 0 else "feljebb", int(absf(v.y) * 100)]
				return "Told pontosan a helye fölé (%d cm)" % int(Vector2(v.x, v.z).length() * 100)
	return "Vidd a motort a motortér fölé, és engedd le a helyére"

func beszerel(sl) -> void:
	var p := motor
	leakaszt(false)
	sl.felszerel(p, false)

# ------------------------------------------------------------------ láncágak a motorhoz

func _sling_torol() -> void:
	for s in sling:
		if is_instance_valid(s):
			s.queue_free()
	sling = []

func _sling_frissit(bas: Basis) -> void:
	if sling.is_empty():
		for k in range(2):
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.008
			cm.bottom_radius = 0.008
			cm.radial_segments = 6
			mi.mesh = cm
			mi.material_override = acel
			get_parent().add_child(mi)
			sling.append(mi)
	var h := horog_pont()
	var b := Alkatreszpolc.helyi_doboz(motor)
	for k in range(2):
		var helyi := Vector3(b.get_center().x + (b.size.x * 0.3 if k == 0 else -b.size.x * 0.3), b.end.y + 0.12, b.get_center().z)
		var v := motor.global_transform * helyi
		var mi: MeshInstance3D = sling[k]
		var irany := (h - v)
		mi.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, irany.normalized())), (h + v) / 2.0)
		(mi.mesh as CylinderMesh).height = irany.length()
