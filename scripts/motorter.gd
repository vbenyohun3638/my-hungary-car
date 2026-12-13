class_name Motorter
extends RefCounted
# A csupasz motortér: két belső sárvédőfal a rugótoronnyal, felső perem a sárvédő alatt, fekete
# kerékjárati ív, hűtőtartó keret. Saját, tiszta modell (tools/motorter/build_v2.py), a régi
# szkennből nincs benne semmi. A fal alja nyitott, így a kerékjáraton át be lehet látni.

const GLB := "res://models/motorter/motorter.glb"
# a régi motortér részei az autó modelljében
const REGI := ["karosszeria__kerekjarat_elso_bal", "karosszeria__kerekjarat_elso_jobb", "belso__sw_inner_2"]
# (a hátsó oszlopok – lemez_*_2 – a karosszérián maradnak)
const CSIK_FORRAS := ["karosszeria__teto_kulsolemez", "karosszeria__teto_belsolemez", "karosszeria__teto_arnyek", "belso__tetokarpit"]
const ELSO_LEMEZ := ["karosszeria__lemez_kulsolemez", "karosszeria__lemez_belsolemez", "karosszeria__lemez_arnyek"]

static func epit(car: Node3D, model: Node3D) -> void:
	for nm in REGI:
		var n := model.get_node_or_null(nm)
		if n != null:
			n.name = String(n.name) + "_torolt"
			n.queue_free()
	for n in model.get_children():
		var nm := String(n.name)
		if not (n is MeshInstance3D):
			continue
		if nm.begins_with("karosszeria__lemez_") and nm.ends_with("_3"):
			# a régi motortér-"fedél" vízszintes darabjai a sárvédők alatt
			kivag(n, AABB(Vector3(-0.64, 0.35, -1.62), Vector3(1.28, 0.35, 0.82)), true)
		elif nm in ELSO_LEMEZ:
			# a lökhárító hátsó lemeze: a hűtő mögött nagy fekete falként lógott be a motortérbe
			kivag(n, AABB(Vector3(-0.62, -1.0, -1.76), Vector3(1.24, 3.0, 0.36)))
		elif nm == "belso__muszerfal":
			# a műszerfal torpedófalon átlógó orra
			kivag(n, AABB(Vector3(-1.0, 0.0, -1.5), Vector3(2.0, 2.0, 0.71)))
	if not ResourceLoader.exists(GLB):
		push_warning("Nincs meg a motortér modellje: " + GLB)
		return
	var sc: Node3D = (load(GLB) as PackedScene).instantiate()
	var festek := StandardMaterial3D.new()
	festek.albedo_color = Color(0.769, 0.769, 0.737).linear_to_srgb()
	festek.roughness = 0.42
	var fekete := StandardMaterial3D.new()
	fekete.albedo_color = Color(0.045, 0.045, 0.05)
	fekete.roughness = 0.92
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = AutoSzereles._helyi(mi, sc)
		mi.owner = null
		mi.get_parent().remove_child(mi)
		model.add_child(mi)
		mi.transform = t
		(mi as MeshInstance3D).material_override = fekete if String(mi.name).contains("alvazvedo") else festek
	sc.queue_free()

# a dobozba eső háromszögeket (bármilyen irányúak) kiveszi a mesh-ből (autó-koordinátában)
static func kivag(mi: MeshInstance3D, box: AABB, csak_vizszintes := false) -> void:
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
			var k := (a + b + c) / 3.0
			if box.has_point(k):
				# csak a vízszintes lapok (a sárvédő ívének pereme marad)
				if not csak_vizszintes or absf((b - a).cross(c - a).normalized().y) > 0.7:
					continue
			keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = keep
		uj.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		uj.surface_set_material(uj.get_surface_count() - 1, src.surface_get_material(si))
	mi.mesh = uj

