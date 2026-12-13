class_name Falu
extends Node3D
# A falu a Balaton déli partján (Bence második vázlata, 2026-12-13): kavicsos, kopott falusi aszfalt utcák,
# középen a templom körúttal körülvéve, a déli utcán benzinkút, a keleti utcán kocsma, köztük családi házak.
# A segédfüggvények a palya.gd-ből (p) és a main.gd-ből (m) jönnek.

var p: Palya
var m: Node

func epit() -> void:
	_utcak()
	_templom()
	_benzinkut()
	_kocsma()
	_hazak()
	_fak()

# ---------------------------------------------------------------------
#  Utcák: falusi aszfalt (világosabb, kavicsos, foltos, töredezett szélű)
# ---------------------------------------------------------------------

func _utcak() -> void:
	var F := Palya.FALU_FEL
	var tex := _falusi_tex()
	var mat := p._ut_anyag("falusi_aszfalt", tex, Color(0.66, 0.65, 0.63, 1.0), 0.18, 0.95, 0.0015, 0.05)
	var padka := p._ut_anyag("falusi_padka", m._tex("kavics"), Color(0.6, 0.56, 0.48), 0.8, 0.95, 0.0011, 0.25)
	var st := p._uj_st()
	var st2 := p._uj_st()
	for u in p.falu_utak:
		var L := Palya._hossz(u)
		p._szalag(st2, u, 0.0, L, [[-F - 0.9, 0.0], [-F - 0.4, 0.02], [F + 0.4, 0.02], [F + 0.9, 0.0]])
		p._szalag(st, u, 0.0, L, [[-F - 0.15, 0.025], [-F, 0.04], [F, 0.04], [F + 0.15, 0.025]])
	p._halo(st2, padka, false)
	p._halo(st, mat, true)

func _falusi_tex() -> ImageTexture:
	var n := 256
	var a := p._noise(n, 0.01, 51, 3)
	var b := p._noise(n, 0.3, 52, 2)
	var c := p._noise(n, 0.03, 53, 2)
	var r := RandomNumberGenerator.new()
	r.seed = 54
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in range(n):
		for x in range(n):
			var v := 0.42 + 0.08 * a.get_pixel(x, y).r + 0.12 * b.get_pixel(x, y).r
			# foltozások (sötétebb, újabb aszfalt) és kikopott, kavicsos részek
			var f := c.get_pixel(x, y).r
			if f > 0.7:
				v -= 0.07
			elif f < 0.26:
				v += 0.04
			var sp := r.randf()
			var col := Color(v, v * 0.99, v * 0.96)
			if sp > 0.95:
				var k := r.randf_range(0.5, 0.72)
				col = Color(k, k * 0.95, k * 0.86)      # kavicsszem
			elif sp < 0.03:
				col = col * 0.7
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------------
#  Segédek: helyi koordinátás csomópont, nyeregtető, íves ablak
# ---------------------------------------------------------------------

func _csomopont(c: Vector2, rot: float, nev: String = "") -> Node3D:
	var o := Node3D.new()
	if nev != "":
		o.name = nev
	o.position = Vector3(c.x, 0, c.y)
	o.rotation_degrees.y = rot
	add_child(o)
	return o

func _doboz(o: Node3D, pos: Vector3, size: Vector3, mat: Material, utk: bool = false) -> Node3D:
	return m._mb(pos, size, mat, utk, Vector3.ZERO, o)

