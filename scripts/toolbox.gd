class_name Szerszamkoffer
extends CarPart
# Fekete műanyag koffer racsnis csillag-villáskulcs szettel (8-19 mm) és a gyertyakulccsal.
# Felvehető és elvihető (mint egy alkatrész: [E] az aljára nézve). A teteje [E]-vel nyílik;
# a kulcsok habszivacs fészkekben fekszenek, a kisebbek a fedélben.
# Helyi tengelyek: X a mélység (+X a zsanér, hátul), Z a szélesség, Y fel.

const SZ := 0.56      # szélesség (Z)
const KZ := -0.05     # a racsnis kulcsok közepe (Z); a +Z oldalon a gyertyakulcs fészke
const MY := 0.36      # mélység (X)
const ALJ_H := 0.06   # alsó rész magassága
const FED_H := 0.035  # fedél magassága

var fedel: Door
var kulcsok: Array = []

func _init() -> void:
	part_id = "szerszamkoffer"
	part_name = "Szerszámkoffer"
	add_to_group("szerszamkoffer")
	mass = 6.0
	_epit()

func _epit() -> void:
	var muanyag := StandardMaterial3D.new()
	muanyag.albedo_color = Color(0.06, 0.06, 0.065)
	muanyag.roughness = 0.55
	var hab := StandardMaterial3D.new()
	hab.albedo_color = Color(0.025, 0.025, 0.028)
	hab.roughness = 0.9
	var fem := StandardMaterial3D.new()
	fem.albedo_color = Color(0.75, 0.76, 0.78)
	fem.metallic = 0.6
	fem.roughness = 0.35

	# --- alsó rész (maga a felvehető test) ---
	var also: Node3D = self
	_doboz(also, Vector3(0, ALJ_H / 2.0, 0), Vector3(MY, ALJ_H, SZ), muanyag)
	_doboz(also, Vector3(0, ALJ_H - 0.004, 0), Vector3(MY - 0.03, 0.01, SZ - 0.03), hab)   # belső mélyedés alja
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(MY, ALJ_H + FED_H, SZ)
	cs.shape = bs
	cs.position = Vector3(0, (ALJ_H + FED_H) / 2.0, 0)
	add_child(cs)
	laza_alak = cs
	# fém csatok elöl
	for z in [-0.15, 0.15]:
		_doboz(also, Vector3(-MY / 2.0 - 0.004, ALJ_H - 0.012, z), Vector3(0.008, 0.045, 0.035), fem)

	# --- fedél: a hátsó élnél lévő zsanér körül nyílik ---
	fedel = Door.new()
	fedel.name = "KofferFedel"
	fedel.label = "Szerszámkoffer"
	fedel.axis = "z"
	fedel.open_angle = -102.0
	fedel.position = Vector3(MY / 2.0, ALJ_H, 0)
	fedel.collision_layer = 2     # csak a célzó sugár éri el, a koffer saját testét nem lökdösi
	fedel.collision_mask = 0
	add_child(fedel)
	_doboz(fedel, Vector3(-MY / 2.0, FED_H / 2.0, 0), Vector3(MY, FED_H, SZ), muanyag)
	_doboz(fedel, Vector3(-MY / 2.0, -0.0005, 0), Vector3(MY - 0.03, 0.002, SZ - 0.03), hab)
	# fogantyú a fedél elülső élén
	_doboz(fedel, Vector3(-MY - 0.018, FED_H / 2.0, 0), Vector3(0.022, 0.022, 0.15), muanyag)
	for z in [-0.08, 0.08]:
		_doboz(fedel, Vector3(-MY - 0.008, FED_H / 2.0, z), Vector3(0.018, 0.016, 0.016), muanyag)
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(MY, FED_H - 0.012, SZ)
	fcs.shape = fbs
	fcs.position = Vector3(-MY / 2.0, FED_H / 2.0 + 0.006, 0)
	fedel.add_child(fcs)

	# --- kulcsok: 14-19 az alsó részben, 8-13 a fedélben (a hosszuk Z irányú) ---
	for i in range(6):
		var k := _kulcs(14 + i)
		also.add_child(k)
		k.position = Vector3(-MY / 2.0 + 0.045 + i * 0.054, ALJ_H + 0.002, KZ)
	for i in range(6):
		var k := _kulcs(8 + i)
		fedel.add_child(k)
		# a fedél belső oldala lefelé néz (csukva), ezért a kulcsok "fejjel lefelé" fekszenek benne
		k.position = Vector3(-MY + 0.05 + i * 0.05, -0.002, KZ)
		k.rotation_degrees.z = 180.0
	# gyertyakulcs laposan a +Z oldali fészekben (a T-rúd a koffer szélessége mentén)
	var gy := Szerszam.new()
	gy.name = "Gyertyakulcs"
	gy.setup(21, true)
	add_child(gy)
	gy.position = Vector3(-0.08, ALJ_H + 0.015, 0.21)
	gy.rotation_degrees = Vector3(90, 90, 0)
	kulcsok.append(gy)

func _kulcs(m: int) -> Szerszam:
	var k := Szerszam.new()
	k.name = "Kulcs_%d" % m
	k.setup(m)
	k.rotation_degrees.y = 90.0          # a hossza a koffer szélessége mentén
	kulcsok.append(k)
	return k

func _doboz(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
