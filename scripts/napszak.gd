class_name Napszak
extends Node
# Napszakváltás: a játékidő telik (1 valós másodperc = SZORZO játékmásodperc), a nap
# keletről (+x) dél (+z, a Balaton felől) át nyugatra (-x) jár, éjjel a hold világít.
# Az eget, a környezeti fényt, a falórák mutatóit és a lámpákat ("lampak" csoport, kapcsol(be))
# ez vezérli. A main.gd _build_environment által létrehozott napot és eget használja.

const SZORZO := 24.0              # 1 játékóra = 2,5 valós perc, egy nap = 1 óra
const NAPKELTE := 5.25            # nyári Balaton: kb. 5:15 napkelte, 20:45 napnyugta
const NAPNYUGTA := 20.75
const LAMPA_BE := 19.75           # a ház lámpái ekkor kapcsolnak fel, és reggel ekkor le
const LAMPA_KI := 6.5

var ora := 9.0                    # játékidő órában (0..24)
var nap := 1

var _nap: DirectionalLight3D
var _hold: DirectionalLight3D
var _env: Environment
var _eg: ProceduralSkyMaterial
var _nap_energia := 1.3
var _amb := 0.7
var _orak: Array = []             # [kismutató, nagymutató]
var _lampak_be = null

# alap (nappali) égszínek: a ProceduralSkyMaterial alapértékei, hogy nappal ugyanúgy nézzen ki, mint eddig
var _nappal := {}
const ESTI := {"top": Color(0.22, 0.27, 0.45), "hor": Color(0.95, 0.55, 0.3), "gh": Color(0.55, 0.38, 0.3), "gb": Color(0.12, 0.1, 0.09)}
const EJJEL := {"top": Color(0.015, 0.025, 0.07), "hor": Color(0.06, 0.08, 0.14), "gh": Color(0.03, 0.04, 0.06), "gb": Color(0.01, 0.01, 0.015)}

func _ready() -> void:
	add_to_group("napszak")
	for c in get_parent().get_children():
		if c is DirectionalLight3D and _nap == null:
			_nap = c
		elif c is WorldEnvironment:
			_env = c.environment
	if _nap != null:
		_nap_energia = _nap.light_energy
		_hold = DirectionalLight3D.new()
		_hold.name = "Hold"
		_hold.light_color = Color(0.6, 0.7, 1.0)
		_hold.shadow_enabled = true
		_hold.directional_shadow_max_distance = 60.0
		_hold.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_hold.visible = false
		get_parent().add_child.call_deferred(_hold)
	if _env != null:
		_amb = _env.ambient_light_energy
		if _env.sky != null and _env.sky.sky_material is ProceduralSkyMaterial:
			_eg = _env.sky.sky_material
			_nappal = {"top": _eg.sky_top_color, "hor": _eg.sky_horizon_color,
				"gh": _eg.ground_horizon_color, "gb": _eg.ground_bottom_color}
	_frissit()

func _process(delta: float) -> void:
	ora += delta * SZORZO / 3600.0
	if ora >= 24.0:
		ora -= 24.0
		nap += 1
	_frissit()

# előretekerés (alvás, zuhany)
func ugrik(orak: float) -> void:
	ora += orak
	while ora >= 24.0:
		ora -= 24.0
		nap += 1
	_frissit()

func ido_szoveg() -> String:
	var perc := int(ora * 60.0) % 60
	return "%d:%02d" % [int(ora), perc]

# a nap magassága fokban (negatív: a horizont alatt)
func nap_magassag() -> float:
	return _nap_irany(ora).y

# ---------------------------------------------------------------- falóra

# mutatók egy falórára: kozep = a számlap közepe, normal = a számlapból kifelé
func ora_hozzaad(kozep: Vector3, normal: Vector3, sugar: float) -> void:
	var jobb := Vector3.UP.cross(normal).normalized()
	var b := Basis(jobb, Vector3.UP, normal)
	var o := Node3D.new()
	o.transform = Transform3D(b, kozep)
	get_parent().add_child.call_deferred(o)
	var fekete := StandardMaterial3D.new()
	fekete.albedo_color = Color(0.06, 0.06, 0.07)
	fekete.roughness = 0.5
	# 12 osztás
	for i in range(12):
		var t := Node3D.new()
		t.rotation.z = -TAU * i / 12.0
		o.add_child(t)
		var hosszu := i % 3 == 0
		_rud(t, Vector3(0, sugar * (0.86 if hosszu else 0.9), 0.002), Vector2(0.008 if hosszu else 0.005, sugar * (0.16 if hosszu else 0.09)), fekete)
	var kis := Node3D.new()
	kis.position.z = 0.006
	o.add_child(kis)
	_rud(kis, Vector3(0, sugar * 0.25, 0), Vector2(0.011, sugar * 0.6), fekete)
	var nagy := Node3D.new()
	nagy.position.z = 0.009
	o.add_child(nagy)
	_rud(nagy, Vector3(0, sugar * 0.36, 0), Vector2(0.007, sugar * 0.85), fekete)
	var tengely := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.009
	c.bottom_radius = 0.009
	c.height = 0.012
	tengely.mesh = c
	tengely.material_override = fekete
	tengely.rotation.x = PI / 2.0
	tengely.position.z = 0.008
	o.add_child(tengely)
	_orak.append([kis, nagy])

