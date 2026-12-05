extends "res://tests/test_case.gd"
## Vérifie les règles chiffrées de la charte d'accessibilité révisée (ACCESSIBILITE.md,
## docs/contrats/interface_conduite.md) sur la disposition calculée sans affichage.

const PAYSAGE := Vector2(750, 390) # iPhone 13 en paysage, zone sûre (pt)
const PORTRAIT := Vector2(390, 750)
const TAILLES := ["tres_petite", "petite", "moyenne", "grande"]
const STYLES := ["simulateur", "grande"] # réglage « manette_style »
## Part minimale de vue libre selon la taille de l'interface. Révision du 04/12/2026 : le
## joueur a demandé de gros boutons de couleur (Radio, Portes, Aiguille, Sortir, Urgence) ;
## les panneaux passent de 15 % à 16 % de l'écran aux tailles normales.
const LIBRE_MIN := {"tres_petite": 0.84, "petite": 0.84, "moyenne": 0.82, "grande": 0.80}
const LIBRE_MIN_SOUS_TITRES := 0.82 # ligne de sous-titres affichée (temporaire)


func test_contrastes() -> void:
	var S := StyleConduite
	verifier(S.contraste(S.BLANC, S.NOIR) >= 7.0, "blanc sur noir ≥ 7:1")
	verifier(S.contraste(S.JAUNE, S.NOIR) >= 7.0, "jaune sur noir ≥ 7:1")
	verifier(S.contraste(S.NOIR, S.JAUNE) >= 7.0, "noir sur jaune (cran actif, bouton appuyé) ≥ 7:1")
	verifier(S.contraste(S.NOIR, S.BLANC) >= 7.0, "noir sur blanc (chiffres de la limite) ≥ 7:1")
	verifier(S.contraste(S.BLANC, S.ROUGE_FONCE) >= 7.0, "blanc sur rouge foncé (survitesse) ≥ 7:1")


func test_constantes() -> void:
	verifier(DispositionConduite.TOUCHER_MIN >= 44.0, "zone de toucher ≥ 44 pt")
	verifier(DispositionConduite.ESPACE >= 8.0, "espace entre zones ≥ 8 pt")
	verifier(StyleConduite.CONTOUR_FIN >= 2.0, "contour ≥ 2 pt")
	verifier(StyleConduite.TEXTE_MIN >= 12, "texte ≥ 12 pt")
	verifier(StyleConduite.VITESSE_MIN >= 20, "vitesse ≥ 20 pt")


func _reglages(taille: String, main: String, mode: String, sous: bool, bien_recu: bool = false,
		style: String = "simulateur") -> Dictionary:
	return {"taille_interface": taille, "main": main, "mode_commande": mode, "sous_titres": sous,
		"bien_recu": bien_recu, "manette_style": style}


## Toutes les combinaisons en paysage : 2 styles de manette, 4 tailles, droitier / gaucher,
## complet / simple.
func test_paysage_toutes_tailles() -> void:
	for style in STYLES:
		for taille in TAILLES:
			for main in ["droite", "gauche"]:
				for mode in ["complet", "simple"]:
					var nom := "%s/%s/%s/%s" % [style, taille, main, mode]
					var d := DispositionConduite.calculer(PAYSAGE, _reglages(taille, main, mode, false, false, style))
					_verifier_paysage(d, nom)
					var libre := DispositionConduite.part_libre(d, PAYSAGE)
					var mini: float = LIBRE_MIN[taille]
					verifier(libre >= mini, "%s : vue libre ≥ %d %% (%.1f %%)" % [nom, int(mini * 100.0), libre * 100.0])


