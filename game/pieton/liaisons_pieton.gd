class_name LiaisonsPieton
extends RefCounted
## Liens souples du piéton avec le reste du jeu (game/main.gd, trafic, radio PCC, terminus) :
## tout passe par get / has_method, pour ne dépendre d'aucun autre agent.


## Appelle obj.nom(args...) si la méthode existe, en coupant les arguments en trop.
static func appeler_souple(obj: Object, nom: String, args: Array) -> bool:
	if obj == null or not obj.has_method(nom):
		return false
	var n := args.size()
	for m in obj.get_method_list():
		if str(m["name"]) == nom:
			n = mini(n, (m["args"] as Array).size())
			break
	obj.callv(nom, args.slice(0, n))
	return true


## Radio PCC (core/radio_pcc.gd) : principal.exploitation.radio, principal.radio ou
## session.radio, sinon null.
static func radio(principal: Object, session: Object) -> Object:
	var expl: Variant = principal.get("exploitation") if principal != null and "exploitation" in principal else null
	for porteur: Object in [expl as Object if expl is Object else null, principal, session]:
		if porteur != null and "radio" in porteur and porteur.get("radio") is Object:
			return porteur.get("radio")
	return null


static func jouer(principal: Object, nom: String) -> void:
	var a: Variant = principal.get("audio") if principal != null else null
	if a is AudioDirector:
		(a as AudioDirector).jouer(nom)


static func trafic(principal: Object) -> Trafic:
	var bt: Variant = principal.get("trafic") if principal != null else null
	var t: Variant = (bt as Object).get("trafic") if bt is Object else null
	return t as Trafic if t is Trafic else null


## Courant coupé : plus aucune rame n'entre ni ne roule ; rétabli : elles repartent.
static func regler_trafic(principal: Object, coupe: bool) -> void:
	var tr := trafic(principal)
	if tr == null:
		return
	tr.voies_actives = {1: not coupe, -1: not coupe}
	for r in tr.rames:
		if coupe:
			r.bloquer(1.0e6)
		elif r.etat == RameTrafic.Etat.BLOQUEE:
			r.blocage_restant = 0.0


## Rames du trafic pour DangersPieton : [{sens, pk_tete, longueur, vitesse}].
static func rames(principal: Object) -> Array:
	var liste: Array = []
	var tr := trafic(principal)
	if tr != null:
		for r in tr.rames:
			liste.append({"sens": r.sens, "pk_tete": r.pk_tete(), "longueur": r.longueur, "vitesse": r.dyn.vitesse})
	return liste


## Terminus (core/terminus.gd) de game/branchement_terminus.gd, ou null.
static func terminus(principal: Object) -> Object:
	var bt: Variant = principal.get("terminus") if principal != null and "terminus" in principal else null
	if bt == null and principal is Node:
		bt = (principal as Node).get_node_or_null("BranchementTerminus")
	var t: Variant = (bt as Object).get("terminus") if bt is Object and "terminus" in (bt as Object) else null
	return t as Object if t is Object else null


## Vrai si le terminus attend que le joueur marche lui-même jusqu'à l'autre cabine
## (étape « marche », Terminus.marche_automatique faux).
static func terminus_attend_marche(principal: Object) -> bool:
	var t := terminus(principal)
	return t != null and str(t.get("etape")) == "marche" and float(t.get("attente")) == INF


## Arrivée dans la cabine arrière : le terminus passe au trajet inverse (s'il l'attend),
## sinon une méthode changer_de_cabine / changer_cabine de la session ou de la scène.
static func changer_de_cabine(session: Object, principal: Object) -> bool:
	var t := terminus(principal)
	if t != null and str(t.get("etape")) == "marche" and t.has_method("arrivee_autre_cabine"):
		t.call("arrivee_autre_cabine")
		return true
	for cible: Object in [session, principal]:
		for nom in ["changer_de_cabine", "changer_cabine"]:
			if cible != null and cible.has_method(nom):
				cible.call(nom)
				return true
	return false


## Écran de conduite montré et actif (en cabine) ou caché et sourd (à pied).
static func ecran_conduite_actif(e: Control, actif: bool) -> void:
	if e == null:
		return
	if e.get("routeur") is RouteurTactile:
		(e.get("routeur") as RouteurTactile).tout_relacher()
	e.visible = actif
	e.set_process_input(actif)
	e.set_process_unhandled_key_input(actif)
