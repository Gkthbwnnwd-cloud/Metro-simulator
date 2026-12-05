extends "res://tests/test_case.gd"
## Couleurs réalistes de la ligne 6 (agent COULEURS ET LUMIÈRE, décembre 2026,
## docs/ligne6/recherche_couleurs.md) : chaque station de Nation à Denfert-Rochereau a son
## style relu sur sa fiche (sièges de la bonne couleur), toutes les couleurs restent dans des
## bornes réalistes (ni blanc pur, ni noir pur), les rampes sont d'un blanc neutre (≈ 4000 K),
## les plaques du nom sont bleu foncé et lisibles (pas noires), les bancs ne sortent pas noirs,
## et les vitres d'une rame en service montrent l'intérieur éclairé (pas un bandeau noir).

const Exposition := preload("res://tests/unit/test_eclairage_exposition.gd")
const ORDRE := ["nation", "picpus", "bel_air", "daumesnil", "dugommier", "bercy", "quai_de_la_gare",
	"chevaleret", "nationale", "place_d_italie", "corvisart", "glaciere", "saint_jacques", "denfert_rochereau"]
## Couleur des sièges d'après les fiches docs/ligne6/stations/*.md : teinte dominante attendue.
const SIEGES := {
	"nation": "blanc", "picpus": "bleu", "bel_air": "rouge", "daumesnil": "rouge", "dugommier": "vert",
	"bercy": "bois", "quai_de_la_gare": "blanc", "chevaleret": "rouge", "nationale": "rouge",
	"place_d_italie": "bleu", "corvisart": "gris", "glaciere": "rouge", "saint_jacques": "gris",
	"denfert_rochereau": "orange",
}
const MIN_ECLAIRE := 0.04 # luminance éclairée minimale d'une couleur de style (≈ sRGB 10 à l'écran)


func _ligne() -> LineData:
	return LineData.charger("res://data/lines/M6.json")


func _style(id: String) -> Dictionary:
	return StyleStation.pour("M6", {"id": id})


func test_toutes_les_stations_ont_leur_style() -> void:
	var f := StyleStation.fichier("M6")
	var stations: Dictionary = f.get("stations", {})
	var ids: Array = []
	for s in _ligne().stations:
		ids.append(str((s as Dictionary).get("id", "")))
	verifier_egal(ids, ORDRE, "les 14 stations de Nation à Denfert-Rochereau, dans l'ordre")
	for id in ORDRE:
		verifier(stations.has(id), "%s : style relu sur sa fiche (M6_stations_style.json)" % id)
		var e: Dictionary = stations.get(id, {})
		verifier(str(e.get("source", "")).length() > 20, "%s : source du style indiquée" % id)
		verifier(e.has("couleur_sieges"), "%s : couleur des sièges donnée" % id)


func _teinte(c: Color) -> String:
	if c.s < 0.15:
		return "blanc" if c.v > 0.8 else "gris"
	var h := c.h * 360.0
	if h < 14.0 or h >= 340.0:
		return "rouge"
	if h < 40.0:
		return "orange" if c.s > 0.75 else "bois"
	if h < 170.0 and h >= 80.0:
		return "vert"
	if h >= 190.0 and h < 260.0:
		return "bleu"
	return "autre"


func test_sieges_de_la_bonne_couleur() -> void:
	for id in ORDRE:
		var c: Color = _style(id)["couleur_sieges"]
		var t := _teinte(c)
		var attendu: String = SIEGES[id]
		# Rouge-orangé de Bel-Air : rouge ou orange acceptés.
		if id == "bel_air" and t == "orange":
			t = "rouge"
		verifier_egal(t, attendu, "%s : sièges %s (couleur %s)" % [id, attendu, c])


