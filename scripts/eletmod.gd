class_name Eletmod
extends Node
# A játékos szükségletei (0 = minden rendben, 100 = elviselhetetlen):
#   éhség, szomjúság, pisilés (vizelési inger), fáradtság, kosz.
# Az idő a játékidő szerint telik (napszak.gd). [P]: pisilés indítása / abbahagyása (amíg ki nem ürül, folyik).
# Ha az éhség vagy a szomjúság eléri a 100-at, elájulsz; ha a fáradtság, ott helyben elalszol;
# ha a pisilés, bepisilsz. A HUD jobb alul mutatja az értékeket.

# növekedés játékóránként (ébren)
const NO_EHSEG := 5.0
const NO_SZOMJ := 7.0
const NO_HUGY := 5.0
const NO_FARAD := 5.5
const NO_KOSZ := 2.5
const PISI_SEB := 22.0            # ennyit csökken a pisilés valós másodpercenként, amíg folyik ([P] be/ki)
const WC_POZ := Vector3(3.85, 0.4, 0.55)

var ehseg := 20.0
var szomjusag := 20.0
var hugy := 25.0
var faradtsag := 15.0
var kosz := 5.0
var ittas := 0.0                  # sörtől; óránként csökken, kicsit dülöngél tőle a kamera
var stressz := 10.0               # lassan nő (és gyorsabban, ha éhes, szomjas, fáradt vagy); [I] cigi, [M] káromkodás
var penz := 1000                  # forint

const NAPOK := ["HÉTFŐ", "KEDD", "SZERDA", "CSÜTÖRTÖK", "PÉNTEK", "SZOMBAT", "VASÁRNAP"]
const KAROMKODAS := ["Basszus!", "A francba!", "A kurva életbe!", "Az istenit neki!", "Hogy a fene egye meg!",
	"A rohadt életbe!", "Te jó ég, ez nem igaz!", "Hogy rohadna meg!"]
const CIGI_IDO := 7.0             # ennyi másodperc szívás egy szál (csak amíg [I]-t nyomod, akkor ég)

var napszak: Napszak
var jatekos: Player
var alszik := false               # alvás / zuhany / ájulás alatt (elsötétített kép)

