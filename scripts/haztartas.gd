class_name Haztartas
extends Node3D
# A ház használható dolgai (a látványt a main.gd építi, ez csak hozzáadja a működést):
#   hűtő tartalma (6 tojás, debreceni, tej, szalonna) és polcai, sörös rekesz a konyhapulton,
#   gáztűzhely (4 égő + sütő, gombokkal, serpenyő), ágy (alvás), zuhany, csapok (ivás), falórák.
# Az [E]-vel használható pontok Hasznalhato területek (a játékos sugara eléri őket, de nem ütközöl beléjük).

const HUTO_X0 := -1.88            # main.gd: _fridge(-1.88, 0.17)
const HUTO_Z0 := 0.17

var eletmod: Eletmod
var napszak: Napszak

func _ready() -> void:
	for c in get_parent().get_children():
		if c is Eletmod:
			eletmod = c
		elif c is Napszak:
			napszak = c
	_huto()
	_sorosrekesz(Vector3(-0.68, 0.905, 0.45))
	_tuzhely()
	_agy()
	_zuhany()
	_csapok.call_deferred()
	if napszak != null:
		napszak.ora_hozzaad(Vector3(2.855, 2.0, 4.6), Vector3(-1, 0, 0), 0.13)     # konyha
		napszak.ora_hozzaad(Vector3(-2.136, 2.15, 1.45), Vector3(-1, 0, 0), 0.12)  # szoba

# ---------------------------------------------------------------- hűtő

func _huto() -> void:
	var x0 := HUTO_X0
	var z0 := HUTO_Z0
	# a két üvegpolc ütközője (a main.gd-ben csak látvány), hogy a visszatett étel ne essen át
	for sy in [0.5, 0.82]:
		_utkozo(Vector3(x0 + 0.31, sy, z0 + 0.27), Vector3(0.53, 0.01, 0.42))
	_utkozo(Vector3(x0 + 0.31, 0.355, z0 + 0.3), Vector3(0.52, 0.01, 0.45))   # a zöldséges fiók teteje
	# felső polc: tojástartó 6 tojással, mellette a debreceni
	var karton := _anyag(Color(0.72, 0.64, 0.5), 0.95)
	var tx := x0 + 0.19
	var tz := z0 + 0.3
	_doboz(Vector3(tx, 0.832, tz), Vector3(0.16, 0.014, 0.11), karton)
	for i in range(3):
		for j in range(2):
			var p := Vector3(tx - 0.05 + i * 0.05, 0.0, tz - 0.026 + j * 0.052)
			_doboz(Vector3(p.x, 0.845, p.z), Vector3(0.044, 0.012, 0.044), karton)
			_etel("tojas", Vector3(p.x, 0.866, p.z), randf() * 40.0)
	_etel("virsli", Vector3(x0 + 0.42, 0.845, z0 + 0.26), 90.0)
	# alsó polc: tej, szalonna
	_etel("tej", Vector3(x0 + 0.13, 0.607, z0 + 0.22), 15.0)
	_etel("szalonna", Vector3(x0 + 0.37, 0.535, z0 + 0.28), -10.0)

func _etel(f: String, pos: Vector3, forg: float) -> Etel:
	var e := Etel.uj(f)
	e.position = pos
	e.rotation_degrees.y = forg
	e.freeze = true
	get_parent().add_child.call_deferred(e)
	return e

# ---------------------------------------------------------------- sörös rekesz (20 üveg)

func _sorosrekesz(alj: Vector3) -> void:
	var w := 0.43
	var d := 0.33
	var h := 0.21                    # az üvegek nyaka kilóg a rekeszből
	var zold := _anyag(Color(0.12, 0.38, 0.16), 0.55)
	var sotet := _anyag(Color(0.07, 0.22, 0.09), 0.6)
	var k := StaticBody3D.new()
	k.position = alj
	k.rotation_degrees.y = 4.0
	add_child(k)
	_doboz(Vector3(0, 0.006, 0), Vector3(w, 0.012, d), zold, k, true)
	for s in [-1.0, 1.0]:
		_doboz(Vector3(s * (w / 2.0 - 0.006), h / 2.0, 0), Vector3(0.012, h, d), zold, k, true)
		_doboz(Vector3(0, h / 2.0, s * (d / 2.0 - 0.006)), Vector3(w, h, 0.012), zold, k, true)
		# fogantyú-nyílás a rövid oldalakon, bordák a hosszú oldalakon
		_doboz(Vector3(s * (w / 2.0 - 0.0), h - 0.04, 0), Vector3(0.004, 0.035, 0.12), sotet, k)
		for b in range(5):
			_doboz(Vector3(-0.16 + b * 0.08, h * 0.45, s * (d / 2.0 + 0.002)), Vector3(0.012, h * 0.7, 0.004), sotet, k)
	# belső rácsok (csak látvány)
	for i in range(1, 5):
		_doboz(Vector3(-w / 2.0 + i * w / 5.0, 0.09, 0), Vector3(0.004, 0.16, d - 0.02), zold, k)
	for j in range(1, 4):
		_doboz(Vector3(0, 0.09, -d / 2.0 + j * d / 4.0), Vector3(w - 0.02, 0.16, 0.004), zold, k)
	# üvegek: a talpuk a rekesz alján
	for i in range(5):
		for j in range(4):
			var bw := w - 0.024           # a falakon belül
			var bd := d - 0.024
			var lp := Vector3(-bw / 2.0 + (i + 0.5) * bw / 5.0, 0.012 + 0.125, -bd / 2.0 + (j + 0.5) * bd / 4.0)
			var e := Etel.uj("sor")
			e.freeze = true
			e.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(randf() * 360.0)), k.transform * lp)
			get_parent().add_child.call_deferred(e)

