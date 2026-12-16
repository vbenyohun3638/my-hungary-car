class_name Player
extends CharacterBody3D

const SPEED := 4.0
const SENS := 0.0025
const GRAVITY := 9.8
const JUMP_SPEED := 4.2
const HEAD_STAND := 0.7
const HEAD_CROUCH := 0.1
const FOV_NORMAL := 75.0
const FOV_ZOOM := 28.0

var head: Node3D
var cam: Camera3D
var ray: RayCast3D
var ray2: RayCast3D
var hold_point: Node3D
var held: CarPart = null
var col: CollisionShape3D
var cap: CapsuleShape3D
var crouching := false
var seat: Node3D = null          # az autó ülése, amiben épp ülünk
var seat_yaw := 0.0              # fejfordítás az ülésben (az autóhoz képest)
var car_label: Label
var _msg := ""
var _msg_t := 0.0
var _col_wait := 0               # kiszállás után ennyi fizikai lépésig még nem ütközünk (ld. _exit_seat)

var prompt_label: Label
var progress_label: Label
var kulcs: Szerszam = null       # a kézben lévő kulcs (a koffer helye üres marad)
var kulcs_vm: Node3D = null      # a kulcs a kamera előtt
var szerelo := false             # [2] szerelő mód: a kulcs a kézben; [1] üres kéz
const KOFFER_TAV := 4.0          # ilyen messze lévő kofferből lehet kulcsot váltani a görgővel
var _vm_rug := 0.0               # racsnis mozdulat animációja
var _katt: AudioStreamPlayer
var _snap_tiltva = null          # amelyik helyről épp levettük (ne pattanjon vissza azonnal)
var held_rot := Basis()          # a kézben lévő alkatrész elforgatása a játékoshoz képest
var _kiemelt: Array = []         # a zölden kiemelt mesh-ek
var _kiemelt_cel = null
var _zold: StandardMaterial3D
var _cel_slot = null             # ahová a kézben lévő alkatrész most beszerelhető (bal klikk)
var _szellem: Node3D = null      # az alkatrész zöld "árnyképe" a helyén
var _szellem_anyag: StandardMaterial3D
var _cel_resz = null             # amit a _cel_slot-ra szerelnénk (a kézben lévő, vagy az emelőn lógó motor)
var _cel_emelo = null            # ha az emelőn lógó motorról van szó
var tolt = null                  # a tolt motoremelő
var _tolt_rel := Transform3D()   # az emelő helyzete a játékoshoz képest
var dol := 0.0                   # előredőlés [Q] (0..1)
var menu_nyitva := false         # a fejlesztői menü nyitva (ld. dev_menu.gd)

func _ready() -> void:
	_setup_inputs()
	floor_max_angle = deg_to_rad(52.0)      # az akna lépcsője (rámpája) 48 fokos

	col = CollisionShape3D.new()
	cap = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	add_child(col)
	collision_mask = 5      # 1 = világ, 4 = az autó ajtói, motorháztetője, ülése (Jarmu.SAJAT_RETEG)

	head = Node3D.new()
	head.position = Vector3(0, HEAD_STAND, 0)
	add_child(head)

	cam = Camera3D.new()
	cam.current = true
	cam.fov = FOV_NORMAL
	head.add_child(cam)

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -3.0)
	ray.collide_with_areas = true
	ray.collide_with_bodies = true
	ray.collision_mask = 7   # 1 = világ/alkatrész, 2 = szerelési helyek, 4 = az autó ajtói/ülése (Jarmu.SAJAT_RETEG)
	ray.add_exception(self)
	head.add_child(ray)

	# második sugár csak a szerelési rétegre (csavarok, felszerelt alkatrészek, kulcsok):
	# az autó durva ütközőtestén "átlát", hogy a kerékanyákat, motortéri részeket el lehessen érni
	ray2 = RayCast3D.new()
	ray2.target_position = Vector3(0, 0, -2.2)
	ray2.collide_with_areas = true
	ray2.collide_with_bodies = true
	ray2.collision_mask = 2
	ray2.add_exception(self)
	head.add_child(ray2)

	hold_point = Node3D.new()
	hold_point.position = Vector3(0, -0.25, -1.4)
	head.add_child(hold_point)

	_build_hud()
	_build_katt()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(action, e)

func _setup_inputs() -> void:
	_add_key("forward", KEY_W)
	_add_key("back", KEY_S)
	_add_key("left", KEY_A)
	_add_key("right", KEY_D)
	_add_key("interact", KEY_E)
	_add_key("sprint", KEY_SHIFT)
	_add_key("jump", KEY_SPACE)
	_add_key("crouch", KEY_C)
	_add_key("zoom", KEY_CTRL)
	_add_key("ignition", KEY_F)
	_add_key("engine_off", KEY_G)
	_add_key("car_door", KEY_Q)
	_add_key("handbrake", KEY_R)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var cross := Label.new()
	cross.text = "+"
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -20
	cross.offset_right = 20
	cross.offset_top = -20
	cross.offset_bottom = 20
	layer.add_child(cross)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_left = -300
	prompt_label.offset_right = 300
	prompt_label.offset_top = -140
	prompt_label.offset_bottom = -100
	layer.add_child(prompt_label)

	progress_label = Label.new()
	progress_label.position = Vector2(20, 20)
	layer.add_child(progress_label)

	car_label = Label.new()
	car_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	car_label.offset_left = 20
	car_label.offset_top = -70
	car_label.offset_bottom = -15
	car_label.offset_right = 1100
	car_label.add_theme_color_override("font_outline_color", Color.BLACK)
	car_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(car_label)

