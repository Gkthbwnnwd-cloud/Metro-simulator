extends "res://tests/test_case.gd"
## Écrans d'information des quais (BranchementExploitation.EcransQuai) : le texte le plus long
## (direction + message de perturbation, ou deux attentes) tient dans le cadre de l'écran,
## et l'écran est suspendu au-dessus du quai, loin du gabarit de la rame.

const E := BranchementExploitation.EcransQuai


func _hauteur_texte(t: String) -> float:
	var f := ThemeDB.fallback_font
	var largeur := (E.TAILLE_ECRAN.x - 0.1) / E.PIXEL_ECRAN
	var taille := f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, largeur, E.POLICE_ECRAN, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	return taille.y * E.PIXEL_ECRAN


func test_le_texte_tient_dans_le_cadre() -> void:
	var messages := [
		"TRAFIC INTERROMPU entre Place d'Italie et Charles de Gaulle Étoile",
		"STATION FERMÉE : colis suspect. Les trains ne s'arrêtent pas.",
		"TRAFIC RALENTI : panne de signalisation",
		"TRAFIC INTERROMPU : coupure de courant",
		"À quai\nSuivant : 12 min",
	]
	for vers in ["→ DENFERT-ROCHEREAU", "→ NATION"]:
		for m in messages:
			var t: String = vers + "\n" + m
			var h := _hauteur_texte(t)
			verifier(h <= E.TAILLE_ECRAN.y, "« %s » : %.2f m de texte pour un écran de %.2f m" % [t.replace("\n", " / "), h, E.TAILLE_ECRAN.y])


func test_ecran_hors_gabarit() -> void:
	verifier(E.ECART_ECRAN - E.TAILLE_ECRAN.x * 0.5 > 2.0, "bord de l'écran à plus de 2 m de l'axe de la voie")
	verifier(E.HAUTEUR_ECRAN - E.TAILLE_ECRAN.y * 0.5 > 2.3, "bas de l'écran au-dessus des têtes")
