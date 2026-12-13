class_name Eletmod
extends Node
# A játékos szükségletei (0 = minden rendben, 100 = elviselhetetlen):
#   éhség, szomjúság, pisilés (vizelési inger), fáradtság, kosz.
# Az idő a játékidő szerint telik (napszak.gd). [P] nyomva tartva: pisilés.
# Ha az éhség vagy a szomjúság eléri a 100-at, elájulsz; ha a fáradtság, ott helyben elalszol;
# ha a pisilés, bepisilsz. A HUD jobb alul mutatja az értékeket.

# növekedés játékóránként (ébren)
const NO_EHSEG := 5.0
const NO_SZOMJ := 7.0
const NO_HUGY := 5.0
const NO_FARAD := 5.5
const NO_KOSZ := 2.5
const PISI_SEB := 22.0            # ennyit csökken a pisilés valós másodpercenként, amíg [P]-t nyomod
const WC_POZ := Vector3(3.85, 0.4, 0.55)

var ehseg := 20.0
var szomjusag := 20.0
var hugy := 25.0
var faradtsag := 15.0
var kosz := 5.0
var ittas := 0.0                  # sörtől; óránként csökken, kicsit dülöngél tőle a kamera

var napszak: Napszak
var jatekos: Player
var alszik := false               # alvás / zuhany / ájulás alatt (elsötétített kép)

var _sorok := {}                  # név -> [kitöltő ColorRect, százalék Label]
var _sotet: ColorRect
var _sotet_felirat: Label
var _pisi: CPUParticles3D
var _pisil := false
var _figy := {}                   # a már kiírt figyelmeztetések (név -> küszöb)
var _tocsa_ido := 0.0
var _ido := 0.0

func _ready() -> void:
	add_to_group("eletmod")
	_hud()
	_setup_p.call_deferred()

func _setup_p() -> void:
	if not InputMap.has_action("pisil"):
		InputMap.add_action("pisil")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_P
		InputMap.action_add_event("pisil", e)
	for c in get_parent().get_children():
		if c is Player:
			jatekos = c
		elif c is Napszak:
			napszak = c
	if jatekos != null:
		_pisi = CPUParticles3D.new()
		_pisi.emitting = false
		_pisi.amount = 160
		_pisi.lifetime = 0.6
		_pisi.local_coords = false
		_pisi.position = Vector3(0, -0.12, -0.25)
		_pisi.direction = Vector3(0, 0.15, -1)
		_pisi.spread = 2.5
		_pisi.initial_velocity_min = 1.9
		_pisi.initial_velocity_max = 2.1
		_pisi.gravity = Vector3(0, -9.8, 0)
		_pisi.scale_amount_min = 0.6
		_pisi.scale_amount_max = 1.0
		# megnyújtott cseppek a sebesség irányában: folytonos sugárnak látszik
		_pisi.particle_flag_align_y = true
		var sm := CapsuleMesh.new()
		sm.radius = 0.0045
		sm.height = 0.05
		sm.radial_segments = 6
		sm.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.85, 0.25, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		sm.material = m
		_pisi.mesh = sm
		jatekos.add_child(_pisi)

# ---------------------------------------------------------------- idő

func _process(delta: float) -> void:
	_ido += delta
	if napszak == null or jatekos == null or alszik:
		_frissit_hud()
		return
	var orak := delta * napszak.SZORZO / 3600.0
	var munka := 1.0
	if jatekos.szerelo or (jatekos.held != null and not (jatekos.held is Etel)):
		munka = 3.0           # szerelés közben gyorsabban koszolódsz
	ehseg += NO_EHSEG * orak
	szomjusag += NO_SZOMJ * orak * (1.4 if jatekos.velocity.length() > 5.0 else 1.0)
	hugy += NO_HUGY * orak
	faradtsag += NO_FARAD * orak
	kosz += NO_KOSZ * orak * munka
	ittas = maxf(0.0, ittas - 12.0 * orak)
	_pisiles(delta)
	_korlatok()
	_figyelmeztet()
	_ittas_kamera()
	_frissit_hud()
	if hugy >= 100.0:
		_bepisil()
	elif ehseg >= 100.0 or szomjusag >= 100.0:
		_elajul("Elájultál az %s" % ("éhségtől" if ehseg >= szomjusag else "szomjúságtól"))
	elif faradtsag >= 100.0:
		alszik_most(false)

