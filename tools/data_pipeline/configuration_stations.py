"""Configuration réelle des stations du prototype d'après OSM : quais (longueur,
voie, côté), nombre de voies à quai, accès aux quais (escaliers, escaliers
mécaniques, ascenseurs cartographiés au niveau des quais), sorties en surface
(railway=subway_entrance) et tags utiles. Rien n'est inventé : ce qui n'est pas
dans OSM est absent (None / liste vide) ; ce qui est déduit porte `estime`.
"""
from __future__ import annotations

import numpy as np

import aiguillages
import geometrie
import osm
import reseau_voies
import sources
import stations as st_mod

STATIONS_PROTOTYPE = ("saint_mande", "berault", "chateau_de_vincennes")
LONGUEUR_PLAUSIBLE_M = (75.0, 110.0)
DISTANCE_MAX_ACCES_QUAI_M = 8.0
DISTANCE_MAX_SORTIE_M = 250.0
ECART_CONCORDANCE_M = 15.0
TAGS_QUAI = ("level", "layer", "covered", "tunnel", "indoor", "location", "wheelchair",
             "tactile_paving", "bench", "shelter", "departures_board", "surface", "length",
             "description", "ref")
TAGS_STATION = ("wikidata", "wikipedia", "ref:FR:RATP", "ref:FR:STIF", "wheelchair", "level",
                "layer", "building", "covered", "old_name", "STIF:zone")


def _niveaux(tags: dict) -> set[str]:
    valeurs = set()
    for cle in ("level", "layer", "indoor:level"):
        valeurs |= {v.strip() for v in tags.get(cle, "").split(";") if v.strip()}
    return valeurs


def _type_acces(tags: dict) -> str | None:
    if tags.get("highway") == "elevator" or tags.get("room") == "elevator":
        return "ascenseur"
    if tags.get("highway") == "steps" or tags.get("room") == "stairs":
        return "escalier_mecanique" if tags.get("conveying") not in (None, "no") else "escalier"
    return None


def _distance_polyligne(p: np.ndarray, poly: np.ndarray) -> float:
    if len(poly) == 1:
        return float(np.linalg.norm(p - poly[0]))
    a, b = poly[:-1], poly[1:]
    ab = b - a
    t = np.clip(np.einsum("ij,ij->i", p - a, ab) / np.maximum(np.einsum("ij,ij->i", ab, ab), 1e-9),
                0, 1)
    return float(np.min(np.linalg.norm(a + ab * t[:, None] - p, axis=1)))


def _zones(idx: dict, arret: osm.Arret, ids_quais: set[int]) -> list[dict]:
    """Relations stop_area contenant le point d'arrêt ou un quai de la station."""
    zones = []
    for (genre, _), e in idx.items():
        if genre != "relation" or e.get("tags", {}).get("public_transport") != "stop_area":
            continue
        refs = {(m["type"], m["ref"]) for m in e["members"]}
        if ("node", arret.noeud) in refs or any(("way", q) in refs for q in ids_quais):
            zones.append(e)
    return zones