var _sorok := {}                  # név -> [kitöltő ColorRect, százalék Label]
var _sotet: ColorRect
var _sotet_felirat: Label
var _pisi: CPUParticles3D
var _pisil := false
var _pisi_akar := false          # [P]-vel be/ki kapcsolt pisilés
var _figy := {}                   # a már kiírt figyelmeztetések (név -> küszöb)
var _tocsa_ido := 0.0
var _ido := 0.0
var _cigi_t := 0.0                # hátralévő szívás (mp), 0 = nem cigizel
var _cigi_vm: Node3D              # a cigi a kamera előtt
var _fust: CPUParticles3D
var _karom_t := 0.0               # utolsó káromkodás óta (mp)
var _karom_db := 0.0              # sok egymás utáni káromkodás egyre kevésbé segít
var _nap_label: Label
var _penz_label: Label
var _cigi_szaj := 0.0             # 0 = a kéz lent, 1 = a cigi a szádnál
var _cigi_elenged := false        # elszívás / eldobás után az [I]-t előbb fel kell engedni
var _cigi_dob := false            # épp eldobja (animáció)
var _i_utolso := -10000           # az előző [I] lenyomás ideje (ms), a dupla nyomáshoz
var _blackout := false
var _font: SystemFont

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
	for a in [["cigi", KEY_I], ["karomkodik", KEY_M]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var k := InputEventKey.new()
			k.physical_keycode = a[1]
			InputMap.action_add_event(a[0], k)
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
	# stressz: alapból lassan nő, a kínzó szükségletektől és a szereléstől gyorsabban
	var sn := 1.5 + (munka - 1.0)
	for v in [ehseg, szomjusag, hugy, faradtsag]:
		if v > 70.0:
			sn += 4.0
	stressz += sn * orak
	_cigizes(delta)
	_karomkodas(delta)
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
	stressz = clampf(stressz, 0.0, 100.0)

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
	# egy [P] nyomásra elkezded és addig folyik, amíg ki nem ürül a hólyag; újabb [P]-re abbahagyod
	if Input.is_action_just_pressed("pisil") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_pisi_akar = not _pisi_akar
		if not _pisi_akar and _pisil:
			jatekos._uzen("Abbahagytad", 1.0)
	var akar := _pisi_akar
	if akar and jatekos.seat != null:
		if Input.is_action_just_pressed("pisil"):
			jatekos._uzen("Előbb szállj ki az autóból")
		akar = false
		_pisi_akar = false
	if akar and hugy <= 0.5:
		if Input.is_action_just_pressed("pisil"):
			jatekos._uzen("Most nem kell pisilned")
		akar = false
		_pisi_akar = false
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
		_pisi_akar = false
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
			_pisi_akar = false
			jatekos._uzen("Megkönnyebbültél", 1.5)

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
	_pisi_akar = false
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
		stressz -= 10.0
		_korlatok()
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
	stressz -= 3.0 * orak
	ittas = 0.0
	_korlatok()

# a kép elsötétül (alfa: mennyire), közben fut a "kozben" függvény, majd kivilágosodik
func _elsotetit(szoveg: String, ido: float, kozben: Callable, alfa := 1.0) -> void:
	alszik = true
	_pisil = false
	_pisi_akar = false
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
	# minél többet ittál, annál jobban dülöngél és "lélegzik" a kép
	var k := clampf((ittas - 8.0) / 60.0, 0.0, 1.6)
	var r := clampf((stressz - 90.0) / 10.0, 0.0, 1.0) * 0.004     # nagy stressznél remeg a kéz
	jatekos.cam.rotation.z = sin(_ido * 0.9) * 0.07 * k + sin(_ido * 2.3) * 0.015 * k * k + sin(_ido * 31.0) * r
	jatekos.cam.rotation.y = sin(_ido * 0.63) * 0.035 * k + sin(_ido * 27.0) * r
	jatekos.cam.position.x = sin(_ido * 0.47) * 0.05 * k
	if jatekos.cam.fov > 60.0:
		jatekos.cam.fov += sin(_ido * 1.7) * 0.15 * k
	# sok italtól blackout: elsötétül, órákkal később térsz magadhoz
	if ittas >= 95.0 and not _blackout:
		_blackout = true
		var f := func():
			_eltelik_alva(6.0)
			ittas = 35.0
			faradtsag = maxf(faradtsag, 55.0)
			szomjusag = maxf(szomjusag, 70.0)
			kosz = minf(100.0, kosz + 15.0)
			_blackout = false
			jatekos._uzen("Fáj a fejed, és semmire sem emlékszel... (%s)" % napszak.ido_szoveg(), 4.0)
		_elsotetit("Blackout", 3.0, f)

# ---------------------------------------------------------------- cigi [I], káromkodás [M]

# [I] nyomva tartva: a cigit a szádhoz emeled és szívod (csak akkor ég és csak akkor csökken a stressz);
# elengedve leengeded. Az első nyomásra rágyújtasz, a szál végén elnyomod.
func _cigizes(delta: float) -> void:
	if _cigi_dob:
		return
	var nyomja := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("cigi")
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("cigi"):
		var most := Time.get_ticks_msec()
		if _cigi_t > 0.0 and most - _i_utolso < 350:
			# [I][I] gyorsan egymás után: eldobod a cigit
			_i_utolso = -10000
			_cigi_eldob()
			return
		_i_utolso = most
	if not nyomja:
		_cigi_elenged = false
	# egy szál elszívása után csak egy új [I] nyomásra gyújtasz rá (a nyomva tartott gomb nem számít újnak)
	if nyomja and _cigi_t <= 0.0 and not _cigi_elenged:
		_cigi_t = CIGI_IDO
		_cigi_szaj = 0.0
		jatekos._uzen("Rágyújtottál", 1.5)
		_cigi_mutat(true)
	if _cigi_t <= 0.0:
		return
	_cigi_szaj = move_toward(_cigi_szaj, 1.0 if nyomja else 0.0, delta * 2.2)
	var szal := _cigi_vm.get_node("szal") as Node3D
	var parazs := _cigi_vm.get_node("parazs") as MeshInstance3D
	var izzo := parazs.material_override as StandardMaterial3D
	if nyomja and _cigi_szaj > 0.85:
		# szívás: ég a parázs, fogy a szál, csökken a stressz
		_cigi_t -= delta
		stressz -= 28.0 / CIGI_IDO * delta
		izzo.emission_energy_multiplier = 7.0
	else:
		izzo.emission_energy_multiplier = 2.0
	var hossz := clampf(_cigi_t / CIGI_IDO, 0.15, 1.0)
	szal.scale.y = hossz
	szal.position.y = -0.035 * (1.0 - hossz)
	parazs.position.y = 0.035 - 0.07 * (1.0 - hossz)
	# a kéz útja: lent jobbra -> a szádhoz (a filter felé fordulva)
	var t := smoothstep(0.0, 1.0, _cigi_szaj)
	_cigi_vm.position = Vector3(0.17, -0.2, -0.36).lerp(Vector3(0.012, -0.085, -0.13), t)
	_cigi_vm.rotation_degrees = Vector3(-60, 0, -25).lerp(Vector3(-100, 25, -10), t)
	_fust.emitting = _cigi_szaj < 0.6 or not nyomja
	if _cigi_t <= 0.0:
		_cigi_mutat(false)
		_cigi_elenged = true
		jatekos._uzen("Elnyomtad a csikket", 1.5)

# a cigi eldobása: a kéz előre pöccint, a csikk kirepül és a földön még egy darabig parázslik, füstöl
func _cigi_eldob() -> void:
	_cigi_dob = true
	_fust.emitting = false
	var tw := create_tween()
	tw.tween_property(_cigi_vm, "position", Vector3(0.2, -0.24, -0.34), 0.12).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_cigi_vm, "rotation_degrees", Vector3(-35, 0, -40), 0.12)
	tw.tween_property(_cigi_vm, "position", Vector3(0.24, -0.1, -0.5), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_cigi_vm, "rotation_degrees", Vector3(-110, 0, -20), 0.1)
	tw.tween_callback(_cigi_kirepul)

