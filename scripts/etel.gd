class_name Etel
extends CarPart
# Felvehető étel / ital (tojás, debreceni, szalonna, tej, sör). [E]-vel felveszed,
# kézben tartva [Bal klikk]-kel eszel / iszol belőle egy adagot (ld. player.gd: _fogyaszt).
# A nyers étel a bekapcsolt gázégőn (a serpenyőben) megsül: haztartas.gd jelöli az égőket ("gazegok" csoport).

const SUTES_IDO := {"tojas": 18.0, "virsli": 25.0, "szalonna": 22.0}   # valós másodperc a lángon

var fajta := ""
var adag := 1
var sult := 0.0                  # 0 = nyers, 1 = kész, 2.5 felett odaégett
var _nyers_resz: Node3D          # a nyers alak (tojásnál a héj)
var _sult_resz: Node3D           # a megsült alak (tojásnál a tükörtojás)
var _szinezett: Array = []       # [anyag, nyers szín, sült szín]
var _gaz: Array = []             # az égők (Node3D, meta "eg": bool)

static func uj(f: String) -> Etel:
	var e := Etel.new()
	e.fajta = f
	e._build()
	return e

func _ready() -> void:
	add_to_group("etelek")
	var uveg := fajta == "ures_uveg" or fajta == "sor"
	set_physics_process(SUTES_IDO.has(fajta) or uveg)
	if uveg:
		# az üveg hangja, ha földet ér / nekiütődik valaminek
		contact_monitor = true
		max_contacts_reported = 4
		body_entered.connect(_koppan)

const KOPPAN_HANG := "res://sounds/sor/uveg_koppan.ogg"
var _seb := 0.0                  # az előző fizikai lépés sebessége (az ütközés erejéhez)
var _koppan_ido := 0
var _hang3d: AudioStreamPlayer3D

func _koppan(_mivel: Node) -> void:
	var most := Time.get_ticks_msec()
	if _seb < 0.7 or most - _koppan_ido < 120 or not ResourceLoader.exists(KOPPAN_HANG):
		return
	_koppan_ido = most
	if _hang3d == null:
		_hang3d = AudioStreamPlayer3D.new()
		_hang3d.stream = load(KOPPAN_HANG)
		_hang3d.unit_size = 3.0
		add_child(_hang3d)
	_hang3d.volume_db = linear_to_db(clampf(_seb / 5.0, 0.15, 1.0)) + 2.0
	_hang3d.pitch_scale = randf_range(0.88, 1.15)
	_hang3d.play()

