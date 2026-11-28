"""Appareils de voie (aiguillages, bretelles, croisements) et signaux de la ligne,
à partir de la topologie des voies OSM (tuiles en cache, voir reseau_voies.py).

- Voie 1 = itinéraire OSM du sens 1 (prolongé vers l'atelier de Fontenay),
  voie 2 = itinéraire du sens 2.
- Un appareil est un nœud d'une voie principale où une autre voie se raccorde
  (degré ≥ 3 dans le graphe des voies railway=subway) ou un nœud tagué
  railway=switch / railway=railway_crossing.
- On suit la voie déviée : si elle rejoint l'autre voie principale en moins de
  LONGUEUR_MAX_BRETELLE_M, les deux aiguilles forment une bretelle ; sinon c'est
  une aiguille simple vers une voie de service, l'atelier ou un raccord.
"""
from __future__ import annotations

import heapq
import math
import re

import numpy as np

import geometrie
import reseau_voies

LONGUEUR_MAX_BRETELLE_M = 160.0
RAPPORT_MIN_BRETELLE = 0.6
LONGUEUR_MIN_BRETELLE_M = 12.0   # plus court : voie de raccord qui coupe les deux voies
PORTEE_BRANCHE_M = 400.0
DISTANCE_COTE_M = 12.0   # point de la voie déviée servant à mesurer le côté
DECALAGE_MAX_CROISEMENT_M = 8.0


class Repere:
    """PK et décalage latéral (positif à gauche en sens 1) d'un point (lon, lat).

    Sur l'axe final quand le point s'y projette ; au-delà de ses extrémités
    (arrière-gares), sur l'axe brut plus long, recalé de `pk0`."""

    def __init__(self, axe: np.ndarray, brut: np.ndarray, pk0: float):
        self.axe, self.brut, self.pk0 = axe, brut, pk0
        self.longueur = float(geometrie.abscisses(axe)[-1])

    def mesurer(self, lonlat: tuple[float, float]) -> tuple[float, float, bool]:
        p = geometrie.projeter([lonlat])[0]
        pk, dec = geometrie.projeter_sur_axe(self.axe, p)
        if 0.5 < pk < self.longueur - 0.5:
            return pk, dec, False
        pk_b, dec_b = geometrie.projeter_sur_axe(self.brut, p)
        return pk_b - self.pk0, dec_b, True


def _chaine_adjacente(chaine: list[int]) -> dict[int, set[int]]:
    adj: dict[int, set[int]] = {}
    for a, b in zip(chaine, chaine[1:]):
        adj.setdefault(a, set()).add(b)
        adj.setdefault(b, set()).add(a)
    return adj


def _suivre(res: reseau_voies.Reseau, depart: int, premier: int,
            principaux: set[int]) -> tuple[int | None, float, list[int]]:
    """Dijkstra sur la voie déviée (depart → premier → …) jusqu'au premier nœud
    d'une voie principale ; renvoie (nœud atteint, longueur, chemin)."""
    d0 = reseau_voies._distance(res.coords[depart], res.coords[premier])
    dist, prec = {premier: d0}, {premier: depart}
    tas = [(d0, premier)]
    while tas:
        d, n = heapq.heappop(tas)
        if d > dist.get(n, math.inf) or d > PORTEE_BRANCHE_M:
            continue
        if n in principaux:
            chemin = [n]
            while chemin[-1] != depart:
                chemin.append(prec[chemin[-1]])
            return n, d, chemin[::-1]
        for v in res.voisins.get(n, ()):
            if v == depart:
                continue
            nd = d + reseau_voies._distance(res.coords[n], res.coords[v])
            if nd < dist.get(v, math.inf):
                dist[v], prec[v] = nd, n
                heapq.heappush(tas, (nd, v))
    return None, math.inf, [depart, premier]


def _point_a_distance(res, chemin: list[int], distance: float) -> tuple[float, float]:
    """Point du chemin (nœuds) à `distance` mètres de son début (ou son bout)."""
    parcouru = 0.0
    for a, b in zip(chemin, chemin[1:]):
        d = reseau_voies._distance(res.coords[a], res.coords[b])
        if parcouru + d >= distance and d > 0:
            t = (distance - parcouru) / d
            pa, pb = res.coords[a], res.coords[b]
            return (pa[0] + t * (pb[0] - pa[0]), pa[1] + t * (pb[1] - pa[1]))
        parcouru += d
    return res.coords[chemin[-1]]


