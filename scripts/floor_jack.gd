class_name Krokodilemelo
extends StaticBody3D
# Piros, gurulós krokodilemelő (hidraulikus garázsemelő). Az emelőkar a helyi -Z felé néz,
# a végén a fekete nyereg; hátul a hosszú pumpakar.
#   [E]       tolás / elengedés (mint a motoremelőnél)
#   [görgő]   pumpálás: emelés / leengedés
# Ha a nyereg az autó egyik emelési pontja alatt van (a küszöb az első/hátsó kerék mögött/előtt,
# vagy a lengőkar a kerék mellett), és felpumpálod, az autó azon a sarkán felemelkedik
# (felfuggesztes.gd: emeles()).

const KAR_L := 0.44          # az emelőkar hossza (a csuklótól a nyeregig)
const CSUKLO := Vector3(0.0, 0.10, 0.17)
const SZOG_MAX := 42.0

var szog := 0.0              # az emelőkar szöge (fok, 0 = lent)
var kar: Node3D
var nyereg: Node3D
var piros: StandardMaterial3D
var fekete: StandardMaterial3D
var acel: StandardMaterial3D
var sarga: StandardMaterial3D

func _ready() -> void:
	add_to_group("krokodilemelo")
	# a 2. rétegen van: célozható (a kocsi alatt is), de nem ütközik az autóval és a játékossal
	collision_layer = 2
	collision_mask = 0
	piros = _anyag(Color(0.80, 0.07, 0.05), 0.35, 0.35)
	fekete = _anyag(Color(0.04, 0.04, 0.04), 0.6, 0.2)
	acel = _anyag(Color(0.72, 0.72, 0.74), 0.3, 0.9)
	sarga = _anyag(Color(0.98, 0.82, 0.05), 0.45, 0.0)
	var gumi := _anyag(Color(0.05, 0.05, 0.05), 0.85, 0.0)
	# alváz: két oldallap (elöl alacsonyabb), hátul fedőlap
	for x in [-0.115, 0.115]:
		_doboz(self, Vector3(x, 0.085, 0.0), Vector3(0.018, 0.11, 0.66), piros)
		_doboz(self, Vector3(x, 0.145, 0.18), Vector3(0.018, 0.05, 0.30), piros)
	_doboz(self, Vector3(0, 0.168, 0.20), Vector3(0.25, 0.012, 0.24), piros)        # hátsó fedőlap
	_doboz(self, Vector3(0, 0.05, -0.28), Vector3(0.25, 0.02, 0.06), piros)         # első kereszttag
	# hidraulika munkahenger a fedőlap alatt
	_henger(self, Vector3(0, 0.105, 0.24), 0.035, 0.14, acel, Vector3(90, 0, 0))
	# első két nagy kerék, hátul két forgó görgő
	for x in [-0.14, 0.14]:
		_henger(self, Vector3(x, 0.05, -0.28), 0.05, 0.03, gumi, Vector3(0, 0, 90))
		_henger(self, Vector3(x, 0.05, -0.28), 0.022, 0.034, acel, Vector3(0, 0, 90))
		_henger(self, Vector3(x * 0.85, 0.035, 0.30), 0.035, 0.025, gumi, Vector3(0, 0, 90))
		_doboz(self, Vector3(x * 0.85, 0.07, 0.30), Vector3(0.04, 0.02, 0.05), piros)
	# sárga hordozófül a fedőlapon
	for z in [0.13, 0.27]:
		_doboz(self, Vector3(0, 0.205, z), Vector3(0.022, 0.07, 0.022), sarga)
	_doboz(self, Vector3(0, 0.24, 0.20), Vector3(0.022, 0.022, 0.16), sarga)
	# pumpakar hátul, ferdén felfelé
	var pk := Node3D.new()
	pk.position = Vector3(0, 0.15, 0.32)
	pk.rotation_degrees.x = 50.0
	add_child(pk)
	_henger(pk, Vector3(0, 0, 0.45), 0.014, 0.9, piros, Vector3(90, 0, 0))
	_henger(pk, Vector3(0, 0, 0.86), 0.019, 0.12, fekete, Vector3(90, 0, 0))
	# emelőkar a csuklón: két ferde lap, a végén a nyereg (mindig vízszintes)
	kar = Node3D.new()
	kar.position = CSUKLO
	add_child(kar)
	for x in [-0.07, 0.07]:
		_doboz(kar, Vector3(x, 0.0, -KAR_L / 2.0), Vector3(0.014, 0.05, KAR_L + 0.04), piros)
	_doboz(kar, Vector3(0, 0.0, -KAR_L + 0.03), Vector3(0.15, 0.03, 0.05), piros)
	_henger(kar, Vector3.ZERO, 0.016, 0.17, acel, Vector3(0, 0, 90))
	nyereg = Node3D.new()
	kar.add_child(nyereg)
	nyereg.position = Vector3(0, 0, -KAR_L)
	_henger(nyereg, Vector3(0, 0.03, 0), 0.03, 0.05, acel)
	_henger(nyereg, Vector3(0, 0.06, 0), 0.05, 0.022, fekete)
	for k in range(4):
		var a := k * PI / 2.0
		_doboz(nyereg, Vector3(cos(a), 0, sin(a)) * 0.042 + Vector3(0, 0.075, 0), Vector3(0.012, 0.012, 0.012), fekete)
	# célzáshoz egy doboz (2. réteg)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.3, 0.2, 0.72)
	cs.shape = bs
	cs.position = Vector3(0, 0.1, 0.0)
	add_child(cs)
	_frissit()

# pumpálás (+) / leengedés (-), fokban
func emel(d: float) -> void:
	szog = clampf(szog + d, 0.0, SZOG_MAX)
	_frissit()

func _frissit() -> void:
	kar.rotation_degrees.x = szog
	nyereg.rotation_degrees.x = -szog

# a nyereg teteje a világban
func nyereg_pont() -> Vector3:
	return nyereg.global_transform * Vector3(0, 0.072, 0)

func nyereg_magassag() -> float:
	return nyereg_pont().y - global_position.y

func _anyag(c: Color, r: float, m: float) -> StandardMaterial3D:
	var a := StandardMaterial3D.new()
	a.albedo_color = c
	a.roughness = r
	a.metallic = m
	return a

func _doboz(par: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	par.add_child(mi)
	return mi

func _henger(par: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	par.add_child(mi)
	return mi
