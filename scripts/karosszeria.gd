class_name KarosszeriaSzereles
extends Node
# A karosszéria és a beltér leszerelhető részei: két ajtó, motorháztető, csomagtérajtó,
# kormány, műszerfal, a két első ülés és a hátsó ülés. Ugyanaz a rendszer, mint a motornál:
# fix hely (CarSlot), csavarok (Csavar, a kulccsal ki-/becsavarhatók), zöld kiemelés, és kézben
# a jó helyre nézve zöld árnykép + [bal klikk] beszerelés.
#
# A nyitható részek (ajtók, motorháztető, csomagtérajtó) a zsanérjuknál lévő Door csomópont
# gyerekei maradnak: a zsanércsavarok csak nyitott állásban érhetők el. Kicsavarás után a
# részre nézve [E] = levétel. Hiányzó ajtónál az ütközője kikapcsol, és be lehet ülni.
# Az AutoSzereles (assembly.gd) "Karosszeria" gyereke; a helyek az AutoSzereles listájában is benne
# vannak (fejlesztői menü: összerakás).

var asm: AutoSzereles
var car: Jarmu
var ajtok := {}          # Door -> CarSlot
var kormany_slot: CarSlot
var muszerfal_slot: CarSlot
var ules_slotok := {}    # "bal" / "jobb" / "hatso" -> CarSlot
var vezetoules: Node3D

func epit(p_asm: AutoSzereles, p_car: Jarmu, model: Node3D) -> void:
	asm = p_asm
	car = p_car
	Motorter.tetocsik(car, model)
	_nyithato("Nyitható_ajto_bal", "ajto_bal", "Bal ajtó", 16.0, 12,
		[Vector3(0.0, 0.17, 0.02), Vector3(0.0, -0.21, 0.02)], Vector3.FORWARD,
		Vector3(0.0, 0.0, 0.63), Vector3(0.08, 0.62, 1.24))
	_nyithato("Nyitható_ajto_jobb", "ajto_jobb", "Jobb ajtó", 16.0, 12,
		[Vector3(0.0, 0.17, 0.02), Vector3(0.0, -0.21, 0.02)], Vector3.FORWARD,
		Vector3(0.0, 0.0, 0.63), Vector3(0.08, 0.62, 1.24))
	# motorháztető: a két hátsó zsanéron 2-2 csavar (alulról, nyitva érhető el)
	_nyithato("Nyitható_motorhaztet", "motorhaztet", "Motorháztető", 9.0, 10,
		[Vector3(-0.52, -0.025, -0.05), Vector3(-0.52, -0.025, -0.11), Vector3(0.52, -0.025, -0.05), Vector3(0.52, -0.025, -0.11)],
		Vector3.DOWN, Vector3(0, -0.17, -0.51), Vector3(1.36, 0.10, 1.06))
	# csomagtérajtó: a tetőn lévő két zsanéron 2-2 csavar
	_nyithato("Nyitható_csomagtarto_ajto", "csomagtarto_ajto", "Csomagtérajtó", 12.0, 10,
		[Vector3(-0.42, -0.03, 0.04), Vector3(-0.42, -0.03, 0.10), Vector3(0.42, -0.03, 0.04), Vector3(0.42, -0.03, 0.10)],
		Vector3.DOWN, Vector3(0, -0.305, 0.28), Vector3(1.2, 0.10, 0.84))
	_kormany()
	_muszerfal(model)
	_ules(model, "bal", "Vezetőülés", ["belso__ules_bal_"], 14.0)
	_ules(model, "jobb", "Utasülés", ["belso__ules_jobb_"], 14.0)
	_ules(model, "hatso", "Hátsó ülés", ["belso__hatso_ules"], 12.0)
	if kormany_slot != null and muszerfal_slot != null:
		muszerfal_slot.takaro.append(kormany_slot)      # a műszerfal csak kormány nélkül jön ki
	for s in _slotok():
		if s.mounted != null:
			s.set_meta("eredeti", s.mounted)
			_alak_igazit(s.mounted)
		for c in s.csavarok:
			c.reteg()
	frissit()

# a laza (kézben / a földön lévő) rész ütközője a látható alakhoz igazodik: így jól megfogható
func _alak_igazit(p: CarPart) -> void:
	if p.laza_alak == null or not (p.laza_alak.shape is BoxShape3D):
		return
	var b := Alkatreszpolc.helyi_doboz(p)
	(p.laza_alak.shape as BoxShape3D).size = b.size.max(Vector3(0.03, 0.03, 0.03))
	p.laza_alak.position = b.get_center()