# a tető hátsó éle a csomagtérajtó fölött (egy csík a tetőlemezen): a csomagtérajtóhoz kerül, így
# vele együtt jön le. A nyitható részek után kell hívni (karosszeria.gd).
static func tetocsik(car: Node3D, model: Node3D) -> void:
	var ajto := car.get_node_or_null("Nyitható_csomagtarto_ajto") as Node3D
	if ajto == null:
		return
	for nm in CSIK_FORRAS:
		var n := model.get_node_or_null(nm) as MeshInstance3D
		if n == null:
			continue
		# csak az egészen a dobozban lévő háromszögek: a tető hátsó éle egyenes marad (nem fűrészfogas)
		var csik := levag(n, AABB(Vector3(-0.565, 1.19, 1.018), Vector3(1.13, 0.5, 0.32)), true)
		if csik != null:
			csik.name = "tetocsik_" + nm.get_slice("__", 1)
			model.add_child(csik)
			csik.reparent(ajto, true)

# a dobozba eső háromszögeket kiveszi, és belőlük egy új MeshInstance3D-t ad (ugyanazzal az anyaggal,
# a régi helyi transzformmal); ha nincs ilyen háromszög, null
# csak a használt csúcsok maradnak (különben a darab befoglaló doboza az eredeti egész hálóé lenne)
static func _tomorit(arr: Array, idx: PackedInt32Array) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := v.size()
	var uj_i := PackedInt32Array()
	uj_i.resize(n)
	uj_i.fill(-1)
	var regi := PackedInt32Array()
	var idx2 := PackedInt32Array()
	idx2.resize(idx.size())
	for t in range(idx.size()):
		var o := idx[t]
		if uj_i[o] < 0:
			uj_i[o] = regi.size()
			regi.append(o)
		idx2[t] = uj_i[o]
	var out := arr.duplicate()
	for c in range(arr.size()):
		if c == Mesh.ARRAY_INDEX or arr[c] == null:
			continue
		var src = arr[c]
		if not (src is PackedVector3Array or src is PackedVector2Array or src is PackedFloat32Array \
				or src is PackedColorArray or src is PackedInt32Array):
			continue
		var k: int = src.size() / n if n > 0 else 0
		if k == 0 or src.size() != k * n:
			continue
		var dst = src.duplicate()
		dst.resize(regi.size() * k)
		for i in range(regi.size()):
			for j in range(k):
				dst[i * k + j] = src[regi[i] * k + j]
		out[c] = dst
	out[Mesh.ARRAY_INDEX] = idx2
	return out

static func levag(mi: MeshInstance3D, box: AABB, mind := false) -> MeshInstance3D:
	var src := mi.mesh as ArrayMesh
	if src == null:
		return null
	var marad := ArrayMesh.new()
	var ki := ArrayMesh.new()
	for si in range(src.get_surface_count()):
		var arr := src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx.resize(v.size())
			for i in range(v.size()):
				idx[i] = i
		var a := PackedInt32Array()
		var b := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var p0 := mi.transform * v[idx[t]]
			var p1 := mi.transform * v[idx[t + 1]]
			var p2 := mi.transform * v[idx[t + 2]]
			var bent := box.has_point(p0) and box.has_point(p1) and box.has_point(p2) if mind \
					else box.has_point((p0 + p1 + p2) / 3.0)
			var cel := b if bent else a
			cel.append(idx[t]); cel.append(idx[t + 1]); cel.append(idx[t + 2])
		for par in [[marad, a], [ki, b]]:
			if (par[1] as PackedInt32Array).is_empty():
				continue
			var arr2 := _tomorit(arr, par[1])
			(par[0] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
			(par[0] as ArrayMesh).surface_set_material((par[0] as ArrayMesh).get_surface_count() - 1, src.surface_get_material(si))
	if ki.get_surface_count() == 0:
		return null
	mi.mesh = marad
	var uj := MeshInstance3D.new()
	uj.mesh = ki
	uj.transform = mi.transform
	uj.material_override = mi.material_override
	uj.cast_shadow = mi.cast_shadow
	return uj
