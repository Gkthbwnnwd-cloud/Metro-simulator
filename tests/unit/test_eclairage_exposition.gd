extends "res://tests/test_case.gd"
## Surexposition des stations (bug vu à Nation : voûte et murs presque blancs, grosse bande
## blanche au plafond, panneau ARRÊT lumineux). Pour TOUTES les stations souterraines de la
## ligne 6, on recalcule la couleur éclairée de chaque sommet de station avec les formules
## et les constantes de world/environment/monde.gdshader (lues dans le fichier), au pire
## cas des reflets, et on vérifie qu'aucune surface ne sort blanche.

const Aide := preload("res://tests/unit/aide_stations_l6.gd")
const SHADER := "res://world/environment/monde.gdshader"
const MAX_MUR := 0.6 # luminance linéaire maximale d'un piédroit ou de la voûte (≈ sRGB 200)
const MAX_SURFACE := 0.66 # aucune surface non émissive au-delà
const MAX_EMISSION := 1.6 # seuil du halo : aucune lampe de station ne doit éblouir
const MIN_MUR_MEDIAN := 0.18 # la station n'est pas sombre pour autant
const TEXTURES := {2: "carrelage", 3: "beton", 4: "acier", 5: "bois", 6: "dalles", 7: "piste", 1: "maconnerie"}

var _moyennes := {}


## Constantes « const float NOM = valeur; » du shader.
func _constantes() -> Dictionary:
	var d := {}
	var re := RegEx.new()
	re.compile("const float (\\w+) = ([0-9.]+);")
	for r in re.search_all(FileAccess.get_file_as_string(SHADER)):
		d[r.get_string(1)] = float(r.get_string(2))
	return d


## Couleur moyenne (rgb) et brillance moyenne (a) d'une texture du monde.
func _moyenne(id: int) -> Color:
	if _moyennes.has(id):
		return _moyennes[id]
	var c := Color(1, 1, 1, 0.55) if id == 9 else Color(1, 1, 1, 0.2)
	if TEXTURES.has(id):
		var tex := load("res://assets/textures/%s.png" % TEXTURES[id]) as Texture2D
		var img := tex.get_image() if tex != null else null
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.resize(16, 16)
			var s := Color(0, 0, 0, 0)
			for y in 16:
				for x in 16:
					s += img.get_pixel(x, y)
			c = s / 256.0
	_moyennes[id] = c
	return c


## Couleur éclairée (pire cas des reflets) d'un sommet de station, comme le shader.
static func eclaire(k: Dictionary, albedo: Color, brillance: float, ny: float) -> Color:
	var hemi := lerpf(k["HEMI_BAS"], k["HEMI_HAUT"], maxf(ny, 0.0))
	var lum: float = k["LUM_STATION"]
	var reflet := brillance * (0.45 + 0.3) * lum * float(k["K_REFLET_STATION"])
	var c := Color(albedo.r * lum * hemi + reflet, albedo.g * lum * hemi + reflet, albedo.b * lum * hemi + reflet)
	var e: float = k["EPAULE"]
	for i in 3:
		var exces := maxf(c[i] - e, 0.0)
		c[i] = minf(c[i], e + exces / (1.0 + exces * 2.5))
	return c


func test_constantes_du_shader() -> void:
	var k := _constantes()
	for nom in ["LUM_STATION", "HEMI_BAS", "HEMI_HAUT", "K_REFLET_STATION", "EPAULE"]:
		verifier(k.has(nom), "constante %s dans monde.gdshader" % nom)
	verifier(float(k.get("LUM_STATION", 9.0)) <= 0.8, "éclairement de station raisonnable")
	verifier(FileAccess.get_file_as_string(SHADER).contains("uniform float exposition"), "adaptation de l'œil")