func _build() -> void:
	part_id = "etel_" + fajta
	match fajta:
		"tojas":
			part_name = "Tojás (nyers)"
			_nyers_resz = Node3D.new()
			add_child(_nyers_resz)
			_gomb(Vector3.ZERO, Vector3(0.021, 0.028, 0.021), _anyag(Color(0.93, 0.85, 0.72), 0.6), _nyers_resz)
			_sult_resz = Node3D.new()
			_sult_resz.visible = false
			add_child(_sult_resz)
			_henger(Vector3(0, -0.022, 0), 0.055, 0.006, _anyag(Color(0.98, 0.97, 0.93), 0.5), _sult_resz)
			_gomb(Vector3(0.008, -0.016, 0.004), Vector3(0.019, 0.009, 0.019), _anyag(Color(1.0, 0.68, 0.08), 0.3), _sult_resz)
			_utkozo(Vector3(0.045, 0.05, 0.045))
			adag = 1
			mass = 0.06
		"virsli":
			part_name = "Debreceni virsli (4 pár)"
			var t := _anyag(Color(0.92, 0.9, 0.85), 0.8)
			_doboz(Vector3(0, -0.012, 0), Vector3(0.2, 0.006, 0.1), t)
			var m := _anyag(Color(0.78, 0.36, 0.26), 0.45)
			_szinezett.append([m, m.albedo_color, Color(0.45, 0.2, 0.1)])
			for k in range(4):
				var r := MeshInstance3D.new()
				var c := CapsuleMesh.new()
				c.radius = 0.011
				c.height = 0.19
				r.mesh = c
				r.material_override = m
				r.rotation_degrees = Vector3(0, 0, 90)
				r.position = Vector3(0, 0.002, -0.034 + k * 0.023)
				add_child(r)
			# átlátszó fólia és címke
			_doboz(Vector3(0, 0.004, 0), Vector3(0.205, 0.03, 0.105), _anyag(Color(0.95, 0.95, 1.0, 0.18), 0.1))
			_felirat("DEBRECENI", Vector3(0, 0.0195, 0.0), Color(0.75, 0.1, 0.1), 0.03, -90.0)
			_utkozo(Vector3(0.2, 0.035, 0.1))
			adag = 4
			mass = 0.4
		"szalonna":
			part_name = "Füstölt szalonna"
			var fat := _anyag(Color(0.95, 0.9, 0.82), 0.6)
			var hus := _anyag(Color(0.72, 0.32, 0.26), 0.6)
			var bor := _anyag(Color(0.55, 0.32, 0.14), 0.5)
			_szinezett.append([fat, fat.albedo_color, Color(0.85, 0.6, 0.3)])
			_szinezett.append([hus, hus.albedo_color, Color(0.5, 0.2, 0.1)])
			_szinezett.append([bor, bor.albedo_color, Color(0.3, 0.15, 0.06)])
			_doboz(Vector3(0, -0.012, 0), Vector3(0.15, 0.025, 0.07), fat)
			_doboz(Vector3(0, 0.006, 0), Vector3(0.15, 0.012, 0.07), hus)
			_doboz(Vector3(0, 0.017, 0), Vector3(0.15, 0.01, 0.07), fat)
			_doboz(Vector3(0, 0.025, 0), Vector3(0.152, 0.006, 0.072), bor)
			_utkozo(Vector3(0.15, 0.056, 0.07))
			adag = 4
			mass = 0.5
		"tej":
			part_name = "Tej (1 liter)"
			_doboz(Vector3(0, 0, 0), Vector3(0.07, 0.19, 0.07), _anyag(Color(0.97, 0.97, 0.98), 0.6))
			_doboz(Vector3(0, 0.055, 0), Vector3(0.072, 0.05, 0.072), _anyag(Color(0.2, 0.42, 0.82), 0.6))
			var teto := MeshInstance3D.new()
			var p := PrismMesh.new()
			p.size = Vector3(0.07, 0.035, 0.07)
			teto.mesh = p
			teto.material_override = _anyag(Color(0.97, 0.97, 0.98), 0.6)
			teto.position = Vector3(0, 0.1125, 0)
			add_child(teto)
			_henger(Vector3(0.018, 0.12, 0.0), 0.009, 0.012, _anyag(Color(0.2, 0.42, 0.82), 0.4))
			_felirat("TEJ 2,8%", Vector3(0, -0.02, 0.0365), Color(0.15, 0.3, 0.7), 0.015)
			_utkozo(Vector3(0.07, 0.23, 0.07), Vector3(0, 0.015, 0))
			adag = 4
			mass = 1.05
		"sor":
			part_name = "Sör (0,5 l)"
			_uveg(true)
			adag = 3
			mass = 0.85
		"ures_uveg":
			part_name = "Üres sörösüveg"
			_uveg(false)
			adag = 0
			mass = 0.35

# barna sörösüveg (a talpa a saját y = -0.125-nél)
func _uveg(cimkes: bool) -> void:
	var g := _anyag(Color(0.32, 0.17, 0.05, 0.92), 0.1)
	g.metallic_specular = 0.8
	_henger(Vector3(0, -0.045, 0), 0.034, 0.16, g)
	var v := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.014
	c.bottom_radius = 0.034
	c.height = 0.05
	v.mesh = c
	v.material_override = g
	v.position = Vector3(0, 0.06, 0)
	add_child(v)
	_henger(Vector3(0, 0.105, 0), 0.014, 0.04, g)
	if cimkes:
		_henger(Vector3(0, 0.127, 0), 0.016, 0.006, _anyag(Color(0.85, 0.7, 0.2), 0.3, 0.8))   # kupak
		_henger(Vector3(0, -0.06, 0), 0.0345, 0.07, _anyag(Color(0.93, 0.86, 0.55), 0.7))      # címke
		_felirat("Balatoni\nvilágos", Vector3(0, -0.06, 0.0349), Color(0.6, 0.08, 0.06), 0.013)
	_utkozo(Vector3(0.068, 0.25, 0.068))

# ---------------------------------------------------------------- használat

# a kézben tartott ételre kiírt segítség
func fogyaszt_szoveg() -> String:
	if fajta == "ures_uveg":
		return "(üres)"
	if fajta == "tojas" and sult < 1.0:
		return "(nyersen nem eszed meg: süsd meg a serpenyőben)"
	var ige := "Iszol" if fajta in ["tej", "sor"] else "Eszel"
	var s := "[Bal klikk] %s belőle" % ige if adag > 1 else "[Bal klikk] %s" % ("Megiszod" if ige == "Iszol" else "Megeszed")
	if SUTES_IDO.has(fajta) and sult < 1.0 and fajta != "tojas":
		s += "   (nyers: a serpenyőben megsütheted)"
	return s

