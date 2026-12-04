extends "res://tests/test_case.gd"
## Livrées des rames du trafic (vidéos du joueur à Quai de la Gare, décembre 2026) : sur
## la ligne 6 roulent des rames vertes et des rames rénovées blanches et bleues.


func _couleurs(livree: String) -> PackedColorArray:
	var m := MaillageMonde.new()
	RameExterieure._caisse(m, "milieu", 2.0, livree)
	return m.couleurs


func _a_couleur(cs: PackedColorArray, c: Color) -> bool:
	for x in cs:
		if x.is_equal_approx(c):
			return true
	return false


func test_deux_livrees_distinctes() -> void:
	var vert := _couleurs("vert")
	var idfm := _couleurs("idfm")
	verifier(_a_couleur(vert, RameExterieure.C_VERT), "rame verte : bandeau vert")
	verifier(not _a_couleur(idfm, RameExterieure.C_VERT), "rame rénovée : pas de vert")
	verifier(_a_couleur(idfm, RameExterieure.C_BLEU_CIEL), "rame rénovée : bandeau bleu ciel")
	verifier(_a_couleur(vert, RameExterieure.C_SOUFFLET), "soufflets noirs entre voitures")


func test_livree_stable_et_les_deux_presentes() -> void:
	var vues := {}
	for i in 20:
		var id := "R%d" % i
		var l := BranchementTrafic.livree_de(id)
		verifier_egal(l, BranchementTrafic.livree_de(id), "même livrée pour la même rame")
		vues[l] = true
	verifier_egal(vues.size(), 2, "rames vertes et rénovées sur 20 rames")
	var r := RameExterieure.new("idfm")
	verifier_egal(r.livree, "idfm", "livrée retenue")
	r.free()
	var inconnue := RameExterieure.new("rose")
	verifier_egal(inconnue.livree, "vert", "livrée inconnue : verte")
	inconnue.free()