func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# jobb klikk (rövid kattintás, húzás nélkül): a kézben lévő tárgy eldobása; jobb gombot nyomva húzva: forgatás
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and captured and not seat:
		if event.pressed:
			_jobb_t = Time.get_ticks_msec()
			_jobb_mozg = 0.0
		elif held != null and _jobb_mozg < 12.0 and Time.get_ticks_msec() - _jobb_t < 350:
			_eldob()
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_jobb_mozg += event.relative.length()
	if event is InputEventMouseMotion and captured and held and not (held is Benzinkanna) \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		# jobb egérgomb nyomva: a kézben lévő alkatrészt forgatjuk (a nézet áll)
		held_rot = (Basis(Vector3.UP, event.relative.x * SENS * 2.0) * Basis(Vector3.RIGHT, event.relative.y * SENS * 2.0) * held_rot).orthonormalized()
	elif event is InputEventMouseMotion and captured:
		if seat:
			seat_yaw = clamp(seat_yaw - event.relative.x * SENS, -2.0, 2.0)
		else:
			rotate_y(-event.relative.x * SENS)
		head.rotation.x = clamp(head.rotation.x - event.relative.y * SENS, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed and captured and not seat \
			and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var d := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		var em = _celzett_emelo()
		if em != null and held == null:
			em.emel(d * 2.5)
		elif held and not (held is Benzinkanna):
			# görgő: elforgatás függőleges tengely körül, SHIFT + görgő: billentés
			var ax := Vector3.RIGHT if Input.is_key_pressed(KEY_SHIFT) else Vector3.UP
			held_rot = (Basis(ax, d * deg_to_rad(15.0)) * held_rot).orthonormalized()
		else:
			_csavaroz(d)
	elif event is InputEventMouseButton and event.pressed and captured and not seat \
			and event.button_index == MOUSE_BUTTON_LEFT and _cel_slot != null:
		if held != null:
			_beszerel()
		elif _cel_emelo != null:
			var e = _cel_emelo
			var sl = _cel_slot
			_cel_slot = null
			_cel_frissit()
			_kiemel(null)
			e.beszerel(sl)
			_uzen("A motor a helyén: húzd meg a 3 motortartó csavart (17-es kulcs), utána vedd le a horgot [T]", 4.0)
	elif event is InputEventMouseButton and event.pressed and captured and not seat \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_fogyaszt()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T \
			and captured and not seat:
		_emelo_akaszt()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_1 \
			and captured and not seat:
		_mod_valt(false)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_2 \
			and captured and not seat:
		_mod_valt(true)
	elif event is InputEventKey and event.pressed and not event.echo and captured and not seat and szerelo \
			and (event.physical_keycode == KEY_Z or event.physical_keycode == KEY_X):
		# kulcsváltás csak kérésre (a görgő csak csavaroz, sosem vált kulcsot)
		_meret_valt(-1 if event.physical_keycode == KEY_Z else 1)
	elif event.is_action_pressed("interact") and captured:
		_interact()
	elif event.is_action_pressed("car_door") and captured and seat:
		_toggle_door_from_inside()
	elif event.is_action_pressed("handbrake") and captured and not seat:
		var kc = _kezifek_auto(_celpont())
		if kc != null:
			kc.kezifek_valt()
			_uzen("Kézifék %s" % ("behúzva" if kc.handbrake else "kiengedve"), 1.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not captured and not menu_nyitva:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	# zoom (CTRL nyomva tartva)
	var want_fov := FOV_ZOOM if Input.is_action_pressed("zoom") else FOV_NORMAL
	cam.fov = lerp(cam.fov, want_fov, clamp(delta * 10.0, 0.0, 1.0))

	if _col_wait > 0:
		_col_wait -= 1
		if _col_wait == 0:
			col.disabled = false
	if seat:
		# ülünk az autóban: a helyzetet a _process tartja az ülésen (az autóval együtt mozog)
		velocity = Vector3.ZERO
		_update_hud()
		return

	# guggolás (C nyomva tartva): alacsonyabb fej és test
	var want_crouch := Input.is_action_pressed("crouch")
	if not want_crouch and crouching:
		# csak akkor áll fel, ha van hely fölötte
		if test_move(global_transform, Vector3(0, 0.75, 0)):
			want_crouch = true
	if want_crouch != crouching:
		crouching = want_crouch
		cap.height = 1.05 if crouching else 1.8
		col.position.y = -0.375 if crouching else 0.0
	var hy := HEAD_CROUCH if crouching else HEAD_STAND
	# [Q] előredőlés: a fej előre és lejjebb kerül (pl. a motortérbe belátni)
	dol = move_toward(dol, 1.0 if Input.is_physical_key_pressed(KEY_Q) else 0.0, delta * 4.0)
	head.position.y = lerp(head.position.y, hy - 0.22 * dol, clamp(delta * 12.0, 0.0, 1.0))
	head.position.z = -0.5 * dol

	# mozgás
	var input_dir := Input.get_vector("left", "right", "forward", "back")
	var dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var spd := SPEED * (1.8 if Input.is_action_pressed("sprint") and not crouching else 1.0)
	if crouching:
		spd *= 0.5
	if tolt != null:
		spd *= 0.55
	if dol > 0.5:
		spd *= 0.3
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump") and not crouching:
		velocity.y = JUMP_SPEED
	else:
		velocity.y = 0.0
	move_and_slide()
	if tolt != null:
		if not is_instance_valid(tolt):
			tolt = null
		else:
			var t: Transform3D = global_transform * _tolt_rel
			t.origin.y = tolt.global_position.y
			tolt.global_transform = Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin)

	# a kézben tartott alkatrész követi a kéz pontját
	if held:
		var hold_at := hold_point.global_position
		var pouring := false
		# tankolás kannából: a nyitott tanksapkára nézve, [E] nyomva tartva
		if held is Benzinkanna and Input.is_action_pressed("interact"):
			var tc = _tank_car(ray.get_collider() if ray.is_colliding() else null)
			if tc != null:
				pouring = true
				var hole: Vector3 = ray.get_collision_point()
				var out := (global_position - hole) * Vector3(1, 0, 1)
				out = out.normalized() if out.length() > 0.01 else global_basis.z
				# a kanna a nyílás fölé kerül (kicsit jobbra, hogy a nyílás látsszon),
				# a kiöntője lefelé a nyílásba mutat
				var to_hole := (-out * 0.35 + Vector3.DOWN - global_basis.x * 0.5).normalized()
				var want := Basis.looking_at(-to_hole, Vector3.UP) * Basis(Vector3.RIGHT, deg_to_rad(60.0))
				hold_at = hole - to_hole * 0.05 - want * Benzinkanna.KIONTO_VEG
				var q := held.global_basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(delta * 6.0, 0.0, 1.0))
				held.global_basis = Basis(q)
				if held.global_position.distance_to(hold_at) < 0.12:
					held.ont(tc.motor, delta)
		var diff := hold_at - held.global_position
		held.linear_velocity = (diff * 12.0).limit_length(15.0)
		held.angular_velocity = Vector3.ZERO
		pass
		if not pouring and held != null and not (held is Benzinkanna):
			var q3 := held.global_basis.get_rotation_quaternion().slerp((global_basis * held_rot).get_rotation_quaternion(), clampf(delta * 10.0, 0.0, 1.0))
			held.global_basis = Basis(q3)
		if not pouring and held is Benzinkanna:
			# egyébként függőlegesen, a játékos felé fordulva tartjuk
			var q2 := held.global_basis.get_rotation_quaternion().slerp(global_basis.get_rotation_quaternion(), clampf(delta * 6.0, 0.0, 1.0))
			held.global_basis = Basis(q2)
	_cel_frissit()

	_update_hud()