func _verifier_paysage(d: Dictionary, nom: String) -> void:
	var W := PAYSAGE.x
	var H := PAYSAGE.y
	var centre := DispositionConduite.rect_central(PAYSAGE)
	var ecran := Rect2(Vector2.ZERO, PAYSAGE)
	var dessins: Array[Rect2] = d["dessins"]
	var touchers: Array[Rect2] = d["touchers"]
	for r in dessins:
		verifier(not r.intersects(centre), "%s : dessin %s hors du centre" % [nom, r])
		verifier(ecran.encloses(r), "%s : dessin %s dans l'écran" % [nom, r])
	for r in touchers:
		verifier(not r.intersects(centre), "%s : zone %s hors du centre" % [nom, r])
		verifier(ecran.encloses(r), "%s : zone %s dans l'écran" % [nom, r])
	_verifier_touchers(touchers, nom)
	# Bandeau fin : ≤ 10 % de la hauteur.
	for cle in ["bandeau_vitesse", "bandeau_station", "pause_dessin"]:
		var rb: Rect2 = d[cle]
		verifier(rb.end.y <= H * 0.10 + 0.01, "%s : %s ≤ 10 %% de la hauteur" % [nom, cle])
	_verifier_manette(d, nom)
	_verifier_polices(d, nom)
	# Manette TOUJOURS à gauche (le réglage « main » ne la déplace plus).
	var manip: Rect2 = d["manip"]
	verifier(manip.get_center().x < W * 0.25, "%s : manette à gauche" % nom)
	# Tableau de bord : en bas, côté manette, hors du centre.
	var tab: Rect2 = d["tableau"]
	verifier(tab.has_area() and tab.position.y >= H * 0.8, "%s : tableau de bord en bas" % nom)
	verifier(tab.get_center().x < W * 0.5, "%s : tableau près de la manette" % nom)
	_verifier_gros(d, nom)


## Manette : 10 crans (T4…T1, N, F1…F4, Urgence), zone de maintien (hystérésis) de chaque
## cran ≥ 44 pt, urgence à part et protégée. Style « grande » : quasi toute la hauteur,
## ≤ 14 % de la largeur. Style « simulateur » : plaque dans la partie basse à gauche (fente
## vers 9 % de la largeur, de 38 % à 90 % de la hauteur), zone de toucher globale ≥ 64 pt
## de large qui couvre et déborde la plaque (la règle des 44 pt s'applique à cette zone
## globale et aux zones de maintien, les crans dessinés faisant environ 18 pt).
func _verifier_manette(d: Dictionary, nom: String) -> void:
	var W := PAYSAGE.x
	var H := PAYSAGE.y
	var manip: Rect2 = d["manip"]
	var simulateur := str(d["style_manette"]) == "simulateur"
	verifier(manip.size.x >= 44.0, "%s : manette ≥ 44 pt de large" % nom)
	if simulateur:
		var plaque: Rect2 = d["plaque"]
		verifier(manip.size.x >= 64.0, "%s : zone de toucher ≥ 64 pt de large" % nom)
		verifier(manip.encloses(plaque) and manip.size.y > plaque.size.y, "%s : la zone couvre et déborde la plaque" % nom)
		var xc := plaque.get_center().x
		verifier_entre(xc / W, 0.08, 0.10, "%s : fente vers 9 %% de la largeur" % nom)
		verifier_entre(plaque.position.y / H, 0.37, 0.39, "%s : plaque à partir de 38 %% de la hauteur" % nom)
		verifier_entre(plaque.end.y / H, 0.89, 0.91, "%s : plaque jusqu'à 90 %% de la hauteur" % nom)
		var tab: Rect2 = d["tableau"]
		verifier(not tab.intersects(d["colonne"]), "%s : tableau de bord hors de la manette" % nom)
	else:
		verifier(manip.size.x <= W * 0.14 + 0.01, "%s : manette ≤ 14 %% de la largeur" % nom)
		verifier(manip.size.y >= H * 0.95, "%s : manette sur quasi toute la hauteur" % nom)
	var crans: Array[Rect2] = d["crans"]
	var captures: Array[Rect2] = d["captures"]
	verifier_egal(crans.size(), Manipulateur.CRANS.size(), "%s : un cran par cran du manipulateur" % nom)
	verifier_egal(crans.size(), 10, "%s : T4…T1, N, F1…F4, Urgence" % nom)
	for i in captures.size():
		verifier(captures[i].size.y >= 44.0, "%s : cran %d, zone de maintien ≥ 44 pt" % [nom, i])
		verifier(captures[i].encloses(crans[i]) or i == 0 or i == crans.size() - 1, "%s : la zone contient le cran" % nom)
		verifier(not captures[i].intersects(DispositionConduite.rect_central(PAYSAGE)), "%s : cran hors du centre" % nom)
	for i in crans.size() - 1:
		verifier(crans[i + 1].position.y >= crans[i].end.y - 0.01, "%s : crans dans l'ordre, de haut en bas" % nom)
	var u := Manipulateur.URGENCE
	verifier(crans[u].position.y - crans[u - 1].end.y >= DispositionConduite.ESPACE_URGENCE - 0.01, "%s : urgence à part" % nom)
	var seuil: float = d["seuil_urgence"]
	verifier(seuil >= crans[u].get_center().y - 0.01, "%s : urgence protégée (aller au bout)" % nom)
	var colonne: Rect2 = d["colonne"]
	for cle in ["barre", "poignee", "libelle"]:
		var r: Rect2 = d[cle]
		verifier(colonne.encloses(r), "%s : %s dans la colonne de la manette" % [nom, cle])


