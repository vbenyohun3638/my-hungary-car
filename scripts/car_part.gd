class_name CarPart
extends RigidBody3D
# Egy felvehető autóalkatrész.

var part_id: String = ""
var part_name: String = ""
var mounted_slot = null   # CarSlot, ha fel van szerelve
