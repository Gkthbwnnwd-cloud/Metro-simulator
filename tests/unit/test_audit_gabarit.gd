extends "res://tests/test_case.gd"
## Audit du décor de la ligne 6 sur tout le parcours (hors stations souterraines, domaine
## de l'agent NATION) : rien dans le gabarit du train, caméra de cabine jamais dans une
## paroi dans les deux sens, pas d'herbe dans les tunnels.
## Le monde complet (morceaux + tuiles de la ville) est construit une fois et partagé.


func _audit() -> AuditDecor:
	return AuditDecor.pour("nation_denfert_rochereau", true)


func test_rien_dans_le_gabarit_du_train() -> void:
	var d := AuditControles.gabarit(_audit(), 1.0)
	verifier(d.is_empty(), "objets dans le gabarit :\n" + "\n".join(d))


func test_camera_jamais_dans_une_paroi_deux_sens() -> void:
	var a := _audit()
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	for id in ["nation_denfert_rochereau", "denfert_rochereau_nation"]:
		var t := Trajet.creer(id, defs[id], a.ligne, 75.4)
		var d := AuditControles.camera(a, t, 1.0)
		verifier(d.is_empty(), "caméra dans une paroi (%s) :\n%s" % [id, "\n".join(d)])


func test_pas_d_herbe_dans_les_tunnels() -> void:
	var d := AuditControles.herbe_tunnel(_audit())
	verifier(d.is_empty(), "herbe dans un tunnel :\n" + "\n".join(d))


## Le contrôle sait voir un vrai défaut : une boîte posée sur la voie en pleine ligne.
func test_le_controle_du_gabarit_voit_un_obstacle() -> void:
	var a := _audit()
	var pk := 2000.0
	var m := MaillageMonde.new()
	m.boite(Transform3D(Basis(), a.point(pk, a.x_voie(pk, 1.0), 1.5)), Vector3(0.3, 0.3, 0.3),
			Color(1, 0, 0, 0), 1.0, 0.0)
	var n := a.blocs.size()
	a.ajouter_maillage("obstacle de test", m)
	var d := AuditControles.gabarit(a, 1.0, pk - 3.0, pk + 3.0)
	a.retirer_depuis(n)
	verifier(not d.is_empty(), "l'obstacle posé sur la voie 1 au PK 2000 n'est pas vu")