func _slotok() -> Array:
	var out: Array = ajtok.values()
	for s in [kormany_slot, muszerfal_slot]:
		if s != null:
			out.append(s)
	out.append_array(ules_slotok.values())
	return out

# ---------------------------------------------------------------- segédek

func _uj_slot(parent: Node3D, t: Transform3D, part_id: String, nev: String) -> CarSlot:
	var s := CarSlot.new()
	s.name = "Hely_" + part_id
	s.part_id = part_id
	s.slot_name = nev + " helye"
	s.transform = t
	s.sugar = 0.35
	s.on_change = asm._slot_valtozott
	parent.add_child(s)
	asm.slots.append(s)
	return s

# a CarPart; felszerelve csak egy apró ütközője van (a nagy dobozt a Door / az autó adja)
func _uj_resz(part_id: String, nev: String, tomeg: float, doboz_pos: Vector3, doboz_meret: Vector3) -> CarPart:
	var p := CarPart.new()
	p.name = nev.replace(" ", "_")
	p.part_id = part_id
	p.part_name = nev
	p.mass = tomeg
	p.continuous_cd = true
	var laza := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = doboz_meret
	laza.shape = bs
	laza.position = doboz_pos
	p.add_child(laza)
	var fix := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.01
	fix.shape = sp
	fix.position = doboz_pos
	fix.disabled = true
	p.add_child(fix)
	p.laza_alak = laza
	p.fix_alak = fix
	return p

func _csavarok(s: CarSlot, pontok: Array, meret: int, tengely: Vector3, nev: String) -> void:
	for pos in pontok:
		var c := Csavar.new()
		c.name = "Csavar_" + nev.replace(" ", "_")
		c.setup(nev, meret, tengely, 0.018, 0.017)
		c.position = pos
		s.add_csavar(c)
		AutoSzereles.hatlap(c.forgo, Vector3.ZERO, meret, meret * 0.0007, tengely)
		AutoSzereles.henger(c.forgo, -tengely * 0.006, meret * 0.00042, 0.012,
			AutoSzereles.anyag(Color(0.5, 0.5, 0.5), 0.4, 0.8), AutoSzereles._tengely_rot(tengely), 8)

# a meshek átrakása az új szülőbe, a helyük megtartásával (a szülő a régi szülő gyereke vagy testvére)
static func _atrak(n: Node3D, uj: Node3D) -> void:
	var g := n.global_transform if n.is_inside_tree() else Transform3D()
	n.owner = null
	if n.is_inside_tree() and uj.is_inside_tree():
		n.reparent(uj, true)
		n.global_transform = g
	else:
		var t := n.transform
		var p := n.get_parent()
		if p != null:
			p.remove_child(n)
		uj.add_child(n)
		n.transform = t

# ---------------------------------------------------------------- ajtók, motorháztető, csomagtérajtó

func _nyithato(door_nev: String, part_id: String, nev: String, tomeg: float, meret: int, csavar_pos: Array,
		tengely: Vector3, doboz_pos: Vector3, doboz_meret: Vector3) -> void:
	var d := car.get_node_or_null(door_nev) as Door
	if d == null:
		return
	var p := _uj_resz(part_id, nev, tomeg, doboz_pos, doboz_meret)
	for n in d.get_children():
		if n is MeshInstance3D or (n is Node3D and not (n is CollisionShape3D)):
			var t := (n as Node3D).transform
			n.owner = null
			d.remove_child(n)
			p.add_child(n)
			(n as Node3D).transform = t
	var s := _uj_slot(d, Transform3D(), part_id, nev)
	s.nyitva_kell = d
	s.sugar = 0.45
	_csavarok(s, csavar_pos, meret, tengely, "zsanércsavar")
	d.resz_slot = s
	ajtok[d] = s
	s.felszerel(p, true)

# ---------------------------------------------------------------- kormány

func _kormany() -> void:
	var piv: Node3D = car._steer_pivot
	if piv == null:
		return
	var sw := piv.get_node_or_null("belso__kormany") as Node3D
	var p := _uj_resz("kormany", "Kormány", 2.5, Vector3.ZERO, Vector3(0.40, 0.40, 0.09))
	if sw != null:
		var t := sw.transform
		sw.owner = null
		piv.remove_child(sw)
		p.add_child(sw)
		sw.transform = t
	kormany_slot = _uj_slot(piv, Transform3D(), "kormany", "Kormány")
	kormany_slot.sugar = 0.25
	# a kormányagy közepén egy 19-es anya (a kormányoszlop tengelyén, a vezető felé)
	_csavarok(kormany_slot, [Vector3(0, 0, 0.035)], 19, Vector3.BACK, "kormányanya")
	kormany_slot.felszerel(p, true)

