"""Voies au-delà des terminus (arrière-gares, accès à l'atelier de Fontenay).

On télécharge des tuiles OSM (API 0.6 /map) de proche en proche en suivant les
voies railway=subway qui sortent de la tuile, puis on construit un graphe des
voies et on mesure les longueurs au-delà du quai terminus.
"""
from __future__ import annotations

import heapq
import math

import osm
import sources

DEMI_TUILE_M = 260.0
PORTEE_MAX_M = 2600.0


def _distance(a: tuple[float, float], b: tuple[float, float]) -> float:
    dx = (a[0] - b[0]) * 111_200.0 * 0.6583
    dy = (a[1] - b[1]) * 111_200.0
    return math.hypot(dx, dy)


def collecter(nom: str, depart: tuple[float, float]) -> tuple[dict, dict]:
    """Graphe {nœud: [(voisin, longueur)]} et coordonnées des voies de métro
    situées à moins de PORTEE_MAX_M de `depart` (lon, lat)."""
    coords: dict[int, tuple[float, float]] = {}
    voies: dict[int, dict] = {}
    a_visiter = [depart]
    centres: list[tuple[float, float]] = []
    while a_visiter and len(centres) < 14:
        centre = a_visiter.pop(0)
        if any(_distance(centre, c) < DEMI_TUILE_M * 0.9 for c in centres):
            continue
        centres.append(centre)
        nom_tuile = f"extremite_{nom}_{centre[0]:.5f}_{centre[1]:.5f}"
        carte = sources.carte_autour(centre[0], centre[1], nom_tuile, DEMI_TUILE_M)
        for e in carte["elements"]:
            if e["type"] == "node":
                coords[e["id"]] = (e["lon"], e["lat"])
        for v in osm.voies_de_la_carte(carte):
            voies.setdefault(v["id"], v)
            for n in v["nodes"]:
                if n not in coords:
                    continue
                p = coords[n]
                sort = _distance(p, centre) > DEMI_TUILE_M * 0.8
                if sort and _distance(p, depart) < PORTEE_MAX_M:
                    a_visiter.append(p)
    graphe: dict[int, list[tuple[int, float]]] = {}
    for v in voies.values():
        ns = [n for n in v["nodes"] if n in coords]
        for a, b in zip(ns, ns[1:]):
            d = _distance(coords[a], coords[b])
            graphe.setdefault(a, []).append((b, d))
            graphe.setdefault(b, []).append((a, d))
    return graphe, {"coords": coords, "voies": voies}


def distances_depuis(graphe: dict, depart: int, interdits: set[int]) -> dict[int, float]:
    """Dijkstra depuis `depart` sans repasser par les nœuds `interdits`."""
    dist = {depart: 0.0}
    tas = [(0.0, depart)]
    while tas:
        d, n = heapq.heappop(tas)
        if d > dist.get(n, math.inf):
            continue
        for voisin, longueur in graphe.get(n, []):
            if voisin in interdits:
                continue
            nd = d + longueur
            if nd < dist.get(voisin, math.inf):
                dist[voisin] = nd
                heapq.heappush(tas, (nd, voisin))
    return dist


def mesurer(nom: str, noeud_fin: int, noeuds_ligne: list[int],
            depart: tuple[float, float]) -> dict:
    """Mesure les voies au-delà de `noeud_fin` (bout de l'itinéraire commercial).

    Renvoie la longueur jusqu'au heurtoir le plus lointain atteignable en restant
    sur des voies de métro (hors ligne commerciale) et le détail des extrémités."""
    graphe, brut = collecter(nom, depart)
    interdits = set(noeuds_ligne) - {noeud_fin}
    dist = distances_depuis(graphe, noeud_fin, interdits)
    impasses = [n for n in dist if len(graphe.get(n, [])) == 1 and n != noeud_fin]
    usages = {}
    for v in brut["voies"].values():
        for n in v["nodes"]:
            usages.setdefault(n, set()).add(
                v["tags"].get("service") or v["tags"].get("usage") or "?")
    details = sorted(((round(dist[n], 1), n, sorted(usages.get(n, []))) for n in impasses),
                     reverse=True)
    return {"details": details, "graphe": graphe, "coords": brut["coords"],
            "distances": dist, "voies": brut["voies"]}


def prolongement(graphe: dict, coords: dict, noeud_fin: int, interdits: set[int],
                 longueur: float) -> list[int]:
    """Marche « tout droit » depuis `noeud_fin` sur au plus `longueur` mètres,
    en évitant les nœuds `interdits` ; renvoie la suite de nœuds parcourus."""
    chemin = [noeud_fin]
    parcouru = 0.0
    while parcouru < longueur:
        courant = chemin[-1]
        candidats = [(v, d) for v, d in graphe.get(courant, [])
                     if v not in interdits and v not in chemin]
        if not candidats:
            break
        if len(chemin) >= 2:
            p0, p1 = coords[chemin[-2]], coords[courant]
            cap = math.atan2(p1[1] - p0[1], (p1[0] - p0[0]) * 0.6583)

            def ecart(item: tuple[int, float]) -> float:
                p2 = coords[item[0]]
                c2 = math.atan2(p2[1] - p1[1], (p2[0] - p1[0]) * 0.6583)
                return abs(math.remainder(c2 - cap, math.tau))
            candidats.sort(key=ecart)
        suivant, d = candidats[0]
        chemin.append(suivant)
        parcouru += d
    return chemin
