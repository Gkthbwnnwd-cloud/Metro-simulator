extends "res://tests/test_case.gd"
## EmpriseLigne : la ville ne doit ni entrer dans les tunnels ni barrer les voies à l'air libre.


func _donnees() -> DonneesExterieur:
	return DonneesExterieur.pour(AuditDecor.pour("nation_denfert_rochereau", true).ligne)


func test_dessus_d_un_tunnel_au_dessus_de_la_voute() -> void:
	var d := _donnees()
	if d == null:
		return
	var l := d.ligne
	for pk in [500.0, 2000.0, 4900.0, 6700.0]:
		var p := l.position_axe(pk)
		var y := EmpriseLigne.dessus_souterrain(d, p.x, p.z)
		verifier(y >= p.y + SectionTunnel.H_CLE, "PK %.0f : dessus du tunnel %.2f sous la clé de voûte" % [pk, y - p.y])


func test_rien_au_dessus_de_la_voie_a_l_air_libre() -> void:
	var d := _donnees()
	if d == null:
		return
	var l := d.ligne
	for pk in [1000.0, 3600.0, 5700.0]:
		var p := l.position_axe(pk)
		# Une rue posée au niveau du rail, sur l'axe, est refusée (ou passe en pont).
		verifier(EmpriseLigne.conflit_air_libre(d, p.x, p.z, p.y + 1.0) != 0,
				"PK %.0f : une rue sur la voie à l'air libre n'est pas vue" % pk)


func test_arbre_supprime_sur_la_voie() -> void:
	var d := _donnees()
	if d == null:
		return
	var p := d.ligne.position_axe(3600.0)
	verifier_egal(EmpriseLigne.echelle_arbre(d, p.x, p.z, p.y - 8.0, 3.0), 0.0, "arbre planté sous le viaduc")
