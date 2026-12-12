class_name FejlesztoMenu
extends CanvasLayer
# Fejlesztői menü az [N] billentyűre: egy gombnyomással összerakja (vagy a polcra szedi) a motort,
# hogy teszteléskor ne kelljen mindig kézzel. Nyitva az egér szabad, a játékos nem forog.

var panel: PanelContainer
var allapot: Label

func _ready() -> void:
	layer = 5
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(380, 0)
	panel.position = Vector2(-190, -230)
	add_child(panel)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.1, 0.92)
	sb.border_color = Color(0.2, 0.85, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var cim := Label.new()
	cim.text = "Fejlesztői menü  [N]"
	cim.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	cim.add_theme_font_size_override("font_size", 20)
	v.add_child(cim)
	for b in [["Motor összerakása", _motor_ossze],
			["Minden összerakása (kerekek, akku, hűtő is)", _minden_ossze],
			["Motor szétszedése a polcra", _szetszed],
			["Felfüggesztés összerakása (kerekekkel)", _felf_ossze],
			["Felfüggesztés szétszedése a földre", _felf_szet],
			["Ajtók, motorháztető, beltér összerakása", _karo_ossze],
			["Ajtók, motorháztető, beltér szétszedése a földre", _karo_szet],
			["Tank teletöltése", _tank],
			["Akku feltöltése", _akku],
			["Bezár", _bezar]]:
		var gomb := Button.new()
		gomb.text = b[0]
		gomb.focus_mode = Control.FOCUS_NONE
		gomb.pressed.connect(b[1])
		v.add_child(gomb)
	allapot = Label.new()
	allapot.autowrap_mode = TextServer.AUTOWRAP_WORD
	allapot.custom_minimum_size = Vector2(350, 0)
	v.add_child(allapot)
	panel.visible = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_N:
		if panel.visible:
			_bezar()
		else:
			_nyit()
		get_viewport().set_input_as_handled()
	elif panel.visible and event.is_action_pressed("ui_cancel"):
		_bezar()
		get_viewport().set_input_as_handled()

func _nyit() -> void:
	panel.visible = true
	allapot.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var j = _jatekos()
	if j != null:
		j.menu_nyitva = true

func _bezar() -> void:
	panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var j = _jatekos()
	if j != null:
		j.menu_nyitva = false

func _auto():
	var t := get_tree().get_nodes_in_group("jarmu")
	return t[0] if t.size() > 0 else null

func _jatekos():
	for n in get_parent().get_children():
		if n is Player:
			return n
	return null

func _polc():
	return get_parent().get_node_or_null("MotorPolc")

func _elenged() -> void:
	var j = _jatekos()
	if j != null and j.held != null and j.held is CarPart and not (j.held is Benzinkanna):
		j._drop()

func _motor_ossze() -> void:
	var a = _auto()
	if a == null:
		return
	_elenged()
	var n: int = a.szereles.osszerak(true)
	allapot.text = "Motor összerakva (%d lépés). Indítás: %s" % [n, _indul(a)]

func _minden_ossze() -> void:
	var a = _auto()
	if a == null:
		return
	_elenged()
	var n: int = a.szereles.osszerak(false)
	allapot.text = "Minden a helyén (%d lépés). Indítás: %s" % [n, _indul(a)]

func _indul(a) -> String:
	var ok: String = a.motor.indithato()
	return "mehet" if ok == "" else ok

func _szetszed() -> void:
	var a = _auto()
	var p = _polc()
	if a == null or p == null:
		allapot.text = "Nincs meg a polc vagy az autó"
		return
	_elenged()
	a.szereles.szetszed(p)
	allapot.text = "A motor szétszedve, a részek a polcon (a blokk és a váltó előtte a földön)."

func _felf_ossze() -> void:
	var a = _auto()
	if a == null or a.szereles.felf == null:
		return
	_elenged()
	var n: int = a.szereles.felf.osszerak()
	allapot.text = "Felfüggesztés és kerekek a helyükön (%d lépés)." % n

func _felf_szet() -> void:
	var a = _auto()
	if a == null or a.szereles.felf == null:
		return
	_elenged()
	a.szereles.felf.szetszed()
	allapot.text = "A felfüggesztés szétszedve a garázs padlóján, a kerekek a falnál; az autó bakokon áll."

func _karo_ossze() -> void:
	var a = _auto()
	if a == null or a.szereles.karo == null:
		return
	_elenged()
	var n: int = a.szereles.karo.osszerak()
	allapot.text = "Ajtók, motorháztető, csomagtérajtó, kormány, műszerfal és ülések a helyükön (%d lépés)." % n

func _karo_szet() -> void:
	var a = _auto()
	if a == null or a.szereles.karo == null:
		return
	_elenged()
	a.szereles.karo.szetszed()
	allapot.text = "A karosszéria- és beltéri elemek leszerelve: az ajtók, a motorháztető és a csomagtérajtó a nyugati falnál, az ülések, a műszerfal és a kormány a munkapad előtt."

func _tank() -> void:
	var a = _auto()
	if a != null:
		a.motor.tankol(a.motor.TANK_L)
		allapot.text = "Tank: %.1f l" % a.motor.benzin

func _akku() -> void:
	var a = _auto()
	if a != null:
		a.motor.akku = 1.0
		allapot.text = "Akku feltöltve"