func _rud(szulo: Node3D, pos: Vector3, meret: Vector2, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(meret.x, meret.y, 0.003)
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	szulo.add_child(mi)

# ---------------------------------------------------------------- frissítés

# a nap felé mutató egységvektor; y = sin(magasság)
func _nap_irany(h: float) -> Vector3:
	var nappal := NAPNYUGTA - NAPKELTE
	var t := (h - NAPKELTE) / nappal                # 0 napkelte, 1 napnyugta
	var azim := lerpf(deg_to_rad(-25.0), PI + deg_to_rad(25.0), t)   # 0 = kelet (+x), PI/2 = dél (+z)
	# magasság: delelőn kb. 64°, éjjel a horizont alatt
	var mag := sin(t * PI) * deg_to_rad(64.0) if t >= 0.0 and t <= 1.0 else -sin(clampf(minf(absf(t), absf(t - 1.0)) * PI * 1.6, 0.0, PI / 2.0)) * deg_to_rad(40.0)
	return Vector3(cos(azim) * cos(mag), sin(mag), sin(azim) * cos(mag)).normalized()

func _frissit() -> void:
	var s := _nap_irany(ora)
	var mag := rad_to_deg(asin(s.y))
	# nap: alacsonyan narancssárga, a horizont alatt kialszik
	var nap_k := clampf((mag + 2.0) / 12.0, 0.0, 1.0)
	var hold_k := clampf((-mag - 4.0) / 10.0, 0.0, 1.0)
	if _nap != null:
		_nap.visible = nap_k > 0.0
		if nap_k > 0.0:
			_nap.global_basis = Basis.looking_at(-s, Vector3.UP if absf(s.y) < 0.99 else Vector3.FORWARD)
		_nap.light_energy = _nap_energia * nap_k
		var meleg := clampf(mag / 25.0, 0.0, 1.0)
		_nap.light_color = Color(1.0, 0.62, 0.35).lerp(Color(1.0, 0.98, 0.95), meleg)
	if _hold != null:
		_hold.visible = hold_k > 0.0 and not _nap.visible
		if _hold.visible:
			# a hold a nappal szemközt, kicsit magasabban
			var hd := Vector3(-s.x, maxf(0.35, -s.y), -s.z).normalized()
			_hold.global_basis = Basis.looking_at(-hd, Vector3.UP)
		_hold.light_energy = 0.2 * hold_k
	# ég és környezeti fény
	var nappali := clampf((mag - 2.0) / 18.0, 0.0, 1.0)      # 1 = teljes nappal
	var szurkulet := clampf((mag + 10.0) / 12.0, 0.0, 1.0)  # 0 = éjjel
	if _eg != null and not _nappal.is_empty():
		for k in ["top", "hor", "gh", "gb"]:
			var c: Color = (EJJEL[k] as Color).lerp(ESTI[k], szurkulet).lerp(_nappal[k], nappali)
			match k:
				"top": _eg.sky_top_color = c
				"hor": _eg.sky_horizon_color = c
				"gh": _eg.ground_horizon_color = c
				"gb": _eg.ground_bottom_color = c
	if _env != null:
		_env.ambient_light_energy = lerpf(0.08, lerpf(0.25, _amb, nappali), szurkulet)
	# falórák
	for o in _orak:
		var perc := fmod(ora, 1.0) * 60.0
		(o[0] as Node3D).rotation.z = -TAU * fmod(ora, 12.0) / 12.0
		(o[1] as Node3D).rotation.z = -TAU * perc / 60.0
	# lámpák (a grafikai rész Lampa osztálya: "lampak" csoport, kapcsol(be))
	var kell_be := ora >= LAMPA_BE or ora < LAMPA_KI
	if kell_be != _lampak_be:
		_lampak_be = kell_be
		for l in get_tree().get_nodes_in_group("lampak"):
			if l.has_method("kapcsol"):
				l.kapcsol(kell_be)