func _verifier_touchers(touchers: Array[Rect2], nom: String) -> void:
	for r in touchers:
		verifier(r.size.x >= 44.0 and r.size.y >= 44.0, "%s : zone %s ≥ 44 × 44 pt" % [nom, r])
	for i in touchers.size():
		for j in range(i + 1, touchers.size()):
			var a := touchers[i].grow(DispositionConduite.ESPACE - 0.01)
			verifier(not a.intersects(touchers[j]), "%s : %s et %s espacées de 8 pt" % [nom, touchers[i], touchers[j]])


func _verifier_polices(d: Dictionary, nom: String) -> void:
	var p: Dictionary = d["polices"]
	for cle in p.keys():
		var t: int = p[cle]
		verifier(t >= StyleConduite.TEXTE_MIN, "%s : police %s ≥ 12 pt" % [nom, cle])
	var fv: int = p["vitesse"]
	verifier(fv >= StyleConduite.VITESSE_MIN, "%s : vitesse ≥ 20 pt" % nom)


## Les 4 tailles sont réellement différentes (le dessin grandit avec le réglage).
func test_tailles_croissantes() -> void:
	var avant := 0.0
	for taille in TAILLES:
		var d := DispositionConduite.calculer(PAYSAGE, _reglages(taille, "droite", "complet", false))
		var libre := DispositionConduite.part_libre(d, PAYSAGE)
		verifier(1.0 - libre > avant, "%s : panneaux plus grands que la taille précédente" % taille)
		avant = 1.0 - libre


## Sous-titres (désactivés par défaut) : ligne fine sous le bandeau, jamais au centre.
## Ligne temporaire (le temps du message) : la règle des 85 % est vérifiée pour les
## deux plus petites tailles même quand elle est affichée.
func test_sous_titres() -> void:
	var centre := DispositionConduite.rect_central(PAYSAGE)
	for taille in TAILLES:
		for main in ["droite", "gauche"]:
			var d := DispositionConduite.calculer(PAYSAGE, _reglages(taille, main, "complet", true))
			var st: Rect2 = d["sous_titres"]
			var bv: Rect2 = d["bandeau_station"]
			verifier(st.has_area(), "%s : ligne de sous-titres" % taille)
			verifier(st.position.y >= bv.end.y, "%s : sous le bandeau" % taille)
			verifier(not st.intersects(centre), "%s : sous-titres hors du centre" % taille)
			if taille == "tres_petite" or taille == "petite":
				verifier(DispositionConduite.part_libre(d, PAYSAGE) >= LIBRE_MIN_SOUS_TITRES, "%s : vue libre ≥ 82 %% avec sous-titres" % taille)
	var sans := DispositionConduite.calculer(PAYSAGE, _reglages("petite", "droite", "complet", false))
	var vide: Rect2 = sans["sous_titres"]
	verifier(not vide.has_area(), "sous-titres désactivés : aucune ligne")