func _process(delta: float) -> void:
	if seat:
		_follow_seat()
	if kulcs_vm:
		_vm_rug = move_toward(_vm_rug, 0.0, delta * 4.0)
		kulcs_vm.rotation_degrees = Vector3(0.0, _vm_rug * 25.0, _vm_rug * 10.0)
	if _msg_t > 0.0:
		_msg_t -= delta

func _follow_seat() -> void:
	var car := seat.get_parent() as Node3D
	var b := car.global_basis.orthonormalized() * Basis(Vector3.UP, seat_yaw)
	var eye := car.to_global(seat.get_meta("seat_eye"))
	global_transform = Transform3D(b, eye - b.y * HEAD_STAND)

# ha a nyitott tanksapkára nézünk, visszaadja az autót (különben null)
func _tank_car(c):
	if c is Door and c.label == "Tanksapka" and c.is_open:
		var car = (c as Node).get_parent()
		if car != null and "motor" in car:
			return car
	# a betöltőnyílásra (a karosszériára a sapka mellett) nézve is lehet tankolni
	if c is Node and "motor" in c and ray.is_colliding():
		for ch in (c as Node).get_children():
			if ch is Door and ch.label == "Tanksapka" and ch.is_open:
				if ray.get_collision_point().distance_to(ch.global_position) < 0.3:
					return c
	return null

# amire nézünk: az első találat, de ha az csak az autó ütközőteste, akkor a mögötte
# lévő szerelhető dolog (ray2)
func _celpont():
	var c = ray.get_collider() if ray.is_colliding() else null
	# a koffer kulcsai: a koffer dobozán / nyitott fedelén át is célozhatók
	if ray2.is_colliding() and ray2.get_collider() is Szerszam and (c == null or c is Szerszamkoffer \
			or (c is Door and (c as Node).get_parent() is Szerszamkoffer)):
		return ray2.get_collider()
	if ray2.is_colliding() and (ray2.get_collider() as Node).has_meta("kezifek"):
		# a kézifékkar: ha az első találat nincs közelebb (vagy csak az ülés / a karosszéria)
		var d2 := ray2.global_position.distance_to(ray2.get_collision_point())
		if c == null or c is Jarmu or (c as Node).has_meta("car_seat") \
				or ray.global_position.distance_to(ray.get_collision_point()) > d2 - 0.05:
			return ray2.get_collider()
	# a nyitott ajtó / motorháztető zsanércsavarjai: a Door ütközőjén át is célozhatók
	if c is Door and ray2.is_colliding() and ray2.get_collider() is Csavar:
		return ray2.get_collider()
	# a földön álló blokk (hordozó) dobozán is átlátunk a rászerelt részekre
	var atlat: bool = c == null or c is Jarmu or (c is CarPart and c.has_meta("hordozo") and c.mounted_slot == null)
	if ray2.is_colliding() and (atlat or c is CarPart and c.mounted_slot != null):
		var c2 = ray2.get_collider()
		if atlat or c2 is Csavar:
			return c2
	return c

