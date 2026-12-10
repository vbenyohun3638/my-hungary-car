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

func _ready() -> void:
	_setup_inputs()

	col = CollisionShape3D.new()
	cap = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	add_child(col)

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
	ray.collision_mask = 3   # 1 = világ/alkatrész, 2 = szerelési helyek
	ray.add_exception(self)
	head.add_child(ray)

	hold_point = Node3D.new()
	hold_point.position = Vector3(0, -0.25, -1.4)
	head.add_child(hold_point)

	_build_hud()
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
	if event is InputEventMouseMotion and captured:
		if seat:
			seat_yaw = clamp(seat_yaw - event.relative.x * SENS, -2.0, 2.0)
		else:
			rotate_y(-event.relative.x * SENS)
		head.rotation.x = clamp(head.rotation.x - event.relative.y * SENS, -1.5, 1.5)
	elif event.is_action_pressed("interact") and captured:
		_interact()
	elif event.is_action_pressed("car_door") and captured and seat:
		_toggle_door_from_inside()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not captured:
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
	head.position.y = lerp(head.position.y, hy, clamp(delta * 12.0, 0.0, 1.0))

	# mozgás
	var input_dir := Input.get_vector("left", "right", "forward", "back")
	var dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var spd := SPEED * (1.8 if Input.is_action_pressed("sprint") and not crouching else 1.0)
	if crouching:
		spd *= 0.5
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump") and not crouching:
		velocity.y = JUMP_SPEED
	else:
		velocity.y = 0.0
	move_and_slide()

	# a kézben tartott alkatrész követi a kéz pontját
	if held:
		var diff := hold_point.global_position - held.global_position
		held.linear_velocity = (diff * 12.0).limit_length(15.0)
		held.angular_velocity = Vector3.ZERO

	_update_hud()

func _process(delta: float) -> void:
	if seat:
		_follow_seat()
	if _msg_t > 0.0:
		_msg_t -= delta

func _follow_seat() -> void:
	var car := seat.get_parent() as Node3D
	var b := car.global_basis.orthonormalized() * Basis(Vector3.UP, seat_yaw)
	var eye := car.to_global(seat.get_meta("seat_eye"))
	global_transform = Transform3D(b, eye - b.y * HEAD_STAND)

func _target_part(c) -> CarPart:
	if c is CarPart:
		return c
	if c is CarSlot and c.mounted:
		return c.mounted
	return null

func _update_hud() -> void:
	var c = ray.get_collider() if ray.is_colliding() else null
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
		if d != null and not d.is_open:
			text = "Előbb nyisd ki az ajtót"
		else:
			text = "[E] Beül: %s" % (c as Node).get_meta("car_seat")
	elif c is Door:
		text = "[E] %s: %s" % ["Becsuk" if c.is_open else "Kinyit", c.label]
	elif held:
		if c is CarSlot and c.mounted == null:
			if c.part_id == held.part_id:
				text = "[E] Felszerelés: %s" % held.part_name
			else:
				text = "Ide nem ez való (%s)" % c.slot_name
		else:
			text = "[E] Letesz"
	else:
		var tp := _target_part(c)
		if tp:
			if tp.mounted_slot:
				text = "[E] Leszerel: %s" % tp.part_name
			else:
				text = "[E] Felvesz: %s" % tp.part_name
	if _msg_t > 0.0:
		text = _msg
	prompt_label.text = text
	var car = seat.get_parent() if seat else null
	car_label.text = car.hud_text() if car != null and car.has_method("hud_text") else ""

	var slots := get_tree().get_nodes_in_group("slots")
	var done := 0
	for s in slots:
		if s.mounted != null:
			done += 1
	if slots.size() > 0 and done == slots.size():
		progress_label.text = "KÉSZ A SWIFT! (következő lépés: motor beindítása, vezetés)"
	else:
		progress_label.text = "Szerelés: %d / %d alkatrész" % [done, slots.size()]

func _interact() -> void:
	if seat:
		_exit_seat()
		return
	var c = ray.get_collider() if ray.is_colliding() else null
	if c is Node and (c as Node).has_meta("car_seat") and not held:
		var d = (c as Node).get_meta("door") if (c as Node).has_meta("door") else null
		if d == null or d.is_open:
			_enter_seat(c)
		return
	if c is Door:
		c.toggle()
		return
	if held:
		if c is CarSlot and c.mounted == null and c.part_id == held.part_id:
			_mount(held, c)
		else:
			_drop()
	else:
		var tp := _target_part(c)
		if tp:
			_pick(tp)

func _pick(p: CarPart) -> void:
	if p.mounted_slot:
		p.mounted_slot.mounted = null
		p.mounted_slot.set_ghost(true)
		p.mounted_slot = null
	p.freeze = false
	p.gravity_scale = 0.0
	p.add_collision_exception_with(self)
	ray.add_exception(p)
	held = p

func _release(p: CarPart) -> void:
	p.gravity_scale = 1.0
	p.remove_collision_exception_with(self)
	ray.remove_exception(p)

func _drop() -> void:
	var p := held
	held = null
	_release(p)

func _mount(p: CarPart, slot: CarSlot) -> void:
	held = null
	_release(p)
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.freeze = true
	p.global_transform = slot.global_transform
	slot.mounted = p
	p.mounted_slot = slot
	slot.set_ghost(false)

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
	if sd != null and not sd.is_open:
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