## Carreau blanc d'un piédroit avec les anciennes constantes : blanc (le test sait échouer).
func test_le_calcul_detecte_l_ancienne_surexposition() -> void:
	# Ancien shader : hémisphère 0,72 + 0,28 × ny (0,72 sur un mur vertical).
	var ancien := {"LUM_STATION": 1.1, "HEMI_BAS": 0.72, "HEMI_HAUT": 1.0, "K_REFLET_STATION": 0.5, "EPAULE": 0.8}
	var blanc := Color(0.95 * 0.92, 0.95 * 0.92, 0.92 * 0.92)
	verifier(eclaire(ancien, blanc, 0.55, 0.0).get_luminance() > MAX_MUR, "ancien réglage : mur blanc")
	verifier(eclaire(_constantes(), blanc, 0.55, 0.0).get_luminance() < MAX_MUR, "nouveau réglage : mur gris clair")


func test_aucune_surface_de_station_surexposee() -> void:
	var k := _constantes()
	var plan := Aide.plan()
	var mat := EclairageMonde.materiau()
	var zones := Aide.zones_souterraines(plan)
	verifier(zones.size() >= 7, "stations souterraines de la ligne 6 (%d)" % zones.size())
	for z in zones:
		var id := Aide.id_de(z)
		var max_mur := 0.0
		var max_surf := 0.0
		var max_emi := 0.0
		var murs: Array[float] = []
		for kk in Aide.morceaux(z):
			var n := ConstructeurMorceau.construire(plan, kk, mat)
			var t := Aide.tableaux(n)
			if not t.is_empty():
				var cs: PackedColorArray = t[Mesh.ARRAY_COLOR]
				var ns: PackedVector3Array = t[Mesh.ARRAY_NORMAL]
				var u2: PackedVector2Array = t[Mesh.ARRAY_TEX_UV2]
				for i in cs.size():
					if absf(u2[i].x - 1.0) > 0.01:
						continue # seulement la station éclairée (ni tunnel, ni air libre)
					var id16 := int(cs[i].a * 16.0 + 0.5)
					if id16 == 16:
						max_emi = maxf(max_emi, Color(cs[i].r, cs[i].g, cs[i].b).get_luminance() * u2[i].y)
						continue
					var mid := 9 if id16 == 1 else id16 / 2
					var tx := _moyenne(mid)
					var alb := Color(cs[i].r * tx.r, cs[i].g * tx.g, cs[i].b * tx.b)
					var l := eclaire(k, alb, tx.a, ns[i].y).get_luminance() + Color(cs[i].r, cs[i].g, cs[i].b).get_luminance() * maxf(u2[i].y, 0.0)
					if l > max_surf and OS.has_environment("DEBUG_EXPO"):
						print(id, " ", cs[i], " ", ns[i], " ", u2[i], " ", l)
					max_surf = maxf(max_surf, l)
					# Piédroits (faces verticales) et voûte (faces tournées vers le bas).
					if (mid == 1 or mid == 2 or mid == 9 or mid == 3) and ns[i].y < 0.3:
						max_mur = maxf(max_mur, l)
						murs.append(l)
			n.free()
		murs.sort()
		verifier(max_mur < MAX_MUR, "%s : piédroits et voûte pas blancs (max %.2f)" % [id, max_mur])
		verifier(max_surf < MAX_SURFACE, "%s : aucune surface surexposée (max %.2f)" % [id, max_surf])
		verifier(max_emi < MAX_EMISSION, "%s : lampes sans éblouissement (max %.2f)" % [id, max_emi])
		if not murs.is_empty():
			verifier(murs[murs.size() / 2] > MIN_MUR_MEDIAN, "%s : murs pas sombres (médiane %.2f)" % [id, murs[murs.size() / 2]])


func test_adaptation_de_l_oeil() -> void:
	EclairageMonde.materiau()
	verifier_proche(EclairageMonde.adapter_exposition("tunnel", 0.0), EclairageMonde.EXPO_TUNNEL, 0.001, "tunnel")
	var e := 0.0
	for i in 10:
		e = EclairageMonde.adapter_exposition("station", 0.1)
	verifier(e < EclairageMonde.EXPO_TUNNEL and e > EclairageMonde.EXPO_LUMIERE, "adaptation progressive (%.3f)" % e)
	for i in 100:
		e = EclairageMonde.adapter_exposition("station", 0.1)
	verifier_proche(e, EclairageMonde.EXPO_LUMIERE, 0.01, "station : exposition neutre")
	EclairageMonde.adapter_exposition("station", 0.0)
