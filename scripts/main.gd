extends Node3D
# Magyar parasztház + udvar + garázs + út a Balatonig. Minden kódból épül fel.
# Berendezés: szoba (franciaágy, kanapé, TV, cserépkályha), konyha (nyitható hűtő), fürdő (WC, zuhany).
#
# Elrendezés (Z = dél felé, a Balaton irányába):
#   Ház:      x -7..7,  z 0..6  (tornác z 6..8.4)
#   Garázs:   x 10..18, z 0..8  (kapu z=8-nál)
#   Udvar:    x -16..26, z -12..30 (kerítés, kapu z=30-nál)
#   Földút:   z 30..57 a Balatonig, stég a vízbe

const CAR_ORIGIN := Vector3(14, 0, 4)
# szerelőakna a garázsban, az autó alatt: x, z határai és a mélysége
const AKNA_X0 := 13.55
const AKNA_X1 := 14.45
const AKNA_Z0 := 0.2
const AKNA_Z1 := 6.4
const AKNA_MELY := 1.6

const CREAM := Color(0.96, 0.93, 0.86)
const BROWN := Color(0.40, 0.22, 0.10)
const DARK_WOOD := Color(0.30, 0.18, 0.09)
const ROOF := Color(0.62, 0.27, 0.15)
const WOOD_FLOOR := Color(0.55, 0.38, 0.22)
const BRICK := Color(0.62, 0.35, 0.25)
const FENCE := Color(0.58, 0.42, 0.26)
const GRASS := Color(0.30, 0.55, 0.20)
const SAND := Color(0.85, 0.78, 0.55)
const GRAVEL := Color(0.68, 0.62, 0.50)

func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_house()
	_build_garage()
	_build_yard()
	_build_lake()
	if ResourceLoader.exists("res://models/auto/auto.glb") or ResourceLoader.exists("res://models/swift/swift.glb"):
		_spawn_swift()
	else:
		push_warning("Nem található az autó modellje (auto.glb)!")

	var player := Player.new()
	player.position = Vector3(0.5, 0.95, 4.5)
	add_child(player)

	_start_nature_ambience()

	# fejlesztői menü [N]: a motor összerakása egy gombnyomással (dev_menu.gd)
	var dm := FejlesztoMenu.new()
	dm.name = "FejlesztoMenu"
	add_child(dm)
	# mint a My Summer Carban: a motor szétszedve, a részei a polcon várnak
	_motor_a_polcra.call_deferred()

func _motor_a_polcra() -> void:
	var polc := get_node_or_null("MotorPolc")
	for car in get_tree().get_nodes_in_group("jarmu"):
		if polc != null and car.szereles != null:
			car.szereles.szetszed(polc)
		# a felfüggesztés is szétszedve: az elemei a padlón, a 4 kerék a nyugati falnál (az autó bakokon)
		if car.szereles != null and car.szereles.felf != null:
			car.szereles.felf.szetszed()
		# az ajtók, a motorháztető, a csomagtérajtó és a beltér is leszerelve: a nyugati falnál
		if car.szereles != null and car.szereles.karo != null:
			car.szereles.karo.szetszed()

# =====================================================================
#  Segédek
# =====================================================================

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
	return m

# tömör doboz ütközéssel
func _box(pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	if color.a < 0.99:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)
	return b

