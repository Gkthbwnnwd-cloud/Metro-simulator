class_name TrainSpec
extends RefCounted
## Caractéristiques d'un type de rame, lues depuis data/rolling_stock/<id>.json.

var id := ""
var nom := ""
var longueur_m := 90.0
var masse_vide_kg := 150000.0
var masse_par_voyageur_kg := 70.0
var voyageurs_charge_normale := 560
var coef_masses_tournantes := 1.06
var vitesse_max_ms := 80.0 / 3.6
var acceleration_max := 1.3
var puissance_max_w := 3500000.0
var freinage_service_max := 1.3
var freinage_urgence := 1.8
var jerk_service := 1.2
var resistance_roulement := 0.010
var resistance_aero := 6.0
var adherence_sec := 0.6
var duree_ouverture_portes := 2.5
var duree_sonnerie := 2.0
var duree_fermeture_portes := 2.5


static func charger(chemin: String) -> TrainSpec:
	var texte := FileAccess.get_file_as_string(chemin)
	var d: Variant = JSON.parse_string(texte)
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Fiche de rame illisible : " + chemin)
		return TrainSpec.new()
	return depuis_dict(d)


static func depuis_dict(d: Dictionary) -> TrainSpec:
	var s := TrainSpec.new()
	s.id = d.get("id", "")
	s.nom = d.get("nom", "")
	s.longueur_m = d.get("longueur_m", s.longueur_m)
	s.masse_vide_kg = float(d.get("masse_vide_t", 150.0)) * 1000.0
	s.masse_par_voyageur_kg = d.get("masse_par_voyageur_kg", s.masse_par_voyageur_kg)
	s.voyageurs_charge_normale = int(d.get("voyageurs_charge_normale", s.voyageurs_charge_normale))
	s.coef_masses_tournantes = d.get("coef_masses_tournantes", s.coef_masses_tournantes)
	s.vitesse_max_ms = float(d.get("vitesse_max_kmh", 80.0)) / 3.6
	s.acceleration_max = d.get("acceleration_max_ms2", s.acceleration_max)
	s.puissance_max_w = float(d.get("puissance_max_kw", 3500.0)) * 1000.0
	s.freinage_service_max = d.get("freinage_service_max_ms2", s.freinage_service_max)
	s.freinage_urgence = d.get("freinage_urgence_ms2", s.freinage_urgence)
	s.jerk_service = d.get("jerk_service_ms3", s.jerk_service)
	s.resistance_roulement = d.get("resistance_roulement", s.resistance_roulement)
	s.resistance_aero = d.get("resistance_aero_n_par_ms2", s.resistance_aero)
	s.adherence_sec = d.get("adherence_sec", s.adherence_sec)
	s.duree_ouverture_portes = d.get("duree_ouverture_portes_s", s.duree_ouverture_portes)
	s.duree_sonnerie = d.get("duree_sonnerie_s", s.duree_sonnerie)
	s.duree_fermeture_portes = d.get("duree_fermeture_portes_s", s.duree_fermeture_portes)
	return s


## Masse totale pour un nombre de voyageurs donné.
func masse_kg(voyageurs: int) -> float:
	return masse_vide_kg + voyageurs * masse_par_voyageur_kg
