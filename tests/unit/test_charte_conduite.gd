extends "res://tests/test_case.gd"
## Vérifie les règles chiffrées de la charte d'accessibilité (ACCESSIBILITE.md).


func test_contrastes() -> void:
	var S := StyleConduite
	verifier(S.contraste(S.BLANC, S.NOIR) >= 7.0, "blanc sur noir ≥ 7:1")
	verifier(S.contraste(S.JAUNE, S.NOIR) >= 7.0, "jaune sur noir ≥ 7:1")
	verifier(S.contraste(S.NOIR, S.JAUNE) >= 7.0, "noir sur jaune (bouton appuyé) ≥ 7:1")


func test_tailles() -> void:
	var S := StyleConduite
	verifier(S.BOUTON_MIN >= 88.0, "boutons ≥ 88 pt")
	verifier(S.ESPACE >= 16.0, "espacement ≥ 16 pt")
	verifier(S.CONTOUR >= 4.0, "contour ≥ 4 pt")
	verifier(S.TEXTE_MIN >= 22 and S.TEXTE_BOUTON >= 22, "texte ≥ 22 pt")
	verifier(S.TEXTE_VITESSE >= 48, "vitesse ≥ 48 pt")
	verifier(S.TEXTE_STATION >= 56, "nom de station ≥ 56 pt")


## Sur un iPhone 13 en paysage (zone sûre ≈ 750 × 390 pt), les 5 boutons du bas
## et la colonne du manipulateur tiennent en respectant tailles et espacements.
func test_disposition_paysage_iphone() -> void:
	var S := StyleConduite
	var largeur := 750.0 - 2 * S.MARGE - S.LARGEUR_MANIP - S.ESPACE
	var bouton := (largeur - 4 * S.ESPACE) / 5.0
	verifier(bouton >= S.BOUTON_MIN, "bouton du bas assez large (%.0f pt)" % bouton)
	var cran := (390.0 - 2 * S.MARGE) / Manipulateur.CRANS.size()
	verifier(cran >= 48.0, "cran du manipulateur ≥ 48 pt (%.0f pt)" % cran)