## Portrait : disposition raisonnable (vue en haut, commandes en bas), zones ≥ 44 pt.
func test_portrait() -> void:
	var ecran := Rect2(Vector2.ZERO, PORTRAIT)
	for taille in TAILLES:
		for main in ["droite", "gauche"]:
			var d := DispositionConduite.calculer(PORTRAIT, _reglages(taille, main, "complet", false))
			var nom := "portrait %s/%s" % [taille, main]
			var touchers: Array[Rect2] = d["touchers"]
			for r in touchers:
				verifier(ecran.encloses(r), "%s : zone %s dans l'écran" % [nom, r])
			_verifier_touchers(touchers, nom)
			var manip: Rect2 = d["manip"]
			verifier(manip.position.y >= PORTRAIT.y * 0.4, "%s : commandes en bas" % nom)


## Le panneau Menu (temporaire) a des boutons ≥ 44 pt qui ne se chevauchent pas.
func test_menu() -> void:
	for taille in TAILLES:
		var d := DispositionConduite.calculer(PAYSAGE, _reglages(taille, "droite", "complet", false))
		var menu: Array[Rect2] = d["menu"]
		verifier(menu.size() == 5, "%s : 5 boutons dans le menu (phares, klaxon, vue, loupe, fermer)" % taille)
		_verifier_touchers(menu, "menu " + taille)
		verifier(Rect2(Vector2.ZERO, PAYSAGE).encloses(menu[0]), "%s : menu dans l'écran" % taille)


## Rangée du bas : seulement les petits boutons de base, aucun bouton de vitesse.
func test_boutons_de_base() -> void:
	var ids: Array = []
	for b in DispositionConduite.BOUTONS:
		ids.append(str(b["id"]))
	verifier_egal(ids, ["aide", "repeter", "camera", "menu"], "petits boutons de la rangée du bas")
	var gros: Array = DispositionConduite.GROS.keys()
	gros.sort()
	verifier_egal(gros, ["aiguille", "portes", "radio", "sortir", "urgence"], "gros boutons de couleur")
	var d := DispositionConduite.calculer(PAYSAGE, _reglages("petite", "droite", "complet", false))
	var boutons: Array[Rect2] = d["boutons"]
	verifier_egal(boutons.size(), DispositionConduite.BOUTONS.size(), "une zone par bouton")


## Disposition définitive (demande du joueur du 04/12/2026) : couleurs, formes, positions.
func _verifier_gros(d: Dictionary, nom: String) -> void:
	var W := PAYSAGE.x
	var H := PAYSAGE.y
	var colonne: Rect2 = d["colonne"]
	var radio: Rect2 = d["radio"]
	var portes: Rect2 = d["portes"]
	var aiguille: Rect2 = d["aiguille"]
	var sortir: Rect2 = d["sortir"]
	var urgence: Rect2 = d["urgence"]
	# Radio bleue : à côté de la manette, en bas.
	verifier(radio.position.x >= colonne.end.x and radio.position.x - colonne.end.x <= 12.0, "%s : Radio à côté de la manette" % nom)
	verifier(radio.end.y >= H - 8.0, "%s : Radio en bas" % nom)
	# À droite, de bas en haut : Portes, Aiguille, Sortir.
	for r in [portes, aiguille, sortir]:
		verifier((r as Rect2).end.x >= W - 8.0, "%s : colonne de droite collée au bord" % nom)
	verifier(portes.end.y >= H - 8.0, "%s : Portes tout en bas à droite" % nom)
	verifier(aiguille.end.y <= portes.position.y - 8.0 + 0.01, "%s : Aiguille au-dessus des Portes" % nom)
	verifier(sortir.end.y <= aiguille.position.y - 8.0 + 0.01, "%s : Sortir au-dessus de l'Aiguille" % nom)
	# Formes : Sortir carré, Urgence rond (zone carrée), séparés de plus de la moitié de l'écran.
	verifier_proche(sortir.size.x, sortir.size.y, 0.01, "%s : Sortir est un carré" % nom)
	verifier_proche(urgence.size.x, urgence.size.y, 0.01, "%s : Urgence dans une zone carrée (rond)" % nom)
	verifier(urgence.get_center().distance_to(sortir.get_center()) >= W * 0.5, "%s : Urgence bien séparée de Sortir" % nom)
	verifier(urgence.get_center().x < W * 0.25, "%s : Urgence côté manette" % nom)
	# Les boutons contextuels (terminus) ne cachent pas la colonne.
	for rc in d["contexte"]:
		verifier(not (rc as Rect2).intersects(sortir), "%s : contexte hors de Sortir" % nom)


