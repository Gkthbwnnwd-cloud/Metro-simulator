extends "res://tests/test_case.gd"
## Air libre de la ligne 6 : sections, zone « air_libre », pont de Bercy, viaduc, stations
## aériennes, extérieur (immeubles), météo. Données réelles : data/lines/M6*.json.

const PK_PONT := 3260.0 # milieu du pont de Bercy (sections : 3185 → 3345)
const PK_VIADUC := 3700.0 # boulevard Vincent-Auriol
const MAX_SOMMETS := 30000


func _ligne() -> LineData:
	return LineData.charger("res://data/lines/M6.json")


func _trajet() -> Trajet:
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	return Trajet.creer("nation_place_italie", defs["nation_place_italie"], _ligne(), 75.0)


func _morceau(plan: PlanLigne, pk: float) -> Node3D:
	return ConstructeurMorceau.construire(plan, floori(pk / ConstructeurMorceau.TAILLE), EclairageMonde.materiau())


func test_sections() -> void:
	var l := _ligne()
	verifier(l.sections.size() >= 5, "la ligne 6 a des sections")
	verifier_egal(l.section(PK_PONT), "pont", "section au milieu du pont")
	verifier_egal(l.section(3190.0), "pont", "début du pont")
	verifier_egal(l.section(3340.0), "pont", "fin du pont")
	verifier_egal(l.section(3100.0), "viaduc", "viaduc avant le pont")
	verifier_egal(l.section(PK_VIADUC), "viaduc", "viaduc Vincent-Auriol")
	verifier_egal(l.section(1000.0), "tranchee", "tranchée de Bel-Air")
	verifier_egal(l.section(2950.0), "rampe", "rampe de Bercy")
	verifier_egal(l.section(500.0), "tunnel", "tunnel de Picpus")
	verifier_egal(l.section(-5.0), "tunnel", "avant le début de l'axe")
	verifier_entre(l.sol(PK_VIADUC) - l.position_axe(PK_VIADUC).y, -15.0, -2.0, "rail au-dessus du sol sur le viaduc")
	var l1 := LineData.charger("res://data/lines/M1.json")
	verifier_egal(l1.section(5000.0), "tunnel", "ligne 1 : tout en tunnel")


func test_zone_air_libre() -> void:
	var t := _trajet()
	var m := Monde.new()
	m.construire(t)
	verifier_egal(m.zone(t.r_de(PK_VIADUC)), "air_libre", "zone sur le viaduc")
	verifier_egal(m.zone(t.r_de(PK_PONT)), "air_libre", "zone sur le pont")
	verifier_egal(m.zone(t.r_de(2300.0)), "tunnel", "zone en tunnel")
	verifier_egal(m.zone(t.r_de(3454.9)), "station", "Quai de la Gare reste une station")
	m.free()


func test_morceau_du_pont() -> void:
	var plan := PlanLigne.new(_trajet())
	for pk in [3200.0, PK_PONT, 3330.0]:
		var n := _morceau(plan, pk)
		var s: int = n.get_meta("sommets", 0)
		verifier(s > 3000, "morceau du pont au PK %d non vide (%d sommets)" % [pk, s])
		verifier(s < MAX_SOMMETS, "morceau du pont au PK %d borné (%d)" % [pk, s])
		verifier(bool(n.get_meta("air_libre", false)), "morceau du pont à l'air libre")
		n.free()


func test_viaduc_tranchee_station_aerienne() -> void:
	var plan := PlanLigne.new(_trajet())
	for pk in [PK_VIADUC, 1000.0, 2950.0, 3454.9, 3869.0, 1108.1]:
		var n := _morceau(plan, pk)
		var s: int = n.get_meta("sommets", 0)
		verifier(s > 1000, "morceau au PK %d non vide (%d)" % [pk, s])
		verifier(s < MAX_SOMMETS, "morceau au PK %d borné (%d)" % [pk, s])
		n.free()
	var gare := _morceau(plan, 3454.9)
	verifier(gare.get_node_or_null("Verriere") != null, "verrière à Quai de la Gare")
	gare.free()
	verifier_egal(plan.portails.size(), 6, "six têtes de tunnel (Bel-Air, Bercy, place des Alpes, Corvisart, Saint-Jacques)")
	verifier(plan.ambiance(PK_VIADUC) > 1.5, "ambiance d'air libre sur le viaduc")
	verifier(plan.ambiance(2300.0) < 0.5, "tunnel sombre loin des têtes")