# ---------------------------------------------------------------- gáztűzhely

func _tuzhely() -> void:
	# égők a main.gd szerint: x 0.0 / 0.3, z 0.33 (hátsó) / 0.6 (első); gombok: x -0.07 + k*0.11, y 0.76, z 0.775
	var egok := [["bal hátsó égő", Vector3(0.0, 0.9, 0.33)], ["bal első égő", Vector3(0.0, 0.9, 0.6)],
		["jobb hátsó égő", Vector3(0.3, 0.9, 0.33)], ["jobb első égő", Vector3(0.3, 0.9, 0.6)], ["sütő", Vector3(0.15, 0.42, 0.47)]]
	for k in range(5):
		var eg := Node3D.new()
		eg.name = "Gazego%d" % k
		eg.position = egok[k][1]
		eg.set_meta("eg", false)
		add_child(eg)
		if k < 4:
			eg.add_to_group("gazegok")
			_lang(eg)
		else:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.6, 0.3)
			l.light_energy = 0.6
			l.omni_range = 0.45
			l.visible = false
			eg.add_child(l)
			_doboz(Vector3(0, 0, 0.3), Vector3(0.34, 0.2, 0.004), _anyag(Color(1.0, 0.55, 0.2, 0.35), 0.2, 1.2), eg).visible = false
		# a gomb jelzővonala (elfordul, ha ég)
		var gomb_poz := Vector3(-0.07 + k * 0.11, 0.76, 0.79)
		var jel := Node3D.new()
		jel.position = gomb_poz
		add_child(jel)
		_doboz(Vector3(0, 0.008, 0), Vector3(0.004, 0.016, 0.003), _anyag(Color(0.95, 0.95, 0.95), 0.5), jel)
		var nev: String = egok[k][0]
		var h := Hasznalhato.uj(gomb_poz, Vector3(0.06, 0.06, 0.06))
		h.szoveg = func(): return "[E] %s: %s" % ["Elzár" if eg.get_meta("eg") else "Begyújt", nev]
		h.hasznal_fv = func(): _gaz_valt(eg, jel)
		add_child(h)
	# serpenyő a jobb első égőn
	_serpenyo(Vector3(0.3, 0.902, 0.6))

func _gaz_valt(eg: Node3D, jel: Node3D) -> void:
	var be: bool = not eg.get_meta("eg")
	eg.set_meta("eg", be)
	jel.rotation.z = -PI / 2.0 if be else 0.0
	for c in eg.get_children():
		(c as Node3D).visible = be

# kék gázláng gyűrű (lobog) + halvány fény
func _lang(eg: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.5, 1.0, 0.75)
	m.emission_enabled = true
	m.emission = Color(0.25, 0.45, 1.0)
	m.emission_energy_multiplier = 3.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var langok := Node3D.new()
	langok.visible = false
	eg.add_child(langok)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.006
	cm.height = 0.022
	cm.radial_segments = 6
	for i in range(14):
		var a := TAU * i / 14.0
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(cos(a) * 0.04, 0.008, sin(a) * 0.04)
		mi.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
		langok.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 0.6, 1.0)
	l.light_energy = 0.25
	l.omni_range = 0.5
	l.visible = false
	eg.add_child(l)
	var tw := langok.create_tween().set_loops()
	tw.tween_property(langok, "scale", Vector3(1.0, 1.25, 1.0), 0.09)
	tw.tween_property(langok, "scale", Vector3(1.0, 0.85, 1.0), 0.11)