func _cigi_kirepul() -> void:
	var csikk_test := RigidBody3D.new()
	csikk_test.mass = 0.01
	csikk_test.continuous_cd = true
	csikk_test.collision_layer = 0
	csikk_test.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.012, 0.09, 0.012)
	cs.shape = bs
	cs.position.y = -0.01
	csikk_test.add_child(cs)
	var csikk := _cigi_vm.duplicate() as Node3D
	csikk.visible = true
	csikk_test.add_child(csikk)
	get_parent().add_child(csikk_test)
	csikk_test.global_transform = _cigi_vm.global_transform
	csikk.transform = Transform3D()
	var cam: Camera3D = jatekos.cam
	csikk_test.linear_velocity = jatekos.velocity + (-cam.global_basis.z * 4.0 + cam.global_basis.x * 1.2 + Vector3.UP * 1.8)
	csikk_test.angular_velocity = cam.global_basis.x * 18.0 + Vector3(0, randf_range(-5, 5), 0)
	# a földön tovább parázslik és füstöl, aztán kialszik
	var parazs := csikk.get_node("parazs") as MeshInstance3D
	var izzo := (parazs.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	izzo.emission_energy_multiplier = 3.0
	parazs.material_override = izzo
	var fust := parazs.get_child(0) as CPUParticles3D
	fust.emitting = true
	var tw := csikk_test.create_tween()
	tw.tween_property(izzo, "emission_energy_multiplier", 0.0, 14.0)
	tw.parallel().tween_callback(func(): fust.emitting = false).set_delay(8.0)
	tw.tween_interval(45.0)
	tw.tween_callback(csikk_test.queue_free)
	_cigi_vm.visible = false
	_cigi_vm.position = Vector3(0.17, -0.2, -0.36)
	_cigi_vm.rotation_degrees = Vector3(-60, 0, -25)
	_cigi_t = 0.0
	_cigi_szaj = 0.0
	_cigi_dob = false
	_cigi_elenged = Input.is_action_pressed("cigi")
	jatekos._uzen("Eldobtad a cigit", 1.5)

func _cigi_mutat(be: bool) -> void:
	if _cigi_vm == null and jatekos != null and jatekos.cam != null:
		_cigi_vm = Node3D.new()
		_cigi_vm.rotation_degrees = Vector3(-60, 0, -25)
		jatekos.cam.add_child(_cigi_vm)
		var feher := StandardMaterial3D.new()
		feher.albedo_color = Color(0.96, 0.95, 0.92)
		var szal := MeshInstance3D.new()
		szal.name = "szal"
		var c := CylinderMesh.new()
		c.top_radius = 0.0035
		c.bottom_radius = 0.0035
		c.height = 0.07
		c.radial_segments = 10
		szal.mesh = c
		szal.material_override = feher
		_cigi_vm.add_child(szal)
		var fil := MeshInstance3D.new()
		var fc := CylinderMesh.new()
		fc.top_radius = 0.0036
		fc.bottom_radius = 0.0036
		fc.height = 0.022
		fc.radial_segments = 10
		fil.mesh = fc
		var narancs := StandardMaterial3D.new()
		narancs.albedo_color = Color(0.85, 0.55, 0.25)
		fil.material_override = narancs
		fil.position.y = -0.046
		_cigi_vm.add_child(fil)
		var parazs := MeshInstance3D.new()
		parazs.name = "parazs"
		var pc := CylinderMesh.new()
		pc.top_radius = 0.0034
		pc.bottom_radius = 0.0035
		pc.height = 0.004
		parazs.mesh = pc
		var izzo := StandardMaterial3D.new()
		izzo.albedo_color = Color(1.0, 0.35, 0.1)
		izzo.emission_enabled = true
		izzo.emission = Color(1.0, 0.3, 0.05)
		izzo.emission_energy_multiplier = 4.0
		parazs.material_override = izzo
		parazs.position.y = 0.035
		_cigi_vm.add_child(parazs)
		_fust = CPUParticles3D.new()
		_fust.amount = 40
		_fust.lifetime = 2.5
		_fust.local_coords = false
		_fust.direction = Vector3.UP
		_fust.spread = 15.0
		_fust.initial_velocity_min = 0.05
		_fust.initial_velocity_max = 0.12
		_fust.gravity = Vector3(0, 0.08, 0)
		_fust.scale_amount_min = 0.5
		_fust.scale_amount_max = 1.6
		var sm := SphereMesh.new()
		sm.radius = 0.006
		sm.height = 0.012
		sm.radial_segments = 6
		sm.rings = 3
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.85, 0.85, 0.88, 0.15)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = fm
		_fust.mesh = sm
		parazs.add_child(_fust)
	if _cigi_vm != null:
		_cigi_vm.visible = be
		_fust.emitting = be