func test_bancs_ni_noirs_ni_textures_de_traverse() -> void:
	for id in ["bercy", "nationale"]:
		var st := _style(id)
		verifier_egal(str(st["sieges"]), "banc", "%s : bancs à lattes" % id)
		var c: Color = st["couleur_sieges"]
		verifier_proche(c.a, MaillageMonde.UNI, 0.001, "%s : couleur apparente (pas la texture sombre des traverses)" % id)
		verifier(Color(c.r, c.g, c.b).get_luminance() > 0.15, "%s : banc pas noir (%s)" % [id, c])


## Toutes les couleurs des styles : ni blanc pur ni noir pur, et visibles une fois éclairées
## par la station (mêmes formules que le shader, test_eclairage_exposition.gd).
func test_couleurs_des_styles_dans_des_bornes_realistes() -> void:
	var k: Dictionary = Exposition.new()._constantes()
	for id in ORDRE:
		var st := _style(id)
		for cle in ["c_carrelage", "c_voute", "c_bandeau", "couleur_sieges", "c_socle", "c_debouche", "bordure", "bande_quai"]:
			var v: Variant = st.get(cle)
			if not (v is Color):
				continue
			var c: Color = v
			for i in 3:
				verifier_entre(c[i], 0.02, 0.97, "%s : %s composante %d réaliste (%s)" % [id, cle, i, c])
			var l := Exposition.eclaire(k, Color(c.r, c.g, c.b), 0.2, 0.0).get_luminance()
			verifier(l > MIN_ECLAIRE, "%s : %s visible une fois éclairé (%.3f)" % [id, cle, l])


## Rampes et tubes : blanc neutre légèrement chaud (≈ 3500-4500 K : rouge ≥ vert ≥ bleu,
## bleu entre 80 et 95 % du rouge), jamais coloré ni bleuté, assez fort pour éclairer.
func test_lumiere_des_stations_blanc_neutre() -> void:
	for id in ORDRE:
		var st := _style(id)
		var c: Color = st["lumiere"]
		verifier(c.r >= c.g and c.g >= c.b, "%s : lumière blanche chaude ou neutre (%s)" % [id, c])
		verifier_entre(c.b / c.r, 0.8, 0.95, "%s : teinte ≈ 4000 K (bleu / rouge)" % id)
		verifier(float(st["force_lumiere"]) >= 1.0, "%s : rampes allumées" % id)


func test_plaque_du_nom_bleu_fonce_lisible() -> void:
	var c := Signaletique.C_PLAQUE
	verifier(c.b > c.r + 0.2 and c.b > c.g + 0.15, "émail bleu (pas noir ni gris) : %s" % c)
	var k: Dictionary = Exposition.new()._constantes()
	var l := Exposition.eclaire(k, Color(c.r, c.g, c.b), 0.2, 0.0)
	verifier(l.b > 0.08, "plaque éclairée encore bleue à l'écran (%s)" % l)
	verifier(l.get_luminance() < 0.25, "plaque foncée : les lettres blanches ressortent (%.2f)" % l.get_luminance())


func _a_vitre_eclairee(m: MaillageMonde) -> bool:
	for i in m.couleurs.size():
		if m.couleurs[i].is_equal_approx(RameExterieure.C_VITRE_ECLAIREE):
			return true
	return false


func test_vitres_des_rames_eclairees() -> void:
	for livree in RameExterieure.LIVREES:
		var m := MaillageMonde.new()
		RameExterieure._caisse(m, "milieu", 1.0, livree)
		verifier(_a_vitre_eclairee(m), "%s : vitres latérales éclairées (intérieur visible)" % livree)
		var e := MaillageMonde.new()
		RameExterieure._caisse(e, "milieu", 1.0, livree, false)
		verifier(not _a_vitre_eclairee(e), "%s hors service : intérieur éteint" % livree)
	var c := RameExterieure.C_VITRE_ECLAIREE
	var vu := Color(c.r, c.g, c.b).get_luminance() * RameExterieure.EMI_VITRE
	verifier_entre(vu, 0.15, 0.4, "vitre : ni noire ni éblouissante (%.2f)" % vu)
	var hs := RameExterieure.new("vert", "hors_service")
	verifier(hs._types[0].ends_with(RameExterieure.SUFFIXE_ETEINT), "rame hors service : voitures éteintes")
	hs.free()


