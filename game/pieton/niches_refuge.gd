class_name NichesRefuge
extends RefCounted
## Niches de refuge des tunnels (dessinées par world/tunnel/equipements_tunnel.gd, agent
## Décor) : une niche tous les ESPACE m (pk = DECALAGE + k × ESPACE), alternativement à
## droite (k pair, x > 0) et à gauche (k impair), largeur ≈ 1,2 m, hauteur ≈ 2 m.
## Le piéton peut s'y abriter : collé au fond de la niche, il est hors du gabarit de la
## rame qui passe (DangersPieton). Sans nœud : testable.
## ⚠️ L'espacement réel des niches du métro parisien n'a pas été trouvé dans une source
## publique : 50 m est la valeur du dessin (docs/ligne6/recherche_pieton.md).

const ESPACE := 50.0
const DECALAGE := 12.5
const DEMI_LARGEUR := 0.55 # m le long de la voie (cadre de ±0,62 m)
const PROFONDEUR := 0.6 # m dans le piédroit
const ENTREE := 0.35 # m du mur à partir desquels on est « dans » la niche


## Niche la plus proche de pk : {"pk", "cote" (+1 / -1), "x_mur"} ; {} hors tunnel.
static func la_plus_proche(geo: GeometriePieton, pk: float) -> Dictionary:
	var k := roundi((pk - DECALAGE) / ESPACE)
	var pk_n := DECALAGE + float(k) * ESPACE
	if not en_tunnel(geo, pk_n):
		return {}
	var cote := 1 if k % 2 == 0 else -1
	return {"pk": pk_n, "cote": cote, "x_mur": float(cote) * SectionTunnel.DEMI_LARGEUR}


## Vrai si le pk est dans un tunnel courant (ni station, ni air libre).
static func en_tunnel(geo: GeometriePieton, pk: float) -> bool:
	return geo.plan.zone_a(pk).is_empty() and not geo.ligne.air_libre(pk) \
		and pk > 0.0 and pk < geo.ligne.longueur()


## Vrai si (pk, x) est dans l'ouverture d'une niche (on peut y entrer).
static func devant_niche(geo: GeometriePieton, pk: float, x: float) -> bool:
	var n := la_plus_proche(geo, pk)
	return not n.is_empty() and absf(pk - float(n["pk"])) <= DEMI_LARGEUR and signf(x) == float(n["cote"])


## Vrai si le piéton est abrité au fond d'une niche.
static func abrite(geo: GeometriePieton, pk: float, x: float) -> bool:
	if not devant_niche(geo, pk, x):
		return false
	return absf(x) >= SectionTunnel.DEMI_LARGEUR - ENTREE


## Demi-largeur libre au pk (pour GeometriePieton.mur) : plus profonde devant une niche.
static func mur_avec_niche(geo: GeometriePieton, pk: float, x: float, mur: float) -> float:
	if devant_niche(geo, pk, x):
		return SectionTunnel.DEMI_LARGEUR + PROFONDEUR - GeometriePieton.MARGE_MUR
	return mur


## « Niche de refuge à 12 mètres devant vous, à droite. » (vide hors tunnel)
static func phrase(c: ControleurPieton) -> String:
	var n := la_plus_proche(c.geo, c.pk)
	if n.is_empty():
		return ""
	var rel := c.relatif(float(n["pk"]), float(n["x_mur"]))
	var d := maxi(1, roundi(float(rel["distance"])))
	return "Niche de refuge à %d %s %s." % [d, "mètre" if d == 1 else "mètres", ReglesPieton.direction(float(rel["angle"]))]
