class_name Motorallapot
extends RefCounted
# Az autó motorjának és elektromos rendszerének állapota: benzin, akkumulátor, gyújtás.
# Minden alkatrésznek van egy azonosítója (alkatreszek): ha valamelyik hiányzik (false),
# a motor nem indul vagy leáll. A későbbi szétszerelés ugyanezeket az azonosítókat
# fogja ki- és bekapcsolni (ld. beszerel / kiszerel).

const TANK_L := 40.0             # tank mérete literben
const KAPACITAS_AH := 45.0       # akkumulátor

var benzin := 10.0               # liter a tankban
var akku := 0.80                 # akkumulátor töltöttsége 0..1

# alkatrész-azonosító -> fel van-e szerelve
var alkatreszek := {
	"akkumulator": true,
	"akku_saruk": true,          # a kábelsaruk rá vannak-e kötve
	"onindito": true,
	"generator": true,           # menet közben ez tölti az akkut
	"benzinszivattyu": true,
	"gyujtoeloszto": true,
	"gyujtokabelek": true,
	"gyujtogyertya_1": true,
	"gyujtogyertya_2": true,
	"gyujtogyertya_3": true,
	"gyujtogyertya_4": true,
	"kerek_elso_bal": true,
	"kerek_elso_jobb": true,
	"kerek_hatso_bal": true,
	"kerek_hatso_jobb": true,
}

# A szétszerelhető motor részei (a szerelés tölti fel a motor_helyek.json alapján):
# alkatrész-azonosító -> magyar név. Ami ezek közül hiányzik vagy laza, attól nem indul a motor.
var motor_reszek := {}
# ezek nélkül jár a motor, de nem hajt (a váltó, a kuplung és a hajtómű)
const HAJTASLANC := ["kuplung", "valto", "hajtomu"]
# ezek nélkül is beindul (a generátor nem tölt, a kipufogó hangos)
const NEM_KELL_INDULASHOZ := ["huto", "generator", "generator_szij", "leomlo", "kuplung", "valto", "hajtomu"]

func hajtas_van() -> bool:
	for id in HAJTASLANC:
		if motor_reszek.has(id) and not van(id):
			return false
	return true

func tolt() -> bool:
	return van("generator") and van("generator_szij")

# az első hiányzó motoralkatrész neve ("" ha minden megvan)
func hianyzo_motorresz() -> String:
	for id in motor_reszek:
		if id in NEM_KELL_INDULASHOZ:
			continue
		if not van(id):
			return motor_reszek[id]
	return ""

func van(id: String) -> bool:
	return alkatreszek.get(id, false)

func beszerel(id: String) -> void:
	alkatreszek[id] = true

func kiszerel(id: String) -> void:
	alkatreszek[id] = false

# ---------------------------------------------------------------- elektromosság

func akku_bekotve() -> bool:
	return van("akkumulator") and van("akku_saruk")

func villany_van() -> bool:
	# van-e áram a műszerfalon (gyújtás állásban)
	return akku_bekotve() and akku > 0.04

func feszultseg(jar: bool) -> float:
	if not akku_bekotve():
		return 0.0
	var v := 11.6 + 1.1 * clampf(akku, 0.0, 1.0)   # 11,6 V (üres) .. 12,7 V (teli)
	if jar and tolt():
		v = 14.1
	return v

# ---------------------------------------------------------------- gyújtás és benzin

func mukodo_hengerek() -> int:
	# hány henger kap szikrát (ha nincs elosztó vagy kábel, egyik sem)
	if not (van("gyujtoeloszto") and van("gyujtokabelek")):
		return 0
	var n := 0
	for i in range(1, 5):
		if van("gyujtogyertya_%d" % i):
			n += 1
	return n

func kap_benzint() -> bool:
	return benzin > 0.02 and van("benzinszivattyu")

func indithato() -> String:
	# üres szöveg, ha elindulhat; különben az ok (teszteléshez és súgóhoz)
	if not akku_bekotve():
		return "nincs áram (akkumulátor)"
	if akku < 0.12:
		return "lemerült akkumulátor"
	if not van("onindito"):
		return "nincs önindító"
	var h := hianyzo_motorresz()
	if h != "":
		return "hiányzik vagy laza: %s" % h
	if mukodo_hengerek() < 2:
		return "nincs szikra (gyújtás)"
	if not kap_benzint():
		return "nincs benzin"
	# kerék és felfüggesztés nélkül is beindul (csak nem tud elmenni)
	return ""

func jarhat() -> bool:
	# járó motor ennyivel még megy (önindító nem kell hozzá)
	return villany_van() and mukodo_hengerek() >= 2 and kap_benzint() and hianyzo_motorresz() == ""

# ---------------------------------------------------------------- időbeli változás

func frissit(delta: float, gyujtas: bool, inditas: bool, jar: bool, rpm: float, gaz: float) -> void:
	if akku_bekotve():
		var aram := 0.0                             # amper (+ = merít)
		if gyujtas:
			aram += 6.0                             # műszerfal, gyújtás, szivattyú
		if inditas and van("onindito"):
			aram += 140.0                           # önindító
		if jar and tolt():
			aram -= 22.0 * clampf(rpm / 2500.0, 0.3, 1.0)   # a generátor tölt
		akku = clampf(akku - aram * delta / 3600.0 / KAPACITAS_AH * 6.0, 0.0, 1.0)
	if jar:
		# fogyasztás: alapjáraton kb. 0,8 l/óra, teljes gázon magas fordulaton kb. 15 l/óra
		var l_per_h := 0.8 + 14.0 * gaz * clampf(rpm / 5500.0, 0.2, 1.2)
		benzin = maxf(0.0, benzin - l_per_h / 3600.0 * delta)

func tankol(liter: float) -> float:
	# visszaadja, mennyi fért bele
	var befer := minf(liter, TANK_L - benzin)
	benzin += befer
	return befer
