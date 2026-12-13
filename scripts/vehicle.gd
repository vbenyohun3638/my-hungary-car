class_name Jarmu
extends VehicleBody3D
# Vezethető autó: kulcsos indítás, motor (fordulat, nyomaték, automata váltó), fék, kézifék,
# kormányzás. Mozgó részek: kerekek (forognak, rugóznak, kanyarodnak), kormánykerék, pedálok,
# gyújtáskulcs, műszerfal mutatói. A motorhang kódból készül (nincs külön hangfájl).
# Az autó orra a helyi -Z irányba néz (a modell így készült).

const WHEEL_R := 0.287
const IDLE := 850.0
const REDLINE := 6300.0
const GEARS := [0.0, 3.42, 1.89, 1.28, 0.97, 0.78]
const REV_RATIO := 3.31
const FINAL := 4.11
const MAX_TORQUE := 102.0      # Nm (1.3-as benzinmotor)
const MIX_RATE := 22050.0

var driver: Node = null         # aki a vezetőülésben ül
var key_pos := 0                # 0 = KI, 1 = GYÚJTÁS, 2 = INDÍTÁS (önindító)
var engine_on := false
var rpm := 0.0
var gear := 1                   # -1 = R, 1..5 = előremenet
var steer := 0.0
var gas := 0.0
var brake_in := 0.0
var handbrake := true           # kézifék: [SPACE] vagy [R] bentről, kívülről [R] a vezetőajtónál / [E] a karon
var speed_ms := 0.0             # előre pozitív
var szereles: AutoSzereles
var kormany_ok := true          # a kormány a helyén és rögzítve (karosszeria.gd); nélküle nem lehet kormányozni
var motor := Motorallapot.new()  # benzin, akkumulátor, gyújtás, alkatrészek (engine_state.gd)
var _cut := 1.0                 # akadozás (kevés benzin, hiányzó gyertya): 0..1
var _cut_t := 0.0
var _lamps := {}
var coolant := 18.0
var _crank_t := 0.0
var _crank_need := 0.9
var _shift_t := 0.0
var _rev_hold := 0.0
var _clutch := 0.0
var _gauge := {"spd": 0.0, "rpm": 0.0, "fuel": 0.0, "temp": 0.0}

var front: Array = []
var rear: Array = []
var _steer_pivot: Node3D
var _steer_base: Basis
var _pedals: Array = []         # [kuplung, fék, gáz]
var _key_pivot: Node3D
var _kf_pivot: Node3D           # a kézifékkar forgáspontja (hátul, a középalagúton)
var _kf_szog := 0.0
var _kf_hang: AudioStreamPlayer3D
var _key_base: Basis
var _needles := {}

var _audio: AudioStreamPlayer3D
var _pb: AudioStreamGeneratorPlayback
var _ph := 0.0
var _ph2 := 0.0
var _cyl := 0
var _ph3 := 0.0
var _snd_gas := 0.0
var _rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- felépítés

