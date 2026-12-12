class_name Alkatreszpolc
extends Node3D
# Fém polc a garázs keleti falánál (a munkapad mellett), mint a My Summer Carban: ide kerülnek
# a szétszedett motor alkatrészei. A nagyon nagy részek (blokk, váltó) elé, a földre kerülnek.
# A polcra tett alkatrész mozdulatlanul áll (fagyasztva), amíg fel nem veszed.

const X0 := 17.38                # a polc eleje (a garázs felé)
const X1 := 17.93                # a fal felőli széle
const Z0 := 4.55
const Z1 := 7.75
const SZINTEK := [0.10, 0.60, 1.10, 1.60]   # a polclapok teteje
const HEZAG := 0.04
const FOLDRE := ["blokk", "valto"]

func _ready() -> void:
	var steel := _anyag(Color(0.30, 0.36, 0.44), 0.45, 0.6)
	var lap := _anyag(Color(0.55, 0.57, 0.6), 0.35, 0.8)
	var narancs := _anyag(Color(0.85, 0.42, 0.1), 0.5, 0.3)
	var hossz := Z1 - Z0
	var mely := X1 - X0
	var oszlopok := 4
	for k in range(oszlopok + 1):
		var z: float = Z0 + hossz * k / oszlopok
		for x in [X0 + 0.02, X1 - 0.02]:
			_doboz(Vector3(x, 0.92, z), Vector3(0.04, 1.84, 0.04), steel, false)
		# keresztmerevítő a falnál
		if k < oszlopok:
			var zc: float = Z0 + hossz * (k + 0.5) / oszlopok
			var hz: float = hossz / oszlopok
			var a := atan2(1.5, hz)
			var mi := _doboz(Vector3(X1 - 0.015, 0.92, zc), Vector3(0.01, 0.02, sqrt(hz * hz + 2.25)), steel, false)
			mi.rotation.x = a if k % 2 == 0 else -a
	for y in SZINTEK:
		_doboz(Vector3((X0 + X1) / 2.0, y - 0.0125, (Z0 + Z1) / 2.0), Vector3(mely, 0.025, hossz), lap, true)
		# narancs homloklemez (mint a raktári polcokon)
		_doboz(Vector3(X0 - 0.005, y - 0.04, (Z0 + Z1) / 2.0), Vector3(0.012, 0.06, hossz), narancs, false)
		_doboz(Vector3(X1 - 0.005, y - 0.04, (Z0 + Z1) / 2.0), Vector3(0.012, 0.06, hossz), narancs, false)

func _anyag(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _doboz(pos: Vector3, size: Vector3, m: Material, utkozo: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	if utkozo:
		var sb := StaticBody3D.new()
		sb.position = pos
		add_child(sb)
		sb.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
	else:
		mi.position = pos
		add_child(mi)
	return mi

# az alkatrész befoglaló doboza a saját koordinátáiban (a látható mesh-ekből)
static func helyi_doboz(p: Node3D) -> AABB:
	var out := AABB()
	var elso := true
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).visible:
			continue
		var t := (mi as Node3D).transform
		var q := mi.get_parent()
		var hely_alatt := false
		while q != null and q != p and q is Node3D:
			if q is CarSlot or q is CarPart:
				hely_alatt = true          # a rászerelt helyek csavarjai és részei nem számítanak
			t = (q as Node3D).transform * t
			q = q.get_parent()
		if hely_alatt:
			continue
		var b: AABB = t * (mi as MeshInstance3D).get_aabb()
		out = b if elso else out.merge(b)
		elso = false
	return out

# az alkatrészeket a polcra (és a nagyokat elé, a földre) rakja. A részek ne legyenek felszerelve.
func kirak(reszek: Array) -> void:
	var lista := reszek.duplicate()
	lista.sort_custom(func(a, b): return a.mass > b.mass)
	var kurzor := []
	for y in SZINTEK:
		kurzor.append(Z0 + 0.03)
	var fold_z := Z0 + 0.05
	var fold_x := X0 - 0.35
	var szulo := get_parent()
	for p in lista:
		var cp: CarPart = p
		if cp.get_parent() != szulo:
			if cp.get_parent():
				cp.reparent(szulo, false)
			else:
				szulo.add_child(cp)
		var b := helyi_doboz(cp)
		# a hosszabbik vízszintes tengelye a polc mentén (világ z) álljon
		var bas := Basis(Vector3.UP, PI / 2.0) if b.size.x >= b.size.z else Basis()
		var bw: AABB = Transform3D(bas, Vector3.ZERO) * b
		var hossz := bw.size.z
		var hova := Vector3.ZERO
		var kesz := false
		if not (cp.part_id in FOLDRE) and bw.size.y < 0.45 and bw.size.x < (X1 - X0) - 0.02:
			for i in range(SZINTEK.size()):
				if kurzor[i] + hossz <= Z1 - 0.02:
					hova = Vector3((X0 + X1) / 2.0, SZINTEK[i], kurzor[i] + hossz / 2.0)
					kurzor[i] += hossz + HEZAG
					kesz = true
					break
		if not kesz:
			if fold_z + hossz > Z1:
				fold_z = Z0 + 0.05
				fold_x -= 0.5
			hova = Vector3(fold_x, 0.03, fold_z + hossz / 2.0)
			fold_z += hossz + 0.1
		var kozep := bw.get_center()
		var talp := Vector3(kozep.x, bw.position.y, kozep.z)
		cp.mounted_slot = null
		cp.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		cp.freeze = true
		cp.collision_layer = 1
		cp.collision_mask = 1
		if cp.fix_alak != null and cp.laza_alak != null:
			cp.fix_alak.disabled = true
			cp.laza_alak.disabled = false
		cp.linear_velocity = Vector3.ZERO
		cp.angular_velocity = Vector3.ZERO
		cp.global_transform = Transform3D(bas, hova + Vector3(0, 0.002, 0) - talp)