# ---------------------------------------------------------------- műszerfal

const MUSZERFAL := ["belso__muszerfal", "belso__muszerfal_teto", "belso__orahaz", "belso__orakeret", "belso__orafal",
	"belso__muszeregyseg", "belso__szellozo", "belso__kapcsolo", "belso__kesztyutarto", "belso__radio",
	"belso__futes", "belso__kozepkonzol"]

func _muszerfal(model: Node3D) -> void:
	var hely := Vector3(0.0, 0.52, -0.70)
	var p := _uj_resz("muszerfal", "Műszerfal", 9.0, Vector3(0, 0.20, 0), Vector3(1.50, 0.42, 0.36))
	var lista := []
	for n in model.get_children():
		var nm := String(n.name)
		for m in MUSZERFAL:
			if nm == m or nm.begins_with(m + "_"):
				lista.append(n)
				break
	for n in lista:
		var t: Transform3D = model.transform * (n as Node3D).transform
		n.owner = null
		model.remove_child(n)
		p.add_child(n)
		(n as Node3D).transform = Transform3D(t.basis, t.origin - hely)
	# a mutatók és a visszajelző lámpák a műszeregységen (vehicle.gd): a műszerfallal együtt jönnek
	for n in car.get_children():
		if not (n is Node3D) or n is CollisionShape3D:
			continue
		var pos := (n as Node3D).position
		var muszer := pos.x > -0.6 and pos.x < 0.0 and pos.y > 0.78 and pos.y < 0.95 and pos.z > -0.62 and pos.z < -0.57
		if muszer and (String(n.name).begins_with("Mutato_") or n is MeshInstance3D):
			var t := (n as Node3D).transform
			car.remove_child(n)
			p.add_child(n)
			(n as Node3D).transform = Transform3D(t.basis, t.origin - hely)
	muszerfal_slot = _uj_slot(car, Transform3D(Basis(), hely), "muszerfal", "Műszerfal")
	muszerfal_slot.sugar = 0.5
	# 4 db 10-es: két szélén az ajtónyílásnál, kettő középen a konzol alján
	_csavarok(muszerfal_slot, [Vector3(-0.72, 0.22, 0.08), Vector3(0.72, 0.22, 0.08)], 10, Vector3.BACK, "műszerfal csavar")
	_csavarok(muszerfal_slot, [Vector3(-0.12, -0.04, 0.17), Vector3(0.12, -0.04, 0.17)], 10, Vector3.BACK, "műszerfal csavar")
	muszerfal_slot.felszerel(p, true)

# ---------------------------------------------------------------- ülések

func _ules(model: Node3D, kulcs: String, nev: String, elotagok: Array, tomeg: float) -> void:
	var lista := []
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for n in model.get_children():
		var nm := String(n.name)
		for e in elotagok:
			if nm.begins_with(e) and n is MeshInstance3D:
				lista.append(n)
				var b: AABB = (n as MeshInstance3D).transform * (n as MeshInstance3D).get_aabb()
				lo = lo.min(b.position)
				hi = hi.max(b.end)
				break
	if lista.is_empty():
		return
	var hely := Vector3((lo.x + hi.x) / 2.0, lo.y, (lo.z + hi.z) / 2.0)
	var meret := hi - lo
	var p := _uj_resz("ules_" + kulcs, nev, tomeg, Vector3(0, meret.y / 2.0, 0), meret)
	for n in lista:
		var t: Transform3D = model.transform * (n as Node3D).transform
		n.owner = null
		model.remove_child(n)
		p.add_child(n)
		(n as Node3D).transform = Transform3D(t.basis, t.origin - hely)
	var s := _uj_slot(car, Transform3D(Basis(), hely), "ules_" + kulcs, nev)
	s.sugar = 0.4
	var hx := meret.x / 2.0 - 0.06
	var hz := meret.z / 2.0 - 0.07
	if kulcs == "hatso":
		# a hátsó ülés alja elöl két csavarral a padlóhoz
		_csavarok(s, [Vector3(-hx + 0.1, 0.02, -hz), Vector3(hx - 0.1, 0.02, -hz)], 12, Vector3.UP, "ülés csavar")
	else:
		# a sínek négy végén egy-egy 14-es csavar
		_csavarok(s, [Vector3(-hx, 0.012, -hz), Vector3(hx, 0.012, -hz), Vector3(-hx, 0.012, hz), Vector3(hx, 0.012, hz)], 14, Vector3.UP, "ülés csavar")
	ules_slotok[kulcs] = s
	s.felszerel(p, true)
	if kulcs == "bal":
		vezetoules = car.get_node_or_null("Vezetoules")
		if vezetoules != null:
			vezetoules.set_meta("ules_slot", s)

