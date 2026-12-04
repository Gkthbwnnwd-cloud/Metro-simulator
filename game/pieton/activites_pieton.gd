class_name ActivitesPieton
extends RefCounted
## Ce que le conducteur fait à pied, en plus de marcher (BranchementPieton) : s'asseoir sur
## un siège du quai, lampe, écrans du quai (heure et prochains passages), annonces et
## courant d'air des rames qui arrivent, retard compté et signalé par le PCC (RetardPieton),
## pause au terminus et local du personnel (PauseTerminus).

const PUISSANCE_LAMPE := 2.2 # metro_phare_puissance de la lampe (phares de la rame : ≈ 5)

var b: BranchementPieton
var retard := RetardPieton.new()
var vie := VieStation.new()
var pause := PauseTerminus.new()
var lampe := false


func _init(p_b: BranchementPieton) -> void:
	b = p_b
	retard.radio.connect(b.dire_radio_pcc)
	retard.faute.connect(func(code: String, texte: String) -> void: b.session.consequences.faute(code, texte))
	vie.annonce.connect(_annonce)
	pause.parle.connect(func(t: String) -> void: Voix.dire(t, 1, "pause_terminus"))
	pause.radio.connect(b.dire_radio_pcc)
	pause.bruit.connect(b.sons.jouer_bruit)
	b.ecran.asseoir_demande.connect(asseoir)
	b.ecran.lampe_demandee.connect(basculer_lampe)
	b.ecran.infos_demandees.connect(infos)
	b.ecran.local_demande.connect(local_personnel)
	b.ecran.panneau.choix.connect(_sur_choix)


func nom_station() -> String:
	var z := b.monde.plan.zone_a(b.pieton.pk if b.dehors else b.geo.rame.pk_tete)
	return str((z.get("station", {}) as Dictionary).get("nom", "")) if not z.is_empty() else ""


func terminus_actif() -> bool:
	var t := LiaisonsPieton.terminus(b.principal)
	return t != null and t.has_method("actif") and bool(t.call("actif"))


## À chaque pas, en cabine comme dehors.
func avancer(dt: float) -> void:
	var term := terminus_actif()
	if term and not pause.actif:
		var h := b.session.heure_jeu_s / 3600.0
		pause.commencer(b.session.heure_jeu_s, Trafic.intervalle_s(h))
	elif not term and pause.actif:
		pause.arreter()
	pause.avancer(dt)
	if not b.dehors:
		return
	var permis := pause.restant if pause.actif else (b.session.arrets.temps_arret_restant if b.session.arrets.embarquement else 0.0)
	retard.avancer(dt, permis, nom_station())
	vie.avancer(dt, b.pieton.lieu == "quai" and not b.pieton.dans_rame)
	b.sons.regler_souffle(VieStation.souffle(LiaisonsPieton.rames(b.principal), b.pieton.pk))
	if b.pieton.assis and b.ecran.marche_voulue().length() > 0.3:
		se_lever()
	var siege := BancsStation.plus_proche(b.pieton)
	var mot := "Se lever" if b.pieton.assis else ("S'asseoir" if not siege.is_empty() and float(siege["distance"]) <= BancsStation.DISTANCE_ASSEOIR and b.pieton.lieu == "quai" else "")
	b.ecran.regler_contexte(mot, lampe, term)
	if lampe:
		_eclairer()


func debut_sortie() -> void:
	retard.debut_sortie()


func fin_sortie() -> void:
	b.pieton.se_lever()
	lampe = false
	b.sons.regler_souffle(0.0)


# ---------- S'asseoir ----------

func asseoir() -> void:
	if b.pieton.assis:
		se_lever()
		return
	var siege := BancsStation.plus_proche(b.pieton)
	if siege.is_empty() or float(siege["distance"]) > BancsStation.DISTANCE_ASSEOIR:
		Voix.dire("Pas de siège ici. Les sièges sont le long du quai, tous les 15 mètres.", 1, "asseoir")
		return
	b.pieton.s_asseoir(siege)
	Voix.dire("Vous vous asseyez sur le siège, face à la voie. Regardez passer les rames et les voyageurs. Poussez le joystick ou touchez Se lever pour repartir.", 1, "asseoir")


func se_lever() -> void:
	if not b.pieton.assis:
		return
	b.pieton.se_lever()
	Voix.dire("Vous vous levez.", 1, "asseoir")


# ---------- Lampe ----------

func basculer_lampe() -> void:
	lampe = not lampe
	Voix.dire("Lampe allumée." if lampe else "Lampe éteinte.", 1, "lampe")


## La lampe torche du conducteur éclaire là où il regarde (faisceau des phares déplacé).
func _eclairer() -> void:
	var cam := b.camera
	if not cam.is_inside_tree():
		return
	var tf := cam.global_transform
	var main := tf.origin + tf.basis * Vector3(0.15, -0.35, -0.2)
	EclairageMonde.regler("metro_phare_g", main)
	EclairageMonde.regler("metro_phare_d", main)
	EclairageMonde.regler("metro_phare_dir", (tf.basis * Vector3(0.0, -0.12, -1.0)).normalized())
	EclairageMonde.regler("metro_phare_puissance", PUISSANCE_LAMPE)


# ---------- Écrans du quai, annonces ----------

func infos() -> void:
	var z := b.monde.plan.zone_a(b.pieton.pk)
	var pk_station := float(z["pk"]) if not z.is_empty() else b.pieton.pk
	var h := b.session.heure_jeu_s
	var texte := VieStation.phrase_infos(b.geo.ligne, h, LiaisonsPieton.rames(b.principal), pk_station,
		nom_station(), Trafic.intervalle_s(h / 3600.0))
	if pause.actif:
		texte += " " + pause.bandeau() + "."
	Voix.dire(texte, 1, "infos")


func _annonce(texte: String) -> void:
	LiaisonsPieton.jouer(b.principal, "carillon_annonce")
	Voix.dire(texte, 3, "annonce_quai")


# ---------- Local du personnel (terminus) ----------

func local_personnel() -> void:
	if not pause.actif:
		Voix.dire("Le local du personnel est au terminus.", 1, "local")
		return
	var options: Array = []
	for id in PauseTerminus.ACTIVITES:
		options.append([id, str(PauseTerminus.ACTIVITES[id][0]), "ok"])
	b.ecran.routeur.tout_relacher()
	b.ecran.panneau.choisir("Local du personnel", pause.bandeau(), options)
	Voix.dire("Local du personnel. %s. Choix : café, collègues, cahier de bord, toilettes, pause repas, ou retour." % pause.bandeau(), 1, "local")


func _sur_choix(id: String) -> void:
	if not PauseTerminus.ACTIVITES.has(id):
		return
	faire(id)


## Fait l'activité : l'horloge du jeu avance de sa durée ; au-delà de la pause, c'est du retard.
func faire(id: String) -> void:
	var d := pause.faire(id)
	if d <= 0.0:
		return
	var s := b.session
	s.temps_total += d
	s.heure_jeu_s = fposmod(s.heure_jeu_s + d, 86400.0)
	var avant := pause.restant
	pause.passer(d, id == "repas")
	if id != "repas" and pause.restant < 0.0:
		retard.avancer(minf(d, -pause.restant) if avant > 0.0 else d, 0.0, nom_station())