func _korlatok() -> void:
	ehseg = clampf(ehseg, 0.0, 100.0)
	szomjusag = clampf(szomjusag, 0.0, 100.0)
	hugy = clampf(hugy, 0.0, 100.0)
	faradtsag = clampf(faradtsag, 0.0, 100.0)
	kosz = clampf(kosz, 0.0, 100.0)
	ittas = clampf(ittas, 0.0, 100.0)

# ---------------------------------------------------------------- étel, ital

func eszik(mennyi: float, szomj: float) -> void:
	ehseg -= mennyi
	szomjusag += szomj
	_korlatok()

func iszik(mennyi: float, hugy_plusz: float) -> void:
	szomjusag -= mennyi
	hugy += hugy_plusz
	_korlatok()

# ---------------------------------------------------------------- pisilés [P]

func _pisiles(delta: float) -> void:
	var akar := Input.is_action_pressed("pisil") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if akar and jatekos.seat != null:
		if Input.is_action_just_pressed("pisil"):
			jatekos._uzen("Előbb szállj ki az autóból")
		akar = false
	if akar and hugy <= 0.5:
		if Input.is_action_just_pressed("pisil"):
			jatekos._uzen("Most nem kell pisilned")
		akar = false
	if akar and not _pisil:
		_pisil = true
		_tocsa_ido = 0.0
		var hely := _pisi_hely()
		if hely == "wc":
			jatekos._uzen("Pisilsz a WC-be...", 1.5)
		elif hely == "fedel":
			jatekos._uzen("Lehajtott fedélre pisilsz! Hajtsd fel a WC fedelét [E]", 2.5)
		elif hely == "lakas":
			jatekos._uzen("A lakás padlójára pisilsz!", 2.0)
		else:
			jatekos._uzen("Pisilsz...", 1.5)
	elif not akar and _pisil:
		_pisil = false
		if hugy <= 0.5:
			jatekos._uzen("Megkönnyebbültél", 1.5)
	if _pisi != null:
		_pisi.emitting = _pisil
		# guggolva / dőlve is a test elől jöjjön
		_pisi.position = Vector3(0, -0.12 - (0.375 if jatekos.crouching else 0.0), -0.25)
	if _pisil:
		hugy = maxf(0.0, hugy - PISI_SEB * delta)
		var hely := _pisi_hely()
		if hely == "lakas" or hely == "fedel":
			kosz += 2.0 * delta
			_tocsa_ido += delta
			if _tocsa_ido > 0.6:
				_tocsa_ido = -100.0
				_tocsa()
		if hugy <= 0.0:
			_pisil = false

# hova megy a sugár: "wc", "fedel" (csukott WC-fedél), "lakas" (a ház padlója) vagy "kint"
func _pisi_hely() -> String:
	var p := jatekos.global_position
	var elore := -jatekos.global_basis.z
	var cel := p + elore * 0.55
	var d := Vector2(cel.x - WC_POZ.x, cel.z - WC_POZ.z).length()
	if d < 0.45 and p.y < 1.5:
		for n in get_parent().get_children():
			if n is Door and n.label == "WC fedél" and not n.is_open:
				return "fedel"
		return "wc"
	if p.x > -7.0 and p.x < 7.0 and p.z > 0.0 and p.z < 6.0 and p.y < 2.5:
		return "lakas"
	return "kint"

# sárga tócsa a padlón, ahova a sugár ér (egy idő után felszárad)
func _tocsa() -> void:
	var p := jatekos.global_position - jatekos.global_basis.z * 0.75
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 2.0, 1)
	q.exclude = [jatekos.get_rid()]
	var r := jatekos.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.22
	c.bottom_radius = 0.22
	c.height = 0.002
	mi.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.8, 0.2, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	mi.material_override = m
	mi.scale = Vector3(1.0, 1.0, 0.7)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = r.position + Vector3.UP * 0.004
	var tw := mi.create_tween()
	tw.tween_interval(90.0)
	tw.tween_property(m, "albedo_color:a", 0.0, 30.0)
	tw.tween_callback(mi.queue_free)