# ---------------------------------------------------------------- állapot

# hiányzó ajtó: a Door ütközője ki (különben láthatatlan fal lenne); hiányzó vezetőülés: nem lehet
# beülni; hiányzó kormány: nem lehet kormányozni
func frissit() -> void:
	for d in ajtok:
		var s: CarSlot = ajtok[d]
		for ch in (d as Node).get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = s.mounted == null
	if vezetoules != null and ules_slotok.has("bal"):
		for ch in vezetoules.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = ules_slotok["bal"].mounted == null
	car.kormany_ok = kormany_slot == null or kormany_slot.rogzitve()

# ---------------------------------------------------------------- szétszedés / összerakás

# a garázs nyugati fala (belső síkja) és a lerakóhelyek
const FAL_X := 10.17
const PANEL_Z0 := 1.42           # a falnak támasztott lemezek a gumik után kezdődnek ...
const PANEL_Z1 := 6.76           # ... és a sarokban álló motoremelő előtt érnek véget
const PAD_X := 17.50             # a munkapad közepe (x 17.15..17.85, teteje y 0.905)
const PAD_Y := 0.905
const PAD_Z0 := 1.28
const PADLO_Y := 0.032
const KOZ := 0.06

# minden karosszéria- és beltéri elemet leszerel: az ajtók, a motorháztető és a csomagtérajtó
# egymás mellett a nyugati falnak támasztva, előttük a padlón az ülések (háttal a falnak), a
# műszerfal és a kormány a munkapadon (a bal végén és a közepén; a jobb végén a szerszámkoffer)
func szetszed() -> void:
	var lista: Array = asm._sorrend(_slotok())
	lista.reverse()
	var reszek := {}
	for s in lista:
		if s.mounted != null:
			var p: CarPart = s.leszerel()
			p.set_felszerelve(false)
			reszek[p.part_id] = p
	var szulo: Node = car.get_parent()
	# lemezek a fal mentén: z irányban egymás után, mind közvetlenül a falnak dőlve
	var z := PANEL_Z0
	var aj_z0 := INF
	var aj_z1 := -INF
	var aj_x1 := FAL_X + 0.3
	for id in ["csomagtarto_ajto", "motorhaztet", "ajto_bal", "ajto_jobb"]:
		if reszek.has(id):
			var z0 := z
			z = _tamaszt(reszek[id], szulo, z) + KOZ
			if id.begins_with("ajto"):
				aj_z0 = minf(aj_z0, z0)
				aj_z1 = maxf(aj_z1, z - KOZ)
				aj_x1 = maxf(aj_x1, (reszek[id].global_transform * Alkatreszpolc.helyi_doboz(reszek[id])).end.x)
	if aj_z0 == INF:
		aj_z0 = PANEL_Z0
		aj_z1 = PANEL_Z1
	if z - KOZ > PANEL_Z1:
		push_warning("A lemezek nem férnek el a nyugati falnál: %.2f" % z)
	# ülések a lemezek előtt, a támlájuk a fal felé
	var ules: Array = []
	var hossz := 0.0
	for id in ["ules_bal", "ules_jobb", "ules_hatso"]:
		if reszek.has(id):
			ules.append(reszek[id])
			hossz += _forgatva(reszek[id], Basis(Vector3.UP, -PI / 2.0)).size.z + 0.10
	# az ajtók előtt, középre igazítva
	z = maxf(PANEL_Z0, (aj_z0 + aj_z1) / 2.0 - (hossz - 0.10) / 2.0)
	var ules_x := aj_x1 + 0.06
	for p in ules:
		var bas := Basis(Vector3.UP, -PI / 2.0)
		var bw := _forgatva(p, bas)
		var hova := Vector3(ules_x - bw.position.x, PADLO_Y + 0.002 - bw.position.y, z - bw.position.z)
		asm.felf._lerak(p, szulo, Transform3D(bas, hova))
		z += bw.size.z + 0.10
	# a munkapadon: a műszerfal hosszában (az eleje a szoba felé), mellette laposan a kormány
	z = PAD_Z0
	if reszek.has("muszerfal"):
		var bas := Basis(Vector3.UP, -PI / 2.0)
		var bw := _forgatva(reszek["muszerfal"], bas)
		var hova := Vector3(PAD_X - bw.get_center().x, PAD_Y + 0.002 - bw.position.y, z - bw.position.z)
		asm.felf._lerak(reszek["muszerfal"], szulo, Transform3D(bas, hova))
		z += bw.size.z + 0.12
	if reszek.has("kormany"):
		var p: CarPart = reszek["kormany"]
		var bas := _laposan(Alkatreszpolc.helyi_doboz(p))
		var bw := _forgatva(p, bas)
		var hova := Vector3(PAD_X - bw.get_center().x, PAD_Y + 0.002 - bw.position.y, z - bw.position.z)
		asm.felf._lerak(p, szulo, Transform3D(bas, hova))
	frissit()
	asm.sync()

