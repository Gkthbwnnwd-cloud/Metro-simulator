class_name ManoeuvreDepot
extends RefCounted
## Mode « Garage et dépôt » (menu de départ, web/src/menus_depart.js) : un trajet de
## data/trajets.json qui a un champ "manoeuvre" (agent AIGUILLES). Rame vide, marche en
## manœuvre (30 km/h au plus sur les aiguilles), itinéraire par la radio du PCC ou par le
## levier, à pied. Uniquement sur des aiguilles qui existent dans data/lines/M6.json.
## Types :
## - "atelier" : de Place d'Italie, prendre l'aiguille de la voie de raccordement (pk
##   5075,5, voie 1, côté droit) en position déviée et entrer dans le raccordement de
##   l'atelier d'Italie. L'atelier n'est pas dessiné : la manœuvre finit à l'entrée du
##   raccordement (dit franchement au joueur) ;
## - "demi_tour" : arriver à Place d'Italie, changer de cabine (terminus), repartir à
##   contre-voie et prendre la bretelle (pk 4727,5) en position déviée pour revenir sur la
##   voie 2 ; fini quand la rame a dégagé la bretelle.
## def : {type, titre, aiguille_pk, consigne}.

const HORIZON := 300.0 # m : le PCC trace l'itinéraire dès le signal de départ

var b: BranchementTerminus
var def: Dictionary
var type := ""
var id_aiguille := ""
var horizon := HORIZON
var reussi := false
var _bretelle_prise := false


func _init(p_b: BranchementTerminus, p_def: Dictionary) -> void:
	b = p_b
	def = p_def
	type = str(def.get("type", ""))
	id_aiguille = aiguille_a(b.aiguilles, float(def.get("aiguille_pk", -1.0)))


## Id de l'aiguille de la ligne la plus proche du pk donné (à 2 m près), ou "".
static func aiguille_a(aig: Aiguilles, pk: float) -> String:
	for a in aig.liste:
		if absf(float(a["pk"]) - pk) < 2.0:
			return str(a["id"])
	return ""


func commencer() -> void:
	var s := b.session
	s.set_meta("mode_depot", {"type": type, "aiguille": id_aiguille, "reussi": false})
	if type == "atelier" and id_aiguille != "":
		b.voulu[id_aiguille] = "deviee"
	b.passage_aiguille.connect(_sur_passage)
	s.dire("Mode garage et dépôt : %s. %s" % [str(def.get("titre", "")), str(def.get("consigne", ""))], SessionConduite.PRIO_GUIDAGE, "depot")


func avancer(_dt: float) -> void:
	if reussi:
		return
	if type == "demi_tour" and _bretelle_prise and not b._a_renormaliser.has(id_aiguille) \
			and not b.itineraire().contre_voie(b._pk_tete()):
		_reussir("Demi-tour réussi : la rame a pris la bretelle de Place d'Italie et roule sur la voie 2, vers Nation. Fin de la manœuvre.")


## Rame sur la voie de service : entrée dans le raccordement de l'atelier.
func verifier_service(it: ItineraireVoie, pk: float) -> void:
	if reussi or not it.hors_ligne(pk):
		return
	if it.parcouru_service(pk) >= it.longueur_service() * 0.55:
		if type == "atelier":
			b.session.dyn.vitesse = 0.0
			_reussir("Vous entrez dans le raccordement de l'atelier d'Italie. Le chef de manœuvre de l'atelier prend la rame en charge. Rame rentrée au dépôt : fin de la manœuvre. L'atelier lui-même n'est pas dessiné dans le jeu.")
		else:
			b.session.consequences.faute("itineraire_errone", "Vous êtes entré sur une voie de service qui n'était pas votre itinéraire.")
			b.session.dyn.vitesse = 0.0
			b.session.terminer(true)


func sur_etape_levier(id: String, etape: String) -> void:
	if etape == "fini" and id == id_aiguille:
		var a := b.aiguilles.aiguille(id)
		if str(a.get("position", "")) == b.position_voulue(id):
			b.session.dire("Aiguille %s prête pour votre itinéraire. Remontez en cabine, rétablissez le courant, puis roulez au pas sur l'aiguille." % id, SessionConduite.PRIO_GUIDAGE, "depot")


func _sur_passage(evt: Dictionary) -> void:
	if type == "demi_tour" and str(evt.get("type", "")) == "bretelle" and bool(evt.get("deviee", false)) \
			and str(evt.get("element", "")) == "pointe" and bool(evt.get("en_pointe", false)):
		_bretelle_prise = true
		id_aiguille = str(evt["id"])


func _reussir(texte: String) -> void:
	reussi = true
	var s := b.session
	s.set_meta("mode_depot", {"type": type, "aiguille": id_aiguille, "reussi": true})
	s.son.emit("frein_fin_arret")
	s.dire(texte, SessionConduite.PRIO_GUIDAGE, "depot")
	s.terminer(true)
