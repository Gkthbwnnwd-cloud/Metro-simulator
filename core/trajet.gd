class_name Trajet
extends RefCounted
## Un trajet du joueur : une suite d'arrêts sur une ligne, dans un sens.
## Coordonnée de trajet « r » : distance en mètres parcourue depuis le départ,
## mesurée à la tête du train. r = 0 au repère d'arrêt de la première station.

const MARGE_REPERE := 1.5 # m entre la tête arrêtée au repère et le bout du quai

var id := ""
var nom := ""
var ligne: LineData
var sens := 1
var pk_depart := 0.0
var arrets: Array[Dictionary] = []
var voyageurs := 0
var temps_arret_s := 15.0
var longueur_train := 90.0
## Voie réellement suivie (contre-voie, voie déviée d'une aiguille) : core/terminus_itineraire.gd.
## null : toujours la voie du sens.
var itineraire: ItineraireVoie = null


## p_station_depart (facultatif) : id d'une station du trajet ; les arrêts commencent alors à
## cette station (ignoré si elle est inconnue ou si c'est le terminus d'arrivée).
static func creer(p_id: String, def: Dictionary, p_ligne: LineData, p_longueur_train: float,
		p_station_depart: String = "") -> Trajet:
	var t := Trajet.new()
	t.id = p_id
	t.nom = def.get("nom", p_id)
	t.ligne = p_ligne
	t.sens = int(def.get("sens", 1))
	t.voyageurs = int(def.get("voyageurs", 0))
	t.temps_arret_s = float(def.get("temps_arret_s", 15.0))
	t.longueur_train = p_longueur_train
	var ids: Array = stations_depuis(def.get("stations", []), p_station_depart)
	for i in ids.size():
		var s := p_ligne.station(ids[i])
		if s.is_empty():
			push_error("Station inconnue dans le trajet %s : %s" % [p_id, ids[i]])
			continue
		var pk_rep: float = s["pk"] + t.sens * (float(s.get("longueur_quai_m", 90.0)) * 0.5 - MARGE_REPERE)
		var cle_cote := "cote_quai_sens1" if t.sens > 0 else "cote_quai_sens2"
		if t.arrets.is_empty():
			t.pk_depart = pk_rep
		t.arrets.append({
			"station": s,
			"nom": s["nom"],
			"r_repere": t.r_de(pk_rep),
			"r_debut_quai": t.r_de(s["pk"] - t.sens * float(s.get("longueur_quai_m", 90.0)) * 0.5),
			"cote": s.get(cle_cote, "droite"),
			"terminus": bool(s.get("terminus", false)),
			"dernier": i == ids.size() - 1,
		})
	return t


## Liste des stations tronquée à partir de `depart` (liste entière si `depart` est vide,
## inconnu ou le dernier arrêt : un trajet garde au moins deux arrêts).
static func stations_depuis(ids: Array, depart: String) -> Array:
	var i := ids.find(depart) if depart != "" else -1
	if i < 0 or i >= ids.size() - 1:
		if depart != "" and i < 0:
			push_warning("Station de départ inconnue : %s (trajet entier)" % depart)
		return ids
	return ids.slice(i)


func pk_de_r(r: float) -> float:
	return pk_depart + sens * r


func r_de(pk: float) -> float:
	return (pk - pk_depart) * sens


func r_fin() -> float:
	return arrets[arrets.size() - 1]["r_repere"] if not arrets.is_empty() else 0.0


## Limite en vigueur : la plus basse sous toute la longueur du train
## (une limitation reste valable jusqu'à ce que la queue en sorte).
func limite_kmh(r_tete: float) -> float:
	var mini := INF
	var x := r_tete
	while x >= r_tete - longueur_train:
		mini = minf(mini, ligne.limite_kmh(pk_de_r(x)))
		x -= 10.0
	return mini


## Prochaine limitation plus basse devant la tête (dans `horizon` m) : {"r": , "kmh": } ou {}.
func prochaine_baisse(r_tete: float, horizon: float) -> Dictionary:
	var actuelle := ligne.limite_kmh(pk_de_r(r_tete))
	var x := r_tete + 10.0
	while x <= r_tete + horizon:
		var l := ligne.limite_kmh(pk_de_r(x))
		if l < actuelle:
			return {"r": x, "kmh": l}
		x += 10.0
	return {}


## Pente moyenne sous le train, en ‰, dans le sens de marche.
func pente(r_tete: float) -> float:
	return ligne.pente(pk_de_r(r_tete - longueur_train * 0.5)) * sens


func rayon(r_tete: float) -> float:
	return ligne.rayon(pk_de_r(r_tete))


## Transform 3D d'un point du trajet (tête du train si r = r_tete).
func transform(r: float, decalage_lateral: float = 0.0) -> Transform3D:
	var pk := pk_de_r(r)
	if itineraire != null:
		decalage_lateral = itineraire.decalage(pk, decalage_lateral)
	return ligne.transform_voie(pk, sens, decalage_lateral)
