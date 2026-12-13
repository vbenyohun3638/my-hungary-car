class_name CarPart
extends RigidBody3D
# Egy felvehető autóalkatrész. Felszerelve (mounted_slot) mozdulatlanul az autón ül,
# és csak a szerelési sugár (2. réteg) éri el.

var part_id: String = ""
var part_name: String = ""
var oldal := 0             # kereknél: melyik oldalra készült (-1 bal, +1 jobb)
var mounted_slot = null    # CarSlot, ha fel van szerelve
var laza_alak: CollisionShape3D = null   # kézben / a földön (doboz)
var fix_alak: CollisionShape3D = null    # felszerelve (pontos, üreges háló: be lehet látni a belsejébe)

func set_felszerelve(v: bool) -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = v
	collision_layer = 2 if v else 1
	collision_mask = 0 if v else 5      # 1 = világ, 4 = az autó ajtói, motorháztetője (Jarmu.SAJAT_RETEG)
	if fix_alak != null and laza_alak != null:
		fix_alak.disabled = not v
		laza_alak.disabled = v
	if v:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