# a karakter hangosan kimondja: előre legenerált felvételek (sounds/hang/karom_N.ogg, a KAROMKODAS sorrendjében;
# Piper "imre" magyar hang, MIT / CC0, tools/hang/OLVASS.txt). Részegen mélyebb és lassabb.
var _hang: AudioStreamPlayer
func _mond(t: String) -> void:
	var i := KAROMKODAS.find(t)
	var ut := "res://sounds/hang/karom_%d.ogg" % i
	if i < 0 or not ResourceLoader.exists(ut):
		return
	if _hang == null:
		_hang = AudioStreamPlayer.new()
		_hang.volume_db = 2.0
		add_child(_hang)
	_hang.stream = load(ut)
	_hang.pitch_scale = randf_range(0.95, 1.05) - clampf(ittas / 100.0, 0.0, 1.0) * 0.15
	_hang.play()

func _karomkodas(delta: float) -> void:
	_karom_t += delta
	_karom_db = maxf(0.0, _karom_db - delta * 0.2)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_just_pressed("karomkodik") and _karom_t > 0.8:
		_karom_t = 0.0
		var hatas := 7.0 / (1.0 + _karom_db)
		_karom_db += 1.0
		stressz -= hatas
		var mondat: String = KAROMKODAS[randi() % KAROMKODAS.size()]
		jatekos._uzen(mondat, 1.5)
		_mond(mondat)

# ---------------------------------------------------------------- figyelmeztetések

func _figyelmeztet() -> void:
	_figy_egy("ehseg", ehseg, ["Éhes vagy", "Nagyon éhes vagy, egyél valamit!"])
	_figy_egy("szomj", szomjusag, ["Szomjas vagy", "Nagyon szomjas vagy, igyál valamit!"])
	_figy_egy("hugy", hugy, ["Pisilned kell [P]", "Mindjárt bepisilsz! [P]"])
	_figy_egy("farad", faradtsag, ["Fáradt vagy", "Alig áll a szemed, feküdj le aludni!"])
	_figy_egy("kosz", kosz, ["Kezdesz büdös lenni", "Nagyon büdös vagy, zuhanyozz le!"])
	_figy_egy("stressz", stressz, ["Ideges vagy: egy cigi [I] vagy egy jó káromkodás [M] segítene", "Mindjárt felrobbansz! [I] cigi, [M] káromkodás"])