# egy adag elfogyasztása; true, ha elfogyott (a hívó eltünteti)
func fogyaszt(e: Eletmod, jatekos) -> bool:
	if fajta == "ures_uveg" or e == null:
		return false
	if fajta == "tojas" and sult < 1.0:
		jatekos._uzen("Nyers tojást nem eszel: tedd a serpenyőbe, és gyújtsd be alatta a gázt", 3.0)
		return false
	var egett := sult > 2.5
	var sutve := sult >= 1.0
	match fajta:
		"tojas":
			e.eszik(14.0 if not egett else 6.0, -2.0)
			jatekos._uzen("Megetted a tükörtojást" if not egett else "Megetted az odaégett tojást... pfuj")
		"virsli":
			e.eszik(13.0 if sutve and not egett else (9.0 if not egett else 5.0), -1.0)
			jatekos._uzen("Megettél egy pár %sdebrecenit" % ("sült " if sutve else "hideg "))
		"szalonna":
			e.eszik(13.0 if sutve and not egett else (9.0 if not egett else 5.0), 3.0)
			jatekos._uzen("Ettél egy kis %sszalonnát" % ("sült " if sutve else ""))
		"tej":
			e.iszik(15.0, 7.0)
			e.eszik(4.0, 0.0)
			jatekos._uzen("Ittál a tejből")
		"sor":
			e.iszik(10.0, 12.0)
			e.eszik(2.0, 0.0)
			e.ittas += 9.0
			e.stressz = maxf(0.0, e.stressz - 3.0)
			jatekos._uzen("Kortyoltál a sörből")
	adag -= 1
	if adag > 0:
		return false
	if fajta == "sor":
		# az üveg megmarad: üres üveg lesz belőle (a kézben marad)
		for ch in get_children():
			ch.queue_free()
		fajta = "ures_uveg"
		_build()
		return false
	return true

# ---------------------------------------------------------------- sütés

func _physics_process(delta: float) -> void:
	_seb = linear_velocity.length()
	if not SUTES_IDO.has(fajta) or freeze:
		return
	if _gaz.is_empty():
		_gaz = get_tree().get_nodes_in_group("gazegok")
	for g in _gaz:
		if not g.get_meta("eg", false):
			continue
		var d: Vector3 = global_position - (g as Node3D).global_position
		if Vector2(d.x, d.z).length() < 0.13 and d.y > -0.06 and d.y < 0.2:
			var regi := sult
			sult += delta / SUTES_IDO[fajta]
			if regi < 1.0 and sult >= 1.0:
				_megsult()
			elif regi < 2.5 and sult >= 2.5:
				_odaeg()
			else:
				_szinez()
			break

func _szinez() -> void:
	var t := clampf(sult, 0.0, 1.0)
	for s in _szinezett:
		(s[0] as StandardMaterial3D).albedo_color = (s[1] as Color).lerp(s[2], t)

func _megsult() -> void:
	_szinez()
	match fajta:
		"tojas":
			part_name = "Tükörtojás"
			_nyers_resz.visible = false
			_sult_resz.visible = true
		"virsli":
			part_name = "Sült debreceni (%d pár)" % adag
		"szalonna":
			part_name = "Sült szalonna"

func _odaeg() -> void:
	part_name = "Odaégett " + part_name.to_lower()
	for s in _szinezett:
		(s[0] as StandardMaterial3D).albedo_color = Color(0.12, 0.08, 0.05)
	if fajta == "tojas":
		for mi in _sult_resz.get_children():
			(mi as MeshInstance3D).material_override = _anyag(Color(0.25, 0.17, 0.1), 0.8)

# ---------------------------------------------------------------- segédek

func _anyag(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _doboz(pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	add_child(mi)

func _henger(pos: Vector3, r: float, h: float, m: Material, szulo: Node = null) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	(szulo if szulo != null else self).add_child(mi)

func _gomb(pos: Vector3, r: Vector3, m: Material, szulo: Node = null) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	mi.mesh = s
	mi.scale = r
	mi.material_override = m
	mi.position = pos
	(szulo if szulo != null else self).add_child(mi)

func _felirat(t: String, pos: Vector3, c: Color, meret: float, dontes := 0.0) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = meret / 64.0
	l.modulate = c
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees.x = dontes
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(l)

func _utkozo(size: Vector3, pos := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	add_child(cs)
