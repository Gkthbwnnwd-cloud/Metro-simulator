"""Lecture des objets OSM de la ligne 1 : voies ordonnées, arrêts, quais."""
from __future__ import annotations

from dataclasses import dataclass, field

import sources


@dataclass
class Arret:
    nom_osm: str
    noeud: int
    lon: float
    lat: float
    quais: list[int] = field(default_factory=list)  # ways role=platform


@dataclass
class Itineraire:
    relation: int
    points: list[tuple[float, float]]          # (lon, lat) de la voie, dans le sens
    noeuds: list[int]                           # identifiants des nœuds de la voie
    arrets: list[Arret]
    voies: dict[int, dict]                      # ways de voie (pour les tags)
    elements: dict[tuple[str, int], dict]       # tous les éléments de la relation


def indexer(donnees: dict) -> dict[tuple[str, int], dict]:
    return {(e["type"], e["id"]): e for e in donnees["elements"]}


def enchainer(listes: list[list[int]]) -> list[int]:
    """Enchaîne des ways (listes de nœuds) dans l'ordre, en les retournant au besoin."""
    chaine: list[int] = []
    for i, noeuds in enumerate(listes):
        if not chaine:
            suivant = listes[i + 1] if i + 1 < len(listes) else []
            if noeuds[0] in (suivant[:1] + suivant[-1:]):
                noeuds = noeuds[::-1]
            chaine = list(noeuds)
            continue
        if noeuds[0] == chaine[-1]:
            chaine.extend(noeuds[1:])
        elif noeuds[-1] == chaine[-1]:
            chaine.extend(noeuds[::-1][1:])
        else:
            raise ValueError(f"Ways non contiguës près du nœud {chaine[-1]}")
    return chaine


def lire_itineraire(relation: int) -> Itineraire:
    elements = indexer(sources.relation_complete(relation))
    rel = elements[("relation", relation)]
    voies: dict[int, dict] = {}
    listes: list[list[int]] = []
    arrets: list[Arret] = []
    for membre in rel["members"]:
        role, ref = membre["role"], membre["ref"]
        if membre["type"] == "way" and role == "":
            voie = elements[("way", ref)]
            voies[ref] = voie
            listes.append(voie["nodes"])
        elif membre["type"] == "node" and role.startswith("stop"):
            n = elements[("node", ref)]
            arrets.append(Arret(n["tags"].get("name", ""), ref, n["lon"], n["lat"]))
        elif membre["type"] == "way" and role.startswith("platform") and arrets:
            arrets[-1].quais.append(ref)
    chaine = enchainer(listes)
    points = [(elements[("node", n)]["lon"], elements[("node", n)]["lat"]) for n in chaine]
    return Itineraire(relation, points, chaine, arrets, voies, elements)


def quais_de_la_carte(carte: dict) -> list[dict]:
    """Quais de métro (polylignes lon/lat + tags) présents dans une carte bbox."""
    elements = indexer(carte)
    quais = []
    for (genre, ident), e in elements.items():
        tags = e.get("tags", {})
        if genre != "way":
            continue
        est_quai = tags.get("railway") == "platform" or tags.get("public_transport") == "platform"
        if not est_quai or tags.get("highway") == "bus_stop" or tags.get("bus") == "yes":
            continue
        pts = [(elements[("node", n)]["lon"], elements[("node", n)]["lat"])
               for n in e["nodes"] if ("node", n) in elements]
        quais.append({"id": ident, "tags": tags, "points": pts})
    return quais


def voies_de_la_carte(carte: dict) -> list[dict]:
    """Voies railway=subway d'une carte bbox (toutes lignes confondues)."""
    elements = indexer(carte)
    resultat = []
    for (genre, ident), e in elements.items():
        tags = e.get("tags", {})
        if genre == "way" and tags.get("railway") == "subway":
            pts = [(elements[("node", n)]["lon"], elements[("node", n)]["lat"])
                   for n in e["nodes"] if ("node", n) in elements]
            resultat.append({"id": ident, "tags": tags, "points": pts, "nodes": e["nodes"]})
    return resultat


def zones_d_arret(carte: dict) -> list[dict]:
    """Relations public_transport=stop_area d'une carte bbox (tags seulement)."""
    return [e for e in carte["elements"]
            if e["type"] == "relation"
            and e.get("tags", {}).get("public_transport") == "stop_area"]