## Stations sous verrière : projecteurs bleus sur la charpente, allumés la nuit seulement.
func test_projecteurs_bleus_la_nuit() -> void:
	const Aide := preload("res://tests/unit/aide_stations_l6.gd")
	var plan := Aide.plan()
	var mat := EclairageMonde.materiau()
	for id in ["quai_de_la_gare", "chevaleret", "nationale", "corvisart", "glaciere"]:
		var nuit := 0
		var jour := 0
		for z in plan.zones:
			if Aide.id_de(z) != id:
				continue
			for kk in Aide.morceaux(z):
				var n := ConstructeurMorceau.construire(plan, kk, mat)
				var t := Aide.tableaux(n)
				if not t.is_empty():
					var cs: PackedColorArray = t[Mesh.ARRAY_COLOR]
					var u2: PackedVector2Array = t[Mesh.ARRAY_TEX_UV2]
					for i in cs.size():
						if _proche(cs[i], VerriereStation.C_PROJECTEUR):
							if u2[i].y < 0.0:
								nuit += 1
							else:
								jour += 1
				n.free()
		verifier(nuit > 0, "%s : projecteurs bleus sur la charpente (%d sommets)" % [id, nuit])
		verifier_egal(jour, 0, "%s : projecteurs éteints le jour" % id)


## Couleurs de sommets stockées sur 8 bits : comparaison à 1/100 près.
func _proche(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01 and absf(a.a - b.a) < 0.01


## Nuit (22 h, 1 h) : quais sous verrière ou marquise éclairés presque comme en souterrain,
## rame à quai éclairée par la station, ville et viaduc pas noirs (halo urbain, lampadaires).
func test_nuit_quais_aeriens_et_viaduc_eclaires() -> void:
	var k: Dictionary = Exposition.new()._constantes()
	var lum: float = k["LUM_STATION"]
	for amb in [PlanLigne.AMB_ABRI, PlanLigne.AMB_MARQUISE]:
		var abri := clampf(amb - 2.0, 0.0, 1.0)
		var nuit := lum * abri * 0.8 # monde.gdshader : l_abri, nuit = 1
		verifier(nuit >= 0.4, "quai abrité la nuit : éclairement %.2f (souterrain %.2f)" % [nuit, lum])
	verifier(RameExterieure.ambiance_rame(PlanLigne.AMB_ABRI) > 2.5, "rame à quai sous verrière : éclairée par la station")
	verifier(RameExterieure.ambiance_rame(PlanLigne.AMB_MARQUISE) > 2.5, "rame à quai sous marquise : éclairée")
	verifier_proche(RameExterieure.ambiance_rame(1.0), 1.0, 0.001, "station souterraine inchangée")
	verifier_proche(RameExterieure.ambiance_rame(2.0), 2.0, 0.001, "plein air inchangé")
	verifier_proche(RameExterieure.ambiance_rame(0.3), 0.0, 0.001, "tunnel inchangé")
	for h in [22.0, 1.0]:
		var p := MeteoMonde.calculer(h * 3600.0, "soleil")
		verifier(float(p["nuit"]) > 0.9, "%d h : nuit" % int(h))
		var ciel: Vector3 = p["ciel_couleur"]
		var sol: Vector3 = p["sol_couleur"]
		# Mur vertical (hémisphère 0,5) : lumière de ville minimale.
		var l := (ciel + sol) * 0.5
		verifier(l.x + l.y + l.z > 0.25, "%d h : viaduc et murs éclairés par la ville (%.3f)" % [int(h), l.x + l.y + l.z])
		verifier(sol.x >= sol.z, "%d h : éclairage public blanc chaud renvoyé par la chaussée" % int(h))
	var midi := MeteoMonde.calculer(12.0 * 3600.0, "soleil")
	verifier(float(midi["nuit"]) < 0.1, "midi : jour")
