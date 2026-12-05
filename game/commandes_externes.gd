class_name CommandesExternes
extends RefCounted
## Commandes de conduite venues de la page web (couche VoiceOver, docs/contrats/pont_web.md) :
## {"type":"conduite","action":"cran","valeur":-4..4} / "portes" / "urgence" / "aide" / "repeter"
## / "klaxon" / "phares" / "bien_recu" / "camera" / "pause".
## Le cran est un index LOGIQUE, indépendant de l'écran de conduite :
## 0 = neutre, 1..4 = traction (4 = le plus fort), -1..-4 = freinage (-4 = le plus fort).
## L'urgence n'est pas un cran logique : action « urgence ».
## Une valeur au-delà des crans de la rame est ramenée au cran le plus proche.
## À pied (game/branchement_pieton.gd, section « Piéton » de pont_web.md) : "sortir",
## "entrer", "marcher" (valeur ±1, metres), "tourner" (degres, > 0 à droite),
## "couper_courant", "retablir_courant", "repondre" (valeur vrai/faux), "reprendre", "ou_suis_je".

const CRAN_MIN := -4
const CRAN_MAX := 4

## Nombre de « Bien reçu » donnés pendant la session (en attendant la radio PCC).
static var accuses_reception := 0


## Index du manipulateur (Manipulateur.CRANS) pour un cran logique.
static func index_pour(valeur: int) -> int:
	valeur = clampi(valeur, CRAN_MIN, CRAN_MAX)
	if valeur == 0:
		return Manipulateur.NEUTRE
	var prefixe := "T" if valeur > 0 else "F"
	var meilleur := Manipulateur.NEUTRE
	var meilleur_n := 0
	for i in Manipulateur.CRANS.size():
		var code: String = Manipulateur.CRANS[i]["code"]
		if not code.begins_with(prefixe):
			continue
		var n := int(code.substr(1))
		if n <= absi(valeur) and n > meilleur_n:
			meilleur = i
			meilleur_n = n
	return meilleur


## Cran logique pour un index du manipulateur.
static func valeur_pour(index: int) -> int:
	var code: String = Manipulateur.CRANS[clampi(index, 0, Manipulateur.CRANS.size() - 1)]["code"]
	if code.begins_with("T"):
		return int(code.substr(1))
	if code.begins_with("F"):
		return -int(code.substr(1))
	if code == "U": # cran d'urgence : lu comme le freinage le plus fort (le libellé dit « Urgence »)
		return bornes().x
	return 0


## Bornes réelles des crans logiques de la rame (pour le curseur de la page).
static func bornes() -> Vector2i:
	var b := Vector2i.ZERO
	for c: Dictionary in Manipulateur.CRANS:
		var code: String = c["code"]
		var v := 0
		if code.begins_with("T"):
			v = int(code.substr(1))
		elif code.begins_with("F"):
			v = -int(code.substr(1))
		b.x = mini(b.x, v)
		b.y = maxi(b.y, v)
	return b


## Champs ajoutés à la télémétrie pour la couche VoiceOver de la page.
static func telemetrie(s: SessionConduite) -> Dictionary:
	var a: Dictionary = s.arrets.arret_vise()
	var b := bornes()
	return {"cran": valeur_pour(s.manip.index), "cran_libelle": str(s.manip.cran()["libelle"]),
		"cran_min": b.x, "cran_max": b.y, "limite_kmh": s.limite_kmh(), "station": str(a.get("nom", "")),
		"urgence": s.dyn.urgence, "en_pause": s.en_pause}.merged(s.get_meta("pieton_etat", {}) as Dictionary)


## Exécute une commande « conduite ». principal = la scène principale (game/main.gd).
static func executer(principal: Node, c: Dictionary) -> void:
	var s: SessionConduite = principal.get("session")
	if s == null:
		return
	var ecran: Node = principal.get("ecran")
	if CommandesPieton.executer(pieton_de(principal), c):
		return
	match str(c.get("action", "")):
		"cran":
			if not s.bloquee():
				s.placer_cran(index_pour(int(c.get("valeur", 0))))
		"portes":
			s.commande_portes()
		"urgence":
			s.urgence_manuelle()
		"aide":
			Voix.dire(Conseiller.conseil(s), 1, "conseil")
		"repeter":
			Voix.repeter()
		"klaxon":
			s.klaxon()
		"phares":
			_phares(ecran)
		"bien_recu":
			accuser_reception(principal)
		"camera":
			changer_camera(principal)
		"pause":
			if principal.has_method("_sur_pause_demandee"):
				principal.call("_sur_pause_demandee")
		"terminus", "changer_cabine", "changer_sens", "terminer_service", "demander_aiguille", "confirmer_aiguille":
			pass # faites par game/branchement_terminus.gd, branché lui aussi sur WebBridge.commande
		_:
			push_warning("Commande de conduite inconnue : " + str(c))


static func _phares(ecran: Node) -> void:
	if ecran == null:
		return
	for nom in ["basculer_phares", "_basculer_phares"]:
		if ecran.has_method(nom):
			ecran.call(nom)
			return
	var forts := not bool(ecran.get("phares_forts"))
	ecran.set("phares_forts", forts)
	Voix.dire("Phares forts" if forts else "Phares normaux", 1, "phares")


## « Bien reçu » (bouton de l'écran de conduite ou de la couche VoiceOver) : acquitte une erreur
## affichée, sinon répond à la radio (radio_bien_recu() de la session quand elle existera).
static func accuser_reception(principal: Node) -> void:
	var s: SessionConduite = principal.get("session")
	if s == null:
		return
	accuses_reception += 1
	var ecran: Node = principal.get("ecran")
	if ecran != null and ecran.has_method("montrer_bien_recu"):
		ecran.call("montrer_bien_recu", false)
	if not s.erreur_en_cours.is_empty():
		s.acquitter_erreur()
	elif s.has_method("radio_bien_recu"):
		s.call("radio_bien_recu")
	else:
		Voix.dire("Bien reçu.", 1, "radio")


## Bouton Caméra (écran de conduite ou couche VoiceOver).
static func changer_camera(principal: Node) -> void:
	var monde: Node = principal.get("monde")
	if monde != null and monde.has_method("changer_camera"):
		monde.call("changer_camera")
	else:
		Voix.dire("Une seule vue pour l'instant : la cabine.", 1, "camera")


## Branchement piéton de la scène principale (variable « pieton » ou nœud « BranchementPieton »).
static func pieton_de(principal: Node) -> BranchementPieton:
	var p: Variant = principal.get("pieton") if "pieton" in principal else null
	if p == null:
		p = principal.get_node_or_null("BranchementPieton")
	return p as BranchementPieton if p is BranchementPieton else null