# csak látvány, ütközés nélkül
func _deco(pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	return mi

func _sphere(pos: Vector3, r: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.material = _mat(color)
	mi.mesh = sm
	mi.position = pos
	add_child(mi)
	return mi

func _cyl(pos: Vector3, radius: float, height: float, color: Color, collide: bool = true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.material = _mat(color)
	mi.mesh = cm
	b.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		cs.shape = sh
		b.add_child(cs)
	add_child(b)
	return b

# láthatatlan fal (a pálya széle)
func _barrier(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)

func _light(pos: Vector3, energy: float, range_: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_energy = energy
	l.omni_range = range_
	add_child(l)

func _roof(center: Vector3, base_w: float, height: float, length: float, color: Color) -> void:
	# nyeregtető, a gerinc az X tengellyel párhuzamos
	var mi := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(base_w, height, length)
	pr.material = _mat(color)
	mi.mesh = pr
	mi.position = center
	mi.rotation_degrees.y = 90.0
	add_child(mi)

# ---------- anyagok, textúrák, általános formák (berendezéshez, kerthez) ----------

var _mat_cache := {}
var _tex_cache := {}
var _sphere_mesh: SphereMesh
var _rng := RandomNumberGenerator.new()

# anyag színnel, érdességgel, fémességgel, opcionális fénnyel (gyorsítótárazva)
func _matx(color: Color, rough: float = 0.8, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(true), rough, metal, glow]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mat_cache[key] = m
	return m

# textúrás anyag: a minta világkoordinátában fut végig (triplanar), így minden dobozon egyforma léptékű
func _texmat(kind: String, tint: Color = Color.WHITE, scale_: float = 1.0, rough: float = 0.85) -> StandardMaterial3D:
	var key := "T|%s|%s|%.3f|%.2f" % [kind, tint.to_html(true), scale_, rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(kind)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale_, scale_, scale_)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m

func _noise_img(n: int, freq: float, seed_: int) -> Image:
	var fn := FastNoiseLite.new()
	fn.seed = seed_
	fn.frequency = freq
	fn.fractal_octaves = 4
	return fn.get_seamless_image(n, n)

# procedurális képek: csempe, padlócsempe, fű, föld, kő, lomb, deszka, kockás terítő, kályhacsempe
func _tex(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var r := RandomNumberGenerator.new()
	r.seed = kind.hash()
	var img: Image
	match kind:
		"csempe", "kalyha":
			var n := 128
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			var tiles := 4 if kind == "csempe" else 2
			var ts := n / tiles
			for ty in range(tiles):
				for tx in range(tiles):
					var v := r.randf_range(-0.025, 0.025)
					for y in range(ts):
						for x in range(ts):
							var c: Color
							if x < 2 or y < 2:
								c = Color(0.72, 0.72, 0.70)
							elif kind == "kalyha":
								var d := Vector2(x - ts / 2.0, y - ts / 2.0).length() / (ts / 2.0)
								var g := 1.0 - 0.35 * d * d
								c = Color(0.9 * g + v, 0.95 * g + v, 0.88 * g + v)
							else:
								var edge := minf(minf(x - 2, ts - 1 - x), minf(y - 2, ts - 1 - y))
								var sh := 0.06 if edge < 2 else 0.0
								c = Color(0.97 + v - sh, 0.97 + v - sh, 0.95 + v - sh)
							img.set_pixel(tx * ts + x, ty * ts + y, c)
		"padlocsempe":
			var n := 128
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			var nz := _noise_img(n, 0.08, 3)
			for y in range(n):
				for x in range(n):
					var t := nz.get_pixel(x, y).r
					var c := Color(0.78, 0.74, 0.68) * (0.85 + 0.25 * t)
					if x % 64 < 2 or y % 64 < 2:
						c = Color(0.45, 0.43, 0.40)
					img.set_pixel(x, y, c)
		"fu", "fold", "lomb", "kavics", "kereg":
			var n := 256 if kind == "fu" else 128
			var nz := _noise_img(n, 0.035 if kind == "fu" else 0.09, kind.length())
			var nz2 := _noise_img(n, 0.4, 7)
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				for x in range(n):
					var a := nz.get_pixel(x, y).r
					var b := nz2.get_pixel(x, y).r
					var c: Color
					match kind:
						"fu":
							c = Color(0.62, 0.78, 0.42).lerp(Color(0.95, 1.05, 0.70), a) * (0.82 + 0.3 * b)
						"fold":
							c = Color(0.55, 0.42, 0.32).lerp(Color(0.85, 0.70, 0.55), a) * (0.75 + 0.4 * b)
						"lomb":
							c = Color(0.62, 0.70, 0.55).lerp(Color(1.05, 1.08, 0.92), b) * (0.85 + 0.25 * a)
						"kavics":
							c = Color(0.80, 0.78, 0.74) * (0.7 + 0.5 * b) * (0.9 + 0.2 * a)
						_:
							c = Color(0.75, 0.72, 0.68) * (0.55 + 0.6 * b * (0.6 + 0.4 * a))
					img.set_pixel(x, y, c)
		"ko":
			var n := 128
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			var nz := _noise_img(n, 0.2, 11)
			for row in range(4):
				var off := (row % 2) * 32
				for x in range(n):
					for y in range(row * 32, row * 32 + 32):
						var bx := int((x + off) / 64)
						var v := float((bx * 7 + row * 13) % 5) * 0.03
						var c := Color(0.72 + v, 0.70 + v, 0.66 + v) * (0.8 + 0.3 * nz.get_pixel(x, y).r)
						if (x + off) % 64 < 3 or y % 32 < 3:
							c = Color(0.48, 0.46, 0.42)
						img.set_pixel(x, y, c)
		"deszka":
			var n := 128
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			var nz := _noise_img(n, 0.05, 5)
			for y in range(n):
				for x in range(n):
					var plank := int(x / 32)
					var v := float((plank * 5) % 4) * 0.04
					var grain := 0.5 + 0.5 * sin(float(y) * 0.35 + nz.get_pixel(x, y).r * 9.0)
					var c := Color(0.95 + v, 0.92 + v, 0.88 + v) * (0.82 + 0.18 * grain)
					if x % 32 < 1:
						c = c * 0.55
					img.set_pixel(x, y, c)
		"kockas":
			var n := 64
			img = Image.create(n, n, false, Image.FORMAT_RGB8)
			for y in range(n):
				for x in range(n):
					var a := int(x / 8) % 2
					var b := int(y / 8) % 2
					var c := Color(0.97, 0.95, 0.92)
					if a + b == 2:
						c = Color(0.75, 0.10, 0.12)
					elif a + b == 1:
						c = Color(0.88, 0.55, 0.55)
					img.set_pixel(x, y, c)
		_:
			img = Image.create(4, 4, false, Image.FORMAT_RGB8)
			img.fill(Color.WHITE)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[kind] = t
	return t

# doboz: ütközéssel (StaticBody3D) vagy anélkül; forgatás fokban; szülő megadható (pl. ajtó)
func _mb(pos: Vector3, size: Vector3, mat: Material, collide: bool = false, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	var host: Node = parent if parent != null else self
	if collide:
		var b := StaticBody3D.new()
		b.position = pos
		b.rotation_degrees = rot
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		b.add_child(cs)
		host.add_child(b)
		return b
	mi.position = pos
	mi.rotation_degrees = rot
	host.add_child(mi)
	return mi

# henger / kúp (r_top=0: kúp)
func _mc(pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, collide: bool = false, rot: Vector3 = Vector3.ZERO, parent: Node = null, segs: int = 16) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	var host: Node = parent if parent != null else self
	if collide:
		var b := StaticBody3D.new()
		b.position = pos
		b.rotation_degrees = rot
		b.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r_top, r_bot)
		sh.height = h
		cs.shape = sh
		b.add_child(cs)
		host.add_child(b)
		return b
	mi.position = pos
	mi.rotation_degrees = rot
	host.add_child(mi)
	return mi

# ellipszoid (közös, alacsony poligonszámú gömb, skálázva) – lombhoz, bokrokhoz, párnákhoz
func _ms(pos: Vector3, radii: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = 1.0
		_sphere_mesh.height = 2.0
		_sphere_mesh.radial_segments = 14
		_sphere_mesh.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = radii
	(parent if parent != null else self).add_child(mi)
	return mi

# csak ütköző test (láthatatlan)
func _col_box(pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation_degrees.y = rot_y
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)

func _col_cyl(pos: Vector3, r: float, h: float) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	b.add_child(cs)
	add_child(b)

# függöny pár egy ablakhoz (axis "x": z=face síkban, "z": x=face síkban)
func _curtains(axis: String, face: float, a0: float, a1: float, y0: float, y1: float, color: Color) -> void:
	var m := _matx(color, 0.95)
	var rod := _matx(Color(0.55, 0.42, 0.2), 0.4, 0.6)
	var w := (a1 - a0) * 0.28
	var h := y1 - y0 + 0.35
	var cy := y0 - 0.15 + h / 2.0
	for side in [0, 1]:
		var c: float = (a0 + w / 2.0 - 0.1) if side == 0 else (a1 - w / 2.0 + 0.1)
		for k in range(3):   # redőzés
			var off := (float(k) - 1.0) * w / 3.0
			var dz := 0.02 if k % 2 == 0 else -0.01
			if axis == "x":
				_mb(Vector3(c + off, cy, face + dz), Vector3(w / 3.0 + 0.02, h, 0.03), m)
			else:
				_mb(Vector3(face + dz, cy, c + off), Vector3(0.03, h, w / 3.0 + 0.02), m)
	if axis == "x":
		_mc(Vector3((a0 + a1) / 2.0, y1 + 0.22, face), 0.012, 0.012, a1 - a0 + 0.5, rod, false, Vector3(0, 0, 90))
	else:
		_mc(Vector3(face, y1 + 0.22, (a0 + a1) / 2.0), 0.012, 0.012, a1 - a0 + 0.5, rod, false, Vector3(90, 0, 0))

# függő mennyezeti lámpa búrával (világító izzóval)
func _ceiling_lamp(pos: Vector3, shade: Color) -> void:
	_mc(pos + Vector3(0, -0.25, 0), 0.006, 0.006, 0.5, _matx(Color(0.1, 0.1, 0.1)))
	_mc(pos + Vector3(0, -0.58, 0), 0.06, 0.24, 0.2, _matx(shade, 0.6))
	_ms(pos + Vector3(0, -0.66, 0), Vector3(0.05, 0.05, 0.05), _matx(Color(1.0, 0.92, 0.7), 0.3, 0.0, 2.5))

# falikép (keret + egyszerű tájkép); nrm: +1/-1, a fal melyik oldalára néz
func _picture(axis: String, face: float, nrm: float, c: float, y: float, w: float, h: float, scene_: int) -> void:
	var frame := _matx(Color(0.42, 0.28, 0.12), 0.5)
	var sky: Color = [Color(0.55, 0.72, 0.9), Color(0.95, 0.75, 0.5), Color(0.7, 0.8, 0.85)][scene_ % 3]
	var land: Color = [Color(0.35, 0.55, 0.25), Color(0.25, 0.45, 0.55), Color(0.6, 0.5, 0.3)][scene_ % 3]
	var parts := [[0.0, w, h, frame, 0.015], [0.08 * h, w - 0.08, h * 0.5, _matx(sky, 0.9), 0.027],
		[-0.25 * h, w - 0.08, h * 0.34, _matx(land, 0.9), 0.027]]
	for p in parts:
		var d: float = p[4] * nrm
		if axis == "x":
			_mb(Vector3(c, y + p[0], face + d), Vector3(p[1], p[2], 0.02), p[3])
		else:
			_mb(Vector3(face + d, y + p[0], c), Vector3(0.02, p[2], p[1]), p[3])

# szék (háttámlával); facing: a támla melyik oldalon legyen (fok, y forgatás)
func _chair(pos: Vector3, rot_y: float, wood: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	add_child(root)
	var m := _matx(wood, 0.6)
	var md := _matx(wood.darkened(0.15), 0.6)
	_mb(Vector3(0, 0.45, 0), Vector3(0.42, 0.04, 0.42), m, false, Vector3.ZERO, root)
	for lx in [-0.18, 0.18]:
		for lz in [-0.18, 0.18]:
			_mb(Vector3(lx, 0.22, lz), Vector3(0.035, 0.44, 0.035), md, false, Vector3.ZERO, root)
	for lx in [-0.18, 0.18]:
		_mb(Vector3(lx, 0.72, 0.19), Vector3(0.035, 0.52, 0.035), md, false, Vector3.ZERO, root)
	_mb(Vector3(0, 0.93, 0.19), Vector3(0.42, 0.09, 0.03), m, false, Vector3.ZERO, root)
	for sx in [-0.08, 0.0, 0.08]:
		_mb(Vector3(sx, 0.68, 0.19), Vector3(0.03, 0.4, 0.02), m, false, Vector3.ZERO, root)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.42, 0.47, 0.42)
	cs.shape = bs
	cs.position = Vector3(0, 0.235, 0)
	b.add_child(cs)
	root.add_child(b)

# ---------- falak, ablakok, ajtók ----------

func _seg(axis: String, fixed: float, s0: float, s1: float, y0: float, y1: float, thick: float, color: Color) -> void:
	var length := s1 - s0
	if length <= 0.001 or (y1 - y0) <= 0.001:
		return
	var c := (s0 + s1) / 2.0
	var cy := (y0 + y1) / 2.0
	if axis == "x":
		_box(Vector3(c, cy, fixed), Vector3(length, y1 - y0, thick), color)
	else:
		_box(Vector3(fixed, cy, c), Vector3(thick, y1 - y0, length), color)

# fal nyílásokkal. axis "x": a fal az X mentén fut z=fixed-nél; "z": a Z mentén fut x=fixed-nél
func _wall(axis: String, fixed: float, a0: float, a1: float, openings: Array, color: Color, thick: float = 0.3, height: float = 3.0) -> void:
	var ops: Array = openings.duplicate()
	ops.sort_custom(func(p, q): return p["a0"] < q["a0"])
	var cur := a0
	for o in ops:
		_seg(axis, fixed, cur, o["a0"], 0.0, height, thick, color)
		_seg(axis, fixed, o["a0"], o["a1"], 0.0, o["y0"], thick, color)
		_seg(axis, fixed, o["a0"], o["a1"], o["y1"], height, thick, color)
		cur = o["a1"]
	_seg(axis, fixed, cur, a1, 0.0, height, thick, color)

func _window(axis: String, fixed: float, a0: float, a1: float, y0: float, y1: float, flowers: bool) -> void:
	var w := a1 - a0
	var h := y1 - y0
	var c := (a0 + a1) / 2.0
	var cy := (y0 + y1) / 2.0
	var t := 0.34
	var frames: Array = [
		[Vector3(0, h / 2.0 - 0.04, 0), Vector3(w, 0.08, t)],
		[Vector3(0, -h / 2.0 + 0.04, 0), Vector3(w, 0.08, t)],
		[Vector3(-w / 2.0 + 0.04, 0, 0), Vector3(0.08, h, t)],
		[Vector3(w / 2.0 - 0.04, 0, 0), Vector3(0.08, h, t)],
		[Vector3(0, 0, 0), Vector3(0.04, h, 0.1)],
		[Vector3(0, 0, 0), Vector3(w, 0.04, 0.1)],
	]
	for f in frames:
		var off: Vector3 = f[0]
		var sz: Vector3 = f[1]
		if axis == "x":
			_deco(Vector3(c + off.x, cy + off.y, fixed + off.z), sz, BROWN)
		else:
			_deco(Vector3(fixed + off.z, cy + off.y, c + off.x), Vector3(sz.z, sz.y, sz.x), BROWN)
	# üveg (ütközéssel, hogy ne lehessen átmenni)
	var glass := Color(0.6, 0.8, 0.95, 0.35)
	if axis == "x":
		_box(Vector3(c, cy, fixed), Vector3(w, h, 0.04), glass)
	else:
		_box(Vector3(fixed, cy, c), Vector3(0.04, h, w), glass)
	# virágláda az ablak alatt (csak a homlokzaton)
	if flowers and axis == "x":
		_deco(Vector3(c, y0 - 0.12, fixed + 0.3), Vector3(w + 0.1, 0.25, 0.3), BROWN)
		_deco(Vector3(c, y0 + 0.04, fixed + 0.3), Vector3(w, 0.14, 0.24), Color(0.85, 0.15, 0.25))

func _door(hinge: Vector3, base_y: float, w: float, h: float, color: Color, label: String, open_angle: float) -> void:
	var d := Door.new()
	d.position = hinge
	d.rotation_degrees.y = base_y
	d.base_y = base_y
	d.open_angle = open_angle
	d.label = label
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.06)
	bm.material = _mat(color)
	mi.mesh = bm
	mi.position = Vector3(w / 2.0, h / 2.0, 0)
	d.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.06)
	cs.shape = bs
	cs.position = Vector3(w / 2.0, h / 2.0, 0)
	d.add_child(cs)
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.05, 0.05, 0.14)
	hm.material = _mat(Color(0.8, 0.65, 0.2))
	handle.mesh = hm
	handle.position = Vector3(w - 0.12, h * 0.48, 0)
	d.add_child(handle)
	add_child(d)

# windows: [[a0, a1, y0, y1], ...]   doors: [[a0, a1, magasság, felirat, nyitási_szög], ...]
func _wall_full(axis: String, fixed: float, a0: float, a1: float, windows: Array, doors: Array, color: Color, thick: float = 0.3, flowers: bool = false) -> void:
	var ops: Array = []
	for w in windows:
		ops.append({"a0": w[0], "a1": w[1], "y0": w[2], "y1": w[3]})
	for d in doors:
		ops.append({"a0": d[0], "a1": d[1], "y0": 0.0, "y1": d[2]})
	_wall(axis, fixed, a0, a1, ops, color, thick)
	for w in windows:
		_window(axis, fixed, w[0], w[1], w[2], w[3], flowers)
	for d in doors:
		var width: float = d[1] - d[0]
		if axis == "x":
			_door(Vector3(d[0], 0.03, fixed), 0.0, width, d[2], BROWN, d[3], d[4])
		else:
			_door(Vector3(fixed, 0.03, d[0]), -90.0, width, d[2], BROWN, d[3], d[4])

# =====================================================================
#  Környezet, talaj
# =====================================================================

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

func _build_ground() -> void:
	# fű: z -150..52, homok: z 52..57.5 (a teteje y=0)
	# (a garázs szerelőaknájánál lyukas: négy darabból áll)
	for r in _lyukas_teglalap(-150.0, 150.0, -150.0, 52.0):
		var g := _box(Vector3((r[0] + r[1]) / 2.0, -0.5, (r[2] + r[3]) / 2.0), Vector3(r[1] - r[0], 1, r[3] - r[2]), GRASS)
		(g.get_child(0) as MeshInstance3D).material_override = _texmat("fu", Color(0.29, 0.43, 0.18), 0.22, 0.95)
	var sand := _box(Vector3(0, -0.5, 54.75), Vector3(300, 1, 5.5), SAND)
	(sand.get_child(0) as MeshInstance3D).material_override = _texmat("kavics", SAND, 0.6, 0.95)
	# lejtős homokos meder a vízbe
	var ramp := _box(Vector3(0, -0.5, 61), Vector3(300, 0.4, 7), SAND)
	ramp.rotation.x = 0.09
	# mederfenék
	_box(Vector3(0, -1.12, 77.25), Vector3(300, 1, 25.5), SAND)

	# a pálya szélei (láthatatlan falak)
	_barrier(Vector3(0, 2, -40.5), Vector3(120, 6, 1))
	_barrier(Vector3(58.5, 2, 20), Vector3(1, 6, 120))
	_barrier(Vector3(-58.5, 2, 20), Vector3(1, 6, 120))
	_barrier(Vector3(0, 2, 78.5), Vector3(120, 6, 1))

# =====================================================================
#  Garázs (külön épület az udvaron) – fém munkapad, polcok az alkatrészeknek
# =====================================================================

func _build_garage() -> void:
	var g := Color(0.93, 0.90, 0.78)
	for r in _lyukas_teglalap(9.85, 18.15, -0.15, 8.15):
		var fl := _box(Vector3((r[0] + r[1]) / 2.0, -0.02, (r[2] + r[3]) / 2.0), Vector3(r[1] - r[0], 0.1, r[3] - r[2]), Color(0.5, 0.5, 0.5))
		(fl.get_child(0) as MeshInstance3D).material_override = _texmat("kavics", Color(0.72, 0.72, 0.72), 0.5, 0.9)
	_build_akna()
	_wall_full("x", 0.0, 9.85, 18.15, [[13.0, 15.0, 1.2, 2.2]], [], g)
	_wall("x", 8.0, 9.85, 18.15, [{"a0": 12.0, "a1": 16.0, "y0": 0.0, "y1": 2.6}], g)
	_wall("z", 10.0, 0.15, 7.85, [], g)
	_wall("z", 18.0, 0.15, 7.85, [], g)
	# kétszárnyú garázskapu
	_door(Vector3(12.0, 0.03, 8.0), 0.0, 2.0, 2.6, Color(0.35, 0.25, 0.15), "Garázskapu", -100.0)
	_door(Vector3(16.0, 0.03, 8.0), 180.0, 2.0, 2.6, Color(0.35, 0.25, 0.15), "Garázskapu", 100.0)
	_roof(Vector3(14, 4.0, 4.0), 8.8, 2.0, 9.0, Color(0.5, 0.3, 0.2))
	_light(Vector3(14, 2.7, 4), 2.0, 10.0)
	_light(Vector3(17.2, 2.3, 2.7), 0.7, 4.5)
	# fénycsövek
	for fz in [2.5, 5.5]:
		_mb(Vector3(14, 2.94, fz), Vector3(1.3, 0.06, 0.12), _matx(Color(0.85, 0.85, 0.87), 0.5))
		_mb(Vector3(14, 2.90, fz), Vector3(1.2, 0.03, 0.05), _matx(Color(0.95, 0.98, 1.0), 0.3, 0.0, 3.0))
	# olajfolt a padlón (az akna mellett)
	_mc(Vector3(14.95, 0.036, 2.9), 0.4, 0.4, 0.003, _matx(Color(0.12, 0.12, 0.12, 0.6), 0.2), false, Vector3.ZERO, null, 20)

	var steel := _matx(Color(0.30, 0.36, 0.44), 0.45, 0.6)
	var plate := _matx(Color(0.55, 0.57, 0.6), 0.35, 0.8)
	var markers := Node3D.new()
	markers.name = "AlkatreszHelyek"
	add_child(markers)

	# --- fém munkapad a keleti falnál: x 17.15..17.85, z 1.2..4.4 ---
	var bx := 17.5
	_mb(Vector3(bx, 0.88, 2.8), Vector3(0.72, 0.05, 3.2), plate, true)
	_mb(Vector3(bx, 0.85, 2.8), Vector3(0.7, 0.04, 3.18), steel)
	_mb(Vector3(bx, 0.15, 2.8), Vector3(0.66, 0.03, 3.1), steel)
	for lz in [1.24, 2.8, 4.36]:
		for lx in [17.17, 17.83]:
			_mb(Vector3(lx, 0.44, lz), Vector3(0.05, 0.86, 0.05), steel)
	# fiókos szerszámszekrény a pad alatt
	_mb(Vector3(bx, 0.45, 1.7), Vector3(0.6, 0.58, 0.8), _matx(Color(0.75, 0.12, 0.1), 0.45, 0.4), true)
	for k in range(4):
		_mb(Vector3(17.195, 0.27 + k * 0.13, 1.7), Vector3(0.01, 0.1, 0.74), _matx(Color(0.68, 0.1, 0.08), 0.45, 0.4))
		_mb(Vector3(17.185, 0.27 + k * 0.13, 1.7), Vector3(0.012, 0.015, 0.3), _matx(Color(0.8, 0.8, 0.82), 0.3, 0.9))
	# szerszámfal (lyuggatott tábla) szerszámokkal
	_mb(Vector3(17.835, 1.5, 2.8), Vector3(0.02, 0.9, 3.0), _matx(Color(0.62, 0.48, 0.3), 0.8))
	_rng.seed = 7
	var tools_m := _matx(Color(0.7, 0.72, 0.75), 0.3, 0.9)
	for k in range(9):
		var tz := 1.5 + k * 0.28
		_mb(Vector3(17.81, 1.55, tz), Vector3(0.012, 0.18 + 0.03 * (k % 4), 0.035), tools_m)
	for k in range(5):
		var tz := 1.6 + k * 0.22
		_mb(Vector3(17.81, 1.2, tz), Vector3(0.025, 0.1, 0.025), _matx(Color.from_hsv(float(k) / 5.0, 0.7, 0.8), 0.5))
		_mb(Vector3(17.81, 1.08, tz), Vector3(0.008, 0.14, 0.008), tools_m)
	_mb(Vector3(17.81, 1.25, 3.6), Vector3(0.03, 0.3, 0.03), _matx(Color(0.5, 0.35, 0.2), 0.7))     # kalapács
	_mb(Vector3(17.81, 1.4, 3.6), Vector3(0.05, 0.05, 0.12), steel)
	# a pad bal oldalán és közepén a műszerfal és a kormány (karosszeria.gd: szetszed),
	# a jobb végén a szerszámkoffer a racsnis kulcsokkal és a gyertyakulccsal (toolbox.gd, felvehető)
	var koffer := Szerszamkoffer.new()
	koffer.name = "Szerszamkoffer"
	koffer.position = Vector3(17.45, 0.91, 3.95)
	add_child(koffer)

	# --- alkatrészpolc a keleti falnál, a munkapad mellett: a motor részei (parts_shelf.gd) ---
	var mpolc := Alkatreszpolc.new()
	mpolc.name = "MotorPolc"
	add_child(mpolc)
	# --- piros motoremelő (engine_hoist.gd) a délnyugati sarokban, a gém az autó felé ---
	var emelo := Motoremelo.new()
	emelo.name = "Motoremelo"
	emelo.position = Vector3(10.75, 0.0, 7.25)
	emelo.rotation_degrees.y = -90.0
	add_child(emelo)
	# --- krokodilemelő (floor_jack.gd) a keleti oldalon, a nyereg az autó felé ---
	var jack := Krokodilemelo.new()
	jack.name = "Krokodilemelo"
	jack.position = Vector3(15.7, 0.03, 6.7)
	jack.rotation_degrees.y = 90.0
	add_child(jack)

	# --- fém polcrendszerek a hátsó falnál (ide kerülnek majd az alkatrészek) ---
	for ux in [15.95, 17.2]:
		for px in [ux - 0.58, ux + 0.58]:
			for pz in [0.2, 0.62]:
				_mb(Vector3(px, 0.98, pz), Vector3(0.035, 1.95, 0.035), steel)
		for sy in [0.12, 0.55, 0.98, 1.41, 1.84]:
			_mb(Vector3(ux, sy, 0.41), Vector3(1.2, 0.025, 0.46), plate, true)
			_mb(Vector3(ux, sy - 0.03, 0.64), Vector3(1.2, 0.04, 0.01), steel)
		for sy in [0.55, 0.98, 1.41]:
			for mx in [ux - 0.3, ux + 0.3]:
				_marker(markers, Vector3(mx, sy + 0.02, 0.41))
	# néhány doboz, olaj, pótkerék a polcokon
	_mb(Vector3(15.6, 1.56, 0.4), Vector3(0.4, 0.26, 0.35), _matx(Color(0.65, 0.5, 0.3), 0.9))
	_mb(Vector3(16.25, 1.53, 0.4), Vector3(0.3, 0.2, 0.3), _matx(Color(0.6, 0.45, 0.28), 0.9))
	for k in range(4):
		_mc(Vector3(16.8 + k * 0.13, 1.98, 0.4), 0.05, 0.05, 0.25, _matx([Color(0.1, 0.3, 0.7), Color(0.85, 0.6, 0.1)][k % 2], 0.4))
	_mc(Vector3(15.95, 0.26, 0.4), 0.28, 0.28, 0.18, _matx(Color(0.08, 0.08, 0.08), 0.85))
	_mc(Vector3(15.95, 0.26, 0.4), 0.16, 0.16, 0.19, _matx(Color(0.55, 0.56, 0.58), 0.4, 0.7))

	# --- a déli fal keleti végén, a kapu mellett: kannák, seprű (a nyugati falnál a leszerelt lemezek
	#     állnak, karosszeria.gd; a gumik helyén az autó 4 igazi kereke, felfuggesztes.gd) ---
	# az egyik kanna felvehető, benzinnel teli (fuel_can.gd), a másik dísz
	var kanna := Benzinkanna.new()
	kanna.name = "Benzinkanna"
	kanna.position = Vector3(16.35, 0.235, 7.6)
	add_child(kanna)
	_mb(Vector3(16.75, 0.24, 7.6), Vector3(0.18, 0.45, 0.32), _matx(Color(0.75, 0.1, 0.08), 0.4), true)
	_mc(Vector3(16.75, 0.5, 7.68), 0.025, 0.025, 0.06, _matx(Color(0.1, 0.1, 0.1), 0.5))
	_mc(Vector3(17.15, 0.75, 7.68), 0.012, 0.012, 1.4, _matx(Color(0.55, 0.4, 0.2), 0.7), false, Vector3(12, 0, 0))
	_mb(Vector3(17.15, 0.08, 7.51), Vector3(0.3, 0.12, 0.08), _matx(Color(0.3, 0.25, 0.15), 0.9), false, Vector3(12, 0, 0))
	# poszter, naptár
	_mb(Vector3(10.16, 1.7, 3.0), Vector3(0.01, 0.6, 0.45), _matx(Color(0.85, 0.82, 0.75), 0.8))
	_mb(Vector3(10.17, 1.82, 3.0), Vector3(0.01, 0.28, 0.38), _matx(Color(0.2, 0.45, 0.7), 0.6))

# egy téglalap négy darabban, a szerelőakna helyén lyukkal: [[x0, x1, z0, z1], ...]
func _lyukas_teglalap(x0: float, x1: float, z0: float, z1: float) -> Array:
	return [[x0, x1, z0, AKNA_Z0], [x0, x1, AKNA_Z1, z1], [x0, AKNA_X0, AKNA_Z0, AKNA_Z1], [AKNA_X1, x1, AKNA_Z0, AKNA_Z1]]

# szerelőakna az autó alatt: betonfal, lépcső az északi végén, acél peremszegély, lámpa
func _build_akna() -> void:
	var beton := _texmat("kavics", Color(0.6, 0.6, 0.58), 0.7, 0.95)
	var sarga := _matx(Color(0.85, 0.65, 0.1), 0.5, 0.3)
	var acel := _matx(Color(0.32, 0.33, 0.35), 0.45, 0.7)
	var cx := (AKNA_X0 + AKNA_X1) / 2.0
	var cz := (AKNA_Z0 + AKNA_Z1) / 2.0
	var w := AKNA_X1 - AKNA_X0
	var l := AKNA_Z1 - AKNA_Z0
	var h := AKNA_MELY + 0.03
	var fal := 0.08
	# alj és falak (a falak az akna szélén belül)
	_mb(Vector3(cx, -AKNA_MELY - 0.05, cz), Vector3(w, 0.1, l), beton, true)
	_mb(Vector3(AKNA_X0 + fal / 2.0, 0.03 - h / 2.0, cz), Vector3(fal, h, l), beton, true)
	_mb(Vector3(AKNA_X1 - fal / 2.0, 0.03 - h / 2.0, cz), Vector3(fal, h, l), beton, true)
	_mb(Vector3(cx, 0.03 - h / 2.0, AKNA_Z0 + fal / 2.0), Vector3(w, h, fal), beton, true)
	_mb(Vector3(cx, 0.03 - h / 2.0, AKNA_Z1 - fal / 2.0), Vector3(w, h, fal), beton, true)
	# lépcső az északi végén, az autó hátulja előtt (7 fok, hogy lent legyél, mire az autó alá érsz).
	# A járható felülete egy rejtett rámpa, mert a játékos (CharacterBody3D) magától nem lép fel a fokokra.
	var fokok := 7
	var emel := AKNA_MELY / fokok
	var mely := 0.21
	var zl := AKNA_Z0 + fal
	for i in range(fokok):
		var teto := -emel * (i + 1)
		var z0 := zl + i * mely
		var hh := teto + AKNA_MELY
		if hh > 0.001:
			_mb(Vector3(cx, -AKNA_MELY + hh / 2.0, z0 + mely / 2.0), Vector3(w - 2 * fal, hh, mely), beton)
		_mb(Vector3(cx, teto + 0.004, z0 + 0.03), Vector3(w - 2 * fal, 0.008, 0.05), sarga)    # sárga élcsík
	var ramp := StaticBody3D.new()
	var rcs := CollisionShape3D.new()
	var rsh := ConvexPolygonShape3D.new()
	var zv := zl + fokok * mely
	var xa := AKNA_X0 + fal
	var xb := AKNA_X1 - fal
	rsh.points = PackedVector3Array([Vector3(xa, 0.03, zl), Vector3(xb, 0.03, zl), Vector3(xa, -AKNA_MELY, zv),
		Vector3(xb, -AKNA_MELY, zv), Vector3(xa, -AKNA_MELY, zl), Vector3(xb, -AKNA_MELY, zl)])
	rcs.shape = rsh
	ramp.add_child(rcs)
	add_child(ramp)
	# acél peremszegély (L-profil) a két hosszanti szélen, sárga-fekete figyelmeztető csíkkal
	for x in [AKNA_X0, AKNA_X1]:
		var kifele := -1.0 if x == AKNA_X0 else 1.0
		_mb(Vector3(x - kifele * 0.01, 0.0, cz), Vector3(0.02, 0.07, l), acel)
		_mb(Vector3(x + kifele * 0.04, 0.034, cz), Vector3(0.1, 0.006, l), acel)
		for k in range(int(l / 0.3)):
			_mb(Vector3(x + kifele * 0.04, 0.038, AKNA_Z0 + 0.15 + k * 0.3), Vector3(0.09, 0.003, 0.13), sarga)
	# lámpa a déli falon, az autó alatt
	_mb(Vector3(cx, -0.45, AKNA_Z1 - fal - 0.03), Vector3(0.22, 0.08, 0.05), _matx(Color(0.95, 0.95, 0.9), 0.3, 0.0, 2.5))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(cx, -0.55, AKNA_Z1 - 0.4)
	lamp.light_energy = 1.2
	lamp.omni_range = 5.5
	lamp.light_color = Color(1.0, 0.95, 0.85)
	add_child(lamp)
	# olajfolt és egy olajos tálca az akna alján
	_mc(Vector3(cx, -AKNA_MELY + 0.003, 3.6), 0.3, 0.3, 0.003, _matx(Color(0.08, 0.08, 0.08, 0.7), 0.15), false, Vector3.ZERO, null, 20)
	_mb(Vector3(cx - 0.12, -AKNA_MELY + 0.04, 4.8), Vector3(0.4, 0.07, 0.3), _matx(Color(0.15, 0.15, 0.16), 0.5, 0.5))

func _marker(parent: Node3D, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.position = pos
	m.add_to_group("alkatresz_helyek")
	parent.add_child(m)

# =====================================================================
#  Udvar: fák, bokrok, sövény, veteményes, kút, kerti asztal, bogrács, farakás, ruhaszárító, fű
# =====================================================================

func _fence(axis: String, fixed: float, a0: float, a1: float) -> void:
	var length := a1 - a0
	var c := (a0 + a1) / 2.0
	var n := int(ceil(length / 2.0))
	var wood := _texmat("deszka", FENCE, 1.5, 0.9)
	for i in range(n + 1):
		var t := a0 + length * float(i) / float(n)
		var p := Vector3(t, 0.6, fixed) if axis == "x" else Vector3(fixed, 0.6, t)
		_mb(p, Vector3(0.12, 1.2, 0.12), wood, true)
		_mc(p + Vector3(0, 0.62, 0), 0.0, 0.09, 0.08, wood, false, Vector3.ZERO, null, 4)
	# lécek (függőleges deszkák) + két vízszintes gerenda
	for y in [0.35, 0.9]:
		if axis == "x":
			_mb(Vector3(c, y, fixed), Vector3(length, 0.08, 0.05), wood, true)
		else:
			_mb(Vector3(fixed, y, c), Vector3(0.05, 0.08, length), wood, true)
	var k := 0.0
	while k < length:
		var h := 1.05 + 0.04 * sin(k * 3.0)
		if axis == "x":
			_mb(Vector3(a0 + k, h / 2.0, fixed + 0.04), Vector3(0.09, h, 0.02), wood)
		else:
			_mb(Vector3(fixed + 0.04, h / 2.0, a0 + k), Vector3(0.02, h, 0.09), wood)
		k += 0.16

# fa: alma, szilva, dio, nyir, feny, fuz
func _tree2(pos: Vector3, kind: String, s: float, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var bark := _texmat("kereg", Color(0.55, 0.42, 0.3), 2.5, 0.95)
	match kind:
		"feny":
			_mc(pos + Vector3(0, 0.6 * s, 0), 0.12 * s, 0.2 * s, 1.2 * s, bark, true)
			var needle := _texmat("lomb", Color(0.14, 0.32, 0.17), 1.5, 0.95)
			for i in range(5):
				var y := (1.0 + i * 0.85) * s
				var rad := (1.7 - i * 0.3) * s
				_mc(pos + Vector3(0, y + 0.6 * s, 0), 0.0, rad, 1.5 * s, needle, false, Vector3(0, r.randf() * 90.0, 0), null, 10)
			return
		"nyir":
			var white := _texmat("kereg", Color(1.25, 1.25, 1.22), 3.0, 0.9)
			_mc(pos + Vector3(0, 2.6 * s, 0), 0.09 * s, 0.15 * s, 5.2 * s, white, true, Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)))
			for i in range(7):
				var a := r.randf() * TAU
				var rr := r.randf_range(0.3, 1.0) * s
				var leaf := _texmat("lomb", [Color(0.45, 0.66, 0.3), Color(0.52, 0.72, 0.34), Color(0.4, 0.6, 0.27)][i % 3], 1.5, 0.95)
				_ms(pos + Vector3(cos(a) * rr, (4.0 + r.randf_range(0.0, 2.2)) * s, sin(a) * rr), Vector3(0.9, 1.3, 0.9) * s * r.randf_range(0.7, 1.0), leaf)
			return
		"fuz":
			_mc(pos + Vector3(0, 1.4 * s, 0), 0.28 * s, 0.42 * s, 2.8 * s, bark, true)
			var wl := [_texmat("lomb", Color(0.55, 0.68, 0.3), 1.2, 0.95), _texmat("lomb", Color(0.48, 0.62, 0.26), 1.2, 0.95)]
			_ms(pos + Vector3(0, 3.8 * s, 0), Vector3(2.4, 1.3, 2.4) * s, wl[0])
			for i in range(14):
				var a := float(i) / 14.0 * TAU + r.randf_range(-0.2, 0.2)
				var rr := r.randf_range(1.6, 2.4) * s
				_ms(pos + Vector3(cos(a) * rr, r.randf_range(2.3, 3.0) * s, sin(a) * rr), Vector3(0.55, 1.5, 0.55) * s, wl[i % 2])
			return
	# lombhullató gyümölcsfa / diófa
	var big := 1.35 if kind == "dio" else 1.0
	var th := 1.9 * s * big
	_mc(pos + Vector3(0, th / 2.0, 0), 0.13 * s * big, 0.22 * s * big, th, bark, true)
	for i in range(3):
		var a := float(i) / 3.0 * TAU + r.randf() * 0.8
		var br := _mc(pos + Vector3(cos(a) * 0.35 * s, th + 0.35 * s, sin(a) * 0.35 * s), 0.05 * s, 0.1 * s, 1.0 * s * big, bark)
		br.rotation = Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)
	var shades := [Color(0.25, 0.48, 0.18), Color(0.3, 0.55, 0.22), Color(0.21, 0.42, 0.16)]
	if kind == "dio":
		shades = [Color(0.28, 0.5, 0.2), Color(0.33, 0.57, 0.24), Color(0.24, 0.45, 0.18)]
	var cy := th + 1.25 * s * big
	var blobs := []
	for i in range(15):
		var a := r.randf() * TAU
		var rr := r.randf_range(0.2, 1.45) * s * big
		var p := pos + Vector3(cos(a) * rr, cy + r.randf_range(-0.6, 0.8) * s * big, sin(a) * rr)
		var rad := r.randf_range(0.6, 1.0) * s * big
		_ms(p, Vector3(rad, rad * 0.85, rad), _texmat("lomb", shades[i % 3], 1.2, 0.95))
		blobs.append([p, rad])
	var fruit := Color(0, 0, 0, 0)
	if kind == "alma":
		fruit = Color(0.8, 0.12, 0.1)
	elif kind == "szilva":
		fruit = Color(0.32, 0.12, 0.38)
	elif kind == "korte":
		fruit = Color(0.8, 0.75, 0.25)
	if fruit.a > 0.0:
		var fm := _matx(fruit, 0.4)
		for i in range(26):
			var b: Array = blobs[r.randi() % blobs.size()]
			var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.8, 0.6), r.randf_range(-1, 1)).normalized()
			var bp: Vector3 = b[0]
			var brad: float = b[1]
			_ms(bp + Vector3(dir.x * brad, dir.y * brad * 0.85, dir.z * brad) * 0.97, Vector3(0.06, 0.06, 0.06), fm)

