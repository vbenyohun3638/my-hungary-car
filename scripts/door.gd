class_name Door
extends StaticBody3D
# Nyitható/csukható ajtó, motorháztető, csomagtérajtó. A test a zsanérnál van.
# axis "y": ajtó (függőleges zsanér), axis "x": motorháztető / csomagtérajtó (vízszintes zsanér).

var is_open := false
var axis := "y"
var base_y := 0.0        # alap elforgatás (fok), csak az "y" tengelynél
var open_angle := -100.0 # ennyivel fordul el nyitáskor (fok)
var label := "Ajtó"
var _tween: Tween

func toggle() -> void:
	is_open = not is_open
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var base := base_y if axis == "y" else 0.0
	var target := base + (open_angle if is_open else 0.0)
	_tween.tween_property(self, "rotation_degrees:" + axis, target, 0.45)