# a kézifékkar, vagy (kívülről, benyúlva az ablakon) a vezetőoldali ajtó: melyik autóé
func _kezifek_auto(c):
	if c is Node and (c as Node).has_meta("kezifek"):
		return (c as Node).get_meta("kezifek")
	if c is Door:
		var car = (c as Node).get_parent()
		if car is Jarmu:
			for ch in car.get_children():
				if ch.has_meta("car_seat") and ch.has_meta("door") and ch.get_meta("door") == c:
					return car
	return null

func _target_part(c) -> CarPart:
	if c is CarPart:
		return c
	if c is CarSlot and c.mounted:
		return c.mounted
	return null

# a célzott csavar zölden világít (mint a My Summer Carban)
func _kiemel(cel) -> void:
	if cel == _kiemelt_cel:
		return
	for mi in _kiemelt:
		if is_instance_valid(mi):
			mi.material_overlay = null
	_kiemelt = []
	_kiemelt_cel = cel
	if cel == null:
		return
	if _zold == null:
		_zold = StandardMaterial3D.new()
		_zold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_zold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_zold.albedo_color = Color(0.15, 1.0, 0.2, 0.6)
		_zold.cull_mode = BaseMaterial3D.CULL_DISABLED
		_zold.render_priority = 1
		_zold.grow = true                  # kicsit nagyobb a csavarnál, így nem takarja el maga a csavar
		_zold.grow_amount = 0.0015
	var gyoker: Node = cel
	if cel is Csavar and cel.a_resz and cel.slot.mounted != null:
		gyoker = cel.slot.mounted          # a gyertya maga a "csavar"
	for mi in gyoker.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _zold
		_kiemelt.append(mi)