# bokor (több lombgömb), virággal vagy anélkül
func _bush2(pos: Vector3, r: float, flower: Color, seed_: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_
	var shades := [Color(0.22, 0.45, 0.17), Color(0.28, 0.52, 0.2), Color(0.2, 0.4, 0.15)]
	var blobs := []
	for i in range(6):
		var a := rr.randf() * TAU
		var d := rr.randf_range(0.0, 0.55) * r
		var rad := rr.randf_range(0.5, 0.8) * r
		var p := pos + Vector3(cos(a) * d, rad * 0.8 + rr.randf_range(0.0, 0.3) * r, sin(a) * d)
		_ms(p, Vector3(rad, rad * 0.9, rad), _texmat("lomb", shades[i % 3], 2.0, 0.95))
		blobs.append([p, rad])
	if flower.a > 0.0:
		var fm := _matx(flower, 0.7)
		var fm2 := _matx(flower.lightened(0.25), 0.7)
		for i in range(18):
			var b: Array = blobs[rr.randi() % blobs.size()]
			var dir := Vector3(rr.randf_range(-1, 1), rr.randf_range(0.0, 1.0), rr.randf_range(-1, 1)).normalized()
			var bp: Vector3 = b[0]
			var brad: float = b[1]
			_ms(bp + dir * brad * 0.92, Vector3(0.07, 0.06, 0.07) * (1.0 + r * 0.3), fm if i % 2 == 0 else fm2)
	_col_cyl(pos + Vector3(0, 0.5 * r, 0), r * 0.8, r)

# nyírt sövény egy szakaszon
func _hedge(p0: Vector3, p1: Vector3, h: float) -> void:
	var d := p1 - p0
	var length := d.length()
	var mid := (p0 + p1) / 2.0
	var ang := rad_to_deg(atan2(d.x, d.z))
	var hm := _texmat("lomb", Color(0.2, 0.42, 0.16), 2.5, 0.95)
	var b := _mb(mid + Vector3(0, h / 2.0, 0), Vector3(0.7, h, length), hm, true, Vector3(0, ang, 0))
	var k := 0.4
	while k < length:
		var q := p0 + d.normalized() * k
		_ms(q + Vector3(0, h - 0.05, 0), Vector3(0.38, 0.18, 0.45), hm)
		k += 0.7

func _veg_garden(x0: float, x1: float, z0: float, z1: float) -> void:
	var picket := _matx(Color(0.92, 0.9, 0.85), 0.8)
	var soil := _texmat("fold", Color(0.42, 0.3, 0.2), 1.5, 0.98)
	var board := _texmat("deszka", Color(0.55, 0.4, 0.25), 2.0)
	var straw := _texmat("kavics", Color(0.78, 0.68, 0.45), 1.0, 0.95)
	# szalmás alap
	_mb(Vector3((x0 + x1) / 2.0, 0.012, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.02, z1 - z0), straw)
	# alacsony léckerítés, kapunyílással a keleti oldalon
	var gate0 := (z0 + z1) / 2.0 - 0.6
	var gate1 := (z0 + z1) / 2.0 + 0.6
	var sides := [["x", z0, x0, x1], ["x", z1, x0, x1], ["z", x0, z0, z1], ["z", x1, z0, gate0], ["z", x1, gate1, z1]]
	for sd in sides:
		var axis: String = sd[0]
		var fixed: float = sd[1]
		var a0: float = sd[2]
		var a1: float = sd[3]
		var t := a0
		while t <= a1 + 0.001:
			var p := Vector3(t, 0.36, fixed) if axis == "x" else Vector3(fixed, 0.36, t)
			_mb(p, Vector3(0.06, 0.72, 0.02) if axis == "x" else Vector3(0.02, 0.72, 0.06), picket)
			t += 0.15
		var c := (a0 + a1) / 2.0
		for y in [0.2, 0.55]:
			if axis == "x":
				_mb(Vector3(c, y, fixed - 0.02), Vector3(a1 - a0, 0.05, 0.02), picket)
			else:
				_mb(Vector3(fixed - 0.02, y, c), Vector3(0.02, 0.05, a1 - a0), picket)
		if axis == "x":
			_col_box(Vector3(c, 0.4, fixed), Vector3(a1 - a0, 0.8, 0.1))
		else:
			_col_box(Vector3(fixed, 0.4, c), Vector3(0.1, 0.8, a1 - a0))
	# ágyások
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var bx0 := x0 + 0.5
	var bx1 := x1 - 0.9
	var blen := bx1 - bx0
	var bcx := (bx0 + bx1) / 2.0
	var leaf := _texmat("lomb", Color(0.25, 0.5, 0.18), 3.0, 0.95)
	var leaf_l := _texmat("lomb", Color(0.45, 0.68, 0.3), 3.0, 0.95)
	var z := z0 + 0.75
	var idx := 0
	while z < z1 - 0.5:
		_mb(Vector3(bcx, 0.08, z), Vector3(blen, 0.14, 0.9), soil)
		_mb(Vector3(bcx, 0.08, z - 0.46), Vector3(blen + 0.04, 0.16, 0.03), board)
		_mb(Vector3(bcx, 0.08, z + 0.46), Vector3(blen + 0.04, 0.16, 0.03), board)
		var kind := idx % 7
		var step: float = [0.6, 0.45, 0.45, 0.35, 0.3, 0.12, 0.5][kind]
		var x := bx0 + 0.25
		while x < bx1 - 0.2:
			for row in ([-0.2, 0.2] if kind != 0 else [0.0]):
				var p := Vector3(x + r.randf_range(-0.04, 0.04), 0.15, z + row)
				match kind:
					0:   # paradicsom karóval
						_mb(p + Vector3(0, 0.55, 0), Vector3(0.025, 1.1, 0.025), board)
						_ms(p + Vector3(0, 0.35, 0), Vector3(0.22, 0.25, 0.22), leaf)
						_ms(p + Vector3(0.02, 0.72, 0), Vector3(0.18, 0.2, 0.18), leaf)
						for k in range(4):
							_ms(p + Vector3(r.randf_range(-0.16, 0.16), r.randf_range(0.3, 0.8), r.randf_range(-0.16, 0.16)), Vector3(0.045, 0.045, 0.045), _matx(Color(0.85, 0.1, 0.08), 0.4))
					1:   # paprika
						_ms(p + Vector3(0, 0.2, 0), Vector3(0.16, 0.18, 0.16), leaf)
						for k in range(2):
							_ms(p + Vector3(r.randf_range(-0.1, 0.1), 0.18, r.randf_range(-0.1, 0.1)), Vector3(0.03, 0.06, 0.03), _matx([Color(0.85, 0.1, 0.08), Color(0.95, 0.8, 0.15), Color(0.3, 0.6, 0.15)][r.randi() % 3], 0.4))
					2:   # káposzta
						_ms(p + Vector3(0, 0.14, 0), Vector3(0.2, 0.15, 0.2), _texmat("lomb", Color(0.58, 0.76, 0.5), 3.0, 0.9))
						_ms(p + Vector3(0, 0.18, 0), Vector3(0.13, 0.12, 0.13), _texmat("lomb", Color(0.72, 0.85, 0.62), 3.0, 0.9))
					3:   # kukorica
						_mb(p + Vector3(0, 0.85, 0), Vector3(0.03, 1.7, 0.03), _matx(Color(0.45, 0.6, 0.25), 0.8))
						for k in range(3):
							_mb(p + Vector3(0, 0.5 + k * 0.38, 0), Vector3(0.55, 0.02, 0.06), _matx(Color(0.4, 0.62, 0.22), 0.8), false, Vector3(0, r.randf() * 180.0, -25.0 if k % 2 == 0 else 25.0))
						_mc(p + Vector3(0.05, 1.0, 0), 0.03, 0.035, 0.18, _matx(Color(0.9, 0.78, 0.3), 0.6), false, Vector3(0, 0, -20))
						_ms(p + Vector3(0, 1.75, 0), Vector3(0.05, 0.1, 0.05), _matx(Color(0.8, 0.7, 0.4), 0.8))
					4:   # saláta
						_ms(p + Vector3(0, 0.1, 0), Vector3(0.12, 0.08, 0.12), leaf_l)
					5:   # hagyma, répa: szálas levelek
						_mb(p + Vector3(0, 0.15, 0), Vector3(0.012, 0.3, 0.012), _matx(Color(0.35, 0.6, 0.25), 0.8), false, Vector3(r.randf_range(-12, 12), 0, r.randf_range(-12, 12)))
					6:   # krumpli virággal
						_ms(p + Vector3(0, 0.18, 0), Vector3(0.22, 0.17, 0.22), leaf)
						_ms(p + Vector3(0, 0.34, 0), Vector3(0.03, 0.03, 0.03), _matx(Color(0.95, 0.95, 0.95), 0.7))
			x += step
		z += 1.4
		idx += 1
	# komposztáló, locsolókanna, talicska a kertkapu mellett
	for k in range(5):
		_mb(Vector3(x1 + 0.9, 0.08 + k * 0.15, z1 - 0.3), Vector3(1.0, 0.1, 0.03), board)
		_mb(Vector3(x1 + 0.9, 0.08 + k * 0.15, z1 - 1.3), Vector3(1.0, 0.1, 0.03), board)
		_mb(Vector3(x1 + 1.4, 0.08 + k * 0.15, z1 - 0.8), Vector3(0.03, 0.1, 1.0), board)
	_mb(Vector3(x1 + 0.9, 0.3, z1 - 0.8), Vector3(0.9, 0.5, 0.9), _texmat("fold", Color(0.35, 0.28, 0.15), 2.0))
	_col_box(Vector3(x1 + 0.9, 0.4, z1 - 0.8), Vector3(1.05, 0.8, 1.05))
	_mc(Vector3(x1 + 0.4, 0.15, gate0 - 0.4), 0.12, 0.12, 0.26, _matx(Color(0.2, 0.5, 0.25), 0.4, 0.4))
	_mc(Vector3(x1 + 0.53, 0.22, gate0 - 0.4), 0.012, 0.02, 0.3, _matx(Color(0.2, 0.5, 0.25), 0.4, 0.4), false, Vector3(0, 0, -50))
	var wb := Node3D.new()
	wb.position = Vector3(x1 + 0.8, 0, gate1 + 0.9)
	wb.rotation_degrees.y = 30
	add_child(wb)
	_mb(Vector3(0, 0.45, 0), Vector3(0.55, 0.22, 0.8), _matx(Color(0.25, 0.45, 0.3), 0.5, 0.4), false, Vector3(8, 0, 0), wb)
	_mc(Vector3(0, 0.2, -0.5), 0.18, 0.18, 0.08, _matx(Color(0.1, 0.1, 0.1), 0.8), false, Vector3(0, 0, 90), wb)
	for hx in [-0.22, 0.22]:
		_mb(Vector3(hx, 0.38, 0.35), Vector3(0.03, 0.03, 1.2), board, false, Vector3(10, 0, 0), wb)
		_mb(Vector3(hx, 0.18, 0.25), Vector3(0.03, 0.35, 0.03), board, false, Vector3.ZERO, wb)
	_col_box(Vector3(x1 + 0.8, 0.3, gate1 + 0.9), Vector3(0.6, 0.6, 1.2), 30)

func _well(c: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var wood := _texmat("deszka", Color(0.5, 0.36, 0.22), 2.0)
	for course in range(4):
		var n := 14
		for i in range(n):
			var a := (float(i) + (0.5 if course % 2 == 1 else 0.0)) / float(n) * TAU
			var tint := 0.8 + r.randf() * 0.3
			var sm := _texmat("ko", Color(tint, tint * 0.97, tint * 0.93), 3.0, 0.95)
			var h := 0.2 if course < 3 else 0.1
			var y := 0.1 + course * 0.2 - (0.05 if course == 3 else 0.0)
			_mb(c + Vector3(cos(a) * 0.72, y, sin(a) * 0.72), Vector3(0.2, h, 0.34), sm, false, Vector3(0, -rad_to_deg(a), 0))
	_mc(c + Vector3(0, 0.35, 0), 0.64, 0.64, 0.02, _matx(Color(0.05, 0.1, 0.12), 0.05, 0.2), false, Vector3.ZERO, null, 20)
	_col_cyl(c + Vector3(0, 0.4, 0), 0.85, 0.8)
	# oszlopok, hengerelő kötéllel és vödörrel, hajtókar
	for sx in [-0.9, 0.9]:
		_mb(c + Vector3(sx, 1.05, 0), Vector3(0.12, 2.1, 0.12), wood, true)
	_mc(c + Vector3(0, 1.45, 0), 0.08, 0.08, 1.7, wood, false, Vector3(0, 0, 90))
	_mc(c + Vector3(0, 1.45, 0), 0.085, 0.085, 0.5, _matx(Color(0.75, 0.68, 0.5), 0.9), false, Vector3(0, 0, 90))
	_mb(c + Vector3(1.02, 1.45, 0.12), Vector3(0.04, 0.04, 0.28), _matx(Color(0.25, 0.25, 0.27), 0.5, 0.8))
	_mb(c + Vector3(1.1, 1.45, 0.25), Vector3(0.16, 0.035, 0.035), wood)
	_mc(c + Vector3(0.1, 1.1, 0), 0.008, 0.008, 0.7, _matx(Color(0.75, 0.68, 0.5), 0.9))
	_mc(c + Vector3(0.1, 0.65, 0), 0.13, 0.1, 0.24, _matx(Color(0.55, 0.57, 0.6), 0.35, 0.8))
	_mb(c + Vector3(0.1, 0.8, 0), Vector3(0.26, 0.01, 0.01), _matx(Color(0.3, 0.3, 0.3), 0.5, 0.8))
	# nyeregtető zsindellyel
	var shingle := _texmat("deszka", Color(0.55, 0.3, 0.18), 3.0)
	for side in [-1.0, 1.0]:
		_mb(c + Vector3(0, 2.2, side * 0.36), Vector3(2.2, 0.04, 0.86), shingle, false, Vector3(side * 38.0, 0, 0))
	_mb(c + Vector3(0, 2.48, 0), Vector3(2.25, 0.08, 0.08), wood)

func _garden_table(c: Vector3) -> void:
	var w := _texmat("deszka", Color(0.6, 0.45, 0.28), 2.0)
	var dark := _texmat("deszka", Color(0.42, 0.3, 0.18), 2.0)
	_mb(c + Vector3(0, 0.74, 0), Vector3(1.9, 0.05, 0.8), w, true)
	for sx in [-0.75, 0.75]:
		for a in [-22.0, 22.0]:
			_mb(c + Vector3(sx, 0.36, 0), Vector3(0.06, 0.78, 0.06), dark, false, Vector3(a, 0, 0))
	for sz in [-0.68, 0.68]:
		_mb(c + Vector3(0, 0.44, sz), Vector3(1.9, 0.05, 0.3), w, true)
		for sx in [-0.75, 0.75]:
			_mb(c + Vector3(sx, 0.21, sz), Vector3(0.06, 0.42, 0.24), dark)
	# kancsó, poharak, kenyér
	_mc(c + Vector3(-0.3, 0.86, 0.05), 0.06, 0.07, 0.2, _matx(Color(0.9, 0.9, 0.95, 0.5), 0.05))
	for k in range(3):
		_mc(c + Vector3(0.1 + k * 0.2, 0.81, -0.2 + (k % 2) * 0.3), 0.03, 0.028, 0.09, _matx(Color(0.9, 0.95, 1.0, 0.45), 0.05))
	_ms(c + Vector3(0.6, 0.8, 0.15), Vector3(0.14, 0.06, 0.1), _matx(Color(0.7, 0.45, 0.2), 0.8))

func _bogracs(c: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in range(10):
		var a := float(i) / 10.0 * TAU
		_ms(c + Vector3(cos(a) * 0.55, 0.06, sin(a) * 0.55), Vector3(0.14, 0.09, 0.12), _texmat("ko", Color(0.75, 0.73, 0.7), 3.0))
	_mc(c + Vector3(0, 0.01, 0), 0.48, 0.48, 0.02, _matx(Color(0.15, 0.13, 0.12), 0.95))
	for i in range(3):
		_mc(c + Vector3(0, 0.07, 0), 0.04, 0.04, 0.6, _matx(Color(0.25, 0.18, 0.12), 0.9), false, Vector3(90, i * 60.0, 0))
	var iron := _matx(Color(0.15, 0.15, 0.16), 0.5, 0.7)
	for i in range(3):
		var a := float(i) / 3.0 * TAU
		_mc(c + Vector3(cos(a) * 0.38, 0.6, sin(a) * 0.38), 0.012, 0.012, 1.3, iron, false, Vector3(-sin(a) * 18.0, 0, cos(a) * 18.0))
	_mc(c + Vector3(0, 0.85, 0), 0.004, 0.004, 0.4, iron)
	_ms(c + Vector3(0, 0.52, 0), Vector3(0.24, 0.2, 0.24), iron)
	_mc(c + Vector3(0, 0.62, 0), 0.22, 0.22, 0.02, _matx(Color(0.6, 0.3, 0.1), 0.4))
	_col_cyl(c + Vector3(0, 0.4, 0), 0.6, 0.8)
	# farönk ülőkék
	for a in [0.8, 2.6, 4.4]:
		_mc(c + Vector3(cos(a) * 1.3, 0.22, sin(a) * 1.3), 0.2, 0.22, 0.44, _texmat("kereg", Color(0.6, 0.45, 0.3), 3.0), true)
		_mc(c + Vector3(cos(a) * 1.3, 0.445, sin(a) * 1.3), 0.19, 0.19, 0.01, _matx(Color(0.8, 0.65, 0.45), 0.9))

func _woodpile(x0: float, z0: float, z1: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var bark := _texmat("kereg", Color(0.55, 0.4, 0.28), 4.0)
	var cut := _matx(Color(0.78, 0.62, 0.42), 0.9)
	var row := 0
	while row < 7:
		var z := z0 + 0.08 + (0.07 if row % 2 == 1 else 0.0)
		while z < z1 - 0.07:
			var rad := r.randf_range(0.06, 0.08)
			var p := Vector3(x0, 0.08 + row * 0.135, z)
			_mc(p, rad, rad, 0.5, bark, false, Vector3(0, 0, 90), null, 8)
			_mc(p + Vector3(0.251, 0, 0), rad * 0.92, rad * 0.92, 0.004, cut, false, Vector3(0, 0, 90), null, 8)
			z += 0.15
		row += 1
	_col_box(Vector3(x0, 0.5, (z0 + z1) / 2.0), Vector3(0.55, 1.0, z1 - z0))
	_mb(Vector3(x0, 1.15, (z0 + z1) / 2.0), Vector3(0.8, 0.04, z1 - z0 + 0.3), _texmat("deszka", Color(0.45, 0.35, 0.25), 2.0), false, Vector3(0, 0, 12))
	# tönk baltával
	var bc := Vector3(x0 - 1.2, 0, z1 + 0.6)
	_mc(bc + Vector3(0, 0.25, 0), 0.25, 0.27, 0.5, bark, true)
	_mc(bc + Vector3(0, 0.505, 0), 0.24, 0.24, 0.01, cut)
	_mb(bc + Vector3(0.05, 0.75, 0), Vector3(0.03, 0.5, 0.03), _matx(Color(0.6, 0.45, 0.25), 0.7), false, Vector3(0, 0, 20))
	_mb(bc + Vector3(-0.02, 0.54, 0), Vector3(0.12, 0.08, 0.02), _matx(Color(0.4, 0.4, 0.42), 0.4, 0.9), false, Vector3(0, 0, 20))

func _clothesline(c: Vector3, length: float) -> void:
	var metal := _matx(Color(0.45, 0.5, 0.45), 0.5, 0.5)
	for sz in [0.0, length]:
		_mc(c + Vector3(0, 1.0, sz), 0.035, 0.035, 2.0, metal, true)
		_mb(c + Vector3(0, 1.95, sz), Vector3(0.9, 0.05, 0.05), metal)
	for lx in [-0.35, 0.0, 0.35]:
		_mc(c + Vector3(lx, 1.93, length / 2.0), 0.004, 0.004, length, _matx(Color(0.9, 0.9, 0.9), 0.8), false, Vector3(90, 0, 0))
	var clothes := [[-0.35, 0.8, 0.7, Color(0.95, 0.95, 0.95)], [-0.35, 2.2, 0.5, Color(0.3, 0.45, 0.75)],
		[0.0, 1.3, 0.6, Color(0.85, 0.3, 0.3)], [0.0, 3.4, 0.9, Color(0.95, 0.85, 0.5)], [0.35, 1.9, 0.45, Color(0.4, 0.65, 0.4)],
		[0.35, 4.6, 0.7, Color(0.9, 0.9, 0.95)], [-0.35, 4.0, 0.4, Color(0.6, 0.35, 0.6)]]
	for cl in clothes:
		var h: float = cl[2]
		_mb(c + Vector3(cl[0], 1.93 - h / 2.0, cl[1]), Vector3(0.012, h, 0.5), _matx(cl[3], 0.95))
		_mb(c + Vector3(cl[0], 1.94, cl[1] - 0.2), Vector3(0.02, 0.05, 0.015), _matx(Color(0.9, 0.7, 0.2), 0.5))
		_mb(c + Vector3(cl[0], 1.94, cl[1] + 0.2), Vector3(0.02, 0.05, 0.015), _matx(Color(0.9, 0.7, 0.2), 0.5))

func _flower_bed(x0: float, x1: float, z0: float, z1: float, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	_mb(Vector3((x0 + x1) / 2.0, 0.04, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.08, z1 - z0), _texmat("fold", Color(0.4, 0.3, 0.22), 2.0))
	var x := x0 + 0.1
	while x < x1:
		_ms(Vector3(x, 0.05, z1 + 0.02), Vector3(0.07, 0.05, 0.06), _texmat("ko", Color(0.85, 0.83, 0.8), 4.0))
		x += 0.16
	var cols := [Color(0.9, 0.15, 0.2), Color(0.95, 0.8, 0.15), Color(0.6, 0.3, 0.8), Color(0.98, 0.98, 0.98), Color(0.95, 0.5, 0.15)]
	for i in range(int((x1 - x0) * (z1 - z0) * 14.0)):
		var p := Vector3(r.randf_range(x0 + 0.08, x1 - 0.08), 0, r.randf_range(z0 + 0.08, z1 - 0.08))
		var h := r.randf_range(0.15, 0.4)
		_mb(p + Vector3(0, h / 2.0, 0), Vector3(0.012, h, 0.012), _matx(Color(0.3, 0.55, 0.2), 0.8))
		_ms(p + Vector3(0, h, 0), Vector3(0.05, 0.035, 0.05), _matx(cols[r.randi() % cols.size()], 0.7))

# kizárt területek a fűszálakhoz (épületek, utak, ágyások)
func _grass_free(x: float, z: float) -> bool:
	var rects := [[-7.6, 7.6, -0.6, 9.8], [9.6, 18.4, -0.4, 8.4], [10.8, 17.2, 7.8, 16.2], [0.8, 14.2, 14.8, 17.2],
		[-1.3, 1.3, 8.0, 30.5], [-1.7, 1.7, 30.0, 52.0], [-15.4, -6.2, 9.7, 20.4], [6.6, 9.4, 10.6, 13.4],
		[-6.6, -2.4, 14.0, 17.2], [8.7, 9.9, 0.3, 7.5]]
	for rc in rects:
		if x > rc[0] and x < rc[1] and z > rc[2] and z < rc[3]:
			return false
	return z < 51.8

func _grass_field() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 777
	var blade := PrismMesh.new()
	blade.size = Vector3(0.03, 0.2, 0.006)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.roughness = 0.95
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade.material = gm
	var xf := []
	var cols := []
	var tries := 0
	while xf.size() < 90000 and tries < 60000:
		tries += 1
		var inside_yard := tries % 3 != 0
		var x := r.randf_range(-16.0, 26.0) if inside_yard else r.randf_range(-45.0, 45.0)
		var z := r.randf_range(-12.0, 30.0) if inside_yard else r.randf_range(-38.0, 51.8)
		if not _grass_free(x, z):
			continue
		for k in range(9):
			var p := Vector3(x + r.randf_range(-0.1, 0.1), 0.0, z + r.randf_range(-0.12, 0.12))
			var s := r.randf_range(0.5, 1.3)
			var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.25, 0.25))
			basis = basis.scaled(Vector3(1.0, s, 1.0))
			xf.append(Transform3D(basis, p + Vector3(0, 0.1 * s, 0)))
			cols.append(Color(0.22, 0.38, 0.13).lerp(Color(0.4, 0.55, 0.2), r.randf()))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = xf.size()
	for i in range(xf.size()):
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# vadvirágok a kerítésen kívül és az udvar szélein
	var fl := SphereMesh.new()
	fl.radius = 0.035
	fl.height = 0.05
	fl.radial_segments = 6
	fl.rings = 3
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 0.8
	fl.material = fm
	var fx := []
	var fc := []
	var palette := [Color(0.95, 0.95, 0.95), Color(0.95, 0.85, 0.2), Color(0.7, 0.4, 0.9), Color(0.9, 0.2, 0.25)]
	for i in range(160):
		var cx := r.randf_range(-45.0, 45.0)
		var cz := r.randf_range(-38.0, 50.0)
		var col: Color = palette[r.randi() % palette.size()]
		for k in range(14):
			var x := cx + r.randf_range(-1.2, 1.2)
			var z := cz + r.randf_range(-1.2, 1.2)
			if not _grass_free(x, z):
				continue
			fx.append(Transform3D(Basis(), Vector3(x, r.randf_range(0.12, 0.3), z)))
			fc.append(col)
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.use_colors = true
	fmm.mesh = fl
	fmm.instance_count = fx.size()
	for i in range(fx.size()):
		fmm.set_instance_transform(i, fx[i])
		fmm.set_instance_color(i, fc[i])
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fmm
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fmi)

func _build_yard() -> void:
	# kerítés: x -16..26, z -12..30, a kapu z=30-nál
	_fence("x", -12.0, -16.0, 26.0)
	_fence("z", -16.0, -12.0, 30.0)
	_fence("z", 26.0, -12.0, 30.0)
	_fence("x", 30.0, -16.0, -1.6)
	_fence("x", 30.0, 1.6, 26.0)
	_door(Vector3(-1.6, 0.03, 30.0), 0.0, 1.6, 1.2, FENCE, "Kapu", 100.0)
	_door(Vector3(1.6, 0.03, 30.0), 180.0, 1.6, 1.2, FENCE, "Kapu", -100.0)

	# utak (kavics), járólapok
	var grav := _texmat("kavics", Color(0.56, 0.52, 0.45), 1.2, 0.95)
	_mb(Vector3(0, 0.012, 19.0), Vector3(2.2, 0.02, 22.0), grav)        # tornác -> kapu
	_mb(Vector3(0, 0.012, 43.75), Vector3(3.0, 0.02, 27.5), grav)       # földút a Balatonig
	_mb(Vector3(14, 0.014, 12.0), Vector3(6.0, 0.02, 8.0), grav)        # garázs előtt
	_mb(Vector3(7.5, 0.014, 16.0), Vector3(13.0, 0.02, 2.0), grav)      # összekötő
	for k in range(8):
		_mb(Vector3(-1.9 - k * 0.55, 0.02, 15.6 + sin(k * 0.8) * 0.15), Vector3(0.42, 0.03, 0.42), _texmat("ko", Color(0.8, 0.78, 0.74), 2.0), false, Vector3(0, k * 17.0, 0))

	# fák: gyümölcsfák, diófa, nyírfák, fenyők
	var trees := [["alma", Vector3(-12, 0, -8)], ["szilva", Vector3(-5, 0, -8.5)], ["dio", Vector3(3, 0, -7.5)],
		["alma", Vector3(12, 0, -6.5)], ["nyir", Vector3(21.5, 0, -9)], ["feny", Vector3(-14, 0, -3)], ["feny", Vector3(24.5, 0, -10.5)],
		["korte", Vector3(22, 0, 4)], ["szilva", Vector3(23, 0, 12)], ["dio", Vector3(21, 0, 22.5)], ["nyir", Vector3(19.5, 0, 27.5)],
		["alma", Vector3(6, 0, 22)], ["szilva", Vector3(10.5, 0, 26)], ["alma", Vector3(-12, 0, 25.5)], ["nyir", Vector3(-14.5, 0, 8.5)],
		["dio", Vector3(-4.5, 0, 19.5)], ["feny", Vector3(-3.4, 0, 28.6)], ["feny", Vector3(3.4, 0, 28.6)], ["korte", Vector3(16, 0, 20.5)],
		["nyir", Vector3(-9.5, 0, -10.5)], ["alma", Vector3(-8.5, 0, 27.5)]]
	for i in range(trees.size()):
		_tree2(trees[i][1], trees[i][0], 1.0, 100 + i)
	# fák a kerítésen túl (háttér)
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	for i in range(26):
		var side := i % 3
		var p := Vector3(r.randf_range(-45, -19), 0, r.randf_range(-35, 45)) if side == 0 else \
			(Vector3(r.randf_range(29, 45), 0, r.randf_range(-35, 45)) if side == 1 else Vector3(r.randf_range(-40, 40), 0, r.randf_range(-38, -16)))
		_tree2(p, ["feny", "nyir", "dio", "feny", "alma"][i % 5], r.randf_range(1.0, 1.4), 300 + i)

	# bokrok, sövény
	var bushes := [[Vector3(-5.5, 0, 10.2), 0.6, Color(0.9, 0.4, 0.7)], [Vector3(-3.6, 0, 10.2), 0.5, Color(0.55, 0.6, 0.95)],
		[Vector3(3.6, 0, 10.2), 0.6, Color(0.9, 0.4, 0.7)], [Vector3(5.5, 0, 10.2), 0.5, Color(0.95, 0.95, 0.95)],
		[Vector3(-15.0, 0, -11.0), 0.9, Color(0.75, 0.55, 0.9)], [Vector3(-13.5, 0, -11.2), 0.7, Color(0, 0, 0, 0)],
		[Vector3(25.0, 0, 7.0), 0.8, Color(0.95, 0.95, 0.9)], [Vector3(25.0, 0, 9.0), 0.7, Color(0, 0, 0, 0)],
		[Vector3(-15.0, 0, 28.8), 0.8, Color(0.95, 0.85, 0.3)], [Vector3(24.8, 0, 28.8), 0.9, Color(0, 0, 0, 0)],
		[Vector3(8.0, 0, -11.0), 0.7, Color(0.95, 0.4, 0.5)], [Vector3(19.5, 0, -0.8), 0.6, Color(0, 0, 0, 0)],
		[Vector3(-8.0, 0, 1.0), 0.6, Color(0, 0, 0, 0)], [Vector3(-8.0, 0, 6.5), 0.55, Color(0.95, 0.4, 0.5)],
		[Vector3(9.0, 0, 9.5), 0.5, Color(0, 0, 0, 0)], [Vector3(-2.2, 0, 29.0), 0.55, Color(0.9, 0.3, 0.35)], [Vector3(2.2, 0, 29.0), 0.55, Color(0.9, 0.3, 0.35)]]
	for i in range(bushes.size()):
		_bush2(bushes[i][0], bushes[i][1], bushes[i][2], 500 + i)
	_hedge(Vector3(25.3, 0, 13.5), Vector3(25.3, 0, 27.0), 1.3)
	_hedge(Vector3(-15.3, 0, -9.5), Vector3(-15.3, 0, 6.0), 1.2)

	# virágágyások a tornác előtt
	_flower_bed(-6.6, -1.6, 8.6, 9.5, 11)
	_flower_bed(1.6, 6.6, 8.6, 9.5, 12)

	# veteményes (bekerítve), kút, kerti asztal, bogrács, farakás, ruhaszárító
	_veg_garden(-15.0, -8.6, 10.0, 20.0)
	_well(Vector3(8, 0, 12))
	_garden_table(Vector3(-4.5, 0, 15.6))
	_bogracs(Vector3(-7.0, 0, 24.5))
	_woodpile(9.55, 1.0, 6.6)
	_clothesline(Vector3(-11.5, 0, 0.5), 5.5)
	_grass_field()

# =====================================================================
#  Ház: szoba, konyha (nyitható hűtő), fürdőszoba WC-vel és zuhanyzóval, tornác
# =====================================================================

func _build_house() -> void:
	# padló, mennyezet, tornác (lábazattal, deszkázattal, szegéllyel)
	_box(Vector3(0, -0.02, 3), Vector3(14.3, 0.1, 6.3), WOOD_FLOOR)
	_mb(Vector3(-2.0, 0.033, 3), Vector3(10.0, 0.006, 6.0), _texmat("deszka", WOOD_FLOOR, 1.2, 0.7))
	_box(Vector3(0, 3.1, 3), Vector3(14.3, 0.2, 6.3), CREAM)
	_deco(Vector3(0, 2.99, 3), Vector3(14.0, 0.04, 6.0), CREAM.lightened(0.04))

	# tornác téglajárda + lábazati sáv
	_box(Vector3(0, -0.02, 7.275), Vector3(14.3, 0.1, 2.25), BRICK)
	_deco(Vector3(0, -0.08, 3.0), Vector3(14.45, 0.14, 6.45), BRICK.darkened(0.15))
	_deco(Vector3(0, -0.08, 7.275), Vector3(14.45, 0.14, 2.35), BRICK.darkened(0.15))

	# külső falak
	# homlokzat (z=6): ablak, bejárati ajtó, ablak, (a fürdőnek nincs kertre nyíló ajtaja), ablak
	_wall_full("x", 6.0, -7.15, 7.15,
		[[-5.5, -3.7, 0.9, 2.1], [1.3, 2.7, 0.9, 2.1], [5.6, 6.6, 0.9, 2.1]],
		[[-0.5, 0.5, 2.2, "Bejárati ajtó", -100.0]],
		CREAM, 0.3, true)
	# hátsó fal (z=0)
	_wall_full("x", 0.0, -7.15, 7.15,
		[[-5.5, -3.7, 0.9, 2.1], [0.5, 2.1, 0.9, 2.1], [4.5, 6.0, 1.2, 2.1]],
		[], CREAM)
	# oldalfalak
	_wall_full("z", -7.0, 0.15, 5.85, [[2.0, 3.6, 0.9, 2.1]], [], CREAM)
	_wall_full("z", 7.0, 0.15, 5.85, [[2.0, 3.6, 1.2, 2.1]], [], CREAM)
	# belső falak ajtóval: szoba | konyha | fürdőszoba (WC + zuhany)
	_wall_full("z", -2.0, 0.15, 5.85, [], [[2.5, 3.5, 2.2, "Szobaajtó", -90.0]], CREAM, 0.2)
	_wall_full("z", 3.0, 0.15, 5.85, [], [[2.5, 3.5, 2.2, "Fürdőszoba ajtó", 90.0]], CREAM, 0.2)

	# tornác: oszlopok (talapzattal, oszloptesttel, fejezettel), gerenda, mennyezet
	for x in [-6.9, -2.0, 3.0, 6.9]:
		_box(Vector3(x, 1.5, 8.1), Vector3(0.35, 3.0, 0.35), CREAM)
		_deco(Vector3(x, 0.12, 8.1), Vector3(0.44, 0.24, 0.44), BRICK)
		_deco(Vector3(x, 2.88, 8.1), Vector3(0.44, 0.14, 0.44), CREAM.darkened(0.08))
	_deco(Vector3(0, 3.08, 8.1), Vector3(14.3, 0.2, 0.35), CREAM)
	_deco(Vector3(0, 2.96, 8.1), Vector3(14.3, 0.06, 0.24), DARK_WOOD)
	_deco(Vector3(0, 3.04, 7.3), Vector3(14.3, 0.06, 2.6), CREAM)

	# tető + kémény (tiszta nyeregtető, párkányos téglakémény)
	_roof(Vector3(0, 4.25, 4.0), 9.2, 2.3, 15.6, ROOF)
	_deco(Vector3(-1.5, 5.2, 3.5), Vector3(0.7, 1.7, 0.7), BRICK)
	_deco(Vector3(-1.5, 6.08, 3.5), Vector3(0.84, 0.12, 0.84), BRICK.darkened(0.15))

	# fények
	_light(Vector3(-4.5, 2.3, 3), 1.2, 7.0)
	_light(Vector3(0.5, 2.3, 3), 1.3, 7.0)
	_light(Vector3(5, 2.3, 3), 1.1, 6.0)
	_light(Vector3(0, 2.8, 7.3), 0.8, 6.0)
	_ceiling_lamp(Vector3(-4.5, 2.97, 3), Color(0.95, 0.85, 0.6))
	_ceiling_lamp(Vector3(0.9, 2.97, 3), Color(0.9, 0.9, 0.85))
	_ceiling_lamp(Vector3(5.0, 2.97, 3), Color(0.98, 0.98, 0.98))

	_furnish_room()
	_furnish_kitchen()
	_furnish_bathroom()
	_furnish_porch()

# ---------------------------------------------------------------------
#  Szoba (x -6.85..-2.1): franciaágy, éjjeliszekrény, szekrény, kanapé, TV, cserépkályha
# ---------------------------------------------------------------------
func _furnish_room() -> void:
	var wood := _matx(Color(0.36, 0.21, 0.11), 0.55)
	var wood_l := _matx(Color(0.46, 0.29, 0.15), 0.55)
	var brass := _matx(Color(0.8, 0.65, 0.25), 0.3, 0.8)
	var white := _matx(Color(0.95, 0.95, 0.94), 0.9)

	# franciaágy: fejtámla a nyugati falnál, x -6.85..-4.75, z 3.95..5.55
	var bz := 4.75
	_mb(Vector3(-5.8, 0.25, bz), Vector3(2.1, 0.3, 1.6), wood, true)
	_mb(Vector3(-6.80, 0.6, bz), Vector3(0.08, 1.15, 1.7), wood)                 # fejtámla
	_mb(Vector3(-6.76, 0.95, bz), Vector3(0.04, 0.3, 1.5), wood_l)
	_mb(Vector3(-4.75, 0.4, bz), Vector3(0.07, 0.75, 1.7), wood)                 # lábtámla
	for lz in [bz - 0.82, bz + 0.82]:
		_mc(Vector3(-6.80, 1.22, lz), 0.035, 0.035, 0.1, wood_l)
		_mc(Vector3(-4.75, 0.82, lz), 0.03, 0.03, 0.1, wood_l)
	_mb(Vector3(-5.78, 0.48, bz), Vector3(2.0, 0.18, 1.5), white)                # matrac
	_mb(Vector3(-5.45, 0.6, bz), Vector3(1.38, 0.08, 1.56), _matx(Color(0.62, 0.17, 0.2), 0.95))   # paplan
	_mb(Vector3(-5.45, 0.55, bz + 0.79), Vector3(1.38, 0.18, 0.03), _matx(Color(0.62, 0.17, 0.2), 0.95))
	_mb(Vector3(-5.45, 0.55, bz - 0.79), Vector3(1.38, 0.18, 0.03), _matx(Color(0.62, 0.17, 0.2), 0.95))
	_mb(Vector3(-6.13, 0.62, bz), Vector3(0.12, 0.09, 1.52), _matx(Color(0.92, 0.88, 0.8), 0.95))  # visszahajtott lepedő
	for pz in [bz - 0.38, bz + 0.38]:
		_ms(Vector3(-6.45, 0.66, pz), Vector3(0.22, 0.08, 0.33), white)      # párnák
	# éjjeliszekrény + lámpa
	_mb(Vector3(-6.6, 0.3, 3.6), Vector3(0.45, 0.55, 0.45), wood, true)
	_mb(Vector3(-6.37, 0.4, 3.6), Vector3(0.01, 0.16, 0.38), wood_l)
	_ms(Vector3(-6.36, 0.4, 3.6), Vector3(0.015, 0.015, 0.015), brass)
	_mc(Vector3(-6.6, 0.62, 3.6), 0.05, 0.07, 0.06, brass)
	_mc(Vector3(-6.6, 0.76, 3.6), 0.012, 0.012, 0.24, brass)
	_mc(Vector3(-6.6, 0.92, 3.6), 0.08, 0.14, 0.17, _matx(Color(0.98, 0.9, 0.7), 0.7, 0.0, 0.6))
	# ruhásszekrény (háromajtós) a homlokzati falnál
	_mb(Vector3(-2.88, 1.03, 5.55), Vector3(1.45, 2.0, 0.6), wood, true)
	_mb(Vector3(-2.88, 2.06, 5.55), Vector3(1.55, 0.06, 0.66), wood_l)
	for dx in [-0.47, 0.0, 0.47]:
		_mb(Vector3(-2.88 + dx, 1.08, 5.245), Vector3(0.43, 1.75, 0.012), wood_l)
		_mb(Vector3(-2.88 + dx, 1.08, 5.238), Vector3(0.33, 1.5, 0.01), wood)
		_mb(Vector3(-2.88 + dx + 0.16, 1.08, 5.225), Vector3(0.02, 0.1, 0.02), brass)
	# kanapé a nyugati fal mentén (a TV felé néz)
	var fab := _matx(Color(0.33, 0.40, 0.30), 0.95)
	var fab_d := _matx(Color(0.27, 0.33, 0.24), 0.95)
	_mb(Vector3(-6.45, 0.24, 1.95), Vector3(0.8, 0.36, 1.8), fab_d, true)
	_mb(Vector3(-6.75, 0.62, 1.95), Vector3(0.2, 0.62, 1.8), fab_d)
	for cz in [1.5, 2.4]:
		_mb(Vector3(-6.38, 0.48, cz), Vector3(0.62, 0.14, 0.82), fab)
		_mb(Vector3(-6.62, 0.75, cz), Vector3(0.16, 0.42, 0.84), fab)
	for az in [1.06, 2.84]:
		_mb(Vector3(-6.45, 0.5, az), Vector3(0.8, 0.34, 0.14), fab_d)
	_ms(Vector3(-6.55, 0.72, 2.6), Vector3(0.08, 0.16, 0.16), _matx(Color(0.8, 0.6, 0.2), 0.95))   # díszpárna
	# dohányzóasztal csipketerítővel, vázával
	_mb(Vector3(-5.3, 0.44, 1.95), Vector3(0.6, 0.04, 1.0), wood_l, true)
	for lx in [-5.55, -5.05]:
		for lz in [1.5, 2.4]:
			_mb(Vector3(lx, 0.22, lz), Vector3(0.04, 0.42, 0.04), wood)
	_mc(Vector3(-5.3, 0.465, 1.95), 0.22, 0.22, 0.005, _matx(Color(0.97, 0.96, 0.92), 0.95), false, Vector3.ZERO, null, 24)
	_mc(Vector3(-5.3, 0.56, 1.95), 0.04, 0.06, 0.18, _matx(Color(0.2, 0.35, 0.6), 0.2))
	for k in range(5):
		_ms(Vector3(-5.3 + (k - 2) * 0.03, 0.7 + (k % 2) * 0.03, 1.95 + (k % 3 - 1) * 0.03), Vector3(0.03, 0.03, 0.03),
			_matx([Color(0.9, 0.2, 0.3), Color(0.95, 0.85, 0.2), Color(0.9, 0.9, 0.95)][k % 3], 0.8))
	# TV-szekrény + régi képcsöves TV (a keleti belső falnál, nyugat felé néz)
	_mb(Vector3(-2.35, 0.3, 1.45), Vector3(0.45, 0.55, 1.1), wood, true)
	_mb(Vector3(-2.575, 0.3, 1.18), Vector3(0.01, 0.45, 0.5), wood_l)
	_mb(Vector3(-2.575, 0.3, 1.72), Vector3(0.01, 0.45, 0.5), wood_l)
	_mb(Vector3(-2.33, 0.81, 1.45), Vector3(0.42, 0.46, 0.56), _matx(Color(0.12, 0.12, 0.13), 0.5), true)
	_mb(Vector3(-2.545, 0.83, 1.42), Vector3(0.01, 0.34, 0.44), _matx(Color(0.05, 0.07, 0.08), 0.08, 0.3))
	for k in range(3):
		_mc(Vector3(-2.545, 0.68, 1.62 + k * 0.035), 0.01, 0.01, 0.01, _matx(Color(0.6, 0.6, 0.6), 0.4, 0.6), false, Vector3(0, 0, 90))
	for a in [-28.0, 28.0]:
		_mc(Vector3(-2.33, 1.17, 1.45), 0.003, 0.003, 0.5, _matx(Color(0.75, 0.75, 0.78), 0.3, 0.9), false, Vector3(a, 0, 0))
	# könyvespolc a hátsó falnál
	_mb(Vector3(-3.15, 0.93, 0.33), Vector3(0.9, 1.8, 0.32), wood, true)
	for sy in [0.4, 0.8, 1.2, 1.6]:
		_mb(Vector3(-3.15, sy, 0.5), Vector3(0.84, 0.02, 0.02), wood_l)
	_rng.seed = 42
	for sy in [0.42, 0.82, 1.22]:
		var x := -3.55
		while x < -2.8:
			var bw := _rng.randf_range(0.03, 0.06)
			var bh := _rng.randf_range(0.2, 0.3)
			var col := Color.from_hsv(_rng.randf(), 0.5, _rng.randf_range(0.35, 0.7))
			_mb(Vector3(x + bw / 2.0, sy + bh / 2.0, 0.35), Vector3(bw, bh, 0.2), _matx(col, 0.8))
			x += bw + 0.005
	# cserépkályha a sarokban (zöld mázas csempe)
	var tile := _texmat("kalyha", Color(0.35, 0.55, 0.42), 2.5, 0.25)
	_mb(Vector3(-6.5, 0.07, 0.5), Vector3(0.75, 0.14, 0.75), _matx(Color(0.3, 0.3, 0.3), 0.8), true)
	_mb(Vector3(-6.5, 0.75, 0.5), Vector3(0.66, 1.25, 0.66), tile, true)
	_mb(Vector3(-6.5, 1.42, 0.5), Vector3(0.72, 0.08, 0.72), tile)
	_mb(Vector3(-6.5, 1.75, 0.5), Vector3(0.56, 0.6, 0.56), tile)
	_mb(Vector3(-6.5, 2.08, 0.5), Vector3(0.64, 0.06, 0.64), tile)
	_mb(Vector3(-6.16, 0.4, 0.5), Vector3(0.02, 0.22, 0.26), _matx(Color(0.15, 0.15, 0.15), 0.5, 0.7))
	# szőnyeg
	_deco(Vector3(-4.4, 0.036, 2.9), Vector3(2.4, 0.01, 1.7), Color(0.55, 0.16, 0.16))
	_deco(Vector3(-4.4, 0.038, 2.9), Vector3(2.16, 0.008, 1.46), Color(0.78, 0.6, 0.3))
	_deco(Vector3(-4.4, 0.040, 2.9), Vector3(1.96, 0.008, 1.26), Color(0.5, 0.14, 0.16))
	_mc(Vector3(-4.4, 0.043, 2.9), 0.36, 0.36, 0.006, _matx(Color(0.78, 0.6, 0.3), 0.95), false, Vector3.ZERO, null, 8)
	_mc(Vector3(-4.4, 0.045, 2.9), 0.26, 0.26, 0.006, _matx(Color(0.2, 0.28, 0.45), 0.95), false, Vector3.ZERO, null, 8)
	# függönyök, képek, falióra
	_curtains("x", 5.82, -5.5, -3.7, 0.9, 2.1, Color(0.85, 0.78, 0.6))
	_curtains("x", 0.18, -5.5, -3.7, 0.9, 2.1, Color(0.85, 0.78, 0.6))
	_curtains("z", -6.82, 2.0, 3.6, 0.9, 2.1, Color(0.85, 0.78, 0.6))
	_picture("z", -6.85, 1.0, bz, 1.75, 0.7, 0.5, 0)
	_picture("z", -2.1, -1.0, 3.9, 1.6, 0.6, 0.45, 1)
	_picture("x", 5.85, -1.0, -6.3, 1.6, 0.4, 0.5, 2)
	_mc(Vector3(-2.11, 2.15, 1.45), 0.16, 0.16, 0.04, _matx(Color(0.42, 0.28, 0.12), 0.5), false, Vector3(0, 0, 90))
	_mc(Vector3(-2.13, 2.15, 1.45), 0.13, 0.13, 0.01, _matx(Color(0.96, 0.95, 0.9), 0.8), false, Vector3(0, 0, 90))

# ---------------------------------------------------------------------
#  Konyha (x -1.9..2.9): hűtő (nyitható), pult mosogatóval, gáztűzhely, felső szekrények, kredenc, asztal
# ---------------------------------------------------------------------
func _furnish_kitchen() -> void:
	var front := _matx(Color(0.74, 0.56, 0.34), 0.55)
	var body := _matx(Color(0.93, 0.91, 0.85), 0.7)
	var top := _matx(Color(0.82, 0.8, 0.76), 0.35)
	var steel := _matx(Color(0.78, 0.79, 0.8), 0.25, 0.9)
	var white := _matx(Color(0.95, 0.95, 0.93), 0.3)
	var black := _matx(Color(0.08, 0.08, 0.09), 0.5)

	_fridge(-1.88, 0.17)

	# alsó szekrénysor a hátsó falnál: x -1.2..-0.15 és 0.45..2.88 (közte a tűzhely)
	for seg in [[-1.2, -0.15], [0.45, 2.88]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var c := (a + b) / 2.0
		_mb(Vector3(c, 0.45, 0.45), Vector3(b - a, 0.82, 0.58), body, true)
		_mb(Vector3(c, 0.06, 0.73), Vector3(b - a, 0.1, 0.02), _matx(Color(0.25, 0.2, 0.15), 0.8))
		_mb(Vector3(c, 0.885, 0.46), Vector3(b - a + 0.02, 0.04, 0.64), top)
		var n := maxi(1, int(round((b - a) / 0.5)))
		var dw := (b - a) / float(n)
		for i in range(n):
			var dx := a + dw * (float(i) + 0.5)
			_mb(Vector3(dx, 0.5, 0.745), Vector3(dw - 0.03, 0.66, 0.02), front)
			_mb(Vector3(dx, 0.78, 0.76), Vector3(0.14, 0.015, 0.02), steel)
	# mosogató az ablak alatt
	_mb(Vector3(1.3, 0.905, 0.45), Vector3(0.78, 0.01, 0.48), steel)
	_mb(Vector3(1.12, 0.9, 0.46), Vector3(0.36, 0.012, 0.36), _matx(Color(0.45, 0.46, 0.47), 0.3, 0.8))
	_mc(Vector3(1.12, 0.907, 0.46), 0.025, 0.025, 0.004, black)
	_mb(Vector3(1.5, 0.912, 0.46), Vector3(0.3, 0.006, 0.36), _matx(Color(0.62, 0.63, 0.64), 0.3, 0.8))
	_mc(Vector3(1.12, 0.98, 0.24), 0.018, 0.022, 0.16, steel)
	_mb(Vector3(1.12, 1.05, 0.31), Vector3(0.03, 0.03, 0.16), steel)
	_mb(Vector3(1.12, 1.03, 0.20), Vector3(0.1, 0.015, 0.03), steel)
	# szárító tányérokkal
	_mb(Vector3(1.55, 0.94, 0.42), Vector3(0.26, 0.05, 0.3), _matx(Color(0.85, 0.85, 0.88), 0.4))
	for k in range(4):
		_mc(Vector3(1.47 + k * 0.05, 1.03, 0.42), 0.11, 0.11, 0.012, white, false, Vector3(0, 0, 80))
	# gáztűzhely (fehér zománc, 4 égő, sütő ablakkal)
	_mb(Vector3(0.15, 0.44, 0.47), Vector3(0.58, 0.84, 0.58), white, true)
	_mb(Vector3(0.15, 0.865, 0.47), Vector3(0.58, 0.012, 0.58), _matx(Color(0.15, 0.15, 0.16), 0.4))
	for bx in [0.0, 0.3]:
		for bzz in [0.33, 0.6]:
			_mc(Vector3(0.0 + bx, 0.88, bzz), 0.07, 0.08, 0.02, black)
			_mc(Vector3(0.0 + bx, 0.895, bzz), 0.035, 0.035, 0.012, _matx(Color(0.3, 0.3, 0.3), 0.4, 0.6))
	_mb(Vector3(0.15, 0.4, 0.765), Vector3(0.5, 0.45, 0.012), white)
	_mb(Vector3(0.15, 0.42, 0.772), Vector3(0.36, 0.22, 0.01), _matx(Color(0.08, 0.08, 0.1), 0.1, 0.3))
	_mb(Vector3(0.15, 0.66, 0.79), Vector3(0.4, 0.02, 0.02), steel)
	for k in range(5):
		_mc(Vector3(-0.07 + k * 0.11, 0.76, 0.775), 0.018, 0.018, 0.025, black, false, Vector3(90, 0, 0))
	# lábas fedővel, teáskanna
	_mc(Vector3(0.0, 0.97, 0.6), 0.12, 0.12, 0.16, _matx(Color(0.7, 0.12, 0.1), 0.35))
	_mc(Vector3(0.0, 1.055, 0.6), 0.125, 0.125, 0.012, _matx(Color(0.7, 0.12, 0.1), 0.35))
	_ms(Vector3(0.0, 1.07, 0.6), Vector3(0.02, 0.015, 0.02), black)
	_ms(Vector3(0.3, 0.97, 0.33), Vector3(0.09, 0.08, 0.09), steel)
	_mc(Vector3(0.38, 0.99, 0.33), 0.01, 0.015, 0.1, steel, false, Vector3(0, 0, -50))
	# felső szekrények
	for seg in [[-1.2, 0.45], [2.15, 2.88]]:
		var a: float = seg[0]
		var b: float = seg[1]
		var c := (a + b) / 2.0
		_mb(Vector3(c, 1.85, 0.33), Vector3(b - a, 0.7, 0.36), body, true)
		var n := maxi(1, int(round((b - a) / 0.42)))
		var dw := (b - a) / float(n)
		for i in range(n):
			var dx := a + dw * (float(i) + 0.5)
			_mb(Vector3(dx, 1.85, 0.515), Vector3(dw - 0.03, 0.64, 0.02), front)
			_mb(Vector3(dx, 1.58, 0.53), Vector3(0.12, 0.015, 0.02), steel)
	# páraelszívó a tűzhely fölött
	_mb(Vector3(0.15, 1.45, 0.38), Vector3(0.6, 0.12, 0.46), white)
	# pulton: kenyértartó, vágódeszka, gyümölcstál, mosogatószer
	_mb(Vector3(-0.7, 0.98, 0.35), Vector3(0.38, 0.16, 0.24), _matx(Color(0.6, 0.42, 0.25), 0.6))
	_mb(Vector3(2.4, 0.92, 0.45), Vector3(0.4, 0.02, 0.26), _matx(Color(0.7, 0.52, 0.32), 0.7))
	_mc(Vector3(0.75, 0.98, 0.3), 0.03, 0.03, 0.14, _matx(Color(0.2, 0.7, 0.3), 0.2))
	# kredenc a homlokzati falnál (üveges felső rész, tányérokkal)
	var kred := _matx(Color(0.55, 0.36, 0.2), 0.55)
	_mb(Vector3(-1.32, 0.45, 5.6), Vector3(1.05, 0.85, 0.48), kred, true)
	_mb(Vector3(-1.32, 0.9, 5.58), Vector3(1.12, 0.04, 0.54), kred)
	_mb(Vector3(-1.32, 1.5, 5.72), Vector3(1.0, 1.15, 0.25), kred, true)
	_mb(Vector3(-1.32, 2.1, 5.7), Vector3(1.08, 0.06, 0.3), kred)
	for dx in [-0.25, 0.25]:
		_mb(Vector3(-1.32 + dx, 0.47, 5.355), Vector3(0.46, 0.7, 0.012), kred)
		_mb(Vector3(-1.32 + dx, 1.5, 5.585), Vector3(0.44, 1.0, 0.01), _matx(Color(0.75, 0.85, 0.9, 0.25), 0.05))
		_mb(Vector3(-1.32 + dx + (0.17 if dx < 0 else -0.17), 0.6, 5.34), Vector3(0.02, 0.08, 0.02), steel)
	for sy in [1.2, 1.55]:
		_mb(Vector3(-1.32, sy, 5.72), Vector3(0.96, 0.015, 0.22), kred)
		for k in range(5):
			_mc(Vector3(-1.7 + k * 0.19, sy + 0.1, 5.78), 0.08, 0.08, 0.01, _matx(Color(0.95, 0.95, 0.97), 0.3), false, Vector3(80, 0, 0))
	# étkezőasztal kockás terítővel + 4 szék
	var tw := _matx(Color(0.5, 0.33, 0.18), 0.55)
	_mb(Vector3(1.4, 0.76, 3.3), Vector3(1.3, 0.05, 0.85), tw, true)
	for lx in [0.82, 1.98]:
		for lz in [2.95, 3.65]:
			_mc(Vector3(lx, 0.37, lz), 0.03, 0.025, 0.74, tw)
	_mb(Vector3(1.4, 0.79, 3.3), Vector3(1.0, 0.012, 0.9), _texmat("kockas", Color.WHITE, 3.0, 0.95))
	_mb(Vector3(1.4, 0.69, 3.76), Vector3(1.0, 0.2, 0.012), _texmat("kockas", Color.WHITE, 3.0, 0.95))
	_mb(Vector3(1.4, 0.69, 2.84), Vector3(1.0, 0.2, 0.012), _texmat("kockas", Color.WHITE, 3.0, 0.95))
	_chair(Vector3(1.1, 0.03, 2.55), 180.0, Color(0.5, 0.33, 0.18))
	_chair(Vector3(1.7, 0.03, 4.05), 0.0, Color(0.5, 0.33, 0.18))
	_chair(Vector3(1.1, 0.03, 4.05), 0.0, Color(0.5, 0.33, 0.18))
	_chair(Vector3(1.7, 0.03, 2.55), 180.0, Color(0.5, 0.33, 0.18))   # a fürdőajtó előtt nem állhat szék
	# gyümölcstál almákkal
	_mc(Vector3(1.4, 0.83, 3.3), 0.14, 0.08, 0.07, _matx(Color(0.9, 0.9, 0.85), 0.3))
	for k in range(5):
		var ang := float(k) * TAU / 5.0
		_ms(Vector3(1.4 + cos(ang) * 0.06, 0.89, 3.3 + sin(ang) * 0.06), Vector3(0.04, 0.04, 0.04),
			_matx([Color(0.8, 0.1, 0.1), Color(0.6, 0.75, 0.2), Color(0.95, 0.7, 0.1)][k % 3], 0.5))
	# szemetes, szőnyeg, függöny, falióra, kép
	_mc(Vector3(2.7, 0.22, 1.05), 0.14, 0.13, 0.4, _matx(Color(0.3, 0.45, 0.6), 0.5), true)
	_deco(Vector3(1.4, 0.036, 3.3), Vector3(2.2, 0.008, 1.6), Color(0.45, 0.5, 0.4))
	_curtains("x", 0.18, 0.5, 2.1, 0.9, 2.1, Color(0.95, 0.95, 0.9))
	_curtains("x", 5.82, 1.3, 2.7, 0.9, 2.1, Color(0.95, 0.95, 0.9))
	var cz := 4.6   # falióra a fürdőajtótól jobbra a falon
	_mc(Vector3(2.88, 2.0, cz), 0.17, 0.17, 0.04, _matx(Color(0.85, 0.2, 0.15), 0.4), false, Vector3(0, 0, 90))
	_mc(Vector3(2.86, 2.0, cz), 0.14, 0.14, 0.01, _matx(Color(0.97, 0.97, 0.95), 0.8), false, Vector3(0, 0, 90))
	_mb(Vector3(2.85, 2.02, cz), Vector3(0.005, 0.1, 0.012), black)
	_mb(Vector3(2.85, 2.0, cz + 0.04), Vector3(0.005, 0.012, 0.08), black)
	_picture("z", -1.9, 1.0, 4.4, 1.6, 0.5, 0.4, 2)

# nyitható hűtő: test x0..x0+0.62, a faltól z0..z0+0.62; az ajtó jobb oldalon zsanérozott
func _fridge(x0: float, z0: float) -> void:
	var w := 0.62
	var d := 0.62
	var h := 1.45
	var white := _matx(Color(0.95, 0.95, 0.93), 0.3)
	var inner := _matx(Color(0.9, 0.93, 0.95), 0.5)
	var chrome := _matx(Color(0.85, 0.86, 0.88), 0.2, 0.9)
	_mb(Vector3(x0 + w / 2.0, h / 2.0, z0 + 0.025), Vector3(w, h, 0.05), white, true)
	_mb(Vector3(x0 + 0.02, h / 2.0, z0 + d / 2.0), Vector3(0.04, h, d), white, true)
	_mb(Vector3(x0 + w - 0.02, h / 2.0, z0 + d / 2.0), Vector3(0.04, h, d), white, true)
	_mb(Vector3(x0 + w / 2.0, h - 0.03, z0 + d / 2.0), Vector3(w, 0.06, d), white, true)
	_mb(Vector3(x0 + w / 2.0, 0.08, z0 + d / 2.0), Vector3(w, 0.16, d), white, true)
	# belső burkolat
	_mb(Vector3(x0 + w / 2.0, h / 2.0, z0 + 0.052), Vector3(w - 0.08, h - 0.2, 0.004), inner)
	_mb(Vector3(x0 + 0.042, h / 2.0, z0 + d / 2.0), Vector3(0.004, h - 0.2, d - 0.04), inner)
	_mb(Vector3(x0 + w - 0.042, h / 2.0, z0 + d / 2.0), Vector3(0.004, h - 0.2, d - 0.04), inner)
	_mb(Vector3(x0 + w / 2.0, 0.162, z0 + d / 2.0), Vector3(w - 0.08, 0.004, d - 0.04), inner)
	# fagyasztó rekesz felül, polcok, zöldséges fiók
	_mb(Vector3(x0 + w / 2.0, 1.2, z0 + 0.28), Vector3(w - 0.12, 0.24, 0.42), _matx(Color(0.78, 0.8, 0.83), 0.3, 0.6))
	_mb(Vector3(x0 + w / 2.0, 1.2, z0 + 0.495), Vector3(w - 0.12, 0.22, 0.01), _matx(Color(0.7, 0.72, 0.75), 0.3, 0.6))
	var glass := _matx(Color(0.85, 0.95, 1.0, 0.45), 0.05)
	for sy in [0.5, 0.82]:
		_mb(Vector3(x0 + w / 2.0, sy, z0 + 0.27), Vector3(w - 0.09, 0.01, 0.42), glass)
	_mb(Vector3(x0 + w / 2.0, 0.26, z0 + 0.3), Vector3(w - 0.1, 0.18, 0.45), _matx(Color(0.85, 0.95, 1.0, 0.35), 0.05))
	# élelmiszer
	_mb(Vector3(x0 + 0.15, 0.63, z0 + 0.2), Vector3(0.07, 0.24, 0.07), _matx(Color(0.95, 0.95, 0.97), 0.6))   # tej
	_mb(Vector3(x0 + 0.15, 0.7, z0 + 0.2), Vector3(0.072, 0.05, 0.072), _matx(Color(0.2, 0.4, 0.8), 0.6))
	_mb(Vector3(x0 + 0.33, 0.55, z0 + 0.25), Vector3(0.16, 0.08, 0.1), _matx(Color(0.95, 0.8, 0.25), 0.6))   # sajt
	_mc(Vector3(x0 + 0.48, 0.57, z0 + 0.2), 0.04, 0.04, 0.12, _matx(Color(0.75, 0.15, 0.12), 0.2))          # befőtt
	_mc(Vector3(x0 + 0.48, 0.64, z0 + 0.2), 0.042, 0.042, 0.02, _matx(Color(0.85, 0.7, 0.2), 0.3, 0.7))
	_mc(Vector3(x0 + 0.3, 0.88, z0 + 0.2), 0.035, 0.035, 0.4, _matx(Color(0.55, 0.15, 0.12), 0.6), false, Vector3(0, 0, 90))   # szalámi
	_mb(Vector3(x0 + 0.3, 0.86, z0 + 0.38), Vector3(0.3, 0.06, 0.1), _matx(Color(0.8, 0.7, 0.55), 0.8))   # tojástartó
	for k in range(4):
		_ms(Vector3(x0 + 0.19 + k * 0.075, 0.9, z0 + 0.38), Vector3(0.022, 0.03, 0.022), _matx(Color(0.95, 0.92, 0.85), 0.6))
	for k in range(4):
		_ms(Vector3(x0 + 0.15 + k * 0.1, 0.25, z0 + 0.3), Vector3(0.045, 0.045, 0.045), _matx([Color(0.9, 0.3, 0.1), Color(0.3, 0.6, 0.15)][k % 2], 0.6))
	# belső világítás (csak a hűtőben)
	var l := OmniLight3D.new()
	l.position = Vector3(x0 + w / 2.0, 1.0, z0 + 0.35)
	l.light_energy = 0.5
	l.omni_range = 0.55
	l.light_color = Color(0.95, 0.98, 1.0)
	add_child(l)
	# ajtó (Door: E-vel nyitható), zsanér jobb oldalt elöl
	var door := Door.new()
	door.label = "Hűtő"
	door.axis = "y"
	door.open_angle = 100.0
	door.position = Vector3(x0 + w, 0.0, z0 + d)
	add_child(door)
	_mb(Vector3(-w / 2.0, h / 2.0 + 0.01, 0.03), Vector3(w, h - 0.02, 0.06), white, false, Vector3.ZERO, door)
	_mb(Vector3(-w / 2.0, h / 2.0, -0.005), Vector3(w - 0.03, h - 0.06, 0.012), _matx(Color(0.4, 0.4, 0.42), 0.8), false, Vector3.ZERO, door)
	_mb(Vector3(-w / 2.0, h / 2.0, -0.013), Vector3(w - 0.09, h - 0.14, 0.006), inner, false, Vector3.ZERO, door)
	_mb(Vector3(-w + 0.05, 1.0, 0.085), Vector3(0.025, 0.3, 0.03), chrome, false, Vector3.ZERO, door)
	_mb(Vector3(-w / 2.0, 1.33, 0.062), Vector3(0.14, 0.03, 0.005), chrome, false, Vector3.ZERO, door)
	for by in [0.35, 0.7, 1.02]:
		_mb(Vector3(-w / 2.0, by, -0.05), Vector3(w - 0.12, 0.07, 0.07), _matx(Color(0.92, 0.95, 0.97, 0.6), 0.1), false, Vector3.ZERO, door)
	var bottles := [Color(0.2, 0.5, 0.2, 0.8), Color(0.55, 0.3, 0.1, 0.8), Color(0.9, 0.85, 0.3), Color(0.8, 0.2, 0.2)]
	for k in range(4):
		_mc(Vector3(-0.12 - k * 0.12, 0.47, -0.05), 0.03, 0.03, 0.22, _matx(bottles[k], 0.15), false, Vector3.ZERO, door)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.07)
	cs.shape = bs
	cs.position = Vector3(-w / 2.0, h / 2.0, 0.035)
	door.add_child(cs)

# ---------------------------------------------------------------------
#  Fürdőszoba (x 3.1..6.85): WC, zuhanyzó üvegajtóval, mosdó tükörrel, mosógép, csempe
# ---------------------------------------------------------------------
func _tile_strip(axis: String, face: float, a0: float, a1: float, y0: float, y1: float, mat: Material) -> void:
	if a1 - a0 < 0.01 or y1 - y0 < 0.01:
		return
	if axis == "x":
		_mb(Vector3((a0 + a1) / 2.0, (y0 + y1) / 2.0, face), Vector3(a1 - a0, y1 - y0, 0.012), mat)
	else:
		_mb(Vector3(face, (y0 + y1) / 2.0, (a0 + a1) / 2.0), Vector3(0.012, y1 - y0, a1 - a0), mat)

func _furnish_bathroom() -> void:
	var wall_t := _texmat("csempe", Color(0.92, 0.96, 1.0), 1.25, 0.15)
	var dark_t := _texmat("csempe", Color(0.25, 0.45, 0.65), 5.0, 0.15)
	var floor_t := _texmat("padlocsempe", Color.WHITE, 1.66, 0.3)
	var porc := _matx(Color(0.97, 0.97, 0.96), 0.12)
	var chrome := _matx(Color(0.88, 0.89, 0.9), 0.12, 1.0)
	var H := 1.6
	# padlócsempe
	_mb(Vector3(4.975, 0.04, 3.0), Vector3(3.75, 0.012, 5.7), floor_t)
	# falcsempe 1,6 m-ig (ablakok, ajtó kihagyva), a zuhany sarkában 2,1 m-ig
	_tile_strip("z", 3.107, 0.15, 2.5, 0.03, H, wall_t)
	_tile_strip("z", 3.107, 3.5, 5.85, 0.03, H, wall_t)
	_tile_strip("z", 3.107, 4.7, 5.85, H, 2.1, wall_t)
	_tile_strip("z", 6.843, 0.15, 2.0, 0.03, H, wall_t)
	_tile_strip("z", 6.843, 2.0, 3.6, 0.03, 1.2, wall_t)
	_tile_strip("z", 6.843, 3.6, 5.85, 0.03, H, wall_t)
	_tile_strip("x", 0.157, 3.1, 4.5, 0.03, H, wall_t)
	_tile_strip("x", 0.157, 4.5, 6.0, 0.03, 1.2, wall_t)
	_tile_strip("x", 0.157, 6.0, 6.85, 0.03, H, wall_t)
	_tile_strip("x", 5.843, 3.1, 5.6, 0.03, H, wall_t)
	_tile_strip("x", 5.843, 5.6, 6.6, 0.03, 0.9, wall_t)
	_tile_strip("x", 5.843, 6.6, 6.85, 0.03, H, wall_t)
	_tile_strip("x", 5.843, 3.1, 4.25, H, 2.1, wall_t)
	# díszcsík
	_tile_strip("z", 3.113, 0.15, 2.5, H - 0.06, H, dark_t)
	_tile_strip("z", 3.113, 3.5, 4.7, H - 0.06, H, dark_t)
	_tile_strip("z", 6.837, 0.15, 2.0, H - 0.06, H, dark_t)
	_tile_strip("z", 6.837, 3.6, 5.85, H - 0.06, H, dark_t)
	_tile_strip("x", 0.163, 3.1, 4.5, H - 0.06, H, dark_t)
	_tile_strip("x", 0.163, 6.0, 6.85, H - 0.06, H, dark_t)
	_tile_strip("x", 5.837, 4.25, 5.6, H - 0.06, H, dark_t)
	_tile_strip("x", 5.837, 6.6, 6.85, H - 0.06, H, dark_t)

	# --- zuhanyzó a bal elülső sarokban: x 3.11..4.2, z 4.75..5.84 ---
	_mb(Vector3(3.655, 0.08, 5.295), Vector3(1.09, 0.1, 1.09), porc, true)
	_mb(Vector3(3.655, 0.131, 5.295), Vector3(0.98, 0.004, 0.98), _matx(Color(0.9, 0.9, 0.9), 0.3))
	_mc(Vector3(3.655, 0.134, 5.295), 0.04, 0.04, 0.004, chrome)
	var glass := Color(0.75, 0.88, 0.95, 0.22)
	_mb(Vector3(4.2, 1.08, 5.3), Vector3(0.012, 1.9, 1.08), _matx(glass, 0.05), true)     # oldalfal
	_mb(Vector3(3.36, 1.08, 4.75), Vector3(0.5, 1.9, 0.012), _matx(glass, 0.05), true)    # fix elülső fal
	for e in [[4.2, 4.75], [4.2, 5.84], [3.11, 4.75]]:
		_mb(Vector3(e[0], 1.08, e[1]), Vector3(0.025, 1.9, 0.025), chrome)
	_mb(Vector3(4.2, 2.035, 5.3), Vector3(0.025, 0.02, 1.08), chrome)
	_mb(Vector3(3.655, 2.035, 4.75), Vector3(1.09, 0.02, 0.025), chrome)
	# nyitható üvegajtó
	var sd := Door.new()
	sd.label = "Zuhanykabin ajtó"
	sd.axis = "y"
	sd.open_angle = -95.0
	sd.position = Vector3(4.19, 0.14, 4.75)
	add_child(sd)
	_mb(Vector3(-0.29, 0.95, 0), Vector3(0.57, 1.88, 0.01), _matx(glass, 0.05), false, Vector3.ZERO, sd)
	_mb(Vector3(-0.54, 0.95, 0.025), Vector3(0.02, 0.35, 0.02), chrome, false, Vector3.ZERO, sd)
	var scs := CollisionShape3D.new()
	var sbs := BoxShape3D.new()
	sbs.size = Vector3(0.57, 1.88, 0.03)
	scs.shape = sbs
	scs.position = Vector3(-0.29, 0.95, 0)
	sd.add_child(scs)
	# zuhanycső, fej, csaptelep, polc samponnal
	_mc(Vector3(3.6, 1.45, 5.815), 0.012, 0.012, 0.9, chrome)
	_mb(Vector3(3.6, 1.9, 5.76), Vector3(0.025, 0.025, 0.11), chrome)
	_mc(Vector3(3.6, 1.88, 5.70), 0.07, 0.05, 0.03, chrome)
	_mb(Vector3(3.6, 1.05, 5.8), Vector3(0.16, 0.06, 0.06), chrome)
	for k in [-1.0, 1.0]:
		_mc(Vector3(3.6 + k * 0.1, 1.05, 5.78), 0.025, 0.025, 0.04, chrome, false, Vector3(90, 0, 0))
	_mb(Vector3(3.16, 1.25, 5.3), Vector3(0.1, 0.015, 0.3), chrome)
	_mc(Vector3(3.17, 1.33, 5.22), 0.03, 0.03, 0.16, _matx(Color(0.2, 0.55, 0.8), 0.3))
	_mc(Vector3(3.17, 1.32, 5.38), 0.03, 0.03, 0.14, _matx(Color(0.95, 0.75, 0.2), 0.3))
	_mb(Vector3(3.9, 0.05, 4.45), Vector3(0.7, 0.015, 0.45), _matx(Color(0.3, 0.5, 0.7), 0.95))   # fürdőszőnyeg

	# --- WC a hátsó falnál (lehajtható fedővel) ---
	var wx := 3.85
	_mb(Vector3(wx, 0.78, 0.3), Vector3(0.42, 0.36, 0.17), porc, true)          # tartály
	_mb(Vector3(wx, 0.97, 0.3), Vector3(0.44, 0.03, 0.19), porc)
	_mb(Vector3(wx, 0.99, 0.3), Vector3(0.06, 0.012, 0.04), chrome)
	_mc(Vector3(wx, 0.2, 0.52), 0.13, 0.11, 0.34, porc, true)                     # talp
	_ms(Vector3(wx, 0.33, 0.58), Vector3(0.19, 0.08, 0.25), porc)               # csésze
	_mb(Vector3(wx, 0.38, 0.5), Vector3(0.36, 0.06, 0.32), porc)
	_ms(Vector3(wx, 0.415, 0.6), Vector3(0.18, 0.015, 0.23), _matx(Color(0.98, 0.98, 0.98), 0.3))  # ülőke
	var lid := Door.new()
	lid.label = "WC fedél"
	lid.axis = "x"
	lid.open_angle = -100.0
	lid.position = Vector3(wx, 0.43, 0.4)
	add_child(lid)
	var lid_m := _ms(Vector3(0, 0.0, 0.21), Vector3(0.18, 0.014, 0.22), _matx(Color(0.99, 0.99, 0.99), 0.25), lid)
	lid_m.name = "fedel"
	var lcs := CollisionShape3D.new()
	var lbs := BoxShape3D.new()
	lbs.size = Vector3(0.36, 0.04, 0.42)
	lcs.shape = lbs
	lcs.position = Vector3(0, 0.0, 0.21)
	lid.add_child(lcs)
	# WC-papír tartó, kefe
	_mb(Vector3(3.13, 0.72, 0.75), Vector3(0.04, 0.02, 0.14), chrome)
	_mc(Vector3(3.2, 0.69, 0.75), 0.055, 0.055, 0.1, _matx(Color(0.99, 0.99, 0.98), 0.9), false, Vector3(90, 0, 0))
	_mc(Vector3(4.25, 0.17, 0.3), 0.05, 0.05, 0.25, _matx(Color(0.9, 0.9, 0.92), 0.3))
	# --- mosdó szekrénnyel, tükör, lámpa a keleti falnál ---
	_mb(Vector3(6.6, 0.42, 1.0), Vector3(0.46, 0.78, 0.7), _matx(Color(0.95, 0.95, 0.94), 0.4), true)
	_mb(Vector3(6.365, 0.42, 0.83), Vector3(0.012, 0.64, 0.32), _matx(Color(0.9, 0.9, 0.9), 0.4))
	_mb(Vector3(6.365, 0.42, 1.17), Vector3(0.012, 0.64, 0.32), _matx(Color(0.9, 0.9, 0.9), 0.4))
	_mb(Vector3(6.58, 0.86, 1.0), Vector3(0.5, 0.1, 0.72), porc)
	_ms(Vector3(6.56, 0.905, 1.0), Vector3(0.17, 0.012, 0.24), _matx(Color(0.82, 0.84, 0.86), 0.15))
	_mc(Vector3(6.78, 0.98, 1.0), 0.018, 0.022, 0.15, chrome)
	_mb(Vector3(6.71, 1.05, 1.0), Vector3(0.14, 0.025, 0.025), chrome)
	_mb(Vector3(6.835, 1.55, 1.0), Vector3(0.02, 0.7, 0.6), _matx(Color(0.5, 0.5, 0.52), 0.05))
	_mb(Vector3(6.82, 1.55, 1.0), Vector3(0.01, 0.66, 0.56), _matx(Color(0.85, 0.9, 0.95), 0.0, 1.0))   # tükör
	_mb(Vector3(6.78, 1.95, 1.0), Vector3(0.08, 0.06, 0.5), _matx(Color(1.0, 0.97, 0.9), 0.3, 0.0, 1.5))
	_mb(Vector3(6.75, 1.12, 1.0), Vector3(0.1, 0.015, 0.4), _matx(Color(0.9, 0.95, 1.0, 0.5), 0.05))
	_mc(Vector3(6.76, 1.17, 0.88), 0.025, 0.02, 0.09, _matx(Color(0.3, 0.7, 0.6), 0.3))
	_mc(Vector3(6.76, 1.17, 1.1), 0.02, 0.025, 0.12, _matx(Color(0.95, 0.6, 0.7), 0.3))
	# mosógép
	_mb(Vector3(6.55, 0.46, 4.75), Vector3(0.58, 0.86, 0.6), _matx(Color(0.96, 0.96, 0.96), 0.3), true)
	_mc(Vector3(6.255, 0.42, 4.75), 0.2, 0.2, 0.02, _matx(Color(0.75, 0.76, 0.78), 0.2, 0.8), false, Vector3(0, 0, 90), null, 24)
	_mc(Vector3(6.25, 0.42, 4.75), 0.15, 0.15, 0.02, _matx(Color(0.3, 0.35, 0.45, 0.7), 0.05), false, Vector3(0, 0, 90), null, 24)
	_mb(Vector3(6.255, 0.8, 4.75), Vector3(0.01, 0.1, 0.5), _matx(Color(0.85, 0.85, 0.87), 0.4))
	_mc(Vector3(6.25, 0.8, 4.9), 0.03, 0.03, 0.02, _matx(Color(0.4, 0.4, 0.42), 0.4), false, Vector3(0, 0, 90))
	# törölközőtartó (radiátor) törölközőkkel, szennyestartó
	for ty in [0.4, 0.6, 0.8, 1.0, 1.2]:
		_mc(Vector3(3.16, ty, 1.6), 0.012, 0.012, 0.5, chrome, false, Vector3(90, 0, 0))
	for tz in [1.35, 1.85]:
		_mc(Vector3(3.16, 0.8, tz), 0.015, 0.015, 0.85, chrome)
	_mb(Vector3(3.2, 1.05, 1.6), Vector3(0.03, 0.5, 0.4), _matx(Color(0.95, 0.55, 0.3), 0.95))
	_mb(Vector3(3.2, 0.6, 1.6), Vector3(0.03, 0.35, 0.4), _matx(Color(0.35, 0.6, 0.75), 0.95))
	_mc(Vector3(6.55, 0.25, 3.95), 0.17, 0.15, 0.45, _matx(Color(0.85, 0.75, 0.55), 0.9), true)
	_curtains("x", 0.18, 4.5, 6.0, 1.2, 2.1, Color(0.85, 0.92, 0.95))

# ---------------------------------------------------------------------
#  Tornác (pad, kinti asztal, székek) – a régi berendezés
# ---------------------------------------------------------------------
func _furnish_porch() -> void:
	_box(Vector3(-1.2, 0.42, 7.6), Vector3(1.4, 0.07, 0.45), BROWN)
	for lx in [-1.8, -0.6]:
		for lz in [7.42, 7.78]:
			_box(Vector3(lx, 0.20, lz), Vector3(0.07, 0.40, 0.07), BROWN.darkened(0.12))
	_deco(Vector3(-1.2, 0.68, 7.80), Vector3(1.4, 0.36, 0.05), BROWN)

	_box(Vector3(4.6, 0.76, 7.3), Vector3(1.0, 0.08, 1.0), BROWN)
	for lx in [4.15, 5.05]:
		for lz in [6.85, 7.75]:
			_box(Vector3(lx, 0.36, lz), Vector3(0.08, 0.72, 0.08), BROWN.darkened(0.12))
	_deco(Vector3(4.6, 0.805, 7.3), Vector3(0.9, 0.01, 0.9), Color(0.95, 0.9, 0.9))
	_deco(Vector3(4.6, 0.812, 7.3), Vector3(0.74, 0.006, 0.74), Color(0.98, 0.96, 0.94))
	for sx in [3.6, 5.6]:
		_chair(Vector3(sx, 0.03, 7.3), -90.0 if sx < 4.6 else 90.0, Color(0.4, 0.22, 0.1))
	# muskátlik cserépben a tornác szélén
	for px in [-6.4, -3.2, 2.2, 6.4]:
		_mc(Vector3(px, 0.17, 8.25), 0.14, 0.1, 0.25, _matx(Color(0.7, 0.35, 0.2), 0.9))
		_ms(Vector3(px, 0.4, 8.25), Vector3(0.2, 0.15, 0.2), _texmat("lomb", Color(0.25, 0.5, 0.2), 3.0))
		for k in range(5):
			_ms(Vector3(px + cos(k * 1.3) * 0.12, 0.5 + (k % 2) * 0.04, 8.25 + sin(k * 1.3) * 0.12), Vector3(0.05, 0.05, 0.05), _matx(Color(0.9, 0.12, 0.2), 0.8))

# =====================================================================
#  Balaton
# =====================================================================

func _build_lake() -> void:
	# víz
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.1, 0.55, 0.7, 0.8)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.08
	wm.metallic = 0.2
	pm.material = wm
	water.mesh = pm
	water.position = Vector3(0, -0.35, 1550)      # az északi széle z=50-nél, a part homokja alatt (ne látsszon a garázs aknájában)
	add_child(water)

	# távoli hegyek a túlparton
	for i in range(5):
		var h := 40.0 + float(i % 3) * 30.0
		_deco(Vector3(-1200.0 + i * 500.0, h / 2.0 - 0.35, 1400), Vector3(700, h, 120), Color(0.4, 0.5, 0.6))

	# stég
	_box(Vector3(0, 0.03, 66), Vector3(1.8, 0.1, 20), Color(0.5, 0.38, 0.25))
	for z in range(57, 77, 4):
		for x in [-0.8, 0.8]:
			_box(Vector3(x, -0.06, float(z)), Vector3(0.12, 1.12, 0.12), DARK_WOOD)

	# tábla az útnál
	_box(Vector3(3.2, 0.6, 52), Vector3(0.12, 1.2, 0.12), BROWN)
	_deco(Vector3(3.2, 1.1, 51.95), Vector3(1.4, 0.3, 0.05), Color(0.85, 0.8, 0.65))
	var lake_sign := Label3D.new()
	lake_sign.text = "BALATON"
	lake_sign.font_size = 64
	lake_sign.pixel_size = 0.004
	lake_sign.modulate = Color(0.1, 0.1, 0.1)
	lake_sign.position = Vector3(3.2, 1.1, 51.9)
	lake_sign.rotation.y = PI
	add_child(lake_sign)

	# fűzfák a parton
	var willows := [Vector3(-9, 0, 44), Vector3(8, 0, 48), Vector3(-14, 0, 54), Vector3(13, 0, 53),
		Vector3(-6, 0, 36), Vector3(10, 0, 38)]
	for i in range(willows.size()):
		_tree2(willows[i], "fuz", 1.1, 600 + i)

	_build_reeds()

func _build_reeds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var clumps := 70
	var per_clump := 12
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 1.8, 0.05)
	bm.material = _mat(Color(0.6, 0.62, 0.28))
	mm.mesh = bm
	mm.instance_count = clumps * per_clump
	var idx := 0
	for i in range(clumps):
		var cx := rng.randf_range(-40.0, 40.0)
		if absf(cx) < 4.0:
			cx = 4.0 + absf(cx) if cx >= 0.0 else -4.0 - absf(cx)
		var cz := rng.randf_range(53.5, 57.0)
		for j in range(per_clump):
			var s := rng.randf_range(0.7, 1.3)
			var pos := Vector3(cx + rng.randf_range(-0.6, 0.6), 0.9 * s, cz + rng.randf_range(-0.6, 0.6))
			var reed_basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, s, 1))
			mm.set_instance_transform(idx, Transform3D(reed_basis, pos))
			idx += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)