func _forgatva(p: CarPart, bas: Basis) -> AABB:
	return Transform3D(bas, Vector3.ZERO) * Alkatreszpolc.helyi_doboz(p)

# a lemezt élére állítva a falnak támasztja, a fal mentén z0-tól; visszaadja, meddig ér (z).
# Irányok a rész saját (autó szerinti) tengelyeiben: n = a lemez külső oldala (a szoba felé néz),
# w = a fal mentén fekvő irány; n × w mutat lefelé (azon az élén áll).
const TAMASZ := {
	"ajto_bal": [Vector3(-1, 0, 0), Vector3(0, 0, -1)],
	"ajto_jobb": [Vector3(1, 0, 0), Vector3(0, 0, 1)],
	"motorhaztet": [Vector3(0, 0.95, -0.31), Vector3(0, 0, 1)],          # az oldalélén áll
	"csomagtarto_ajto": [Vector3(0, 0.6, 0.8), Vector3(0, 0, 1)],        # az oldalélén áll
}

func _tamaszt(p: CarPart, szulo: Node, z0: float) -> float:
	var b := Alkatreszpolc.helyi_doboz(p)
	var t: Array = TAMASZ.get(p.part_id, [Vector3(1, 0, 0), Vector3(0, 0, 1)])
	var n: Vector3 = (t[0] as Vector3).normalized()
	var w: Vector3 = t[1]
	w = (w - n * w.dot(n)).normalized()
	var u := n.cross(w)
	# helyi (n, w, u) -> világ (+X, +Z, -Y)
	var helyi := Basis(n, w, u)
	var vilag := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	var bas := vilag * helyi.inverse()
	bas = Basis(Vector3.BACK, deg_to_rad(5.0)) * bas     # a teteje a fal felé dől
	var bw: AABB = Transform3D(bas, Vector3.ZERO) * b
	var hova := Vector3(FAL_X + 0.02 - bw.position.x, PADLO_Y + 0.002 - bw.position.y, z0 - bw.position.z)
	asm.felf._lerak(p, szulo, Transform3D(bas, hova))
	return z0 + bw.size.z

# fektetve: a legkisebb kiterjedése legyen függőleges
func _laposan(b: AABB) -> Basis:
	var bas := Basis()
	var legjobb := INF
	for jelolt in [Basis(), Basis(Vector3.RIGHT, PI / 2.0), Basis(Vector3.FORWARD, PI / 2.0)]:
		var h: float = (Transform3D(jelolt, Vector3.ZERO) * b).size.y
		if h < legjobb - 0.01:
			legjobb = h
			bas = jelolt
	return bas

# minden karosszéria- és beltéri elem a helyére, minden csavar meghúzva
func osszerak() -> int:
	var n := 0
	for s in asm._sorrend(_slotok()):
		if s.mounted == null:
			var p = s.get_meta("eredeti") if s.has_meta("eredeti") else null
			if p == null or not is_instance_valid(p) or p.mounted_slot != null:
				continue
			(p as CarPart).freeze = false
			s.felszerel(p, true)
			n += 1
		else:
			for c in s.csavarok:
				if c.allas != Csavar.LEPES:
					c.allas = Csavar.LEPES
					c.frissit()
					n += 1
	frissit()
	asm.sync()
	return n