func _figy_egy(nev: String, v: float, szovegek: Array) -> void:
	var szint := 2 if v >= 90.0 else (1 if v >= 70.0 else 0)
	var volt: int = _figy.get(nev, 0)
	if szint > volt:
		jatekos._uzen(szovegek[szint - 1], 3.0)
	if szint != volt and (szint > volt or v < 65.0):
		_figy[nev] = szint

# ---------------------------------------------------------------- HUD (bal felül)
# Letisztult, saját kinézet: jobbra igazított nagybetűs feliratok, fekete keretben fehér csík,
# fölötte a hét napja, alul a pénz és a cigi.

const HUD_SOROK := [["hugy", "PISILÉS"], ["ehseg", "ÉHSÉG"], ["szomj", "SZOMJÚSÁG"], ["farad", "FÁRADTSÁG"],
	["kosz", "KOSZ"], ["stressz", "STRESSZ"]]
const CSIK := Vector2(74, 9)

func _hud() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Bahnschrift", "Arial Narrow", "Roboto Condensed", "DejaVu Sans Condensed", "Arial"])
	_font.font_weight = 600
	_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(18, 58)
	box.add_theme_constant_override("separation", 3)
	layer.add_child(box)
	# a hét napja: fekete címke a csíkok fölött
	var fej := HBoxContainer.new()
	fej.add_theme_constant_override("separation", 6)
	box.add_child(fej)
	var ures := Control.new()
	ures.custom_minimum_size = Vector2(92, 0)
	fej.add_child(ures)
	_nap_label = _doboz_cimke(fej)
	for s in HUD_SOROK:
		var sor := HBoxContainer.new()
		sor.add_theme_constant_override("separation", 6)
		box.add_child(sor)
		var l := _cimke(s[1])
		sor.add_child(l)
		var hatter := ColorRect.new()
		hatter.color = Color(0.02, 0.02, 0.02, 0.82)
		hatter.custom_minimum_size = CSIK
		hatter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sor.add_child(hatter)
		var kit := ColorRect.new()
		kit.position = Vector2(1, 1)
		kit.size = Vector2(0, CSIK.y - 2)
		kit.color = Color(0.97, 0.97, 0.95)
		hatter.add_child(kit)
		_sorok[s[0]] = [kit, l]
	for s in [["PÉNZ", "penz"]]:
		var sor := HBoxContainer.new()
		sor.add_theme_constant_override("separation", 6)
		box.add_child(sor)
		sor.add_child(_cimke(s[0]))
		var c := _doboz_cimke(sor)
		_penz_label = c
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
	_sotet_felirat.add_theme_font_override("font", _font)
	_sotet_felirat.add_theme_font_size_override("font_size", 30)
	_sotet_felirat.modulate.a = 0.0
	layer.add_child(_sotet_felirat)

func _cimke(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(92, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.97, 0.97, 0.95))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	return l

# fekete dobozban fehér szöveg (nap, pénz, cigi)
func _doboz_cimke(szulo: Node) -> Label:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.02, 0.82)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(CSIK.x, 0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	szulo.add_child(p)
	var l := Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.97, 0.97, 0.95))
	p.add_child(l)
	return l

func _frissit_hud() -> void:
	var ertek := {"ehseg": ehseg, "szomj": szomjusag, "hugy": hugy, "farad": faradtsag, "kosz": kosz,
		"stressz": stressz}
	for k in _sorok:
		var v: float = ertek[k]
		var kit: ColorRect = _sorok[k][0]
		kit.size = Vector2((CSIK.x - 2.0) * v / 100.0, CSIK.y - 2.0)
		# kritikus értéknél a felirat pirosan villog
		var vesz: bool = v >= 85.0 and k != "ittas" and fmod(_ido, 1.0) < 0.5
		(_sorok[k][1] as Label).add_theme_color_override("font_color", Color(1.0, 0.35, 0.3) if vesz else Color(0.97, 0.97, 0.95))
	if napszak != null:
		_nap_label.text = NAPOK[(napszak.nap - 1) % 7]
	_penz_label.text = "%d Ft" % penz
