class_name ContexteMorceau
extends RefCounted
## Tout ce qu'un morceau de 50 m accumule pendant sa construction :
## - `m` : le maillage principal (une seule surface, matériau partagé) ;
## - `halos` : les halos des feux (petits quads additifs tournés vers la caméra) ;
## - `formes` : pictogrammes de forme des signaux (masquables : réglage formes_signaux) ;
## - `racine` : le nœud du morceau (les textes Label3D y sont ajoutés) ;
## - `noeud_formes` : nœud masquable qui reçoit les textes « VOIE LIBRE ».

var m := MaillageMonde.new()
var halos := MaillageMonde.new()
var formes := MaillageMonde.new()
var racine: Node3D
var noeud_formes: Node3D
var origine := Vector3.ZERO
var materiau: Material # matériau partagé du monde (voyageurs, etc.)
var signaux := 0 # nombre de signaux construits dans ce morceau
var voyageurs := 0


func _init(p_racine: Node3D, p_origine: Vector3, p_materiau: Material) -> void:
	racine = p_racine
	origine = p_origine
	materiau = p_materiau
	noeud_formes = Node3D.new()
	noeud_formes.name = "Formes"
	racine.add_child(noeud_formes)


## Halo d'un feu : 4 sommets confondus au centre ; UV = coin (0..1), UV2.x = demi-taille (m).
## Le shader world/signaux/halo.gdshader les écarte face à la caméra.
func halo(centre: Vector3, couleur: Color, demi_taille: float) -> void:
	var i0 := halos.sommet(centre, Vector3.UP, couleur, Vector2(0, 0), demi_taille, 0.0)
	halos.sommet(centre, Vector3.UP, couleur, Vector2(1, 0), demi_taille, 0.0)
	halos.sommet(centre, Vector3.UP, couleur, Vector2(1, 1), demi_taille, 0.0)
	halos.sommet(centre, Vector3.UP, couleur, Vector2(0, 1), demi_taille, 0.0)
	halos.quad_idx(i0, i0 + 1, i0 + 2, i0 + 3)
