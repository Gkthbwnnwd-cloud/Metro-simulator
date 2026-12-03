"""Stations : position (PK), type de quai et longueur à partir des quais OSM."""
from __future__ import annotations

import re
import unicodedata

import numpy as np

import geometrie
import osm
import sources

LONGUEUR_QUAI_DEFAUT = 90.0
DECALAGE_MAX_QUAI_M = 14.0   # au-delà, le quai appartient à une autre ligne
FENETRE_PK_M = 90.0          # recherche des quais autour de l'arrêt OSM


def identifiant(nom: str) -> str:
    """« Hôtel de Ville » → « hotel_de_ville » (minuscules, sans accents, « _ »)."""
    ascii_ = unicodedata.normalize("NFKD", nom).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "_", ascii_.lower()).strip("_")


def _quais_candidats(arret: osm.Arret, quais_relations: dict[int, int],
                     tous: bool = False, prefixe: str = "") -> list[dict]:
    carte = sources.carte_autour(arret.lon, arret.lat,
                                 prefixe + "station_" + identifiant(arret.nom_osm))
    resultat = []
    for quai in osm.quais_de_la_carte(carte):
        if quai["tags"].get("railway") == "platform_edge" or len(quai["points"]) < 2:
            continue
        quai["sens_relation"] = quais_relations.get(quai["id"])
        # Quais hors itinéraire : seulement ceux marqués métro (exclut tram, RER, bus).
        if tous or quai["sens_relation"] or quai["tags"].get("subway") == "yes":
            resultat.append(quai)
    return resultat


def analyser(arret: osm.Arret, axe: np.ndarray, voie2: np.ndarray,
             quais_relations: dict[int, int], entraxe: float, prefixe: str = "",
             ecart_max: float = DECALAGE_MAX_QUAI_M) -> dict:
    """Mesure une station : PK, côtés des quais, type de quai, quais retenus.

    La voie 1 est à -entraxe/2 de l'axe (à droite en sens 1) ; la voie 2 est
    mesurée sur l'itinéraire OSM du sens 2 (elle peut s'écarter, ex. La Défense).
    Chaque quai est rattaché à la voie la plus proche puis classé à gauche ou à
    droite de cette voie dans son propre sens de circulation.
    `prefixe` distingue les tuiles OSM de lignes différentes (ex. « m6_ » : la
    station Nation de la ligne 6 n'est pas centrée comme celle de la ligne 1).
    `ecart_max` : écart latéral maximal (m) entre un quai et la voie la plus proche
    (au-delà, le quai est attribué à une autre ligne de la même station)."""
    point_arret = geometrie.projeter([(arret.lon, arret.lat)])[0]
    pk_arret, _ = geometrie.projeter_sur_axe(axe, point_arret)
    s_axe = geometrie.abscisses(axe)
    i = int(np.argmin(np.abs(s_axe - pk_arret)))
    _, dec_v2 = geometrie.projeter_sur_axe(axe, voie2[_plus_proche(voie2, axe[i])])
    dec_v1 = -entraxe / 2
    retenus = _retenir(arret, axe, quais_relations, False, pk_arret, dec_v1, dec_v2,
                       ecart_max, prefixe)
    if not retenus:  # quais non étiquetés « subway » : on accepte les plus proches
        retenus = _retenir(arret, axe, quais_relations, True, pk_arret, dec_v1, dec_v2,
                           min(7.0, ecart_max), prefixe)
    cote1, cote2 = (_cote_unique([q for q in retenus if q["voie"] == v]) for v in (1, 2))
    connus = {c for c in (cote1, cote2) if c}
    type_quai = None
    if len(connus) == 1:
        type_quai = "lateral" if connus == {"droite"} else "central"
    # Centre : milieu des quais de longueur plausible, sinon point d'arrêt OSM.
    plausibles = [q for q in retenus if 60.0 <= q["longueur"] <= 170.0
                  and (q["relation"] or not any(r["relation"] for r in retenus))]
    pk = (float(np.mean([(q["pk_min"] + q["pk_max"]) / 2 for q in plausibles]))
          if plausibles else pk_arret)
    return {"pk": pk, "pk_arret_osm": pk_arret, "type_quai": type_quai,
            "cote1": cote1, "cote2": cote2, "quais": retenus,
            "decalage_voie2": dec_v2, "centre_depuis_quais": bool(plausibles)}


def _retenir(arret, axe, quais_relations, tous, pk_arret, dec_v1, dec_v2,
             ecart_max: float = DECALAGE_MAX_QUAI_M, prefixe: str = "") -> list[dict]:
    retenus = []
    for quai in _quais_candidats(arret, quais_relations, tous, prefixe):
        pts = geometrie.projeter(quai["points"])
        proj = np.array([geometrie.projeter_sur_axe(axe, p) for p in pts])
        pk_min, pk_max = proj[:, 0].min(), proj[:, 0].max()
        dec = float(np.median(proj[:, 1]))
        ecart = min(abs(dec - dec_v1), abs(dec - dec_v2))
        recouvre = pk_max > pk_arret - FENETRE_PK_M and pk_min < pk_arret + FENETRE_PK_M
        if ecart > ecart_max or not recouvre:
            continue
        voie = quai["sens_relation"] or (1 if abs(dec - dec_v1) <= abs(dec - dec_v2) else 2)
        if voie == 1:
            cote = "gauche" if dec > dec_v1 else "droite"
        else:  # le sens 2 parcourt l'axe à l'envers : gauche/droite inversés
            cote = "droite" if dec > dec_v2 else "gauche"
        retenus.append({"id": quai["id"], "pk_min": pk_min, "pk_max": pk_max,
                        "decalage": dec, "longueur": pk_max - pk_min,
                        "voie": voie, "cote": cote, "relation": bool(quai["sens_relation"])})
    return retenus


def _cote_unique(quais: list[dict]) -> str | None:
    """Côté du quai d'une voie : celui de l'itinéraire OSM s'il existe, sinon
    le côté commun à tous les quais trouvés (None si ambigu ou absent)."""
    officiels = {q["cote"] for q in quais if q["relation"]}
    cotes = officiels or {q["cote"] for q in quais}
    return cotes.pop() if len(cotes) == 1 else None


def _plus_proche(points: np.ndarray, cible: np.ndarray) -> int:
    return int(np.argmin(np.linalg.norm(points - cible, axis=1)))


def cotes_quai(type_quai: str) -> tuple[str, str]:
    """Côté d'ouverture des portes, circulation à droite : latéral → droite,
    central → gauche (identique dans les deux sens)."""
    cote = "droite" if type_quai == "lateral" else "gauche"
    return cote, cote
