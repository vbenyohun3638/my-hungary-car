class_name Csavar
extends Area3D
# Egy csavar vagy anya egy szerelési helyen (CarSlot). A célkereszttel rá kell nézni,
# és a megfelelő méretű kulccsal a görgővel lehet ki- és becsavarni.
# allas: 0 = kicsavarva (kint), LEPES = meghúzva.

const LEPES := 8

var meret := 10                  # kulcsméret mm-ben (a gyertyakulcsé 21)
var nev := "csavar"
var allas := LEPES
var tengely := Vector3.UP        # a csavar tengelye kifelé (a saját koordinátáiban)
var ut := 0.012                  # teljesen kilazítva ennyit jön ki
var rejtve_ha_kint := true       # kicsavarva eltűnik (a zsebedbe kerül)
var slot                         # CarSlot
var forgo: Node3D                # ez forog/mozog (a csavar látható része)
var a_resz := false              # a csavar maga az alkatrész (gyertya): azt forgatja és emeli ki

func _init() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	forgo = Node3D.new()
	forgo.name = "Forgo"
	add_child(forgo)

func setup(p_nev: String, p_meret: int, p_tengely: Vector3, p_ut: float, sugar := 0.018) -> void:
	nev = p_nev
	meret = p_meret
	tengely = p_tengely.normalized()
	ut = p_ut
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = sugar
	cs.shape = sh
	add_child(cs)

func kulcs_nev() -> String:
	if meret == 0:
		return "kézzel"
	return "gyertyakulcs" if meret == 21 else "%d-es kulcs" % meret

func aktiv() -> bool:
	return slot != null and slot.mounted != null and slot.hozzaferheto()

# egy racsnis lépés: +1 húz, -1 lazít. Visszaadja, hogy történt-e változás.
func lep(d: int) -> bool:
	var uj := clampi(allas + d, 0, LEPES)
	if uj == allas or not aktiv():
		return false
	allas = uj
	frissit()
	slot.csavar_valtozott()
	return true

func frissit() -> void:
	var ki := 1.0 - float(allas) / LEPES
	var szog := float(LEPES - allas) * PI / 3.0     # meghúzva 0 (az eredeti helyzet)
	var tr := Transform3D(Basis(tengely, szog), tengely * ut * ki)
	forgo.transform = tr
	forgo.visible = not (rejtve_ha_kint and (allas == 0 or not aktiv()))
	if a_resz and slot.mounted != null:
		# a gyertya maga forog és jön ki a hengerfejből
		slot.mounted.transform = slot.felszerelt_transform(slot.mounted) * tr
	reteg()

# üres vagy eltakart helyen a csavart nem lehet célba venni
func reteg() -> void:
	collision_layer = 2 if aktiv() else 0