func _serpenyo(alj: Vector3) -> void:
	var fem := _anyag(Color(0.13, 0.13, 0.14), 0.45, 0.6)
	fem.cull_mode = BaseMaterial3D.CULL_DISABLED
	var s := StaticBody3D.new()
	s.position = alj
	add_child(s)
	var r := 0.12
	var fal := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r - 0.015
	c.height = 0.045
	c.cap_top = false
	c.radial_segments = 28
	fal.mesh = c
	fal.material_override = fem
	fal.position.y = 0.0225
	s.add_child(fal)
	_doboz(Vector3(r + 0.09, 0.035, 0), Vector3(0.18, 0.012, 0.028), _anyag(Color(0.08, 0.06, 0.05), 0.6), s)   # nyél
	_utkozo(Vector3(0, 0.004, 0), Vector3(0.21, 0.008, 0.21), s)
	for a in range(4):
		var b := Basis(Vector3.UP, a * PI / 2.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.22, 0.02, 0.01)     # alacsony fal: a benne sülő étel felülről jól célozható
		cs.shape = bs
		cs.transform = Transform3D(b, b * Vector3(0, 0.01, r - 0.005))
		s.add_child(cs)

# ---------------------------------------------------------------- ágy, zuhany, csap

func _agy() -> void:
	# main.gd: franciaágy x -6.85..-4.75, z 3.95..5.55, matrac teteje kb. 0.6
	var h := Hasznalhato.uj(Vector3(-5.75, 0.68, 4.75), Vector3(1.9, 0.18, 1.45))
	h.szoveg = func(): return "[E] Lefekszel aludni   (fáradtság: %d%%)" % int(eletmod.faradtsag) if eletmod else ""
	h.hasznal_fv = func():
		if eletmod == null:
			return
		if eletmod.faradtsag < 25.0:
			_uzen("Nem vagy álmos")
		else:
			eletmod.alszik_most(true)
	add_child(h)

var _zuhany_viz: CPUParticles3D

func _zuhany() -> void:
	# main.gd: zuhanyzó x 3.11..4.2, z 4.75..5.84, a fej (3.6, 1.88, 5.70)
	_zuhany_viz = _vizsugar(Vector3(3.6, 1.86, 5.69), Vector3(0, -1, -0.15), 0.35, 26.0, 300)
	var h := Hasznalhato.uj(Vector3(3.66, 1.0, 5.3), Vector3(0.85, 1.5, 0.85))
	h.szoveg = func(): return "[E] Zuhanyzás   (kosz: %d%%)" % int(eletmod.kosz) if eletmod else ""
	h.hasznal_fv = func():
		if eletmod != null:
			eletmod.zuhanyoz(_zuhany_viz)
	add_child(h)

# ha a grafikai rész csapjai (Csap, "csapok" csoport) megvannak, azokból iszol ([Bal klikk], player.gd);
# különben itt jön létre egy-egy ivóhely a két csapnál
func _csapok() -> void:
	if not get_tree().get_nodes_in_group("csapok").is_empty():
		return
	for p in [[Vector3(1.12, 0.99, 0.26), Vector3(1.12, 1.02, 0.2), "konyhai csap"], [Vector3(6.72, 1.0, 1.0), Vector3(6.66, 1.04, 1.0), "mosdó csap"]]:
		var sugar := _vizsugar(p[1], Vector3.DOWN, 0.0, 0.0, 60)
		var h := Hasznalhato.uj(p[0], Vector3(0.14, 0.14, 0.18))
		h.szoveg = func(): return "[E] Iszol a csapból (%s)" % p[2]
		h.hasznal_fv = func():
			sugar.emitting = true
			get_tree().create_timer(1.5).timeout.connect(func(): sugar.emitting = false)
			ivas_csapbol()
		add_child(h)

func ivas_csapbol() -> void:
	if eletmod != null:
		eletmod.iszik(20.0, 8.0)
		_uzen("Ittál egy jót a csapból")

func _vizsugar(pos: Vector3, irany: Vector3, szoras_r: float, szoras: float, db: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = false
	p.amount = db
	p.lifetime = 0.6
	p.direction = irany
	p.spread = szoras
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, -9.8, 0)
	if szoras_r > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.05
	var sm := SphereMesh.new()
	sm.radius = 0.005
	sm.height = 0.02
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.88, 1.0, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	sm.material = m
	p.mesh = sm
	add_child(p)
	return p

func _uzen(t: String) -> void:
	if eletmod != null and eletmod.jatekos != null:
		eletmod.jatekos._uzen(t, 2.0)

# ---------------------------------------------------------------- segédek

func _anyag(c: Color, rough: float, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	return m

func _doboz(pos: Vector3, size: Vector3, m: Material, szulo: Node = null, utkozik := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	(szulo if szulo != null else self).add_child(mi)
	if utkozik:
		_utkozo(pos, size, szulo)
	return mi

# láthatatlan ütköző (StaticBody3D a szülőben, vagy egy új testben)
func _utkozo(pos: Vector3, size: Vector3, szulo: Node = null) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	if szulo is CollisionObject3D:
		szulo.add_child(cs)
	else:
		var b := StaticBody3D.new()
		b.add_child(cs)
		add_child(b)