func _update_hud() -> void:
	var c = _celpont()
	if _cel_slot != null and _cel_resz != null:
		_kiemel(_cel_resz)
	else:
		_kiemel(c if c is Csavar and not seat and not menu_nyitva else null)
	var text := ""
	if seat:
		var sd = seat.get_meta("door") if seat.has_meta("door") else null
		var look_door = c is Door and c != sd and (c as Node).get_parent() == seat.get_parent()
		if look_door:
			text = "[Q] %s: %s   [E] Kiszáll" % ["Becsuk" if c.is_open else "Kinyit", c.label]
		elif sd != null:
			text = "[Q] Ajtó %s   [E] Kiszáll" % ("becsukása" if sd.is_open else "kinyitása")
		else:
			text = "[E] Kiszáll"
	elif c is Node and (c as Node).has_meta("car_seat"):
		var d = (c as Node).get_meta("door") if (c as Node).has_meta("door") else null
		if d != null and not d.is_open and not d.ures():
			text = "Előbb nyisd ki az ajtót"
		else:
			text = "[E] Beül: %s" % (c as Node).get_meta("car_seat")
	elif c is Hasznalhato:
		text = c.hasznal_szoveg()      # ágy, zuhany, tűzhelygomb, csap (haztartas.gd)
	elif held is Benzinkanna and _tank_car(c) != null:
		var tc = _tank_car(c)
		text = "[E] tartsd: Tankolás   (kanna: %.1f l, tank: %.1f l)" % [held.benzin, tc.motor.benzin]
		if held.benzin <= 0.01:
			text = "Üres a kanna"
		elif tc.motor.benzin >= tc.motor.TANK_L - 0.01:
			text = "Tele a tank"
	elif c is Csavar:
		text = _csavar_szoveg(c)
	elif c is Szerszam:
		if c == kulcs:
			text = "[E] Visszatesz: %s" % c.nev
		else:
			text = "[E] Elvesz: %s" % c.nev
	elif c is Node and (c as Node).has_meta("kezifek"):
		text = "[E] Kézifék %s" % ("kiengedése" if c.get_meta("kezifek").handbrake else "behúzása")
	elif c is Door and c.leveheto() and not held:
		text = "[E] Levesz: %s   (a zsanércsavarok kint vannak)" % c.resz_slot.mounted.part_name
	elif c is Door:
		text = "[E] %s: %s" % ["Becsuk" if c.is_open else "Kinyit", c.label]
		if c.resz_slot != null and c.resz_slot.mounted != null and c.resz_slot.kint_db() > 0:
			text += "   (%d zsanércsavar kint)" % c.resz_slot.kint_db()
		if c.is_in_group("csapok") and c.is_open and held == null:
			text += "   [Bal klikk] Iszol"
		var kc = _kezifek_auto(c)
		if kc != null:
			text += "   [R] Kézifék %s" % ("kiengedése" if kc.handbrake else "behúzása")
	elif held == null and _cel_slot != null and _cel_emelo != null:
		text = "[Bal klikk] Motor beszerelése   [görgő] gém   [T] leakaszt"
	elif held == null and (c is Krokodilemelo or tolt is Krokodilemelo):
		var kj = c if c is Krokodilemelo else tolt
		text = "Krokodilemelő   [E] %s   [görgő] pumpálás fel / leengedés   (nyereg: %d cm)" % ["elenged" if tolt != null else "tol", int(round(kj.nyereg_magassag() * 100.0))]
	elif held == null and (c is Motoremelo or tolt is Motoremelo):
		var em = c if c is Motoremelo else tolt
		text = "Motoremelő   [E] %s   [görgő] gém fel/le   [T] %s" % ["elenged" if tolt != null else "tol", "motor leakasztása" if em.motor != null else "motor ráakasztása"]
		var mn: String = em.miert_nem()
		if mn != "":
			text += "\n" + mn
	elif held and _cel_slot != null:
		text = "[Bal klikk] Beszerel: %s   [E] Letesz" % held.part_name
	elif held is Etel:
		text = "[E] Letesz: %s   %s   [jobb klikk] Eldob" % [held.part_name, held.fogyaszt_szoveg()]
	elif held:
		text = "[E] Letesz: %s   [jobb klikk] Eldob   [görgő] forgat   [SHIFT+görgő] billent   [jobb egér húzva] szabadon forgat" % held.part_name
		var sl = _celzott_slot(held, 3.0)
		if sl != null:
			text = "Közelebb a helyéhez: %s" % sl.slot_name
		else:
			var gond := _miert_nem(held)
			if gond != "":
				text += "   (%s)" % gond
	else:
		var tp := _target_part(c)
		if tp:
			if tp.mounted_slot:
				var ms = tp.mounted_slot
				if ms.szabad():
					text = "[E] Levesz: %s" % tp.part_name
				elif not ms.hozzaferheto():
					text = "%s: %s" % [tp.part_name, ms.akadaly_szoveg()]
				else:
					text = "%s: rögzítve (%d csavar van még bent)" % [tp.part_name, ms.kint_db()]
			else:
				text = "[E] Felvesz: %s" % tp.part_name
	if _msg_t > 0.0:
		text = _msg
	prompt_label.text = text
	var car = seat.get_parent() if seat else null
	car_label.text = car.hud_text() if car != null and car.has_method("hud_text") else ""

	# felül: a kézben lévő kulcs és a szerelés állapota
	var slots := get_tree().get_nodes_in_group("slots")
	var done := 0
	for sl in slots:
		if sl.rogzitve():
			done += 1
	var sor := ""
	if kulcs and szerelo:
		sor = "[2] Szerelő mód: %s   [Z]/[X] kulcsváltás   [1] kéz" % kulcs.nev
	elif kulcs:
		sor = "[1] Kéz   (kulcs: %s, [2] elővesz)" % kulcs.nev
	if slots.size() > 0 and done < slots.size():
		sor += ("   " if sor != "" else "") + "Szerelés: %d / %d alkatrész a helyén és rögzítve" % [done, slots.size()]
	progress_label.text = sor

func _interact() -> void:
	if seat:
		_exit_seat()
		return
	if tolt != null:
		tolt = null
		return
	var c = _celpont()
	if (c is Motoremelo or c is Krokodilemelo) and not held:
		tolt = c
		_tolt_rel = global_transform.affine_inverse() * c.global_transform
		return
	if c is Node and (c as Node).has_meta("car_seat") and not held:
		var d = (c as Node).get_meta("door") if (c as Node).has_meta("door") else null
		if d == null or d.is_open or d.ures():
			_enter_seat(c)
		return
	if held is Benzinkanna and _tank_car(c) != null:
		return                      # tankolás: az [E] nyomva tartása (ld. _physics_process)
	if c is Szerszam:
		_kulcs_csere(c)
		return
	if c is Node and (c as Node).has_meta("kezifek"):
		var kc = c.get_meta("kezifek")
		kc.kezifek_valt()
		_uzen("Kézifék %s" % ("behúzva" if kc.handbrake else "kiengedve"), 1.5)
		return
	if c is Hasznalhato:
		c.hasznal()
		return
	if c is Door and c.leveheto() and not held:
		# kicsavart ajtó / tető: levétel (a Door csak a zsanér, maga az alkatrész kerül a kézbe)
		var dp: CarPart = c.resz_slot.mounted
		_snap_tiltva = c.resz_slot
		c.resz_slot.leszerel()
		dp.reparent(get_parent(), true)
		dp.set_felszerelve(false)
		_pick(dp)
		return
	if c is Door:
		c.toggle()
		return
	if held:
		_drop()
		return
	var tp: CarPart = null
	if c is Csavar and c.slot.mounted != null:
		tp = c.slot.mounted
	else:
		tp = _target_part(c)
	if tp:
		if tp.mounted_slot:
			var ms = tp.mounted_slot
			if not ms.hozzaferheto():
				_uzen(ms.akadaly_szoveg())
				return
			if not ms.szabad():
				_uzen("Előbb csavard ki: még %d csavar van bent" % ms.kint_db())
				return
			_snap_tiltva = ms
			ms.leszerel()
			tp.reparent(get_parent(), true)
			tp.set_felszerelve(false)
		_pick(tp)