# nyeregtető: a gerinc a helyi z mentén (x0..x1 szélesség, z0..z1 hossz), oromfal a két végén falszínnel
func _nyeregteto(o: Node3D, x0: float, x1: float, z0: float, z1: float, y: float, h: float, teto: Material, orom: Material, fal_x0: float, fal_x1: float) -> void:
	var xc := (x0 + x1) / 2.0
	var st := p._uj_st()
	var slant := Vector2(xc - x0, h).length()
	for side in [[x0, xc], [x1, xc]]:
		var xa: float = side[0]
		var A := Vector3(xa, y, z0)
		var B := Vector3(xa, y, z1)
		var C := Vector3(xc, y + h, z1)
		var D := Vector3(xc, y + h, z0)
		var nrm := (B - A).cross(D - A).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		var L := z1 - z0
		var sor := [[A, Vector2(0, slant)], [B, Vector2(L, slant)], [C, Vector2(L, 0)], [A, Vector2(0, slant)], [C, Vector2(L, 0)], [D, Vector2(0, 0)]]
		# Godotban az óramutató szerinti az előlap: a jobbkezes normál befelé mutasson
		if (B - A).cross(C - A).dot(nrm) > 0.0:
			sor = [sor[0], sor[2], sor[1], sor[3], sor[5], sor[4]]
		for v in sor:
			st.set_normal(nrm)
			st.set_uv(v[1] * 0.45)
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = teto
	o.add_child(mi)
	# gerinccserép
	p._lec(o, Vector3(xc, y + h + 0.05, z0), Vector3(xc, y + h + 0.05, z1), 0.2, 0.12, p._szin(Color(0.5, 0.2, 0.12), 0.8))
	# oromfalak (háromszög a fal síkjában)
	var hh := h * (xc - fal_x0) / (xc - x0)
	var st2 := p._uj_st()
	for zf in [z0 + 0.6, z1 - 0.6]:
		var kn := Vector3(0, 0, signf(zf - (z0 + z1) / 2.0))
		var tri := [Vector3(fal_x0, y, zf), Vector3(fal_x1, y, zf), Vector3(xc, y + hh, zf)]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(kn) > 0.0:
			tri = [tri[0], tri[2], tri[1]]
		for v in tri:
			st2.set_normal(kn)
			st2.add_vertex(v)
	var mo := MeshInstance3D.new()
	mo.mesh = st2.commit()
	var om: Material = orom
	if om is StandardMaterial3D:
		om = (orom as StandardMaterial3D).duplicate()
		(om as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mo.material_override = om
	o.add_child(mo)
	# eresz alja
	_doboz(o, Vector3(xc, y - 0.02, (z0 + z1) / 2.0), Vector3(x1 - x0, 0.03, z1 - z0), p._szin(Color(0.45, 0.3, 0.2), 0.9))

# íves (félköríves tetejű) ablak vagy ajtó a helyi z = sik síkú falon (kifelé +z ha kifele=1)
func _ives(o: Node3D, axis: String, sik: float, kifele: float, kozep: float, w: float, h: float, y0: float, ures: Material, keret: Material) -> void:
	var r := w / 2.0
	var yt := y0 + h - r
	for spec in [[w + 0.24, 0.03, keret], [w, 0.05, ures]]:
		var ww: float = spec[0]
		var dep: float = spec[1]
		var off := sik + kifele * dep / 2.0
		var hh := yt - y0 + (0.12 if ww > w else 0.0)
		var yc := y0 - (0.12 if ww > w else 0.0) + hh / 2.0
		if axis == "x":
			_doboz(o, Vector3(kozep, yc, off), Vector3(ww, hh, dep), spec[2])
			m._mc(Vector3(kozep, yt, off), ww / 2.0, ww / 2.0, dep, spec[2], false, Vector3(90, 0, 0), o, 20)
		else:
			_doboz(o, Vector3(off, yc, kozep), Vector3(dep, hh, ww), spec[2])
			m._mc(Vector3(off, yt, kozep), ww / 2.0, ww / 2.0, dep, spec[2], false, Vector3(0, 0, 90), o, 20)

# ---------------------------------------------------------------------
#  Templom: sárga barokk falusi templom, déli homlokzat előtt toronnyal
# ---------------------------------------------------------------------

func _templom() -> void:
	var o := _csomopont(Palya.TEMPLOM, 0.0, "Templom")
	var sarga := p._anyag("templom_fal", p._tex("vakolat"), Color(0.95, 0.80, 0.42), 0.5, 0.95)
	var feher := p._anyag("templom_feher", p._tex("vakolat"), Color(0.97, 0.96, 0.92), 0.5, 0.9)
	var labazat := p._anyag("labazat", m._tex("kavics"), Color(0.55, 0.54, 0.52), 1.2, 0.95)
	var cserep := p._anyag("cserep", p._tex("cserep"), Color(1, 1, 1), 1.0, 0.85, false)
	var rez := p._szin(Color(0.28, 0.5, 0.42), 0.5, 0.5)
	var arany := p._szin(Color(0.95, 0.75, 0.25), 0.3, 0.9)
	var uveg := p._szin(Color(0.12, 0.16, 0.22), 0.1, 0.4)
	var sotet := p._szin(Color(0.08, 0.08, 0.09), 0.9)
	var fa := p._anyag("ajto", m._tex("deszka"), Color(0.45, 0.28, 0.15), 1.6, 0.7)
	# hajó: x ±5.5, z -11..8, fal 8.5 m
	var FAL := 8.5
	_doboz(o, Vector3(0, FAL / 2.0, -1.5), Vector3(11.0, FAL, 19.0), sarga, true)
	_doboz(o, Vector3(0, 0.4, -1.5), Vector3(11.12, 0.8, 19.12), labazat)
	_doboz(o, Vector3(0, FAL - 0.15, -1.5), Vector3(11.3, 0.3, 19.3), feher)        # párkány
	for sd in [-1.0, 1.0]:
		for z in [-10.8, -6.0, -1.2, 3.6, 7.8]:
			_doboz(o, Vector3(sd * 5.52, FAL / 2.0, z), Vector3(0.06, FAL - 0.6, 0.6), feher)   # lizéna
		for z in [-8.4, -3.6, 1.2, 5.6]:
			_ives(o, "z", sd * 5.5, sd, z, 1.4, 3.6, 3.2, uveg, feher)
	_nyeregteto(o, -6.1, 6.1, -11.6, 8.3, FAL, 5.8, cserep, sarga, -5.5, 5.5)
	# szentély (északon, keskenyebb) sátortetővel
	_doboz(o, Vector3(0, 3.6, -13.5), Vector3(8.0, 7.2, 5.0), sarga, true)
	_doboz(o, Vector3(0, 0.4, -13.5), Vector3(8.12, 0.8, 5.12), labazat)
	_doboz(o, Vector3(0, 7.05, -13.5), Vector3(8.25, 0.3, 5.25), feher)
	for sd in [-1.0, 1.0]:
		_ives(o, "z", sd * 4.0, sd, -13.5, 1.2, 3.0, 3.0, uveg, feher)
	p._satorteto(-4.4, 4.4, -16.4, -11.0, 7.2, 3.2, o, cserep)
	# torony (délen): 5.6 x 5.6, 21 m, órával, rézsisakkal
	var TZ := 10.8
	var TH := 21.0
	_doboz(o, Vector3(0, TH / 2.0, TZ), Vector3(5.6, TH, 5.6), sarga, true)
	_doboz(o, Vector3(0, 0.4, TZ), Vector3(5.72, 0.8, 5.72), labazat)
	for y in [FAL - 0.15, 15.0, TH - 0.15]:
		_doboz(o, Vector3(0, y, TZ), Vector3(5.95, 0.3, 5.95), feher)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_doboz(o, Vector3(sx * 2.77, TH / 2.0, TZ + sz * 2.77), Vector3(0.12, TH - 0.4, 0.12), feher)
	# harangablakok (4 oldalon) és óralapok (D, K, Ny)
	_ives(o, "x", TZ + 2.8, 1.0, 0.0, 1.3, 2.6, 16.0, sotet, feher)
	_ives(o, "x", TZ - 2.8, -1.0, 0.0, 1.3, 2.6, 16.0, sotet, feher)
	_ives(o, "z", 2.8, 1.0, TZ, 1.3, 2.6, 16.0, sotet, feher)
	_ives(o, "z", -2.8, -1.0, TZ, 1.3, 2.6, 16.0, sotet, feher)
	for f in [[Vector3(0, 12.6, TZ + 2.82), Vector3(90, 0, 0), Vector3(0, 0, 1)], [Vector3(2.82, 12.6, TZ), Vector3(0, 0, 90), Vector3(1, 0, 0)], [Vector3(-2.82, 12.6, TZ), Vector3(0, 0, 90), Vector3(-1, 0, 0)]]:
		m._mc(f[0], 0.95, 0.95, 0.05, sotet, false, f[1], o, 24)
		m._mc(f[0] + f[2] * 0.02, 0.85, 0.85, 0.05, p._szin(Color(0.97, 0.96, 0.9), 0.4), false, f[1], o, 24)
		# mutatók (10:10)
		var n: Vector3 = f[2]
		var c: Vector3 = f[0] + n * 0.06
		var oldal := Vector3(n.z, 0, -n.x) if absf(n.z) < 0.5 else Vector3(n.z, 0, 0)
		p._lec(o, c, c + Vector3(0, 0.6, 0) + oldal * 0.15, 0.06, 0.02, sotet)
		p._lec(o, c, c + Vector3(0, 0.25, 0) - oldal * 0.38, 0.07, 0.02, sotet)
	# rézsisak: alacsony gúla + karcsú csúcs, gömb, kereszt
	p._satorteto(-3.0, 3.0, TZ - 3.0, TZ + 3.0, TH, 1.6, o, rez)
	m._mc(Vector3(0, TH + 1.9, TZ), 1.0, 1.4, 0.8, rez, false, Vector3.ZERO, o, 12)
	m._ms(Vector3(0, TH + 2.8, TZ), Vector3(1.05, 0.9, 1.05), rez, o)
	m._mc(Vector3(0, TH + 6.0, TZ), 0.0, 0.75, 5.5, rez, false, Vector3.ZERO, o, 12)
	m._ms(Vector3(0, TH + 8.75, TZ), Vector3(0.22, 0.22, 0.22), arany, o)
	_doboz(o, Vector3(0, TH + 9.6, TZ), Vector3(0.08, 1.5, 0.08), arany)
	_doboz(o, Vector3(0, TH + 9.9, TZ), Vector3(0.75, 0.08, 0.08), arany)
	# kapu (délen), lépcső, járda a körútig
	_ives(o, "x", TZ + 2.8, 1.0, 0.0, 1.8, 3.4, 0.6, fa, feher)
	var beton := p._anyag("beton", m._tex("kavics"), Color(0.72, 0.71, 0.68), 0.9, 0.9)
	for k in range(3):
		_doboz(o, Vector3(0, 0.1 + k * 0.17, TZ + 4.4 - k * 0.4), Vector3(3.6 - k * 0.3, 0.2 + k * 0.17, 1.2), beton, true)
	var jarda := p._ut_anyag("jarolap_t", m._tex("ko"), Color(0.8, 0.79, 0.76), 1.2, 0.9, 0.0013)
	m._mb(Vector3(0, 0.015, TZ + 10.5), Vector3(2.4, 0.03, 9.8), jarda, false, Vector3.ZERO, o)
	# padok és fák a templomkertben, kőkereszt
	for sd in [-1.0, 1.0]:
		_pad(o, Vector3(sd * 2.6, 0, TZ + 9.0), sd * 90.0)
	var kereszt := p._szin(Color(0.75, 0.74, 0.7), 0.8)
	_doboz(o, Vector3(-9.5, 0.3, 4.0), Vector3(1.2, 0.6, 1.2), kereszt, true)
	_doboz(o, Vector3(-9.5, 2.0, 4.0), Vector3(0.22, 2.8, 0.22), kereszt)
	_doboz(o, Vector3(-9.5, 2.8, 4.0), Vector3(1.1, 0.2, 0.22), kereszt)

func _pad(o: Node3D, pos: Vector3, rot: float) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = rot
	o.add_child(b)
	var fa := p._anyag("pad_fa", m._tex("deszka"), Color(0.6, 0.42, 0.25), 2.0, 0.8)
	var vas := p._szin(Color(0.15, 0.15, 0.15), 0.5, 0.6)
	_doboz(b, Vector3(0, 0.45, 0), Vector3(1.8, 0.05, 0.42), fa, true)
	_doboz(b, Vector3(0, 0.75, -0.2), Vector3(1.8, 0.35, 0.04), fa)
	for x in [-0.8, 0.8]:
		_doboz(b, Vector3(x, 0.22, 0), Vector3(0.06, 0.45, 0.4), vas)

# ---------------------------------------------------------------------
#  Benzinkút: tető a kutak fölött, két kút egy szigeten, kis bolt, ártábla
# ---------------------------------------------------------------------

func _benzinkut() -> void:
	var o := _csomopont(Palya.KUT, 0.0, "Benzinkut")
	var beton := p._ut_anyag("kut_beton", m._tex("kavics"), Color(0.62, 0.61, 0.59), 0.5, 0.85, 0.0018)
	# betonplacc (vékony, ráhajtható)
	_doboz(o, Vector3(0, 0.02, 0.5), Vector3(40.0, 0.04, 17.0), beton, true)
	var feher := p._szin(Color(0.95, 0.95, 0.94), 0.4, 0.2)
	var zold := p._szin(Color(0.1, 0.55, 0.25), 0.45, 0.2)
	var sarga := p._szin(Color(0.98, 0.78, 0.1), 0.45)
	var fem := p._szin(Color(0.7, 0.72, 0.74), 0.35, 0.8)
	var feny := p._szin(Color(1.0, 0.98, 0.9), 0.3, 0.0, 1.5)
	# tető 15 x 10, 5.2 m magasan, 4 oszlopon
	var CX := -4.0
	_doboz(o, Vector3(CX, 5.4, 0.5), Vector3(15.0, 0.7, 10.0), feher)
	_doboz(o, Vector3(CX, 5.4, 0.5), Vector3(15.1, 0.36, 10.1), zold)
	_doboz(o, Vector3(CX, 5.6, 0.5), Vector3(15.12, 0.1, 10.12), sarga)
	for x in [-4.5, 0.0, 4.5]:
		_doboz(o, Vector3(CX + x, 5.04, 0.5), Vector3(1.2, 0.02, 6.0), feny)
	for x in [-5.5, 5.5]:
		for z in [-2.0, 3.0]:
			_doboz(o, Vector3(CX + x, 2.55, z), Vector3(0.35, 5.1, 0.35), fem, true)
	for sd in [-1.0, 1.0]:
		var lb := Label3D.new()
		lb.text = "BENZINKÚT"
		lb.font_size = 96
		lb.pixel_size = 0.006
		lb.outline_size = 0
		lb.modulate = Color(1, 1, 1)
		lb.position = Vector3(CX, 5.4, 0.5 + sd * 5.07)
		lb.rotation_degrees.y = 0.0 if sd > 0.0 else 180.0
		o.add_child(lb)
	# kútsziget két kúttal
	_doboz(o, Vector3(CX, 0.1, 0.5), Vector3(9.0, 0.2, 1.3), p._szin(Color(0.85, 0.85, 0.8), 0.7), true)
	for x in [-2.6, 2.6]:
		_kutoszlop(o, Vector3(CX + x, 0.2, 0.5))
	# bolt: 9 x 7, lapos tető, üvegportál északra (az utca felé)
	var BX := 10.5
	var vakolat := p._anyag("vakolat_bolt", p._tex("vakolat"), Color(0.93, 0.93, 0.9), 0.6, 0.9)
	_doboz(o, Vector3(BX, 1.7, 3.0), Vector3(9.0, 3.4, 7.0), vakolat, true)
	_doboz(o, Vector3(BX, 3.55, 3.0), Vector3(9.3, 0.4, 7.3), zold)
	var uveg := p._szin(Color(0.25, 0.35, 0.4), 0.05, 0.6)
	_doboz(o, Vector3(BX, 1.5, -0.53), Vector3(7.0, 2.4, 0.06), uveg)
	for x in [-3.5, -1.2, 1.2, 3.5]:
		_doboz(o, Vector3(BX + x, 1.5, -0.57), Vector3(0.1, 2.5, 0.1), fem)
	_doboz(o, Vector3(BX, 2.72, -0.57), Vector3(7.2, 0.1, 0.1), fem)
	var bl := Label3D.new()
	bl.text = "BOLT"
	bl.font_size = 64
	bl.pixel_size = 0.006
	bl.modulate = Color(1, 1, 1)
	bl.position = Vector3(BX, 3.55, -0.68)
	bl.rotation_degrees.y = 180.0
	o.add_child(bl)
	# ártábla az utca sarkán
	var TX := -18.0
	var TZ := -6.0
	_doboz(o, Vector3(TX, 2.5, TZ), Vector3(0.25, 5.0, 0.25), fem, true)
	_doboz(o, Vector3(TX, 4.2, TZ), Vector3(1.6, 2.6, 0.3), zold)
	_doboz(o, Vector3(TX, 5.45, TZ), Vector3(1.62, 0.2, 0.32), sarga)
	var arak := Label3D.new()
	arak.text = "BENZIN\n95   589,9\nDIESEL   612,9\nLPG   329,9"
	arak.font_size = 40
	arak.pixel_size = 0.005
	arak.line_spacing = 6
	arak.modulate = Color(1, 1, 0.9)
	arak.position = Vector3(TX, 4.2, TZ - 0.16)
	arak.rotation_degrees.y = 180.0
	o.add_child(arak)
	var arak2 := arak.duplicate() as Label3D
	arak2.position = Vector3(TX, 4.2, TZ + 0.16)
	arak2.rotation_degrees.y = 0.0
	o.add_child(arak2)
	# szemetes, levegő-víz oszlop
	_doboz(o, Vector3(CX + 5.2, 0.45, -1.6), Vector3(0.45, 0.9, 0.45), p._szin(Color(0.2, 0.22, 0.2), 0.6))
	_doboz(o, Vector3(-17.0, 0.7, 5.0), Vector3(0.5, 1.4, 0.4), p._szin(Color(0.2, 0.35, 0.7), 0.5))

func _kutoszlop(o: Node3D, pos: Vector3) -> void:
	var feher := p._szin(Color(0.95, 0.95, 0.94), 0.4)
	var zold := p._szin(Color(0.1, 0.55, 0.25), 0.45)
	var fekete := p._szin(Color(0.06, 0.06, 0.07), 0.5)
	var kijelzo := p._szin(Color(0.2, 0.9, 0.4), 0.3, 0.0, 1.2)
	_doboz(o, pos + Vector3(0, 0.85, 0), Vector3(1.0, 1.7, 0.5), feher, true)
	_doboz(o, pos + Vector3(0, 1.55, 0), Vector3(1.02, 0.3, 0.52), zold)
	for sd in [-1.0, 1.0]:
		_doboz(o, pos + Vector3(0, 1.15, sd * 0.26), Vector3(0.6, 0.3, 0.02), fekete)
		_doboz(o, pos + Vector3(0, 1.15, sd * 0.272), Vector3(0.5, 0.2, 0.01), kijelzo)
		for x in [-0.3, 0.0, 0.3]:
			_doboz(o, pos + Vector3(x, 0.8, sd * 0.29), Vector3(0.1, 0.22, 0.08), fekete)    # pisztolyok
		var cso := p._szin(Color(0.1, 0.1, 0.1), 0.6)
		p._lec(o, pos + Vector3(-0.3, 0.75, sd * 0.3), pos + Vector3(-0.42, 0.25, sd * 0.36), 0.03, 0.03, cso)

# ---------------------------------------------------------------------
#  Kocsma: hosszú, nyeregtetős ház az utcára néző bejárattal, cégér, sörpadok
# ---------------------------------------------------------------------

func _kocsma() -> void:
	# a homlokzat kelet felé (az utca felé) néz: a helyi +z kelet => rot 90
	var o := _csomopont(Palya.KOCSMA + Vector2(-1.5, 0.0), 90.0, "Kocsma")
	var vakolat := p._anyag("vakolat_kocsma", p._tex("vakolat"), Color(0.95, 0.91, 0.80), 0.6, 0.95)
	var labazat := p._anyag("labazat", m._tex("kavics"), Color(0.55, 0.54, 0.52), 1.2, 0.95)
	var cserep := p._anyag("cserep", p._tex("cserep"), Color(1, 1, 1), 1.0, 0.85, false)
	var W := 18.0      # helyi x (észak-dél)
	var D := 9.0       # helyi z (nyugat-kelet)
	var FAL := 3.4
	_doboz(o, Vector3(0, FAL / 2.0, 0), Vector3(W, FAL, D), vakolat, true)
	_doboz(o, Vector3(0, 0.3, 0), Vector3(W + 0.1, 0.6, D + 0.1), labazat)
	# a gerinc a helyi x mentén: a nyeregtetőt 90°-kal elforgatott csomópontba tesszük
	var t := Node3D.new()
	t.rotation_degrees.y = 90.0
	o.add_child(t)
	_nyeregteto(t, -D / 2.0 - 0.6, D / 2.0 + 0.6, -W / 2.0 - 0.6, W / 2.0 + 0.6, FAL, 3.6, cserep, vakolat, -D / 2.0, D / 2.0)
	# ablakok a homlokzaton és a hátoldalon, ajtó középen
	for x in [-7.0, -4.0, 4.0, 7.0]:
		p._ablak("x", D / 2.0, 1.0, x, 1.3, 1.3, 1.0, o)
		p._ablak("x", -D / 2.0, -1.0, x, 1.3, 1.3, 1.0, o)
	var fa := p._anyag("ajto", m._tex("deszka"), Color(0.45, 0.28, 0.15), 1.6, 0.7)
	_doboz(o, Vector3(0, 1.15, D / 2.0 + 0.03), Vector3(1.6, 2.3, 0.06), fa)
	_doboz(o, Vector3(0, 1.75, D / 2.0 + 0.07), Vector3(1.2, 0.7, 0.02), p._szin(Color(0.6, 0.72, 0.75, 0.6), 0.1))
	# cégér: sötétzöld tábla aranyszínű felirattal
	_doboz(o, Vector3(0, 2.95, D / 2.0 + 0.06), Vector3(5.0, 0.7, 0.08), p._szin(Color(0.08, 0.25, 0.14), 0.6))
	var lb := Label3D.new()
	lb.text = "KOCSMA"
	lb.font_size = 80
	lb.pixel_size = 0.006
	lb.modulate = Color(0.98, 0.82, 0.35)
	lb.position = Vector3(0, 2.95, D / 2.0 + 0.11)
	o.add_child(lb)
	var lb2 := Label3D.new()
	lb2.text = "Italbolt · Büfé"
	lb2.font_size = 40
	lb2.pixel_size = 0.005
	lb2.modulate = Color(0.95, 0.95, 0.9)
	lb2.position = Vector3(-6.0, 2.3, D / 2.0 + 0.05)
	o.add_child(lb2)
	# lámpa az ajtó fölött
	m._ms(Vector3(1.3, 2.5, D / 2.0 + 0.2), Vector3(0.12, 0.12, 0.12), p._szin(Color(1, 0.9, 0.6), 0.3, 0.0, 2.0), o)
	# terasz: sörpadok, napernyő a ház előtt
	var terasz := p._ut_anyag("terasz", m._tex("ko"), Color(0.78, 0.74, 0.7), 1.0, 0.9, 0.0013)
	m._mb(Vector3(0, 0.015, D / 2.0 + 2.6), Vector3(W - 4.0, 0.03, 4.6), terasz, false, Vector3.ZERO, o)
	for x in [-5.0, 5.0]:
		_sorpad(o, Vector3(x, 0, D / 2.0 + 2.6))
		m._mc(Vector3(x, 1.2, D / 2.0 + 2.6), 0.025, 0.025, 2.4, p._szin(Color(0.8, 0.8, 0.8), 0.4, 0.6), false, Vector3.ZERO, o, 8)
		m._mc(Vector3(x, 2.35, D / 2.0 + 2.6), 0.0, 1.6, 0.45, p._szin(Color(0.8, 0.15, 0.12), 0.8), false, Vector3.ZERO, o, 8)
	# kerékpártároló
	for k in range(4):
		_doboz(o, Vector3(-W / 2.0 + 1.0 + k * 0.5, 0.35, D / 2.0 + 0.6), Vector3(0.04, 0.7, 0.5), p._szin(Color(0.6, 0.6, 0.62), 0.4, 0.8))

func _sorpad(o: Node3D, pos: Vector3) -> void:
	var fa := p._anyag("sorpad", m._tex("deszka"), Color(0.62, 0.45, 0.28), 2.0, 0.8)
	_doboz(o, pos + Vector3(0, 0.75, 0), Vector3(2.2, 0.05, 0.6), fa, true)
	for z in [-0.6, 0.6]:
		_doboz(o, pos + Vector3(0, 0.45, z), Vector3(2.2, 0.04, 0.25), fa)
		for x in [-0.9, 0.9]:
			_doboz(o, pos + Vector3(x, 0.22, z), Vector3(0.05, 0.44, 0.05), fa)
	for x in [-0.9, 0.9]:
		_doboz(o, pos + Vector3(x, 0.37, 0), Vector3(0.06, 0.74, 0.5), fa)

# ---------------------------------------------------------------------
#  Családi házak az utcák mentén (Kádár-kockák és nyeregtetős parasztházak)
# ---------------------------------------------------------------------

func _hazak() -> void:
	# [hely, forgatás (a homlokzat helyi +z), tipus, falszín]
	var hazak := [
		[Vector2(-140.0, 228.0), 90.0, "kocka", Color(0.92, 0.84, 0.66)],
		[Vector2(-140.0, 254.0), 90.0, "paraszt", Color(0.96, 0.95, 0.9)],
		[Vector2(-140.0, 281.0), 90.0, "kocka", Color(0.93, 0.78, 0.72)],
		[Vector2(-140.0, 307.0), 90.0, "paraszt", Color(0.95, 0.88, 0.62)],
		[Vector2(-26.0, 230.0), -90.0, "paraszt", Color(0.96, 0.95, 0.9)],
		[Vector2(-26.0, 257.0), -90.0, "kocka", Color(0.86, 0.86, 0.78)],
		[Vector2(-26.0, 286.0), -90.0, "kocka", Color(0.95, 0.86, 0.6)],
		[Vector2(-26.0, 314.0), -90.0, "paraszt", Color(0.92, 0.82, 0.74)],
		[Vector2(-60.0, 290.0), 90.0, "kocka", Color(0.9, 0.9, 0.86)],
		[Vector2(-60.0, 314.0), 90.0, "paraszt", Color(0.96, 0.92, 0.78)],
		[Vector2(-128.0, 346.0), 180.0, "kocka", Color(0.94, 0.86, 0.7)],
	]
	for i in range(hazak.size()):
		var h: Array = hazak[i]
		if h[2] == "kocka":
			_kocka_haz(h[0], h[1], h[3], i)
		else:
			_paraszthaz(h[0], h[1], h[3], i)

func _kocka_haz(c: Vector2, rot: float, szin: Color, i: int) -> void:
	var o := _csomopont(c, rot)
	var vak := p._anyag("vakolat_%d" % i, p._tex("vakolat"), szin, 0.6, 0.95)
	var labazat := p._anyag("labazat", m._tex("kavics"), Color(0.55, 0.54, 0.52), 1.2, 0.95)
	var A := 9.0
	var LAB := 0.7
	var FAL := 2.8
	_doboz(o, Vector3(0, LAB / 2.0, 0), Vector3(A + 0.08, LAB, A + 0.08), labazat, true)
	_doboz(o, Vector3(0, LAB + FAL / 2.0, 0), Vector3(A, FAL, A), vak, true)
	for x in [-2.3, 2.3]:
		p._ablak("x", A / 2.0, 1.0, x, 1.4, 1.3, LAB + 0.9, o)
	p._ablak("x", -A / 2.0, -1.0, 2.0, 1.2, 1.2, LAB + 1.0, o)
	p._ablak("z", A / 2.0, 1.0, -2.0, 1.4, 1.3, LAB + 0.9, o)
	p._ablak("z", -A / 2.0, -1.0, 0.0, 1.4, 1.3, LAB + 0.9, o)
	# bejárat az oldalán lépcsővel
	var fa := p._anyag("ajto", m._tex("deszka"), Color(0.45, 0.28, 0.15), 1.6, 0.7)
	_doboz(o, Vector3(A / 2.0 + 0.03, LAB + 1.05, 2.4), Vector3(0.06, 2.1, 1.0), fa)
	var beton := p._anyag("beton", m._tex("kavics"), Color(0.72, 0.71, 0.68), 0.9, 0.9)
	for k in range(3):
		var hh := LAB * float(3 - k) / 3.0
		_doboz(o, Vector3(A / 2.0 + 0.5 + k * 0.3, hh / 2.0, 2.4), Vector3(0.3 + (0.4 if k == 0 else 0.0), hh, 1.4), beton, true)
	p._satorteto(-A / 2.0 - 0.6, A / 2.0 + 0.6, -A / 2.0 - 0.6, A / 2.0 + 0.6, LAB + FAL, 2.7, o)
	var tegla := p._anyag("tegla", p._tex("tegla"), Color(1, 1, 1), 1.6, 0.9)
	_doboz(o, Vector3(1.6, LAB + FAL + 2.4, -1.2), Vector3(0.55, 2.6, 0.55), tegla)
	_kerites(o, A / 2.0 + 5.5, 12.0)

func _paraszthaz(c: Vector2, rot: float, szin: Color, i: int) -> void:
	# hosszú, keskeny ház, oromfala az utcára néz (helyi +z), tornáccal az oldalán
	var o := _csomopont(c, rot)
	var vak := p._anyag("vakolat_%d" % i, p._tex("vakolat"), szin, 0.6, 0.95)
	var labazat := p._anyag("labazat", m._tex("kavics"), Color(0.55, 0.54, 0.52), 1.2, 0.95)
	var cserep := p._anyag("cserep", p._tex("cserep"), Color(1, 1, 1), 1.0, 0.85, false)
	var Wd := 7.0
	var L := 15.0
	var FAL := 3.0
	_doboz(o, Vector3(0, FAL / 2.0, 0), Vector3(Wd, FAL, L), vak, true)
	_doboz(o, Vector3(0, 0.3, 0), Vector3(Wd + 0.08, 0.6, L + 0.08), labazat)
	_nyeregteto(o, -Wd / 2.0 - 0.5, Wd / 2.0 + 0.5, -L / 2.0 - 0.6, L / 2.0 + 0.6, FAL, 3.8, cserep, vak, -Wd / 2.0, Wd / 2.0)
	# utcai homlokzat két ablakkal, padlásszellőző
	for x in [-1.5, 1.5]:
		p._ablak("x", L / 2.0, 1.0, x, 1.1, 1.3, 0.9, o)
	_doboz(o, Vector3(0, FAL + 1.4, L / 2.0 + 0.02), Vector3(0.5, 0.5, 0.04), p._szin(Color(0.2, 0.15, 0.1), 0.9))
	# oldalt ablakok, ajtó
	for z in [3.5, -2.5]:
		p._ablak("z", Wd / 2.0, 1.0, z, 1.1, 1.3, 0.9, o)
	var fa := p._anyag("ajto", m._tex("deszka"), Color(0.45, 0.28, 0.15), 1.6, 0.7)
	_doboz(o, Vector3(Wd / 2.0 + 0.03, 1.05, 0.5), Vector3(0.06, 2.1, 1.0), fa)
	p._ablak("z", -Wd / 2.0, -1.0, 0.0, 1.1, 1.3, 0.9, o)
	var tegla := p._anyag("tegla", p._tex("tegla"), Color(1, 1, 1), 1.6, 0.9)
	_doboz(o, Vector3(-1.0, FAL + 3.0, -3.0), Vector3(0.55, 2.4, 0.55), tegla)
	_kerites(o, L / 2.0 + 3.0, 16.0)

# alacsony léckerítés az utcai homlokzat előtt (helyi z = z0), kapunyílással
func _kerites(o: Node3D, z0: float, w: float) -> void:
	var lec := p._anyag("lec_%s" % "z", m._tex("deszka"), Color(0.88, 0.86, 0.8), 1.5, 0.8)
	var x := -w / 2.0
	while x < w / 2.0:
		if absf(x - 1.5) > 0.9:
			_doboz(o, Vector3(x, 0.55, z0), Vector3(0.08, 1.1, 0.025), lec)
		x += 0.18
	for y in [0.3, 0.85]:
		_doboz(o, Vector3(-w / 4.0 + 0.15, y, z0 - 0.03), Vector3(w / 2.0 + 0.3, 0.07, 0.04), lec)
		_doboz(o, Vector3(w / 4.0 + 1.2, y, z0 - 0.03), Vector3(w / 2.0 - 2.4, 0.07, 0.04), lec)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, 1.1, 0.1)
	cs.shape = bs
	b.position = Vector3(0, 0.55, z0)
	b.add_child(cs)
	o.add_child(b)