func _bepisil() -> void:
	hugy = 0.0
	kosz = minf(100.0, kosz + 35.0)
	_pisil = false
	jatekos._uzen("Nem bírtad tovább: bepisiltél! Ideje lezuhanyozni.", 4.0)

# ---------------------------------------------------------------- alvás, zuhany, ájulás

# ágyban (agyban = true) vagy ott helyben, ahol épp elnyom az álom
func alszik_most(agyban: bool) -> void:
	if alszik:
		return
	var orak := clampf(faradtsag / 12.5, 1.0, 10.0)
	# ne aludj éhen / szomjan halálra: ha előbb elfogyna, korábban felébredsz
	orak = minf(orak, (100.0 - maxf(ehseg, szomjusag)) / 3.5 - 0.5)
	orak = maxf(orak, 0.5)
	var szoveg := "Alszol..." if agyban else "Elaludtál a fáradtságtól..."
	var f := func():
		_eltelik_alva(orak)
		faradtsag = maxf(0.0, faradtsag - orak * 12.5)
		if not agyban:
			faradtsag = maxf(faradtsag, 20.0)
		jatekos._uzen("Felébredtél: %s" % napszak.ido_szoveg(), 3.0)
	_elsotetit(szoveg, 2.5, f)

func zuhanyoz(zuhany_viz: CPUParticles3D) -> void:
	if alszik:
		return
	if zuhany_viz != null:
		zuhany_viz.emitting = true
	var f := func():
		if napszak != null:
			napszak.ugrik(0.25)
		kosz = 0.0
		if zuhany_viz != null:
			zuhany_viz.emitting = false
		jatekos._uzen("Tiszta vagy", 2.0)
	_elsotetit("Zuhanyzol...", 4.0, f, 0.55)

func _elajul(ok: String) -> void:
	var f := func():
		_eltelik_alva(5.0)
		ehseg = minf(ehseg, 80.0)
		szomjusag = minf(szomjusag, 80.0)
		faradtsag = 30.0
		jatekos._uzen("Magadhoz tértél (%s). Egyél és igyál valamit!" % napszak.ido_szoveg(), 4.0)
	_elsotetit(ok + "...", 3.0, f)

func _eltelik_alva(orak: float) -> void:
	if napszak != null:
		napszak.ugrik(orak)
	ehseg += NO_EHSEG * 0.5 * orak
	szomjusag += NO_SZOMJ * 0.5 * orak
	hugy += NO_HUGY * 0.6 * orak
	kosz += 1.0 * orak
	ittas = 0.0
	_korlatok()

# a kép elsötétül (alfa: mennyire), közben fut a "kozben" függvény, majd kivilágosodik
func _elsotetit(szoveg: String, ido: float, kozben: Callable, alfa := 1.0) -> void:
	alszik = true
	_pisil = false
	if _pisi != null:
		_pisi.emitting = false
	jatekos.set_physics_process(false)
	_sotet_felirat.text = szoveg
	var tw := create_tween()
	tw.tween_property(_sotet, "color:a", alfa, 0.8)
	tw.parallel().tween_property(_sotet_felirat, "modulate:a", 1.0, 0.8)
	tw.tween_interval(ido)
	tw.tween_callback(kozben)
	tw.tween_property(_sotet, "color:a", 0.0, 1.0)
	tw.parallel().tween_property(_sotet_felirat, "modulate:a", 0.0, 1.0)
	tw.tween_callback(_felebred)

func _felebred() -> void:
	alszik = false
	jatekos.set_physics_process(true)

# ---------------------------------------------------------------- ittasság

