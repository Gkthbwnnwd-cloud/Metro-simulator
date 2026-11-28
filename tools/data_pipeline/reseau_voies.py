"""Graphe des voies de métro le long de la ligne, à partir des tuiles OSM en cache.

Les tuiles « station » (±150 m) et « extrémité » ne couvrent pas tout le
parcours : on complète par des tuiles « interstation » (API 0.6 /map) posées sur
les portions de l'itinéraire qui sortent des tuiles existantes. Leur position ne
dépend que des tuiles station/extrémité et des itinéraires OSM (déterministe,
donc relisible hors ligne).
"""
from __future__ import annotations

import json
import math

import osm
import sources

DEMI_TUILE_INTER_M = 170.0


def _distance(a: tuple[float, float], b: tuple[float, float]) -> float:
    return math.hypot((a[0] - b[0]) * 111_200.0 * 0.6583, (a[1] - b[1]) * 111_200.0)


def _cartes(motif: str) -> list[dict]:
    return [json.loads(p.read_text(encoding="utf-8"))
            for p in sorted(sources.DOSSIER_OSM.glob(motif))]


def _dans(bornes: list[dict], p: tuple[float, float]) -> bool:
    return any(b["minlon"] <= p[0] <= b["maxlon"] and b["minlat"] <= p[1] <= b["maxlat"]
               for b in bornes)


def centres_interstations(itineraires: list[osm.Itineraire]) -> list[tuple[float, float]]:
    """Centres des tuiles à ajouter pour couvrir tout le parcours des itinéraires :
    au premier point non couvert, on pose une tuile centrée ~150 m plus loin."""
    bornes = [c["bounds"] for c in _cartes("carte_station_*.json") + _cartes("carte_extremite_*.json")]
    centres: list[tuple[float, float]] = []
    demi_lat = DEMI_TUILE_INTER_M * 0.95 / 111_200.0
    demi_lon = demi_lat / 0.6583
    for it in itineraires:
        pts = it.points
        for i, p in enumerate(pts):
            if _dans(bornes, p):
                continue
            j, parcouru = i, 0.0
            while j + 1 < len(pts) and parcouru < DEMI_TUILE_INTER_M * 0.85:
                parcouru += _distance(pts[j], pts[j + 1])
                j += 1
            for c in (pts[j], p):  # repli : tuile centrée sur le point lui-même
                boite = {"minlon": c[0] - demi_lon, "maxlon": c[0] + demi_lon,
                         "minlat": c[1] - demi_lat, "maxlat": c[1] + demi_lat}
                if _dans([boite], p):
                    break
            centres.append(c)
            bornes.append(boite)
    return centres


def cartes_ligne(itineraires: list[osm.Itineraire]) -> list[dict]:
    """Toutes les tuiles couvrant la ligne (téléchargées si absentes du cache)."""
    cartes = _cartes("carte_station_*.json") + _cartes("carte_extremite_*.json")
    for lon, lat in centres_interstations(itineraires):
        cartes.append(sources.carte_autour(lon, lat, f"interstation_{lon:.5f}_{lat:.5f}",
                                           DEMI_TUILE_INTER_M))
    return cartes


class Reseau:
    """Voies railway=subway (toutes lignes) et nœuds tagués des tuiles."""

    def __init__(self, cartes: list[dict]):
        self.coords: dict[int, tuple[float, float]] = {}
        self.tags_noeuds: dict[int, dict] = {}
        self.voies: dict[int, dict] = {}
        self.bornes = [c["bounds"] for c in cartes]
        for carte in cartes:
            for e in carte["elements"]:
                if e["type"] == "node":
                    self.coords[e["id"]] = (e["lon"], e["lat"])
                    if e.get("tags"):
                        self.tags_noeuds[e["id"]] = e["tags"]
            for v in osm.voies_de_la_carte(carte):
                self.voies.setdefault(v["id"], v)
        self.voisins: dict[int, set[int]] = {}
        self.voies_du_noeud: dict[int, set[int]] = {}
        for ident, v in self.voies.items():
            ns = [n for n in v["nodes"] if n in self.coords]
            for n in ns:
                self.voies_du_noeud.setdefault(n, set()).add(ident)
            for a, b in zip(ns, ns[1:]):
                self.voisins.setdefault(a, set()).add(b)
                self.voisins.setdefault(b, set()).add(a)

    def degre(self, n: int) -> int:
        return len(self.voisins.get(n, ()))

    def couvert(self, n: int) -> bool:
        """Vrai si le nœud est dans l'emprise d'une tuile (voies connectées complètes)."""
        return n in self.coords and _dans(self.bornes, self.coords[n])