func setup(model: Node3D) -> void:
	mass = 820.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.34, -0.25)
	continuous_cd = true
	# a projekt alap csillapítása (0.1) fékezné az autót: itt a légellenállást mi számoljuk
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.3
	# kerekek: név, kerékközép, első-e
	var specs := [["kerek_elso_bal", Vector3(-0.675, 0.292, -1.171), true],
		["kerek_elso_jobb", Vector3(0.675, 0.292, -1.171), true],
		["kerek_hatso_bal", Vector3(-0.675, 0.292, 1.168), false],
		["kerek_hatso_jobb", Vector3(0.675, 0.292, 1.168), false]]
	for s in specs:
		var w := VehicleWheel3D.new()
		w.name = "Kerek_" + String(s[0]).trim_prefix("kerek_")
		var c: Vector3 = s[1]
		var is_front: bool = s[2]
		var stiff := 40.0
		# a rugó nyugalmi összenyomódása (elöl van a motor, ott nagyobb a terhelés)
		var sag := 9.8 * (0.61 if is_front else 0.39) / (2.0 * stiff)
		# a fizikai sugár 4,5 cm-rel nagyobb: a kerék sugara a talajt ennyivel lejjebb éri,
		# így a gumi pont a talajon áll (a látható kerék mérete nem változik)
		w.wheel_radius = WHEEL_R + 0.045
		w.wheel_rest_length = 0.15
		w.suspension_travel = 0.14
		w.suspension_stiffness = stiff
		w.suspension_max_force = 14000.0
		w.damping_compression = 2.2
		w.damping_relaxation = 3.2
		w.wheel_friction_slip = 1.15 if is_front else 1.2
		w.wheel_roll_influence = 0.04
		w.use_as_steering = is_front
		w.use_as_traction = is_front          # elsőkerék-hajtás
		w.position = Vector3(c.x, c.y + 0.15 - sag, c.z)
		add_child(w)
		for n in model.get_children():
			if String(n.name).begins_with(String(s[0]) + "__"):
				n.owner = null
				n.reparent(w, false)
				(n as Node3D).transform = Transform3D(Basis(), -c)
		if is_front:
			front.append(w)
		else:
			rear.append(w)
	# szerelhető alkatrészek (akku, gyertyák, elosztó, kerekek) és a fékek
	szereles = AutoSzereles.new()
	szereles.name = "Szereles"
	add_child(szereles)
	szereles.epit(self, model)
	add_to_group("jarmu")
	_build_steering_wheel(model)
	_build_pedals(model)
	_build_handbrake(model)
	_build_key()
	_build_needles()
	_build_lamps()
	_build_audio()

func _build_steering_wheel(model: Node3D) -> void:
	var sw := model.get_node_or_null("belso__kormany") as Node3D
	if sw == null:
		return
	var z := Vector3(0, 0.412, 0.911).normalized()      # a kormányoszlop tengelye (a vezető felé)
	var x := Vector3(1, 0, 0)
	var y := z.cross(x).normalized()
	_steer_base = Basis(x, y, z)
	_steer_pivot = Node3D.new()
	_steer_pivot.name = "Kormanykerek"
	_steer_pivot.transform = Transform3D(_steer_base, Vector3(-0.36, 0.8591, -0.3526))
	add_child(_steer_pivot)
	var t := sw.transform
	sw.owner = null
	sw.reparent(_steer_pivot, false)
	sw.transform = _steer_pivot.transform.affine_inverse() * t

func _build_pedals(model: Node3D) -> void:
	for i in range(3):
		var p := Node3D.new()
		p.name = "Pedal_%d" % i
		p.position = Vector3([-0.52, -0.43, -0.34][i], 0.59, -0.704)
		add_child(p)
		for n in model.get_children():
			var nm := String(n.name)
			if nm == "pedalok__pedal_%d" % i or nm.begins_with("pedalok__pedal_kar_%d_" % i):
				var t := (n as Node3D).transform
				n.owner = null
				n.reparent(p, false)
				(n as Node3D).transform = p.transform.affine_inverse() * t
		_pedals.append(p)

# ---------------------------------------------------------------- kézifék

# A modellben a kar nagyrészt a középalagút burkolata alá süllyedt: kicsit feljebb tesszük, hogy
# kiengedve az alagúton feküdjön, behúzva pedig látványosan felálljon.
const KF_EMEL := 0.045          # m
const KF_LENT := -9.0           # kiengedve (fok, a kar eleje lefelé)
const KF_FENT := 16.0           # behúzva

