class_name Benzinkanna
extends CarPart
# Felvehető benzineskanna. Kézben tartva, a nyitott tanksapkára nézve
# az [E] nyomva tartásával a benzin átfolyik az autó tankjába.

const KAPACITAS := 20.0          # liter
const FOLYAS := 1.5              # liter / másodperc töltéskor
const URES_TOMEG := 1.2          # kg
const KIONTO_VEG := Vector3(0, 0.257, 0.137)   # a kiöntő vége a kanna saját koordinátáiban

var benzin := 20.0

func _init() -> void:
	part_id = "benzinkanna"
	part_name = "Benzineskanna"
	_build()
	_update_mass()

func _build() -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.72, 0.08, 0.06)
	red.roughness = 0.4
	red.metallic = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.08)
	dark.roughness = 0.6
	# test: 18 x 45 x 32 cm (mint a garázs másik kannája)
	_box(Vector3(0, 0, 0), Vector3(0.18, 0.40, 0.32), red)
	# felső perem és fogantyú
	_box(Vector3(0, 0.21, -0.02), Vector3(0.16, 0.02, 0.26), red)
	_box(Vector3(0, 0.26, -0.04), Vector3(0.03, 0.025, 0.18), red)
	_box(Vector3(0, 0.235, -0.12), Vector3(0.03, 0.05, 0.025), red)
	_box(Vector3(0, 0.235, 0.04), Vector3(0.03, 0.05, 0.025), red)
	# oldalsó préselt X bordák helyett két vízszintes borda
	for y in [-0.08, 0.08]:
		_box(Vector3(0, y, 0), Vector3(0.186, 0.02, 0.28), red)
	# kiöntőnyak fekete kupakkal (a fogantyú előtt)
	var neck := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.024
	c.bottom_radius = 0.024
	c.height = 0.05
	neck.mesh = c
	neck.position = Vector3(0, 0.235, 0.125)
	neck.rotation_degrees = Vector3(30, 0, 0)
	neck.material_override = dark
	add_child(neck)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.18, 0.46, 0.32)
	col.shape = bs
	col.position = Vector3(0, 0.02, 0)
	add_child(col)

func _box(pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = m
	add_child(mi)

func _update_mass() -> void:
	mass = URES_TOMEG + benzin * 0.74

# Átönt legfeljebb delta ideig tartó adagot az autóba. Visszaadja az átfolyt litert.
func ont(motor: Motorallapot, delta: float) -> float:
	var adag := minf(FOLYAS * delta, benzin)
	var bement := motor.tankol(adag)
	benzin -= bement
	_update_mass()
	return bement