def configurer(arret: osm.Arret, station: dict, quais_retenus: list[dict],
               rep: aiguillages.Repere, res, autres_pk: list[float], prefixe: str = "",
               plausible: tuple[float, float] = LONGUEUR_PLAUSIBLE_M) -> dict:
    """`prefixe` : tuiles OSM de la ligne (voir stations.analyser) ; `plausible` :
    longueurs de quai admises (ligne 1 : 75–110 m ; ligne 6 : 65–110 m)."""
    carte = sources.carte_autour(arret.lon, arret.lat,
                                 prefixe + "station_" + st_mod.identifiant(arret.nom_osm))
    idx = osm.indexer(carte)
    pk_st = station["pk"]

    # Quais
    quais = []
    for q in sorted(quais_retenus, key=lambda q: q["voie"]):
        way = idx[("way", q["id"])]
        pts = [idx[("node", n)] for n in way["nodes"] if ("node", n) in idx]
        mes = [rep.mesurer((n["lon"], n["lat"])) for n in pts]
        pk_min, pk_max = min(m[0] for m in mes), max(m[0] for m in mes)
        tags = way.get("tags", {})
        longueur_tag = tags.get("length", "")
        if longueur_tag.replace(".", "", 1).isdigit():
            longueur, source = float(longueur_tag), "tag OSM length"
        else:
            longueur, source = pk_max - pk_min, "emprise OSM projetée sur l'axe"
        quais.append({
            "voie": q["voie"], "cote": q["cote"], "pk_debut": round(pk_min, 1),
            "pk_fin": round(pk_max, 1), "longueur_m": round(longueur, 1),
            "emprise_m": round(pk_max - pk_min, 1), "source_longueur": source,
            "plausible": plausible[0] <= longueur <= plausible[1],
            "osm_way": q["id"], "tags_osm": {k: tags[k] for k in TAGS_QUAI if k in tags},
            "geometrie_osm": "surface" if way["nodes"][0] == way["nodes"][-1] else "ligne"})
    # Quai représentatif par voie : surface OSM de préférence (plus détaillée), sinon ligne.
    representatifs = {}
    for q in sorted(quais, key=lambda q: q["geometrie_osm"] != "surface"):
        representatifs.setdefault(q["voie"], q)
    for q in quais:
        q["representatif"] = representatifs[q["voie"]] is q
    plausibles = [q["longueur_m"] for q in representatifs.values() if q["plausible"]]
    # Concordance : toutes les mesures OSM d'une même voie (tag length, emprises des
    # différents objets) à ± ECART_CONCORDANCE_M de la longueur retenue.
    concordant = bool(plausibles) and all(
        abs(x - representatifs[q["voie"]]["longueur_m"]) <= ECART_CONCORDANCE_M
        for q in quais for x in (q["longueur_m"], q["emprise_m"]))
    niveaux_quai = set().union(*(_niveaux(q["tags_osm"]) for q in quais)) if quais else set()

    # Accès aux quais : escaliers / escaliers mécaniques / ascenseurs au niveau des quais.
    geom_quais = []
    for q in quais:
        way = idx[("way", q["osm_way"])]
        geom_quais.append((q, geometrie.projeter(
            [(idx[("node", n)]["lon"], idx[("node", n)]["lat"]) for n in way["nodes"]])))
    acces = []
    for (genre, ident), e in idx.items():
        tags = e.get("tags", {})
        genre_acces = _type_acces(tags)
        if genre != "way" or genre_acces is None or not (_niveaux(tags) & niveaux_quai):
            continue
        noeuds = [idx[("node", n)] for n in e["nodes"] if ("node", n) in idx]
        meilleur = None
        for n in noeuds:
            p = geometrie.projeter([(n["lon"], n["lat"])])[0]
            for q, g in geom_quais:
                d = _distance_polyligne(p, g)
                if meilleur is None or d < meilleur[0]:
                    meilleur = (d, n, q)
        if meilleur is None or meilleur[0] > DISTANCE_MAX_ACCES_QUAI_M:
            continue
        d, n, q = meilleur
        pk, _, _ = rep.mesurer((n["lon"], n["lat"]))
        ref = representatifs[q["voie"]]
        if any(a["voie"] == q["voie"] and a["type"] == genre_acces and abs(a["pk"] - pk) < 3.0
               for a in acces):
            continue  # même escalier cartographié deux fois (pièce + marches)
        acces.append({"pk": round(pk, 1), "voie": q["voie"], "type": genre_acces,
                      "distance_centre_m": round(pk - pk_st, 1),
                      "distance_debut_quai_m": round(pk - ref["pk_debut"], 1),
                      "sur_quai_representatif": ref["pk_debut"] - 3 <= pk <= ref["pk_fin"] + 3,
                      "niveaux": tags.get("level") or tags.get("layer"),
                      "osm_way": ident, "estime": False})
    acces.sort(key=lambda a: (a["voie"], a["pk"]))

    # Sorties en surface (bouches) : membres des zones d'arrêt, sinon les plus proches.
    zones = _zones(idx, arret, {q["osm_way"] for q in quais})
    membres = {m["ref"] for z in zones for m in z["members"] if m["type"] == "node"}
    sorties = []
    for (genre, ident), e in idx.items():
        tags = e.get("tags", {})
        if genre != "node" or tags.get("railway") != "subway_entrance":
            continue
        pk, dec, _ = rep.mesurer((e["lon"], e["lat"]))
        proche = min([pk_st] + autres_pk, key=lambda x: abs(x - pk)) == pk_st
        if ident not in membres and not (proche and abs(pk - pk_st) < DISTANCE_MAX_SORTIE_M):
            continue
        if any(x["ref"] == tags.get("ref") and x["nom"] == tags.get("name")
               and abs(x["pk_surface"] - pk) < 10.0 for x in sorties):
            continue  # même bouche cartographiée deux fois
        sorties.append({
            "ref": tags.get("ref"), "nom": tags.get("name"), "pk_surface": round(pk, 1),
            "distance_centre_m": round(pk - pk_st, 1), "cote": "gauche" if dec > 0 else "droite",
            "decalage_m": round(dec, 1), "sortie_seule": tags.get("exit") == "only",
            "escalier_mecanique": tags.get("conveying") not in (None, "no"),
            "fauteuil": tags.get("wheelchair"), "osm_noeud": ident,
            "rattachement": "zone d'arrêt OSM" if ident in membres else "proximité (estimé)",
            "estime": ident not in membres})
    sorties.sort(key=lambda s: s["pk_surface"])

    # Tags de la station (nœud railway=station de la zone d'arrêt, sinon point d'arrêt).
    tags_station: dict = {}
    for (genre, ident), e in idx.items():
        t = e.get("tags", {})
        if genre == "node" and t.get("railway") == "station" and (
                ident in membres or t.get("name") == arret.nom_osm):
            tags_station = {k: t[k] for k in TAGS_STATION if k in t}
            tags_station["osm_noeud"] = ident
            break
    portes = any(e.get("tags", {}).get("barrier") == "platform_doors"
                 and e.get("tags", {}).get("railway") == "platform_edge"
                 for e in idx.values())

    voies = _voies_a_quai(res, rep, pk_st, (arret.lon, arret.lat))
    return {
        "quais": quais,
        "longueur_quai_osm_m": round(float(np.mean(plausibles)), 1) if plausibles else None,
        "longueur_quai_osm_concordante": concordant,
        "voies_a_quai": voies["nombre"], "decalages_voies_m": voies["decalages"],
        "acces_quai": acces,
        "sorties": sorties,
        "tags_osm": tags_station,
        "facades_de_quai_osm": portes,
        "zones_arret_osm": [z["id"] for z in zones],
        "estime": {"longueur_quai_osm_m": not concordant, "voies_a_quai": False,
                   "sorties_position_quai": True},
        "methode": {
            "quais": "OSM : quais retenus pour la station ; voie et côté d'après leur position "
                     "par rapport aux voies (convention du contrat : la numérotation ref/"
                     "description d'OSM peut différer) ; longueur = tag length si présent, "
                     "sinon emprise projetée sur l'axe ; plausible si 75–110 m ; quai "
                     "représentatif = surface OSM de préférence",
            "longueur_quai_osm_m": "moyenne des quais représentatifs plausibles ; "
                                   "concordante si toutes les mesures OSM de la station "
                                   "(tags et emprises) sont à ± 15 m",
            "voies_a_quai": "OSM : voies railway=subway coupant le profil en travers au centre "
                            "de la station (±15 m de l'axe)",
            "acces_quai": "OSM : escaliers / escaliers mécaniques / ascenseurs dont le niveau "
                          "est celui des quais et qui touchent un quai (≤ 8 m) ; liste vide si "
                          "rien n'est cartographié",
            "sorties": "OSM : nœuds railway=subway_entrance (position en surface) ; "
                       "distance_centre_m = PK de la bouche − PK de la station. Le trajet des "
                       "couloirs jusqu'au quai n'est pas dans OSM (estime.sorties_position_quai)",
            "facades_de_quai_osm": "OSM : railway=platform_edge + barrier=platform_doors "
                                   "(état actuel ; installées sur la ligne 1 vers 2009-2011, "
                                   "présence en 2010 non vérifiée)"},
    }


def _voies_a_quai(res, rep: aiguillages.Repere, pk_st: float,
                  centre: tuple[float, float]) -> dict:
    decalages: list[float] = []
    for v in res.voies.values():
        ns = [n for n in v["nodes"] if n in res.coords]
        for a, b in zip(ns, ns[1:]):
            if min(reseau_voies._distance(res.coords[a], centre),
                   reseau_voies._distance(res.coords[b], centre)) > 600.0:
                continue
            pa, da, _ = rep.mesurer(res.coords[a])
            pb, db, _ = rep.mesurer(res.coords[b])
            if (pa - pk_st) * (pb - pk_st) <= 0 and pa != pb:
                d = da + (pk_st - pa) / (pb - pa) * (db - da)
                if abs(d) <= 15.0:
                    decalages.append(d)
    decalages.sort()
    groupes: list[list[float]] = []
    for d in decalages:
        if groupes and d - groupes[-1][-1] < 1.5:
            groupes[-1].append(d)
        else:
            groupes.append([d])
    centres = [round(float(np.mean(g)), 1) for g in groupes]
    return {"nombre": len(centres), "decalages": centres}