## Prolongement vers Denfert-Rochereau : Corvisart (remblai), viaduc du boulevard
## Auguste-Blanqui, Glacière, remblai et tranchée de Saint-Jacques, Denfert souterraine.
func test_prolongement_denfert_rochereau() -> void:
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var t := Trajet.creer("nation_denfert_rochereau", defs["nation_denfert_rochereau"], _ligne(), 75.0)
	var plan := PlanLigne.new(t)
	verifier(plan.pk_max > 6728.6, "le plan couvre Denfert-Rochereau")
	for pk in [5200.0, 5305.7, 5600.0, 5856.8, 6250.0, 6362.9, 6728.6]:
		var n := _morceau(plan, pk)
		var s: int = n.get_meta("sommets", 0)
		verifier(s > 1000, "morceau au PK %d non vide (%d)" % [pk, s])
		verifier(s < MAX_SOMMETS, "morceau au PK %d borné (%d)" % [pk, s])
		n.free()
	var gl := _morceau(plan, 5856.8)
	verifier(gl.get_node_or_null("Verriere") != null, "verrière à Glacière")
	gl.free()
	verifier_egal(str(plan.zone_a(6362.9)["situation"]), "tranchee", "Saint-Jacques en tranchée")
	verifier(plan.ambiance(5600.0) > 1.5, "air libre sur le viaduc Auguste-Blanqui")
	verifier(plan.ambiance(6600.0) < 1.5, "tunnel vers Denfert-Rochereau")
	var m := Monde.new()
	m.construire(t)
	verifier_egal(m.zone(t.r_de(5856.8)), "station", "Glacière est une station")
	verifier_egal(m.zone(t.r_de(5600.0)), "air_libre", "viaduc à l'air libre")
	verifier_egal(m.zone(t.r_de(6728.6)), "station", "Denfert-Rochereau est une station")
	m.free()


func test_immeubles_pres_du_viaduc() -> void:
	var ligne := _ligne()
	var ext := Exterieur.new()
	verifier(ext.configurer(ligne, EclairageMonde.materiau()), "données d'environnement chargées")
	ext.charger_autour(ligne.position_axe(PK_VIADUC), 150.0)
	verifier(ext.nombre_tuiles() > 0, "tuiles chargées")
	verifier(ext.nombre_batiments() > 10, "immeubles près du viaduc (%d)" % ext.nombre_batiments())
	verifier(ext.sommets_max_tuile() < 120000, "tuile bornée (%d sommets)" % ext.sommets_max_tuile())
	var d := ext.donnees
	verifier(d.eau.size() > 0, "la Seine est chargée")
	verifier(d.y_eau < -10.0 and d.y_eau > -25.0, "niveau de la Seine plausible (%.1f)" % d.y_eau)
	ext.free()


func test_meteo() -> void:
	var t := _trajet()
	var m := Monde.new()
	m.construire(t)
	for mt in MeteoMonde.METEOS:
		m.regler_meteo(14.0 * 3600.0, mt)
		m.mettre_a_jour(t.r_de(PK_PONT), 1.0 / 60.0, {})
	m.regler_meteo(14.0 * 3600.0, "pluie")
	m.mettre_a_jour(t.r_de(PK_PONT), 1.0 / 60.0, {})
	verifier_proche(m.adherence(), 0.7, 0.001, "adhérence sous la pluie sur le pont")
	m.mettre_a_jour(t.r_de(2300.0), 1.0 / 60.0, {})
	verifier_proche(m.adherence(), 1.0, 0.001, "adhérence en tunnel")
	m.regler_meteo(14.0 * 3600.0, "neige")
	m.mettre_a_jour(t.r_de(PK_VIADUC), 1.0 / 60.0, {"heure_jeu_s": 23.0 * 3600.0})
	verifier_proche(m.adherence(), 0.5, 0.001, "adhérence sous la neige")
	verifier(m.meteo().nuit() > 0.9, "23 h : il fait nuit")
	m.regler_meteo(13.0 * 3600.0, "soleil")
	verifier(m.meteo().nuit() < 0.1, "13 h : il fait jour")
	verifier(MeteoMonde.direction_soleil(13.0 * 3600.0).y > 0.5, "soleil haut à midi solaire")
	verifier(MeteoMonde.direction_soleil(13.0 * 3600.0).z > 0.0, "soleil au sud à midi (z = -nord)")
	m.free()