def _destination(res, chemin: list[int], ref_ligne: str = "1") -> tuple[str, str | None]:
    """Nature de la voie déviée d'après les tags des voies parcourues."""
    voies = [res.voies[w] for a, b in zip(chemin, chemin[1:])
             for w in res.voies_du_noeud.get(a, set()) & res.voies_du_noeud.get(b, set())]
    for v in voies:
        t = v["tags"]
        ref = t.get("ref")
        nom = t.get("name", "")
        if ref and ref != ref_ligne:
            return "raccord", f"M{ref}"
        autres = [x for x in re.findall(r"\d+", nom) if x != ref_ligne]
        if nom.startswith("Raccordement") and autres:  # « Raccordement lignes 6 et 7 »
            return "raccord", f"M{autres[0]}"
        if t.get("service") == "yard" or "telier" in nom:
            return "atelier", None
    for v in voies:
        if v["tags"].get("service") in ("siding", "spur", "crossover"):
            return "voie_de_service", None
    return "inconnu", None


def _tag_aiguille(res, n: int) -> bool:
    return res.tags_noeuds.get(n, {}).get("railway") == "switch"


def construire(res: reseau_voies.Reseau, rep: Repere, voie1: list[int],
               voie2: list[int], ref_ligne: str = "1") -> list[dict]:
    chaines = {1: voie1, 2: voie2}
    ensembles = {k: set(c) for k, c in chaines.items()}
    adj = {k: _chaine_adjacente(c) for k, c in chaines.items()}
    principaux = ensembles[1] | ensembles[2]
    mesure = {}

    def m(n: int) -> tuple[float, float, bool]:
        if n not in mesure:
            mesure[n] = rep.mesurer(res.coords[n])
        return mesure[n]

    def voie_de(n: int) -> int:
        dans = [k for k in (1, 2) if n in ensembles[k]]
        if len(dans) == 1:
            return dans[0]
        return 1 if m(n)[1] < 0 else 2

    appareils: list[dict] = []
    paires_vues: set[frozenset] = set()
    candidats = [n for n in voie1 + voie2
                 if n in res.coords and (res.degre(n) >= 3 or _tag_aiguille(res, n))
                 and res.tags_noeuds.get(n, {}).get("railway") != "railway_crossing"]
    deja: set[int] = set()
    for n in candidats:
        if n in deja:
            continue
        deja.add(n)
        voie = voie_de(n)
        pk, dec, hors_axe = m(n)
        cote_chaine = adj[1].get(n, set()) | adj[2].get(n, set())
        branches = [v for v in res.voisins.get(n, ()) if v not in cote_chaine]
        tag = _tag_aiguille(res, n)
        if not branches:
            appareils.append({
                "pk": round(pk, 1), "type": "simple", "voie": voie, "cote": None,
                "vers": "inconnu", "estime": True, "hors_axe": hors_axe, "osm_noeuds": [n],
                "methode": "OSM : nœud tagué railway=switch sans voie déviée cartographiée ; "
                           "côté inconnu"})
            continue
        for b in branches:
            atteint, longueur, chemin = _suivre(res, n, b, principaux)
            p_cote = _point_a_distance(res, chemin, DISTANCE_COTE_M)
            pk_b, dec_b, _ = rep.mesurer(p_cote)
            cote = "gauche" if dec_b > dec else "droite"
            pointe = "sens1" if pk_b > pk else "sens2"
            vers_autre_voie = (atteint is not None and voie_de(atteint) != voie
                               and atteint not in cote_chaine)
            if vers_autre_voie and longueur < LONGUEUR_MIN_BRETELLE_M:
                continue  # même voie de raccord traversant les deux voies (ex. raccord M9)
            # Une bretelle se parcourt sans rebroussement : l'écart de PK entre ses deux
            # aiguilles est proche de sa longueur. Sinon (voie en V, tiroir central relié
            # aux deux voies), chaque aiguille est une aiguille simple.
            directe = vers_autre_voie and abs(m(atteint)[0] - pk) >= RAPPORT_MIN_BRETELLE * longueur
            if vers_autre_voie and directe and longueur <= LONGUEUR_MAX_BRETELLE_M:
                paire = frozenset((n, atteint))
                if paire in paires_vues:
                    continue
                paires_vues.add(paire)
                v1, v2 = (n, atteint) if voie == 1 else (atteint, n)
                pk1, pk2 = m(v1)[0], m(v2)[0]
                connus = _tag_aiguille(res, v1) and _tag_aiguille(res, v2)
                appareils.append({
                    "pk": round((pk1 + pk2) / 2, 1), "type": "bretelle", "voie": 0,
                    "cote": "gauche", "pk_voie1": round(pk1, 1), "pk_voie2": round(pk2, 1),
                    "pointe_voie1": "sens1" if pk2 > pk1 else "sens2",
                    "longueur_m": round(longueur, 0), "estime": not connus,
                    "hors_axe": m(v1)[2] or m(v2)[2], "osm_noeuds": [v1, v2],
                    "methode": "OSM : voie reliant la voie 1 à la voie 2"
                               + ("" if connus else " (aiguilles non taguées railway=switch : "
                                  "jonctions de voies)")})
                continue
            vers, ligne = _destination(res, chemin, ref_ligne)
            if atteint is not None and vers == "inconnu":
                vers = "voie_de_service"  # voie déviée qui revient sur une voie principale
            app = {"pk": round(pk, 1), "type": "simple", "voie": voie, "cote": cote,
                   "pointe": pointe, "vers": vers, "estime": not tag, "hors_axe": hors_axe,
                   "osm_noeuds": [n],
                   "methode": "OSM : voie déviée raccordée à la voie principale"
                              + ("" if tag else " (nœud non tagué railway=switch)")}
            if ligne:
                app["ligne"] = ligne
            appareils.append(app)

    # Croisements à niveau (railway=railway_crossing) sur ou entre les voies.
    for n, tags in res.tags_noeuds.items():
        if tags.get("railway") != "railway_crossing" or n not in res.voisins:
            continue
        pk, dec, hors_axe = m(n)
        if abs(dec) > DECALAGE_MAX_CROISEMENT_M or not -1000 < pk < rep.longueur + 2500:
            continue
        voie = voie_de(n) if n in principaux else 0
        appareils.append({
            "pk": round(pk, 1), "type": "croisement", "voie": voie,
            "cote": "gauche" if dec > 0 else "droite", "estime": False, "hors_axe": hors_axe,
            "osm_noeuds": [n],
            "methode": "OSM : nœud railway=railway_crossing (traversée de voies, ex. "
                       "bretelle double)"})
    appareils.sort(key=lambda a: (a["pk"], a["voie"]))
    return appareils


