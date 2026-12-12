class_name Szerszam
extends Area3D
# Egy kulcs a szerszámkofferben (vagy a gyertyakulcs a padon). [E]-vel a kezedbe veszed,
# ekkor a koffer üres helyén [E]-vel visszateheted.

var meret := 10                  # mm (gyertyakulcs: 21)
var nev := ""
var hossz := 0.2
var vizual: Node3D

func _init() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false

func setup(p_meret: int, gyertyakulcs := false) -> void:
	meret = p_meret
	if gyertyakulcs:
		nev = "Gyertyakulcs (21 mm)"
		vizual = Szerszam.gyertyakulcs_mesh()
		hossz = 0.16
	else:
		nev = "%d-es racsnis csillag-villáskulcs" % meret
		vizual = Szerszam.kulcs_mesh(meret)
		hossz = Szerszam.kulcs_hossz(meret)
	add_child(vizual)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(hossz + 0.02, 0.02, 0.035) if not gyertyakulcs else Vector3(0.16, 0.11, 0.035)
	cs.shape = bs
	if gyertyakulcs:
		cs.position = Vector3(0.0, 0.055, 0.0)
	add_child(cs)

func kezben(v: bool) -> void:
	vizual.visible = not v
	collision_layer = 2       # üres helyként is célozható (visszatevés)

static func kulcs_hossz(m: int) -> float:
	return 0.10 + m * 0.0088

static func krom() -> StandardMaterial3D:
	var k := StandardMaterial3D.new()
	k.albedo_color = Color(0.80, 0.81, 0.83)
	k.metallic = 0.75
	k.roughness = 0.25
	return k

# racsnis csillag-villáskulcs, a hossztengelye a helyi X, laposan fekszik (vastagsága Y)
static func kulcs_mesh(m: int) -> Node3D:
	var root := Node3D.new()
	var L := kulcs_hossz(m)
	var vast := 0.0045 + m * 0.00018
	var ro := 0.0075 + m * 0.00095          # gyűrű külső sugara
	var ri := m * 0.00055                    # a 12 szögű lyuk
	var mat := krom()
	var csg := CSGCombiner3D.new()
	csg.material_override = mat
	root.add_child(csg)
	# nyél (a két vége felé kicsit szélesedik)
	var nyel := CSGBox3D.new()
	nyel.size = Vector3(L - 2.0 * ro, vast * 0.85, 0.007 + m * 0.0006)
	csg.add_child(nyel)
	# racsnis gyűrű a -X végen
	var gyuru := CSGCylinder3D.new()
	gyuru.radius = ro
	gyuru.height = vast * 1.25
	gyuru.sides = 24
	gyuru.position = Vector3(-L / 2.0 + ro, 0, 0)
	csg.add_child(gyuru)
	var lyuk := CSGCylinder3D.new()
	lyuk.operation = CSGShape3D.OPERATION_SUBTRACTION
	lyuk.radius = ri
	lyuk.height = vast * 2.0
	lyuk.sides = 12
	lyuk.position = gyuru.position
	csg.add_child(lyuk)
	# villás vég a +X végen (kicsit elfordítva, mint a valódin)
	var fej := CSGCylinder3D.new()
	fej.radius = ro * 1.05
	fej.height = vast
	fej.sides = 20
	fej.position = Vector3(L / 2.0 - ro, 0, 0)
	csg.add_child(fej)
	var nyilas := CSGBox3D.new()
	nyilas.operation = CSGShape3D.OPERATION_SUBTRACTION
	nyilas.size = Vector3(ro * 2.4, vast * 2.0, m * 0.001)
	nyilas.position = fej.position + Vector3(ro * 0.9, 0, 0)
	nyilas.rotation_degrees = Vector3(0, 15, 0)
	csg.add_child(nyilas)
	# méret a nyélen
	var felirat := Label3D.new()
	felirat.text = str(m)
	felirat.font_size = 48
	felirat.pixel_size = 0.00012
	felirat.modulate = Color(0.25, 0.25, 0.27)
	felirat.outline_size = 0
	felirat.rotation_degrees = Vector3(-90, 0, 0)
	felirat.position = Vector3(L * 0.18, vast * 0.45, 0)
	root.add_child(felirat)
	return root

# gyertyakulcs: hosszú 21 mm-es cső, keresztben átdugott tolórúddal (T-kulcs)
static func gyertyakulcs_mesh() -> Node3D:
	var root := Node3D.new()
	var mat := krom()
	var cso := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0145
	cm.bottom_radius = 0.0145
	cm.height = 0.10
	cm.radial_segments = 6
	cso.mesh = cm
	cso.material_override = mat
	cso.position = Vector3(0, 0.05, 0)
	root.add_child(cso)
	var rud := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.005
	rm.bottom_radius = 0.005
	rm.height = 0.15
	rud.mesh = rm
	rud.material_override = mat
	rud.rotation_degrees = Vector3(0, 0, 90)
	rud.position = Vector3(0.03, 0.09, 0)
	root.add_child(rud)
	return root