func _ittas_kamera() -> void:
	if jatekos.cam == null:
		return
	var k := clampf((ittas - 20.0) / 60.0, 0.0, 1.0)
	jatekos.cam.rotation.z = sin(_ido * 0.9) * 0.06 * k
	jatekos.cam.rotation.y = sin(_ido * 0.63) * 0.03 * k

# ---------------------------------------------------------------- figyelmeztetések

func _figyelmeztet() -> void:
	_figy_egy("ehseg", ehseg, ["Éhes vagy", "Nagyon éhes vagy, egyél valamit!"])
	_figy_egy("szomj", szomjusag, ["Szomjas vagy", "Nagyon szomjas vagy, igyál valamit!"])
	_figy_egy("hugy", hugy, ["Pisilned kell [P]", "Mindjárt bepisilsz! [P]"])
	_figy_egy("farad", faradtsag, ["Fáradt vagy", "Alig áll a szemed, feküdj le aludni!"])
	_figy_egy("kosz", kosz, ["Kezdesz büdös lenni", "Nagyon büdös vagy, zuhanyozz le!"])

func _figy_egy(nev: String, v: float, szovegek: Array) -> void:
	var szint := 2 if v >= 90.0 else (1 if v >= 70.0 else 0)
	var volt: int = _figy.get(nev, 0)
	if szint > volt:
		jatekos._uzen(szovegek[szint - 1], 3.0)
	if szint != volt and (szint > volt or v < 65.0):
		_figy[nev] = szint

# ---------------------------------------------------------------- HUD (jobb alul)

func _hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.offset_left = -250
	box.offset_top = -150
	box.offset_right = -20
	box.offset_bottom = -18
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.add_theme_constant_override("separation", 4)
	layer.add_child(box)
	for s in [["ehseg", "Éhség"], ["szomj", "Szomjúság"], ["hugy", "Pisilés"], ["farad", "Fáradtság"], ["kosz", "Kosz"]]:
		var sor := HBoxContainer.new()
		sor.add_theme_constant_override("separation", 8)
		box.add_child(sor)
		var l := Label.new()
		l.text = s[1]
		l.custom_minimum_size = Vector2(86, 0)
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 4)
		sor.add_child(l)
		var hatter := ColorRect.new()
		hatter.color = Color(0, 0, 0, 0.45)
		hatter.custom_minimum_size = Vector2(110, 12)
		hatter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sor.add_child(hatter)
		var kit := ColorRect.new()
		kit.position = Vector2(1, 1)
		kit.size = Vector2(0, 10)
		hatter.add_child(kit)
		var sz := Label.new()
		sz.custom_minimum_size = Vector2(36, 0)
		sz.add_theme_font_size_override("font_size", 13)
		sz.add_theme_color_override("font_outline_color", Color.BLACK)
		sz.add_theme_constant_override("outline_size", 4)
		sor.add_child(sz)
		_sorok[s[0]] = [kit, sz]
	# elsötétítés (alvás, zuhany, ájulás)
	_sotet = ColorRect.new()
	_sotet.color = Color(0, 0, 0, 0)
	_sotet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sotet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_sotet)
	_sotet_felirat = Label.new()
	_sotet_felirat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sotet_felirat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sotet_felirat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sotet_felirat.add_theme_font_size_override("font_size", 28)
	_sotet_felirat.modulate.a = 0.0
	layer.add_child(_sotet_felirat)

func _frissit_hud() -> void:
	var ertek := {"ehseg": ehseg, "szomj": szomjusag, "hugy": hugy, "farad": faradtsag, "kosz": kosz}
	for k in _sorok:
		var v: float = ertek[k]
		var kit: ColorRect = _sorok[k][0]
		kit.size = Vector2(108.0 * v / 100.0, 10)
		kit.color = Color(0.35, 0.8, 0.35).lerp(Color(0.95, 0.75, 0.2), clampf((v - 40.0) / 30.0, 0.0, 1.0)) \
			.lerp(Color(0.95, 0.2, 0.15), clampf((v - 70.0) / 20.0, 0.0, 1.0))
		(_sorok[k][1] as Label).text = "%d%%" % int(round(v))
