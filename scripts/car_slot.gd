class_name CarSlot
extends Area3D
# Egy fix hely az autón, ahová egy alkatrész felszerelhető. Ha a kézben tartott,
# megfelelő alkatrészt a közelébe viszed, a helyére pattan. Ott marad, amíg a
# csavarjait ki nem csavarod és le nem veszed.

var part_id: String = ""         # milyen típusú alkatrész való ide (CarPart.part_id)
var slot_name: String = ""
var motor_id: String = ""        # Motorallapot azonosító (pl. gyujtogyertya_2)
var oldal := 0                   # kerekeknél: -1 bal, +1 jobb
var sugar := 0.14                # ennyire kell megközelíteni, hogy a helyére pattanjon
var mounted = null               # CarPart, ha foglalt
var csavarok: Array = []         # Csavar-ok
var on_change: Callable          # (slot) -> void, ha változik valami
var ghost: MeshInstance3D
var kell: Array = []             # CarSlot-ok: ezeknek a helyén kell lennie, mielőtt ide szerelhetsz
var takaro: Array = []           # CarSlot-ok: ha ezek fel vannak szerelve, ez a hely nem érhető el
var fuggok: Array = []           # CarSlot-ok, amelyek erre épülnek (a kell fordítottja)
var csak_emelovel := false       # csak motoremelőn lógva szerelhető be (a motor)
var csak_teljes := false         # csak akkor, ha az alkatrészen lévő összes hely kész (a motor)
var nyitva_kell = null           # Door: csak nyitott állásban érhető el (a zsanércsavarok)

func _init() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	add_to_group("slots")

func set_ghost(v: bool) -> void:
	if ghost:
		ghost.visible = v

func add_csavar(c: Csavar) -> void:
	c.slot = self
	csavarok.append(c)
	add_child(c)

# hozzá lehet-e férni (semmi sincs rajta / előtte)
func hozzaferheto() -> bool:
	if nyitva_kell != null and not nyitva_kell.is_open:
		return false
	return akadaly() == null

# ami útban van: egy felszerelt takaró vagy ráépülő alkatrész helye (vagy null)
# (ami magán az alkatrészen ül, pl. a blokkra szerelt részek, az nem akadály: azzal együtt jön)
func akadaly(resz = null):
	if resz == null:
		resz = mounted
	for s in fuggok:
		if s.mounted != null and not _rajta(s, resz):
			return s
	for s in takaro:
		if s.mounted != null and not _rajta(s, resz):
			return s
	return null

func _rajta(s, resz) -> bool:
	if resz == null:
		return false
	var n: Node = s
	while n != null:
		if n == resz:
			return true
		n = n.get_parent()
	return false

func akadaly_szoveg() -> String:
	if nyitva_kell != null and not nyitva_kell.is_open:
		return "Előbb nyisd ki: %s" % nyitva_kell.label
	var a = akadaly()
	if a == null:
		return ""
	return "Előbb vedd le: %s" % (a.mounted.part_name if a.mounted else a.slot_name)

# hiányzik-e valami, ami alá ez kerül
func hianyzo():
	for s in kell:
		if s.mounted == null and not _hordozon(s):
			return s
	return null

# ez a hely azon az alkatrészen ül, amelyik a "kell" helyre való (pl. a földön álló blokkon):
# akkor az megvan, akkor is, ha maga a blokk még nincs az autóban
func _hordozon(s) -> bool:
	var n: Node = get_parent()
	while n != null:
		if n is CarPart and n.part_id == s.part_id:
			return true
		n = n.get_parent()
	return false

# minden csavar kint van-e (le lehet venni az alkatrészt)
func szabad() -> bool:
	if not hozzaferheto():
		return false
	for c in csavarok:
		if c.allas > 0:
			return false
	return true

func rogzitve() -> bool:
	if mounted == null:
		return false
	for c in csavarok:
		if c.allas < Csavar.LEPES:
			return false
	return true

func kint_db() -> int:
	var n := 0
	for c in csavarok:
		if c.allas > 0:
			n += 1
	return n

# a felszerelt alkatrész helyzete a slot szülőjéhez képest
func felszerelt_transform(p) -> Transform3D:
	var t := transform
	if oldal != 0 and p.oldal != 0 and p.oldal != oldal:
		t = t * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)   # a másik oldali kereket megfordítjuk
	return t

func elfogad(p) -> bool:
	if csak_emelovel and not (p is CarPart and p.has_meta("emelo")):
		return false
	if csak_teljes and hianyos_resz(p) != null:
		return false
	return mounted == null and p is CarPart and p.part_id == part_id and hianyzo() == null and akadaly(p) == null

# a p alkatrészen lévő első hely, ami még nincs kész (nincs fent vagy laza), különben null
static func hianyos_resz(p):
	if p == null:
		return null
	for n in (p as Node).find_children("*", "Area3D", true, false):
		if n is CarSlot and not n.rogzitve():
			return n
	return null

func felszerel(p: CarPart, csavarok_be := false) -> void:
	mounted = p
	p.mounted_slot = self
	p.set_felszerelve(true)
	if p.get_parent() != get_parent():
		if p.get_parent():
			p.reparent(get_parent(), false)
		else:
			get_parent().add_child(p)
	p.transform = felszerelt_transform(p)
	for c in csavarok:
		c.allas = Csavar.LEPES if csavarok_be else 0
		c.frissit()
	csavar_valtozott()

func leszerel() -> CarPart:
	var p: CarPart = mounted
	mounted = null
	p.mounted_slot = null
	for c in csavarok:
		c.allas = 0
		c.frissit()
	csavar_valtozott()
	return p

func csavar_valtozott() -> void:
	if on_change.is_valid():
		on_change.call(self)
