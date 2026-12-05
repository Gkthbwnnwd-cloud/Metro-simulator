extends "res://tests/test_case.gd"
## Manœuvre d'une aiguille à la main, au levier, à pied (procédure de secours) :
## courant coupé exigé, autorisation du PCC, commande locale (signaux fermés),
## déverrouiller, manœuvrer, verrouiller, rendre au PCC ; voyant dit à la voix ;
## leviers de la ligne 6 posés à portée, dans le tunnel.

var paroles: Array[String] = []
var sons: Array[String] = []


func _aig() -> Aiguilles:
	return Aiguilles.creer([{"type": "simple", "voie": 1, "pk": 600.0, "pointe": "sens1", "vers": "voie_de_service"}])


func _ecouter(m: ManoeuvreLevier) -> void:
	paroles.clear()
	sons.clear()
	m.dire.connect(func(t: String, _p: int, _c: String): paroles.append(t))
	m.son.connect(func(n: String): sons.append(n))


func _attendre(m: ManoeuvreLevier, a: Aiguilles, duree: float) -> void:
	var t := 0.0
	while t < duree:
		a.avancer(0.1)
		m.avancer(0.1)
		t += 0.1


func test_courant_non_coupe_refuse() -> void:
	var a := _aig()
	var m := ManoeuvreLevier.new(a, "A1", "deviee")
	_ecouter(m)
	m.courant_coupe = func() -> bool: return false
	m.action()
	verifier_egal(m.etape, "autorisation", "pas d'autorisation sans coupure du courant")
	verifier(paroles.back().contains("courant"), "le PCC explique le refus")
	verifier_egal(str(a.aiguille("A1")["commande"]), "pcc", "l'aiguille reste au PCC")


func test_procedure_complete() -> void:
	var a := _aig()
	var m := ManoeuvreLevier.new(a, "A1", "deviee")
	_ecouter(m)
	m.courant_coupe = func() -> bool: return true
	verifier(m.phrase_voyant().begins_with("Voyant blanc"), "au départ : contrôlée par le PCC")
	m.action()
	verifier_egal(m.etape, "attente_pcc", "demande radio envoyée")
	verifier(sons.has("radio_bip"), "bip radio")
	_attendre(m, a, ManoeuvreLevier.DELAI_PCC + 0.2)
	verifier_egal(m.etape, "deverrouiller", "le PCC donne la commande locale")
	verifier(not Aiguilles.bien_placee(a.aiguille("A1")), "commande locale : l'aiguille n'est plus contrôlée, signaux fermés")
	verifier(m.phrase_voyant().begins_with("Voyant orange"), "voyant orange dit à la voix")
	m.action()
	verifier_egal(m.etape, "manoeuvrer", "verrou retiré")
	verifier(sons.has("verrou_aiguille"), "son du verrou")
	verifier(m.phrase_voyant().begins_with("Voyant rouge"), "déverrouillée : voyant rouge")
	m.action()
	verifier_egal(m.etape, "mouvement", "levier tiré")
	verifier(sons.has("levier_aiguille") and sons.has("lames_aiguille"), "sons du levier et des lames")
	verifier(Aiguilles.en_mouvement(a.aiguille("A1")), "les lames bougent")
	verifier(m.phrase_voyant().contains("clignotant"), "lames en mouvement : rouge clignotant")
	_attendre(m, a, Aiguilles.DUREE_MAIN + 0.3)
	verifier_egal(m.etape, "verrouiller", "lames en place")
	verifier_egal(m.position(), "deviee", "position déviée atteinte à la main")
	m.action()
	verifier_egal(m.etape, "rendre", "verrou posé")
	m.action()
	verifier_egal(m.etape, "attente_rendu", "compte rendu au PCC")
	_attendre(m, a, ManoeuvreLevier.DELAI_PCC)
	verifier(m.termine(), "procédure finie")
	var fin := a.aiguille("A1")
	verifier(Aiguilles.controlee(fin), "le PCC reprend le contrôle")
	verifier_egal(str(fin["position"]), "deviee", "en position déviée")
	verifier(paroles.back().contains("courant"), "rappel : rétablir le courant")


func test_mauvaise_position_redemandee() -> void:
	var a := _aig()
	a.forcer("A1", "deviee")
	var m := ManoeuvreLevier.new(a, "A1", "deviee")
	_ecouter(m)
	m.action()
	_attendre(m, a, ManoeuvreLevier.DELAI_PCC + 0.2)
	m.action()
	m.action() # déviée → normale : pas la position attendue
	_attendre(m, a, Aiguilles.DUREE_MAIN + 0.3)
	verifier_egal(m.etape, "manoeuvrer", "le joueur doit manœuvrer de nouveau")
	verifier(paroles.back().contains("attend la position"), "la position attendue est dite")


func test_demande_pcc_refusee_en_local() -> void:
	var a := _aig()
	verifier(a.passer_en_local("A1"), "commande locale")
	var r := a.demander("A1", "deviee", true)
	verifier(not bool(r.get("ok", false)), "le PCC ne peut pas commander une aiguille en local")
	var m := ManoeuvreLevier.new(a, "A1")
	verifier_egal(m.etape, "deverrouiller", "reprise de la procédure en cours")


## Chaque point d'aiguille de la ligne 6 a son levier au bord de la voie, dans le
## tunnel (entre la voie et le piédroit), à quelques mètres de la pointe.
func test_leviers_de_la_ligne_6() -> void:
	var l := LineData.charger("res://data/lines/M6.json")
	var a := Aiguilles.depuis_ligne(l)
	var n := 0
	for ai in a.liste:
		for p in ai["points"]:
			var pl := LevierAiguille.place(l.entraxe, p)
			n += 1
			verifier(absf(pl.y) < SectionTunnel.DEMI_LARGEUR - 0.3, "%s : levier dans le gabarit du tunnel (x=%.2f)" % [ai["id"], pl.y])
			verifier(absf(pl.y) > l.entraxe * 0.5 + 0.9, "%s : hors du gabarit de la rame" % ai["id"])
			verifier(absf(pl.x - float(p["pk"])) <= 4.0, "%s : près de la pointe" % ai["id"])
	verifier(n >= a.liste.size(), "au moins un levier par aiguille (%d)" % n)


## Boîtier 3D : le voyant et le levier sont dans le boîtier (aucun nœud orphelin qui fuit).
func test_boitier_sans_noeud_orphelin() -> void:
	var l := LineData.charger("res://data/lines/M6.json")
	var a := Aiguilles.depuis_ligne(l)
	var n := LevierAiguille.creer(l, a.liste[0]["points"][0], "A1")
	verifier(n.voyant != null and n.voyant.get_parent() == n, "voyant posé sur le boîtier")
	verifier(n.levier.get_parent() == n, "levier posé sur le boîtier")
	n.regler(1.0, "mouvement", 0.2)
	verifier(n.levier.rotation.x > 0.0, "levier basculé en position déviée")
	n.free()