## Couleur + forme + mot de chaque gros bouton, contrastes ≥ 7:1 entre le mot et le fond.
func test_gros_boutons_charte() -> void:
	var S := StyleConduite
	var attendu := {"radio": ["bleu", "rect"], "portes": ["vert", "rect"], "aiguille": ["jaune", "rect"],
		"sortir": ["rouge", "carre"], "urgence": ["rouge", "rond"]}
	for id in attendu.keys():
		var g: Dictionary = DispositionConduite.GROS[id]
		verifier_egal(g["couleur"], attendu[id][0], "%s : couleur" % id)
		verifier_egal(g["forme"], attendu[id][1], "%s : forme" % id)
		verifier(str(g["mot"]) != "" and str(g["icone"]) != "", "%s : mot et icône" % id)
		var c: Array = S.COULEURS_GROS[g["couleur"]]
		verifier(S.contraste(c[2], c[0]) >= 7.0, "%s : mot / fond ≥ 7:1 (%.1f)" % [id, S.contraste(c[2], c[0])])
		verifier(S.contraste(c[1], c[0]) >= 3.0, "%s : contour visible sur le fond" % id)
	verifier(DispositionConduite.GROS["sortir"]["forme"] != DispositionConduite.GROS["urgence"]["forme"], "carré rouge ≠ rond rouge")
	for taille in TAILLES:
		var tg := DispositionConduite.taille_gros(DispositionConduite.ECHELLES[taille])
		verifier(tg.x >= 44.0 and tg.y >= 44.0, "%s : gros boutons ≥ 44 pt" % taille)


## Le réglage « main » ne change plus rien : même disposition pour droitier et gaucher.
func test_manette_toujours_a_gauche() -> void:
	for taille in TAILLES:
		var a := DispositionConduite.calculer(PAYSAGE, _reglages(taille, "droite", "complet", false))
		var b := DispositionConduite.calculer(PAYSAGE, _reglages(taille, "gauche", "complet", false))
		verifier(a["manip"] == b["manip"] and a["portes"] == b["portes"], "%s : main ignorée" % taille)
		var manip: Rect2 = a["manip"]
		verifier(manip.position.x < 40.0, "%s : manette contre le bord gauche" % taille)


## Le bouton bleu change de mot (« Bien reçu ») sans bouger : rien ne dépend de la radio.
func test_bouton_radio() -> void:
	for taille in ["tres_petite", "petite"]:
		var avec := DispositionConduite.calculer(PAYSAGE, _reglages(taille, "droite", "complet", false, true))
		var sans := DispositionConduite.calculer(PAYSAGE, _reglages(taille, "droite", "complet", false))
		verifier(avec["radio"] == sans["radio"], "%s : la Radio ne bouge pas" % taille)
		verifier(DispositionConduite.part_libre(avec, PAYSAGE) >= LIBRE_MIN[taille], "%s : vue libre avec Radio" % taille)