func _pick(p: CarPart) -> void:
	held_rot = (global_basis.orthonormalized().inverse() * p.global_basis.orthonormalized()).orthonormalized()
	p.freeze = false
	p.gravity_scale = 0.0
	p.add_collision_exception_with(self)
	# kézben átfér az autó karosszériáján (különben nem lehetne a motortérbe tenni)
	for car in get_tree().get_nodes_in_group("jarmu"):
		p.add_collision_exception_with(car)
	ray.add_exception(p)
	ray2.add_exception(p)
	held = p

func _release(p: CarPart) -> void:
	p.gravity_scale = 1.0
	p.remove_collision_exception_with(self)
	for car in get_tree().get_nodes_in_group("jarmu"):
		p.remove_collision_exception_with(car)
	ray.remove_exception(p)
	ray2.remove_exception(p)

func _drop() -> void:
	var p := held
	held = null
	_release(p)

# eldobás előre (könnyű tárgy messzebb repül, nehéz csak kiesik a kezedből)
var _jobb_t := 0
var _jobb_mozg := 0.0
func _eldob() -> void:
	var p := held
	_drop()
	var seb := clampf(5.5 * sqrt(1.0 / maxf(p.mass, 0.05)), 0.6, 7.5)
	var irany := (-cam.global_basis.z + Vector3(0, 0.25, 0)).normalized()
	p.linear_velocity = velocity + irany * seb
	p.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6)) * minf(1.0, seb / 4.0)
	# egy pillanatig ne akadjon bele a játékosba
	p.add_collision_exception_with(self)
	var vissza := func():
		if is_instance_valid(p):
			p.remove_collision_exception_with(self)
	get_tree().create_timer(0.4).timeout.connect(vissza)

# [Bal klikk]: a kézben lévő étel / ital egy adagja, vagy ivás a nyitott csapból (eletmod.gd, etel.gd)
func _fogyaszt() -> void:
	var em = get_tree().get_first_node_in_group("eletmod")
	if held is Etel:
		if held.fogyaszt(em, self):
			var p := held
			_drop()
			p.queue_free()
		return
	var c = _celpont()
	if held == null and em != null and c is Door and c.is_in_group("csapok") and c.is_open:
		em.iszik(20.0, 8.0)
		_uzen("Ittál egy jót a csapból")

func _uzen(t: String, ido := 2.0) -> void:
	_msg = t
	_msg_t = ido

# ---------------------------------------------------------------- szerelés

# az a szabad hely, amelyre a kézben lévő alkatrésszel célzunk (a célvonaltól mért távolság)
func _celzott_slot(p: CarPart, szorzo := 1.0):
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var best = null
	var best_d := 1e9
	for sl in get_tree().get_nodes_in_group("slots"):
		if not sl.elfogad(p):
			continue
		var v: Vector3 = sl.global_position - from
		var t := v.dot(dir)
		if t < 0.2 or t > 2.2:
			continue
		var d := (v - dir * t).length()
		if d < sl.sugar * szorzo and d < best_d:
			best = sl
			best_d = d
	return best

# ha egy szabad, ugyanilyen hely felé nézünk, de oda még nem szerelhető: miért nem
func _miert_nem(p: CarPart) -> String:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	for sl in get_tree().get_nodes_in_group("slots"):
		if sl.mounted != null or sl.part_id != p.part_id:
			continue
		var v: Vector3 = sl.global_position - from
		var t := v.dot(dir)
		if t < 0.2 or t > 2.2 or (v - dir * t).length() > sl.sugar * 3.0:
			continue
		if sl.csak_emelovel:
			var hr = CarSlot.hianyos_resz(p)
			if hr != null:
				return "A motor még nincs kész: %s" % hr.slot_name.trim_suffix(" helye")
			return "A kész motort a motoremelővel tudod beemelni (a horogra: [T])"
		var h = sl.hianyzo()
		if h != null:
			return "Előbb ezt szereld fel: %s" % h.slot_name.trim_suffix(" helye")
		if not sl.hozzaferheto():
			return sl.akadaly_szoveg()
	return ""

# a kézben lévő alkatrész jó helyen van-e (a helyére nézel vele): zöld árnykép és zöld alkatrész
func _cel_frissit() -> void:
	var sl = null
	var resz = null
	var em = null
	if held != null and not (held is Benzinkanna) and not menu_nyitva:
		sl = _celzott_slot(held, 1.3)
		resz = held
	elif held == null and not menu_nyitva and seat == null:
		em = _kozeli_emelo()
		if em != null and em.motor != null:
			sl = em.beszerelheto_hely()
			resz = em.motor
	if sl == null:
		resz = null
		em = null
	if sl == _cel_slot and resz == _cel_resz and (sl == null or _szellem != null):
		return
	_cel_slot = sl
	_cel_resz = resz
	_cel_emelo = em
	if _szellem != null:
		_szellem.queue_free()
		_szellem = null
	if sl == null:
		return
	if _szellem_anyag == null:
		_szellem_anyag = StandardMaterial3D.new()
		_szellem_anyag.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_szellem_anyag.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_szellem_anyag.albedo_color = Color(0.2, 1.0, 0.3, 0.35)
		_szellem_anyag.cull_mode = BaseMaterial3D.CULL_DISABLED
	_szellem = Node3D.new()
	_szellem.name = "Szellem"
	(sl.get_parent() as Node).add_child(_szellem)
	_szellem.transform = sl.felszerelt_transform(resz)
	for mi in (resz as Node).find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree():
			continue
		var t := (mi as Node3D).transform
		var q := mi.get_parent()
		while q != null and q != resz and q is Node3D:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var g := MeshInstance3D.new()
		g.mesh = (mi as MeshInstance3D).mesh
		g.transform = t
		g.material_override = _szellem_anyag
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_szellem.add_child(g)