# =====================================================================
#  Az autó a garázsban (auto.glb)
#  Karosszéria: "Old Chevrolet Geo Metro" by Vintar, CC-BY-4.0
#  Hűtőventilátor: "Dual-flow Radiator" by Steven Samuel, CC-BY-4.0
#  https://sketchfab.com/3d-models/dual-flow-radiator-c636a988e9974ba28b2a4beb6679f589
#  https://sketchfab.com/3d-models/old-chevrolet-geo-metro-90c79ddc7c09406bb1be18858624d2c7
#  (fehérre festve, átméretezve, nyitható részekre bontva; beltér és motortér a saját Swiftből)
#  A korábbi saját ötajtós Swift a swift.glb-ben megmaradt.
# =====================================================================

func _spawn_swift() -> void:
	var path := "res://models/auto/auto.glb" if ResourceLoader.exists("res://models/auto/auto.glb") else "res://models/swift/swift.glb"
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("Nem sikerült betölteni a modellt: " + path)
		return
	# vezethető autó (vehicle.gd): fizika, kulcsos indítás, kormányzás
	var car := Jarmu.new()
	car.name = "Auto"
	car.position = CAR_ORIGIN + Vector3(0, 0.03, 0)
	car.rotation_degrees.y = 180.0          # az orra a garázskapu felé néz
	var model: Node3D = packed.instantiate()
	model.name = "Modell"
	car.add_child(model)
	_no_shadow_inner_shell(model)
	car.setup(model)                        # kerekek, kormány, pedálok, kulcs, mutatók, motorhang
	add_child(car)

	# ütközőtest: alsó karosszéria + utastér (kb. 3630 x 1600 x 1390 mm, tengelytáv kb. 2345 mm)
	var body := car
	# az utastér üreges (be lehet ülni), oldalt az ajtók zárják
	for spec in [[Vector3(0, 0.33, -0.105), Vector3(1.58, 0.18, 3.60)],     # padló
			[Vector3(0, 0.60, -1.36), Vector3(1.58, 0.60, 1.12)],          # motortér
			[Vector3(0, 0.62, 1.10), Vector3(1.58, 0.64, 1.22)],           # hátsó ülés + csomagtér
			[Vector3(0, 1.33, 0.25), Vector3(1.26, 0.10, 1.60)]]:          # tető
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[1]
		cs.shape = bs
		cs.position = spec[0]
		body.add_child(cs)

	# nyitható részek: csoportnév, felirat, zsanér, tengely, nyitási szög, ütköző közepe/mérete/dőlése
	_make_openable(car, model, "ajto_jobb", "Jobb ajtó", Vector3(0.79, 0.60, -0.79), "y", 70.0,
		Vector3(0.0, 0.0, 0.63), Vector3(0.08, 0.62, 1.24), 0.0)
	_make_openable(car, model, "ajto_bal", "Bal ajtó", Vector3(-0.79, 0.60, -0.79), "y", -70.0,
		Vector3(0.0, 0.0, 0.63), Vector3(0.08, 0.62, 1.24), 0.0)
	_make_openable(car, model, "motorhaztet", "Motorháztető", Vector3(0, 0.885, -0.80), "x", 62.0,
		Vector3(0, -0.17, -0.51), Vector3(1.36, 0.08, 1.06), -18.0)
	_make_openable(car, model, "csomagtarto_ajto", "Csomagtérajtó", Vector3(0, 1.36, 1.06), "x", -80.0,
		Vector3(0, -0.305, 0.28), Vector3(1.2, 0.08, 0.84), 47.7)
	_make_openable(car, model, "tanksapka", "Tanksapka", Vector3(-0.768, 0.795, 1.155), "y", -75.0,
		Vector3(-0.01, 0.0, 0.055), Vector3(0.03, 0.10, 0.11), 0.0)

	# vezetőülés: [E]-vel be lehet ülni (ha a bal ajtó nyitva van), [E]-vel ki
	var seat := StaticBody3D.new()
	seat.name = "Vezetoules"
	seat.position = Vector3(-0.36, 0.62, 0.12)
	seat.set_meta("car_seat", "Vezetőülés")
	seat.set_meta("seat_eye", Vector3(-0.36, 1.10, 0.20))
	seat.set_meta("seat_exit", Vector3(-1.25, 0.92, 0.15))
	seat.set_meta("door", car.get_node("Nyitható_ajto_bal"))
	var scs := CollisionShape3D.new()
	var sbs := BoxShape3D.new()
	sbs.size = Vector3(0.48, 0.5, 0.55)
	scs.shape = sbs
	seat.add_child(scs)
	car.add_child(seat)
	# ajtók, motorháztető, csomagtérajtó, kormány, műszerfal, ülések: leszerelhetők (karosszeria.gd)
	if car.szereles != null:
		car.szereles.karosszeria_epit(model)
	car.add_own_exceptions()

