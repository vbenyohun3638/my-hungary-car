class_name CarSlot
extends Area3D
# Egy hely az autón, ahová egy alkatrész felszerelhető.

var part_id: String = ""
var slot_name: String = ""
var mounted = null        # CarPart, ha foglalt
var ghost: MeshInstance3D

func set_ghost(v: bool) -> void:
	if ghost:
		ghost.visible = v