# a tolt, vagy a közelben (3 m) lévő motoremelő
func _kozeli_emelo():
	if tolt is Motoremelo:
		return tolt
	var best = null
	var best_d := 3.0
	for e in get_tree().get_nodes_in_group("motoremelo"):
		var d: float = (e as Node3D).global_position.distance_to(global_position)
		if d < best_d:
			best = e
			best_d = d
	return best

# az emelő, amelyikre nézünk, vagy amelyiket toljuk
func _celzett_emelo():
	var c = _celpont()
	if c is Motoremelo or c is Krokodilemelo:
		return c
	if tolt != null:
		return tolt
	if _cel_emelo != null:
		return _cel_emelo
	return null

func _emelo_akaszt() -> void:
	var em = _celzett_emelo()
	if em == null or em is Krokodilemelo:
		em = _kozeli_emelo()
	if em == null:
		return
	if em.motor != null:
		em.leakaszt()
		_uzen("Motor leakasztva", 1.5)
		return
	var p = em.motor_a_horognal(held)
	if p == null:
		_uzen("Nincs motorblokk a horog közelében: engedd le a gémet a motor fölé", 2.5)
		return
	if p == held:
		held = null
		_release(p)
	em.rakaszt(p)
	_uzen("%s a horgon: a görgővel emeled, [E]-vel tolod az emelőt" % p.part_name, 3.0)

func _beszerel() -> void:
	var sl = _cel_slot
	var p := held
	held = null
	_release(p)
	_cel_frissit()
	_kiemel(null)
	sl.felszerel(p, false)
	if sl.csavarok.size() > 0:
		_uzen("%s a helyén: csavard be (%s)" % [p.part_name, sl.csavarok[0].kulcs_nev()], 2.5)
	else:
		_uzen("%s a helyén" % p.part_name, 2.0)

func _probal_bepattan() -> void:
	if held == null or held is Benzinkanna:
		return
	if _snap_tiltva != null and held.global_position.distance_to(_snap_tiltva.global_position) > _snap_tiltva.sugar * 2.0:
		_snap_tiltva = null
	var sl = _celzott_slot(held)
	if sl == null or sl == _snap_tiltva:
		return
	var p := held
	held = null
	_release(p)
	sl.felszerel(p, false)
	_uzen("%s a helyén: csavard be (%s)" % [p.part_name, sl.csavarok[0].kulcs_nev() if sl.csavarok.size() > 0 else ""], 2.5)

func _csavar_szoveg(c: Csavar) -> String:
	var t := "%s (%s)   %d / %d" % [c.nev.capitalize(), c.kulcs_nev(), c.allas, Csavar.LEPES]
	if c.meret == 0:
		t += "   [görgő le] kicsavar   [görgő fel] becsavar"
		if c.slot.mounted != null and c.slot.szabad():
			t += "   [E] Levesz: %s" % c.slot.mounted.part_name
		return t
	if kulcs == null or not szerelo:
		return t + "   Ehhez kulcs kell: %s   [2] szerelő mód" % c.kulcs_nev()
	if kulcs.meret != c.meret:
		return t + "   Ez nem jó kulcs, %s kell" % c.kulcs_nev()
	t += "   [görgő le] kicsavar   [görgő fel] becsavar"
	if c.slot.mounted != null and c.slot.szabad():
		t += "   [E] Levesz: %s" % c.slot.mounted.part_name
	return t

func _csavaroz(d: int) -> void:
	var c = _celpont()
	if not (c is Csavar):
		return
	if c.meret == 0:
		if c.lep(d):
			_vm_rug = 0.3
		return
	if kulcs == null or not szerelo:
		_uzen("Ehhez kulcs kell: %s   [2] szerelő mód (a szerszámkoffer legyen a közelben)" % c.kulcs_nev())
		return
	if kulcs.meret != c.meret:
		_uzen("Ez nem jó kulcs: %s kell" % c.kulcs_nev())
		return
	if c.lep(d):
		_vm_rug = 1.0
		_katt.pitch_scale = randf_range(0.92, 1.08)
		_katt.play()

# [1] kéz / [2] szerelő mód (a kulcs a kézben)
func _mod_valt(v: bool) -> void:
	if v and kulcs == null:
		# még nincs kulcs a kézben: a legközelebbi kofferből a 10-es
		var k = _koffer_kozel()
		if k == null:
			_uzen("Nincs a közelben a szerszámkoffer", 2.0)
			return
		for t in k.kulcsok:
			if t.meret == 10:
				_kulcs_csere(t)
				break
	szerelo = v and kulcs != null
	if kulcs_vm:
		kulcs_vm.visible = szerelo
	_uzen("Szerelő mód: %s   [Z] kisebb / [X] nagyobb kulcs" % kulcs.nev if szerelo else "Kéz", 1.5)