# A karosszérialemez (külső és belső oldala) nem vet árnyékot; helyette egy kicsit beljebb
# lévő láthatatlan "arnyek" héj adja az autó árnyékát. Így nem lesz pöttyös/csíkos a festés.
func _no_shadow_inner_shell(n: Node) -> void:
	if n is GeometryInstance3D:
		var nm := String(n.name)
		if nm.contains("kulsolemez") or nm.contains("belsolemez") or nm.contains("nincsarnyek"):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif nm.contains("arnyek"):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		elif nm.contains("karpit"):
			# a tetőkárpit és az oldalkárpitok mindkét oldalukkal árnyékolnak, hogy ne süssön be a nap a tetőn át
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	for c in n.get_children():
		_no_shadow_inner_shell(c)

func _make_openable(car: Node3D, model: Node3D, group: String, label: String, hinge: Vector3, axis: String,
		angle: float, col_pos: Vector3, col_size: Vector3, col_tilt_deg: float) -> void:
	var d := Door.new()
	d.name = "Nyitható_" + group
	d.label = label
	d.axis = axis
	d.open_angle = angle
	d.position = hinge
	car.add_child(d)
	for n in model.get_children():
		var nm := String(n.name)
		if nm == group or nm.begins_with(group + "__"):
			n.reparent(d, true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = col_size
	cs.shape = bs
	cs.position = col_pos
	cs.rotation_degrees.x = col_tilt_deg
	d.add_child(cs)


# =====================================================================
#  Nyári természetes háttérhang
# =====================================================================

func _start_nature_ambience() -> void:
	var audio_path := "res://sounds/ambient/nyari_termeszethang_minta.ogg"
	if not ResourceLoader.exists(audio_path):
		push_warning("Nem található a természet háttérhangja: " + audio_path)
		return

	var ambience := load(audio_path) as AudioStreamOggVorbis
	if ambience == null:
		push_warning("A természet háttérhangját nem sikerült betölteni.")
		return

	ambience.loop = true

	var audio_player := AudioStreamPlayer.new()
	audio_player.name = "NatureAmbience"
	audio_player.stream = ambience
	audio_player.volume_db = -12.0
	add_child(audio_player)
	audio_player.play()