# ---------------------------------------------------------------------
#  Fák a faluban (a templomkertben, a házak mögött)
# ---------------------------------------------------------------------

func _fak() -> void:
	var t := Palya.TEMPLOM
	var fak := [
		["nyir", t + Vector2(-10.0, -12.0)], ["dio", t + Vector2(10.0, -10.0)], ["nyir", t + Vector2(9.5, 13.0)],
		["feny", t + Vector2(-10.0, 17.0)], ["dio", t + Vector2(-7.0, -21.0)],
		["dio", Vector2(-154.0, 240.0)], ["alma", Vector2(-155.0, 268.0)], ["szilva", Vector2(-154.0, 296.0)], ["dio", Vector2(-156.0, 318.0)],
		["alma", Vector2(-12.0, 243.0)], ["dio", Vector2(-11.0, 272.0)], ["szilva", Vector2(-12.0, 300.0)], ["korte", Vector2(-11.0, 325.0)],
		["alma", Vector2(-70.0, 302.0)], ["nyir", Vector2(-58.0, 222.0)], ["feny", Vector2(-112.0, 350.0)],
		["dio", Vector2(-105.0, 215.0)], ["fuz", Vector2(-178.0, 252.0)],
	]
	for i in range(fak.size()):
		var f: Array = fak[i]
		var q: Vector2 = f[1]
		p._fa(Vector3(q.x, 0, q.y), f[0], 1.05, 9300 + i)