func _koffer_kozel():
	var best = null
	var bd := KOFFER_TAV
	for k in get_tree().get_nodes_in_group("szerszamkoffer"):
		var d := global_position.distance_to(k.global_position)
		if d < bd:
			bd = d
			best = k
	return best

# görgő szerelő módban (nem csavarra nézve): a következő / előző kulcs a közeli kofferből
func _meret_valt(d: int) -> void:
	var k = _koffer_kozel()
	if k == null:
		_uzen("Kulcsot váltani a szerszámkoffer mellett lehet", 1.5)
		return
	var lista: Array = k.kulcsok.duplicate()
	lista.sort_custom(func(a, b): return a.meret < b.meret)
	var i := lista.find(kulcs)
	if i < 0:
		i = 0
		for j in lista.size():
			if kulcs != null and lista[j].meret <= kulcs.meret:
				i = j
	i = posmod(i + d, lista.size())
	_kulcs_csere(lista[i])
	_uzen(kulcs.nev, 1.0)

func _kulcs_csere(t: Szerszam) -> void:
	if kulcs == t:
		# visszatesszük a helyére
		kulcs.kezben(false)
		kulcs = null
		szerelo = false
	else:
		if kulcs:
			kulcs.kezben(false)
		kulcs = t
		kulcs.kezben(true)
		szerelo = true
	if kulcs_vm:
		kulcs_vm.queue_free()
		kulcs_vm = null
	if kulcs:
		kulcs_vm = Node3D.new()
		var m: Node3D = Szerszam.gyertyakulcs_mesh() if kulcs.meret == 21 else Szerszam.kulcs_mesh(kulcs.meret)
		# a kulcs előre-balra mutat, a lapjával felénk (a gyűrűs vége elöl)
		var hossz_ir := Vector3(-0.3, 0.3, -1.0).normalized()
		var xa := -hossz_ir
		var ya := (Vector3(0.25, 0.6, 1.0) - xa * xa.dot(Vector3(0.25, 0.6, 1.0))).normalized()
		if kulcs.meret != 21:
			m.basis = Basis(xa, ya, xa.cross(ya))
		else:
			m.basis = Basis(Vector3.RIGHT, deg_to_rad(-70.0))
		kulcs_vm.add_child(m)
		kulcs_vm.position = Vector3(0.17, -0.14, -0.4)
		cam.add_child(kulcs_vm)

func _build_katt() -> void:
	# racsnis kattanás: rövid, lecsengő fémes zaj
	var rate := 22050
	var n := int(rate * 0.035)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	for i in range(n):
		var t := float(i) / rate
		var v := (rng.randf_range(-1.0, 1.0) * 0.6 + sin(t * TAU * 3100.0) * 0.4) * exp(-t * 160.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	_katt = AudioStreamPlayer.new()
	_katt.stream = w
	_katt.volume_db = -6.0
	add_child(_katt)

func _enter_seat(s: Node3D) -> void:
	seat = s
	crouching = false
	cap.height = 1.8
	col.position.y = 0.0
	col.disabled = true
	head.position.y = HEAD_STAND
	var car := s.get_parent() as Node3D
	seat_yaw = 0.0
	head.rotation.x = -0.12
	_follow_seat()
	if "driver" in car:
		car.driver = self

func _toggle_door_from_inside() -> void:
	# bentről: amelyik ajtóra nézel (pl. az utasoldali), azt; különben a vezetőoldalit
	var c = ray.get_collider() if ray.is_colliding() else null
	if c is Door and (c as Node).get_parent() == seat.get_parent():
		c.toggle()
		return
	var d = seat.get_meta("door") if seat.has_meta("door") else null
	if d != null:
		d.toggle()

func _exit_seat() -> void:
	var car := seat.get_parent() as Node3D
	if car is RigidBody3D and (car as RigidBody3D).linear_velocity.length() > 1.5:
		_msg = "Előbb állj meg!"
		_msg_t = 1.5
		return
	var sd = seat.get_meta("door") if seat.has_meta("door") else null
	if sd != null and not sd.is_open and not sd.ures():
		_msg = "Előbb nyisd ki az ajtót: [Q]"
		_msg_t = 1.5
		return
	# kiszállás az ajtó felől; ha ott fal van, a másik oldalon vagy a tetőn át
	var spots := [car.to_global(seat.get_meta("seat_exit")),
		car.to_global(Vector3(1.25, 0.92, 0.15)), car.to_global(Vector3(0, 2.3, 0.2))]
	var dest: Vector3 = spots[0]
	for p in spots:
		if _is_free(p, car):
			dest = p
			break
	var yaw := global_rotation.y
	if "driver" in car:
		car.driver = null
	seat = null
	global_transform = Transform3D(Basis(Vector3.UP, yaw), dest)
	# Az ütközést csak két fizikai lépés múlva kapcsoljuk vissza. Ha rögtön bekapcsolnánk, a fizika
	# úgy venné, hogy a test az ülésből a kiszállási pontig "átsöpört" az autón, és meglökné
	# (ettől repült el az autó).
	_col_wait = 2
	velocity = Vector3.ZERO

func _is_free(p: Vector3, car: Node) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.1, 0))
	var ex: Array[RID] = [get_rid()]
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
