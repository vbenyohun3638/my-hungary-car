class_name Hasznalhato
extends Area3D
# Egy [E]-vel használható pont (ágy, zuhany, tűzhelygomb, csap). A játékos sugara eléri
# (1. réteg), de mivel terület, nem ütközöl bele. player.gd: hasznal_szoveg() / hasznal().

var szoveg: Callable              # -> String, a súgó sor
var hasznal_fv: Callable

static func uj(pos: Vector3, meret: Vector3) -> Hasznalhato:
	var h := Hasznalhato.new()
	h.position = pos
	h.collision_layer = 1
	h.collision_mask = 0
	h.monitoring = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = meret
	cs.shape = bs
	h.add_child(cs)
	return h

func hasznal_szoveg() -> String:
	return szoveg.call() if szoveg.is_valid() else ""

func hasznal() -> void:
	if hasznal_fv.is_valid():
		hasznal_fv.call()
