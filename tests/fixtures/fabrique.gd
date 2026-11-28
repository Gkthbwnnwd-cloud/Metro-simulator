extends RefCounted
## Fabrique d'objets de test : une ligne droite de 3 km avec 3 stations.


static func ligne(pente_pour_mille: float = 0.0) -> LineData:
	var pts := []
	for i in 601:
		pts.append([0.0, i * 5.0, 0.0])
	var d := {
		"id": "TEST", "nom": "Ligne de test", "entraxe_voies_m": 3.3,
		"axe": {"pas_m": 5.0, "points": pts},
		"stations": [
			{"id": "a", "nom": "Alpha", "pk": 500.0, "type_quai": "lateral", "cote_quai_sens1": "droite", "cote_quai_sens2": "droite", "longueur_quai_m": 90.0, "terminus": true},
			{"id": "b", "nom": "Bravo", "pk": 1200.0, "type_quai": "central", "cote_quai_sens1": "gauche", "cote_quai_sens2": "gauche", "longueur_quai_m": 90.0},
			{"id": "c", "nom": "Charlie", "pk": 1900.0, "type_quai": "lateral", "cote_quai_sens1": "droite", "cote_quai_sens2": "droite", "longueur_quai_m": 90.0},
		],
		"limites_vitesse": [
			{"pk_debut": 0.0, "pk_fin": 1500.0, "kmh": 60},
			{"pk_debut": 1500.0, "pk_fin": 1700.0, "kmh": 30},
			{"pk_debut": 1700.0, "pk_fin": 3000.0, "kmh": 60},
		],
		"profil": [{"pk_debut": 0.0, "pk_fin": 3000.0, "pente_pour_mille": pente_pour_mille}],
		"courbes": [],
	}
	return LineData.depuis_dict(d)


static func spec() -> TrainSpec:
	return TrainSpec.charger("res://data/rolling_stock/MP89CC.json")


static func trajet(l: LineData = null) -> Trajet:
	if l == null:
		l = ligne()
	var def := {"nom": "Alpha → Charlie", "sens": 1, "stations": ["a", "b", "c"], "voyageurs": 300, "temps_arret_s": 10}
	return Trajet.creer("test", def, l, 90.0)


static func session(l: LineData = null) -> SessionConduite:
	var s := SessionConduite.new(trajet(l), spec())
	s.demarrer()
	return s


## Avance la session de `duree` secondes par pas de 1/60 s.
static func avancer(s: SessionConduite, duree: float) -> void:
	var n := int(duree * 60.0)
	for i in n:
		s.avancer(1.0 / 60.0)