TYPES_SIGNAL = (("railway:signal:main", "principal"), ("railway:signal:distant", "avertissement"),
                ("railway:signal:speed_limit", "limitation_vitesse"),
                ("railway:signal:shunting", "manoeuvre"))


def signaux(res: reseau_voies.Reseau, rep: Repere, voie1: list[int],
            voie2: list[int]) -> list[dict]:
    """Nœuds railway=signal des voies principales, sens d'après
    railway:signal:direction et l'orientation de la way qui les porte."""
    resultat = []
    for voie, chaine in ((1, voie1), (2, voie2)):
        for i, n in enumerate(chaine):
            tags = res.tags_noeuds.get(n, {})
            if tags.get("railway") != "signal":
                continue
            pk, dec, hors_axe = rep.mesurer(res.coords[n])
            direction = tags.get("railway:signal:direction")
            sens, estime = (1 if voie == 1 else 2), True
            way = _way_portant(res, n, chaine, i)
            if direction in ("forward", "backward") and way is not None:
                noeuds = [x for x in res.voies[way]["nodes"] if x in res.coords]
                j = noeuds.index(n)
                suivant = noeuds[j + 1] if j + 1 < len(noeuds) else None
                precedent = noeuds[j - 1] if j > 0 else None
                if suivant is not None:
                    avance_pk = rep.mesurer(res.coords[suivant])[0] > pk
                else:
                    avance_pk = rep.mesurer(res.coords[precedent])[0] < pk
                vers_pk_croissant = avance_pk == (direction == "forward")
                sens, estime = (1 if vers_pk_croissant else 2), False
            genre = next((nom for cle, nom in TYPES_SIGNAL if tags.get(cle) == "yes"), "inconnu")
            sig = {"pk": round(pk, 1), "voie": voie, "sens": sens, "type": genre,
                   "estime": estime, "hors_axe": hors_axe, "osm_noeud": n}
            if tags.get("ref"):
                sig["ref"] = tags["ref"]
            vitesse = tags.get("railway:signal:speed_limit:speed", "")
            if vitesse.isdigit():
                sig["vitesse_kmh"] = int(vitesse)
            if estime:
                sig["methode"] = "sens non tagué : sens de circulation de la voie supposé"
            resultat.append(sig)
    resultat.sort(key=lambda s: (s["pk"], s["voie"]))
    return resultat


def _way_portant(res, n: int, chaine: list[int], i: int) -> int | None:
    """Way de la voie principale qui contient le nœud n et un voisin de chaîne."""
    voisins = {chaine[k] for k in (i - 1, i + 1) if 0 <= k < len(chaine)}
    for w in res.voies_du_noeud.get(n, ()):
        if voisins & set(res.voies[w]["nodes"]):
            return w
    return None