func _build_handbrake(model: Node3D) -> void:
	var kar := model.get_node_or_null("belso__kezifek") as Node3D
	_kf_pivot = Node3D.new()
	_kf_pivot.name = "Kezifekkar"
	_kf_pivot.position = Vector3(0.0, 0.345, 0.285)
	add_child(_kf_pivot)
	if kar != null:
		var t := kar.transform
		kar.owner = null
		kar.reparent(_kf_pivot, false)
		kar.transform = _kf_pivot.transform.affine_inverse() * Transform3D(t.basis, t.origin + Vector3(0, KF_EMEL, 0))
	_kf_szog = KF_FENT if handbrake else KF_LENT
	_kf_pivot.rotation_degrees.x = _kf_szog
	# a kar a szerelési rétegen (2) célozható: a nyitott ajtón át [E]-vel be/ki lehet húzni
	var a := Area3D.new()
	a.name = "Kezifek"
	a.collision_layer = 2
	a.collision_mask = 0
	a.monitoring = false
	a.set_meta("kezifek", self)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.09, 0.14, 0.3)
	cs.shape = bs
	a.add_child(cs)
	a.position = Vector3(0.0, 0.44, 0.16)
	add_child(a)
	# racsnis kattogás behúzáskor
	var rate := 22050
	var n := int(rate * 0.32)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	for i in range(n):
		var t := float(i) / rate
		var ph := fmod(t, 0.045)
		var v := (rng.randf_range(-1.0, 1.0) * 0.5 + sin(t * TAU * 2400.0) * 0.5) * exp(-ph * 220.0) * 0.8
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 22000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	_kf_hang = AudioStreamPlayer3D.new()
	_kf_hang.stream = w
	_kf_hang.unit_size = 2.0
	_kf_hang.volume_db = -8.0
	_kf_hang.position = a.position
	add_child(_kf_hang)

func kezifek_valt() -> void:
	handbrake = not handbrake
	if handbrake and _kf_hang:
		_kf_hang.pitch_scale = randf_range(0.95, 1.05)
		_kf_hang.play()
	sleeping = false

func _std(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _build_key() -> void:
	# gyújtáskapcsoló a kormányoszlop jobb oldalán, benne a kulcs
	var axis := Vector3(0.55, 0.22, 0.80).normalized()
	var x := Vector3.UP.cross(axis).normalized()
	var y := axis.cross(x).normalized()
	var base := Basis(x, y, axis)
	var barrel := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.014
	cm.bottom_radius = 0.016
	cm.height = 0.012
	cm.material = _std(Color(0.08, 0.08, 0.09), 0.5, 0.3)
	barrel.mesh = cm
	barrel.transform = Transform3D(base * Basis(Vector3.RIGHT, PI / 2), Vector3(-0.292, 0.80, -0.485))
	add_child(barrel)
	_key_base = base
	_key_pivot = Node3D.new()
	_key_pivot.name = "Gyujtaskulcs"
	_key_pivot.transform = Transform3D(base, Vector3(-0.292, 0.80, -0.485) + axis * 0.006)
	add_child(_key_pivot)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.007, 0.0022, 0.016)
	bm.material = _std(Color(0.78, 0.78, 0.8), 0.25, 0.9)
	blade.mesh = bm
	blade.position = Vector3(0, 0, 0.008)
	_key_pivot.add_child(blade)
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.03, 0.005, 0.026)
	hm.material = _std(Color(0.05, 0.05, 0.05), 0.6, 0.0)
	head.mesh = hm
	head.position = Vector3(0, 0, 0.028)
	_key_pivot.add_child(head)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.008
	tm.outer_radius = 0.011
	tm.material = _std(Color(0.75, 0.75, 0.78), 0.3, 0.9)
	ring.mesh = tm
	ring.position = Vector3(0, -0.012, 0.045)
	ring.rotation_degrees = Vector3(0, 0, 90)
	_key_pivot.add_child(ring)

func _needle(nm: String, pivot: Vector3, length: float, width: float, cap: float) -> void:
	var p := Node3D.new()
	p.name = "Mutato_" + nm
	p.position = pivot
	add_child(p)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, width, 0.0008)
	var m := _std(Color(0.95, 0.36, 0.1), 0.5, 0.0)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.3, 0.05)
	m.emission_energy_multiplier = 0.0
	bm.material = m
	mi.mesh = bm
	mi.position = Vector3(length * 0.5 - length * 0.12, 0, 0)
	p.add_child(mi)
	if cap > 0.0:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = cap
		cm.bottom_radius = cap
		cm.height = 0.0015
		cm.material = _std(Color(0.12, 0.12, 0.12), 0.5, 0.2)
		c.mesh = cm
		c.rotation_degrees = Vector3(90, 0, 0)
		c.position = Vector3(0, 0, 0.0008)
		p.add_child(c)
	_needles[nm] = [p, m]

