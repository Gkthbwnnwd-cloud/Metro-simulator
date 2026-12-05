extends "res://tests/test_case.gd"
## Audit du décor de la ligne 6 : pas de trou dans les tunnels (tout rayon partant d'une voie
## touche une paroi, jamais la ville), pas d'objet flottant, sur tout le parcours.
##
## Défauts connus hors de mon domaine (stations souterraines et mobilier de quai, agent
## NATION), signalés et tolérés ici pour que le test reste utile sur le reste de la ligne :
##  - sol absent à côté des voies juste avant et juste après les quais de Nation (PK < 200) ;
##  - afficheurs, poubelles et plaques d'aiguillage décollés de 1 à 2 cm.

const PK_NATION := 200.0
const FLOTTANTS_CONNUS: Array[String] = [
	"couleur (0.03, 0.03, 0.03) matériau 0.000", # afficheurs de quai (mobilier_station)
	"couleur (0.16, 0.32, 0.22) matériau 0.498", # anneau des poubelles (details_station)
	"couleur (0.90, 0.90, 0.86) matériau 0.000", # plaques d'aiguillage (voie/aiguillages)
]


func _audit() -> AuditDecor:
	return AuditDecor.pour("nation_denfert_rochereau", true)


func test_pas_de_trou_dans_les_tunnels() -> void:
	var d := AuditControles.trous(_audit(), 2.0, PK_NATION)
	verifier(d.is_empty(), "trous :\n" + "\n".join(d))


func test_rien_ne_flotte() -> void:
	var nouveaux: Array[String] = []
	for ligne_d in AuditControles.flottants(_audit()):
		var connu := false
		for c in FLOTTANTS_CONNUS:
			if c in ligne_d and ligne_d.count("objet de") == ligne_d.count(c):
				connu = true
		if not connu:
			nouveaux.append(ligne_d)
	verifier(nouveaux.is_empty(), "objets flottants :\n" + "\n".join(nouveaux))


## Le contrôle sait voir un vrai défaut : une boîte suspendue en l'air dans un morceau.
func test_le_controle_voit_un_objet_suspendu() -> void:
	var a := _audit()
	var pk := 2010.0
	var m := MaillageMonde.new()
	m.boite(Transform3D(Basis(), a.point(pk, 0.0, 3.0)), Vector3(0.2, 0.2, 0.2), Color(1, 0, 0, 0), 1.0, 0.0)
	var n := a.blocs.size()
	a.ajouter_maillage("objet suspendu", m)
	a.blocs[n]["morceau"] = floori(pk / ConstructeurMorceau.TAILLE)
	var d := AuditControles.flottants(a, 0.08, n)
	a.retirer_depuis(n)
	verifier(d.size() == 1, "la boîte suspendue au PK 2010 n'est pas vue (%d défauts)" % d.size())


## Une paroi retirée laisse un trou : le contrôle le voit.
func test_le_controle_voit_un_trou() -> void:
	var a := _audit()
	var pk := 2010.0
	var k := floori(pk / ConstructeurMorceau.TAILLE)
	var ib := -1
	for i in a.blocs.size():
		if a.blocs[i]["nom"] == "morceau %d" % k:
			ib = i
	verifier(ib >= 0, "morceau du PK 2010 introuvable")
	if ib < 0:
		return
	var garde: Dictionary = a.blocs[ib]
	a.blocs[ib] = garde.duplicate()
	a.blocs[ib]["aabb"] = AABB(Vector3.ONE * 1.0e6, Vector3.ZERO)
	var d := AuditControles.trous(a, 4.0, pk - 4.0, pk + 4.0)
	a.blocs[ib] = garde
	verifier(not d.is_empty(), "un morceau de tunnel vide au PK 2010 n'est pas vu comme un trou")