func _build_needles() -> void:
	# a műszeregység lapja: x -0.525..-0.195, y 0.813..0.923, z -0.596 (a textúra 1024x340 px)
	var zf := -0.596 + 0.0022
	var px := func(u: float, v: float) -> Vector3:
		return Vector3(-0.525 + u / 1024.0 * 0.33, 0.813 + (1.0 - v / 340.0) * 0.11, zf)
	_needle("spd", px.call(330.0, 175.0), 0.040, 0.0021, 0.0042)
	_needle("rpm", px.call(690.0, 175.0), 0.040, 0.0021, 0.0042)
	_needle("fuel", px.call(150.0, 175.0), 0.032, 0.0018, 0.0030)
	_needle("temp", px.call(880.0, 175.0), 0.032, 0.0018, 0.0030)
	_set_needles()

func _build_lamps() -> void:
	# visszajelzők a két óra között (fent, a kormányagy fölött látszanak): kézifék és akkumulátor (piros), benzintartalék (sárga)
	var zf := -0.596 + 0.0018
	for spec in [["kezifek", 456.0, Color(1.0, 0.1, 0.06)], ["akku", 492.0, Color(1.0, 0.12, 0.08)], ["benzin", 528.0, Color(1.0, 0.62, 0.05)]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0042
		cm.bottom_radius = 0.0042
		cm.height = 0.0008
		var m := _std(Color(spec[2]).darkened(0.75), 0.4, 0.0)
		m.emission_enabled = true
		m.emission = spec[2]
		m.emission_energy_multiplier = 0.0
		cm.material = m
		mi.mesh = cm
		mi.rotation_degrees = Vector3(90, 0, 0)
		mi.position = Vector3(-0.525 + float(spec[1]) / 1024.0 * 0.33, 0.813 + (1.0 - 140.0 / 340.0) * 0.11, zf)
		add_child(mi)
		_lamps[spec[0]] = m

func _build_audio() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "Motorhang"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.12
	_audio.stream = gen
	_audio.position = Vector3(0, 0.7, -1.3)
	_audio.unit_size = 5.0
	_audio.max_distance = 70.0
	_audio.volume_db = -4.0
	add_child(_audio)

func _ready() -> void:
	_audio.play()
	_pb = _audio.get_stream_playback() as AudioStreamGeneratorPlayback

# Az autó saját, vele mozgó ütközői (ajtók, motorháztető, csomagtérajtó, tanksapka, ülés) a 3. rétegen
# (érték 4) vannak. A kerekek talajkereső sugara csak az autó maszkját (1) nézi: ha ezek az 1. rétegen
# lennének, nagyobb sebességnél (kb. 60 km/h fölött) a sugár eltalálta a motorháztető egy képkockával
# lemaradó ütközőjét, az első rugó "összenyomódott", az autó orra a földbe bukott és ott csúszott
# (nem ment 55 km/h fölé, dülöngélt). A játékos és a laza alkatrészek a 3. réteggel is ütköznek.
const SAJAT_RETEG := 4

func add_own_exceptions() -> void:
	# a saját nyitható részei és az ülés ne lökjék meg az autót
	for c in get_children():
		if c is CollisionObject3D:
			add_collision_exception_with(c)
			if (c as CollisionObject3D).collision_layer & 1:
				(c as CollisionObject3D).collision_layer = ((c as CollisionObject3D).collision_layer & ~1) | SAJAT_RETEG

# ---------------------------------------------------------------- kulcs

func _process(delta: float) -> void:
	if driver != null:
		if Input.is_action_just_pressed("ignition"):
			if key_pos == 0:
				key_pos = 1
			elif key_pos == 1 and not engine_on:
				key_pos = 2
				_crank_t = 0.0
				_crank_need = _rng.randf_range(0.5, 0.9) * (1.3 if coolant < 30.0 else 1.0)
				# gyengébb akkuval és kevesebb gyertyával tovább kell tekerni
				_crank_need *= 1.0 + clampf(0.5 - motor.akku, 0.0, 0.5) * 2.0
				_crank_need *= 1.0 + float(4 - motor.mukodo_hengerek()) * 0.6
		if Input.is_action_just_pressed("engine_off"):
			key_pos = 0
			engine_on = false
		if key_pos == 2 and not Input.is_action_pressed("ignition"):
			key_pos = 1
		if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("handbrake"):
			kezifek_valt()
	if key_pos == 2 and not engine_on and _cranking():
		_crank_t += delta
		# indulás: ha minden megvan, és elég ideig tekert az önindító
		if _crank_t >= _crank_need and motor.indithato() == "":
			engine_on = true
			rpm = 1300.0
			key_pos = 1
	if key_pos == 0:
		engine_on = false
	# járó motor leáll, ha elfogy a benzin, nincs szikra vagy áram
	if engine_on and not motor.jarhat():
		engine_on = false
	motor.frissit(delta, key_pos >= 1 and motor.villany_van(), key_pos == 2 and _cranking(), engine_on, rpm, gas)
	_animate(delta)
	_fill_audio()

func _cranking() -> bool:
	# forog-e az önindító (kell hozzá önindító és elég erős akku)
	return motor.van("onindito") and motor.akku_bekotve() and motor.akku >= 0.12

func _crank_rpm() -> float:
	return 260.0 * clampf(0.35 + motor.akku, 0.4, 1.0)

# ---------------------------------------------------------------- fizika

func _physics_process(delta: float) -> void:
	var fwd := -global_basis.z
	speed_ms = fwd.dot(linear_velocity)
	var spd := absf(speed_ms)
	var drv := driver != null
	var in_gas := Input.get_action_strength("forward") if drv else 0.0
	var in_brk := Input.get_action_strength("back") if drv else 0.0
	var in_steer := (Input.get_action_strength("left") - Input.get_action_strength("right")) if drv and kormany_ok else 0.0

	# irányváltás: álló helyzetben a fék nyomva tartása hátramenetbe kapcsol, a gáz előremenetbe
	gas = 0.0
	brake_in = 0.0
	if gear >= 1:
		gas = in_gas
		brake_in = in_brk
		if spd < 0.5 and in_brk > 0.5 and in_gas < 0.1 and engine_on:
			_rev_hold += delta
			if _rev_hold > 0.35:
				gear = -1
				_rev_hold = 0.0
				_clutch = 1.0
		else:
			_rev_hold = 0.0
	else:
		gas = in_brk
		brake_in = in_gas
		if spd < 0.5 and in_gas > 0.5 and in_brk < 0.1:
			_rev_hold += delta
			if _rev_hold > 0.2:
				gear = 1
				_rev_hold = 0.0
				_clutch = 1.0
		else:
			_rev_hold = 0.0

	# automata váltó
	var wheel_rpm := spd / WHEEL_R / TAU * 60.0
	if _shift_t > 0.0:
		_shift_t -= delta
	elif gear >= 1 and engine_on:
		var r_now: float = wheel_rpm * GEARS[gear] * FINAL
		var up_at := lerpf(2600.0, 5400.0, clampf(gas, 0.0, 1.0))
		if gear < 5 and r_now > up_at and speed_ms > 0.0:
			gear += 1
			_shift_t = 0.3
			_clutch = 1.0
		elif gear > 1 and r_now < 1500.0:
			gear -= 1
			_shift_t = 0.25
			_clutch = 1.0
	var ratio: float = (REV_RATIO if gear < 0 else GEARS[gear]) * FINAL

	# motorfordulat
	var drive := 0.0
	if engine_on:
		var hajt := motor.hajtas_van()               # kuplung, váltó, hajtómű a helyén
		var from_wheels := wheel_rpm * ratio if hajt else 0.0
		var target := maxf(from_wheels, IDLE)
		if from_wheels < 2000.0:
			target = maxf(target, IDLE + gas * 1700.0)    # induláskor csúszik a kuplung
		if _shift_t > 0.0:
			target = maxf(IDLE, from_wheels * 0.85)
		rpm = lerpf(rpm, target, clampf(delta * 8.0, 0.0, 1.0))
		if rpm > REDLINE or (gear < 0 and spd > 4.5):
			gas = 0.0                                      # fordulatszám-határoló (hátramenetben lassabb)
		var x := clampf((rpm - 1000.0) / 5000.0, 0.0, 1.0)
		var torque := MAX_TORQUE * (0.68 + 0.32 * sin(PI * x))
		# akadozás: hiányzó gyertya vagy majdnem üres tank
		var hengerek := motor.mukodo_hengerek()
		_cut_t -= delta
		if _cut_t <= 0.0:
			_cut_t = _rng.randf_range(0.05, 0.25)
			var p_kihagy := 0.0
			if motor.benzin < 0.4:
				p_kihagy = 0.5
			_cut = 0.0 if _rng.randf() < p_kihagy else 1.0
		var teljesitmeny := float(hengerek) / 4.0 * _cut
		torque *= teljesitmeny
		if teljesitmeny < 0.8:
			rpm -= delta * 600.0 * (1.0 - teljesitmeny)
		if not hajt:
			target = IDLE + gas * 4200.0
			rpm = lerpf(rpm, target, clampf(delta * 3.0, 0.0, 1.0))
		elif _shift_t <= 0.0:
			drive = torque * gas * ratio * 0.88 / WHEEL_R
		coolant = move_toward(coolant, 88.0, delta * (0.25 + gas * 0.35))
	else:
		var crank := _crank_rpm() if (key_pos == 2 and _cranking()) else 0.0
		rpm = move_toward(rpm, crank, delta * (2500.0 if crank > rpm else 1800.0))
		coolant = move_toward(coolant, 18.0, delta * 0.02)

	# hajtóerő: a helyi -Z az előre, ezért negatív az előremenet
	var dir_sign := -1.0 if gear >= 1 else 1.0
	for w in front:
		w.engine_force = dir_sign * drive * 0.5
	# fékek
	var fb := brake_in * 26.0
	var rb := brake_in * 16.0
	if drive == 0.0 and engine_on and gas < 0.05 and spd > 1.0:
		fb = maxf(fb, 1.6)                                 # motorfék
	if handbrake:
		rb = maxf(rb, 40.0)
	if drive == 0.0:
		fb = maxf(fb, 0.6)                                 # gördülési ellenállás: magától nem gurul el
		rb = maxf(rb, 0.6)
	if not drv and spd < 2.0:
		fb = maxf(fb, 30.0)
		rb = maxf(rb, 30.0)
	if handbrake and gas < 0.05:
		rb = maxf(rb, 30.0)          # nagyobb értéknél a fizika lassan csúsztatja az álló autót (elgurult magától)
	for w in front:
		w.brake = fb if w.engine_force == 0.0 else 0.0
	for w in rear:
		w.brake = rb
	if handbrake and gas < 0.05:
		_kezifek_tart(delta)
	if drv and (in_gas > 0.0 or in_brk > 0.0 or absf(in_steer) > 0.0):
		sleeping = false

	# kormányzás: nagyobb sebességnél kisebb szög, és lassabban fordul
	var max_a := lerpf(0.60, 0.14, clampf(spd / 28.0, 0.0, 1.0))
	var target_s := in_steer * max_a
	var rate := lerpf(2.4, 1.2, clampf(spd / 28.0, 0.0, 1.0))
	steer = move_toward(steer, target_s, delta * (rate if absf(target_s) > absf(steer) else rate * 1.6))
	steering = steer

	# légellenállás és gördülési ellenállás
	var v := linear_velocity
	var hv := Vector3(v.x, 0, v.z)
	var hs := hv.length()
	if hs > 0.4:
		apply_central_force(-hv / hs * (0.38 * hs * hs + 110.0))

# Behúzott kéziféknél az álló vagy lassan guruló autót megfogja: a talajjal párhuzamos
# sebességét és a függőleges tengely körüli elfordulását (pl. ha nekimész) visszafogja.
# A rugózást nem zavarja (a függőleges mozgáshoz nem nyúl). Felső korlát: kb. a hátsó
# kerekek tapadása, így egy nagyobb ütközés (vagy kézifékkel gázadás) még elmozdíthatja.
func _kezifek_tart(delta: float) -> void:
	var up := global_basis.y.normalized()
	var v := linear_velocity
	var hv := v - up * up.dot(v)
	if hv.length() < 1.5:
		var f := (-hv * mass / delta * 0.6).limit_length(mass * 9.8 * 0.8)
		apply_central_force(f)
	var wy := up.dot(angular_velocity)
	if absf(wy) < 1.0:
		var tq := clampf(-wy * 1100.0 / delta * 0.6, -6000.0, 6000.0)
		apply_torque(up * tq)

# ---------------------------------------------------------------- mozgó részek

func _animate(delta: float) -> void:
	if _steer_pivot:
		_steer_pivot.basis = _steer_base * Basis(Vector3(0, 0, 1), steer * 15.0)
	_clutch = move_toward(_clutch, 0.0, delta * 3.0)
	var ang := [_clutch, brake_in if driver else 0.0, gas if driver else 0.0]
	for i in range(_pedals.size()):
		var target := deg_to_rad(18.0) * float(ang[i])
		var p: Node3D = _pedals[i]
		p.rotation.x = lerpf(p.rotation.x, target, clampf(delta * 14.0, 0.0, 1.0))
	if _key_pivot:
		var ka: float = [0.0, -0.65, -1.15][key_pos]
		var cur := _key_pivot.get_meta("a", 0.0) as float
		cur = lerpf(cur, ka, clampf(delta * 14.0, 0.0, 1.0))
		_key_pivot.set_meta("a", cur)
		_key_pivot.basis = _key_base * Basis(Vector3(0, 0, 1), cur)
	if _kf_pivot:
		_kf_szog = move_toward(_kf_szog, KF_FENT if handbrake else KF_LENT, delta * 110.0)
		_kf_pivot.rotation_degrees.x = _kf_szog
	var on := key_pos >= 1 and motor.villany_van()
	var k := clampf(delta * 6.0, 0.0, 1.0)
	_gauge.spd = lerpf(_gauge.spd, absf(speed_ms) * 3.6 if on else 0.0, k)
	_gauge.rpm = lerpf(_gauge.rpm, rpm if on else 0.0, k * 1.5)
	_gauge.fuel = lerpf(_gauge.fuel, motor.benzin / Motorallapot.TANK_L if on else 0.0, delta * 0.8)
	_gauge.temp = lerpf(_gauge.temp, clampf((coolant - 40.0) / 80.0, 0.0, 1.0) if on else 0.0, delta * 0.8)
	_set_needles()
	if not _lamps.is_empty():
		var akku_lampa := on and (not engine_on or not motor.tolt())
		(_lamps["akku"] as StandardMaterial3D).emission_energy_multiplier = 2.5 if akku_lampa else 0.0
		(_lamps["benzin"] as StandardMaterial3D).emission_energy_multiplier = 2.5 if on and motor.benzin < 5.0 else 0.0
		(_lamps["kezifek"] as StandardMaterial3D).emission_energy_multiplier = 2.5 if on and handbrake else 0.0

func _set_needles() -> void:
	if _needles.is_empty():
		return
	var lit := 0.6 if key_pos >= 1 and motor.villany_van() else 0.0
	var a := {"spd": 225.0 - 270.0 * clampf(_gauge.spd / 180.0, 0.0, 1.0),
		"rpm": 225.0 - 270.0 * clampf(_gauge.rpm / 8000.0, 0.0, 1.0),
		"fuel": 232.0 - 104.0 * clampf(_gauge.fuel, 0.0, 1.0),
		"temp": -52.0 + 104.0 * clampf(_gauge.temp, 0.0, 1.0)}
	for nm in _needles:
		var p: Node3D = _needles[nm][0]
		p.rotation = Vector3(0, 0, deg_to_rad(a[nm]))
		(_needles[nm][1] as StandardMaterial3D).emission_energy_multiplier = lit

# ---------------------------------------------------------------- motorhang (szintetizált)

func _fill_audio() -> void:
	if _pb == null:
		return
	var n := _pb.get_frames_available()
	if n <= 0:
		return
	_snd_gas = lerpf(_snd_gas, gas if engine_on else 0.0, 0.2)
	var f := maxf(rpm, 1.0) / 60.0 * 2.0          # 4 hengeres négyütemű: fordulatonként 2 gyújtás
	var amp := 0.0
	if engine_on:
		amp = (0.22 + 0.35 * _snd_gas + 0.15 * clampf(rpm / 6000.0, 0.0, 1.0)) * (0.35 + 0.65 * _cut)
	var crank := key_pos == 2 and not engine_on and _cranking()
	# gyenge akku: az önindító relé csak kattog, a motor nem fordul
	var katt := key_pos == 2 and not engine_on and not crank and motor.villany_van() and motor.van("onindito")
	var hengerek := motor.mukodo_hengerek()
	var buf := PackedVector2Array()
	buf.resize(n)
	for i in range(n):
		var s := 0.0
		if amp > 0.0:
			var regi := _ph
			_ph = fmod(_ph + f / MIX_RATE, 1.0)
			if _ph < regi:
				_cyl = (_cyl + 1) % 4                  # következő henger gyújt
			var t := _ph * TAU
			s = 0.55 * sin(t) + 0.30 * sin(2.0 * t + 0.6) + 0.18 * sin(3.0 * t + 1.1) + 0.10 * sin(5.0 * t)
			s += (0.35 if _ph < 0.12 else 0.0) + _rng.randf_range(-0.12, 0.12) * (0.4 + _snd_gas)
			s *= amp
			if _cyl >= hengerek:
				s *= 0.25                            # ez a henger nem gyújt (hiányzó gyertya)
		if crank:
			_ph2 = fmod(_ph2 + 9.0 / MIX_RATE, 1.0)
			var whine := sin(_ph * TAU)
			_ph = fmod(_ph + 190.0 / MIX_RATE, 1.0)
			s += (0.25 * whine + _rng.randf_range(-0.1, 0.1)) * (0.55 + 0.45 * sin(_ph2 * TAU))
		if katt:
			_ph3 = fmod(_ph3 + 6.0 / MIX_RATE, 1.0)
			if _ph3 < 0.012:
				s += _rng.randf_range(-0.6, 0.6) * (1.0 - _ph3 / 0.012)
		buf[i] = Vector2(s, s) * 0.5
	_pb.push_buffer(buf)

# ---------------------------------------------------------------- kijelző

func hud_text() -> String:
	var ks: String = ["KI", "GYÚJTÁS", "INDÍTÁS..."][key_pos]
	var mot := "jár" if engine_on else "áll"
	var g := "R" if gear < 0 else str(gear)
	var t := "Kulcs: %s   Motor: %s   %d km/h   %d /perc   Fokozat: %s   Benzin: %.1f l   Akku: %.1f V" % [ks, mot, roundi(absf(speed_ms) * 3.6), roundi(rpm), g, motor.benzin, motor.feszultseg(engine_on)]
	if handbrake:
		t += "   (KÉZIFÉK BEHÚZVA)"
	t += "\n[F] gyújtás, tartsd: indítás   [G] leállítás   [W] gáz   [S] fék / hátramenet   [A][D] kormány   [SPACE] kézifék be/ki"
	return t
