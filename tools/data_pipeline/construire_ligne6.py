"""Construit data/lines/M6.json (ligne 6, tronçon Nation ⇄ Denfert-Rochereau) et
data/lines/M6_environnement.json (abords des parties aériennes).

Usage : python3 tools/data_pipeline/construire_ligne6.py [--hors-ligne]
   (ou python3 tools/data_pipeline/construire_ligne.py --ligne M6)
Sources : OSM (API 0.6, relations 3328764 / 123912 et tuiles « m6_* »), GTFS IDFM,
altimétrie IGN (RGE ALTI), en cache dans data/raw/. Avec --hors-ligne (ou
METRO_HORS_LIGNE=1), aucun accès réseau.

Même schéma que M1.json (version 2) plus : `troncon`, `altitude_reference_ngf_m`,
`axe.sol`, `sections`, `stations_aeriennes`, `boucle_nation`, `franchissements`.
PK propres au tronçon : PK 0 = début de l'axe, sur la boucle, environ 84 m avant le
centre du quai de Nation ; PK croissants vers Denfert-Rochereau (= sens 1). Le début de
l'axe est figé (AXE_BRUT_M) pour garder les PK du jeu et le cache IGN ; seule la fin a
été repoussée (04/12/2026) pour le prolongement Place d'Italie → Denfert-Rochereau
(Corvisart, Glacière, Saint-Jacques, Denfert-Rochereau) : les PK de Nation à Place
d'Italie sont inchangés.
"""
from __future__ import annotations

import datetime
import json
import os
import sys
from pathlib import Path

if "--hors-ligne" in sys.argv:
    os.environ["METRO_HORS_LIGNE"] = "1"
sys.path.insert(0, str(Path(__file__).resolve().parent))

import numpy as np  # noqa: E402

import aiguillages  # noqa: E402
import axe as axe_mod  # noqa: E402
import configuration_stations as config_st  # noqa: E402
import environnement  # noqa: E402
import estimations  # noqa: E402
import extremites  # noqa: E402
import geo_outils  # noqa: E402
import geometrie  # noqa: E402
import idfm  # noqa: E402
import osm  # noqa: E402
import reseau_voies  # noqa: E402
import sources  # noqa: E402
import stations as st_mod  # noqa: E402
from construire_ligne import _lisser_bruit, _point_axe  # noqa: E402

ID = "M6"
REF_OSM = "6"
PREFIXE = "m6_"
SORTIE = sources.RACINE / "data" / "lines" / "M6.json"
SORTIE_ENV = sources.RACINE / "data" / "lines" / "M6_environnement.json"
ENTRAXE_M = 3.3
# Bornes de l'axe (abscisses sur l'axe brut issu de la voie 1 OSM), figées depuis la
# construction du 29/11/2026 (alors « 100 m avant / après » des centres de Nation et
# de Place d'Italie, mal placés à cause des quais des lignes 1 et 5) : garder les
# mêmes bornes conserve tous les PK du jeu et le cache d'altitudes IGN de l'axe.
# Centres corrigés le 03/12/2026 : Nation à PK ≈ 84 m. Fin de l'axe repoussée le
# 04/12/2026 (ancienne fin : 5164.3950439436885, 132 m après Place d'Italie) jusqu'à
# environ 131 m après le centre de Denfert-Rochereau (prolongement) ; le début ne change pas.
AXE_BRUT_M = (245.14715280532528, 7105.0)
# Origine du repère local et altitude de référence, figées (valeurs de la construction
# Nation → Place d'Italie) : le prolongement vers Denfert-Rochereau ne déplace ni les
# coordonnées ni les altitudes déjà utilisées par le jeu.
ORIGINE_L93 = (654000.0, 6860000.0)
REF_NGF_M = 44.0
DEMI_FENETRE_COURBE = 5
RAYON_MAX_COURBE = 1500.0
LONGUEUR_MIN_COURBE = 15.0
LONGUEUR_RAME_M = 75.4        # data/rolling_stock/MP89CC_5.json
LONGUEUR_QUAI_DEFAUT = 76.0   # estimation : rame de 75,4 m + marge
QUAIS_PLAUSIBLES_M = (65.0, 110.0)
# Écart latéral maximal quai ↔ voie (m). Un quai de la ligne 6 est à moins de 5 m de
# sa voie ; au-delà, c'est celui d'une autre ligne de la même station (ligne 1 à
# Nation, à 22 m ; terminus de la ligne 5 à Place d'Italie, à 13 m).
ECART_MAX_QUAI_M = 8.0
# Sans quai OSM, le centre de la station est le milieu des points d'arrêt des deux
# sens, s'ils sont à moins de cette distance l'un de l'autre (le long de l'axe).
ECART_MAX_ARRETS_M = 90.0
STATIONS_OSM = ["Nation", "Picpus", "Bel-Air", "Daumesnil", "Dugommier", "Bercy",
                "Quai de la Gare", "Chevaleret", "Nationale", "Place d'Italie",
                "Corvisart", "Glacière", "Saint-Jacques", "Denfert-Rochereau"]
# Tuiles OSM (API /map) le long de l'itinéraire du sens 1 : PK de l'itinéraire OSM.
PK_TUILES = np.arange(150.0, 7500.0, 300.0)
DEMI_TUILE_M = 330.0
TUILE_NATION = (2.3955, 48.8476, "m6_nation_2.39550_48.84760", 300.0)

# ---- Valeurs ESTIMÉES du profil en long (m) ----
# Profondeur du rail sous le sol (IGN) des stations souterraines : stations de
# 1909 sous chaussée (≈ 6-8 m) ; Bercy peu profonde (rampe vers le viaduc), Place d'Italie plus bas.
PROFONDEURS = {"nation": 7.0, "picpus": 6.5, "daumesnil": 6.5, "dugommier": 6.5,
               "bercy": 5.5, "place_d_italie": 8.0,
               # Denfert-Rochereau : « établie plus profondément » que la ligne 4, quais
               # « partiellement sous la ligne 4 » (Wikipédia) ; rail alors presque au
               # niveau de celui de Saint-Jacques (la rue monte de 9 m entre les deux).
               "denfert_rochereau": 12.0}
# Année d'ouverture (Wikipédia) quand ce n'est pas 1909 (Nation → Place d'Italie).
OUVERTURE = {"corvisart": 1906, "glaciere": 1906, "saint_jacques": 1906,
             "denfert_rochereau": 1906}
# Stations à l'air libre hors du cas général, d'après Wikipédia et OSM (estimé) :
# - Saint-Jacques : « tranchée ouverte » (Wikipédia, article de la ligne), quais OSM
#   level=-1 ; OSM ne tague pas la voie (ni tunnel, ni pont, ni layer) ;
# - Corvisart : « en remblai », quais « à l'extrémité du viaduc et partiellement au
#   niveau du sol (côté oriental) » (Wikipédia) : rail à peine au-dessus de la rue.
SITUATIONS_REFERENCES = {"saint_jacques": "tranchee"}
PROFONDEURS_TRANCHEE = {"saint_jacques": 3.0}   # rail sous la rue (m), sinon 5,5 m
HAUTEURS_STATION = {"corvisart": 1.5}            # rail au-dessus de la rue (m), sinon 7,5 m
# Entre ces deux stations, le viaduc du boulevard Auguste-Blanqui franchit la vallée de
# la Bièvre presque de niveau : pas de points « viaduc à 7,5 m au-dessus du sol » (le rail
# suit les paliers des stations ; viaduc plus haut au fond de la vallée).
VIADUC_DE_NIVEAU = ("corvisart", "saint_jacques")
# Prolongement : au-delà de cette abscisse (fin de l'ancien axe), le sol de l'axe est la
# médiane de l'IGN au droit de l'axe et de 4 points latéraux (rue), car l'axe passe dans
# des trémies, un remblai et la tranchée de Saint-Jacques (sol IGN = fond de l'ouvrage).
PK_DEBUT_PROLONGEMENT = 4915.0
DECALAGES_SOL_RUE_M = (-22.0, -16.0, 16.0, 22.0)
PROFONDEUR_TRANCHEE_M = 5.5   # Bel-Air : tranchée ouverte (OSM layer=-1 sans tunnel)
HAUTEUR_VIADUC_M = 7.5        # rail au-dessus de la chaussée sur le viaduc
HAUTEUR_PONT_M = 8.5          # rail au-dessus du tablier routier du pont de Bercy
COUVERTURE_PORTAIL_M = 4.5    # rail sous le sol à la sortie d'un tunnel
PALIER_STATION_M = 90.0
PENTE_MAX = 40.0


# --------------------------------------------------------------------------
# Lecture OSM
# --------------------------------------------------------------------------

def cartes_couloir(s1: osm.Itineraire) -> list[dict]:
    """Tuiles OSM (±330 m) tous les 300 m le long du sens 1, plus la boucle de Nation."""
    p = geometrie.projeter(s1.points)
    s = geometrie.abscisses(p)
    lon = np.array([q[0] for q in s1.points])
    lat = np.array([q[1] for q in s1.points])
    cartes = [sources.carte_autour(*TUILE_NATION[:2], TUILE_NATION[2], TUILE_NATION[3])]
    for pk in PK_TUILES:
        cartes.append(sources.carte_autour(float(np.interp(pk, s, lon)),
                                           float(np.interp(pk, s, lat)),
                                           f"{PREFIXE}couloir_{pk:05.0f}", DEMI_TUILE_M))
    return cartes


def index_cartes(cartes: list[dict]) -> dict:
    idx: dict = {}
    for c in cartes:
        for e in c["elements"]:
            idx[(e["type"], e["id"])] = e
    return idx


def _graphe(res: reseau_voies.Reseau) -> dict:
    return {n: [(v, reseau_voies._distance(res.coords[n], res.coords[v])) for v in vs]
            for n, vs in res.voisins.items()}


def _tronquer(noeuds: list[int], coords: dict, debut: int | None, fin: int | None,
              avant_m: float, apres_m: float) -> list[int]:
    """Portion de chaîne de nœuds de `avant_m` avant `debut` à `apres_m` après `fin`."""
    cum = [0.0]
    for a, b in zip(noeuds, noeuds[1:]):
        cum.append(cum[-1] + reseau_voies._distance(coords[a], coords[b]))
    c0 = cum[noeuds.index(debut)] - avant_m if debut is not None else -1.0
    c1 = cum[noeuds.index(fin)] + apres_m if fin is not None else cum[-1] + 1.0
    return [n for n, c in zip(noeuds, cum) if c0 <= c <= c1]


def _coords(it: osm.Itineraire, res: reseau_voies.Reseau) -> dict:
    coords = dict(res.coords)
    for n in it.noeuds:
        e = it.elements[("node", n)]
        coords.setdefault(n, (e["lon"], e["lat"]))
    return coords


# --------------------------------------------------------------------------
# Sections (tunnel, tranchée, rampe, viaduc, pont)
# --------------------------------------------------------------------------

def type_section(tags: dict) -> str:
    if tags.get("tunnel") in ("yes", "covered", "building_passage") \
            or tags.get("location") == "underground":
        return "tunnel"
    if tags.get("bridge") not in (None, "no"):
        return "viaduc"
    try:
        couche = int(tags.get("layer", "0"))
    except ValueError:
        couche = 0
    if couche < 0:
        return "tranchee"
    if couche > 0:
        return "viaduc"
    return "rampe"


def _way_entre(res: reseau_voies.Reseau, a: int, b: int, voies_rel: dict) -> dict | None:
    communs = res.voies_du_noeud.get(a, set()) & res.voies_du_noeud.get(b, set())
    for w in sorted(communs):
        return res.voies[w]
    for w, v in voies_rel.items():
        ns = v["nodes"]
        if a in ns and b in ns:
            return v
    return None


def sections_brutes(res, rep, noeuds_voie1: list[int], coords: dict, voies_rel: dict,
                    longueur: float) -> list[dict]:
    """Découpe l'axe d'après les tags des ways OSM de la voie 1 (tunnel / bridge / layer)."""
    morceaux: list[list] = []
    for a, b in zip(noeuds_voie1, noeuds_voie1[1:]):
        way = _way_entre(res, a, b, voies_rel)
        if way is None:
            continue
        pa, pb = rep.mesurer(coords[a])[0], rep.mesurer(coords[b])[0]
        lo, hi = max(0.0, min(pa, pb)), min(longueur, max(pa, pb))
        if hi - lo <= 0.01:
            continue
        genre = type_section(way["tags"])
        couche = way["tags"].get("layer", "0")
        if morceaux and morceaux[-1][2] == genre and lo <= morceaux[-1][1] + 2.0:
            morceaux[-1][1] = max(morceaux[-1][1], hi)
            if way["id"] not in morceaux[-1][3]:
                morceaux[-1][3].append(way["id"])
            morceaux[-1][4].add(couche)
        else:
            morceaux.append([lo, hi, genre, [way["id"]], {couche}])
    # Couverture sans trou ni chevauchement de [0 ; longueur].
    morceaux.sort(key=lambda m: m[0])
    morceaux[0][0] = 0.0
    morceaux[-1][1] = longueur
    for m0, m1 in zip(morceaux, morceaux[1:]):
        milieu = (m0[1] + m1[0]) / 2
        m0[1] = m1[0] = milieu
    return [{"pk_debut": m[0], "pk_fin": m[1], "type": m[2], "osm_ways": m[3],
             "layer_osm": sorted(m[4])} for m in morceaux if m[1] - m[0] > 0.01]


def ponts_sur_eau(idx: dict, axe: np.ndarray, s_axe: np.ndarray, eau: list[np.ndarray],
                  sections: list[dict]) -> list[dict]:
    """Ouvrages man_made=bridge (surfaces OSM) traversés par l'axe hors tunnel et
    qui enjambent de l'eau : PK d'entrée / sortie, nom, structure."""
    resultat = []
    aerien = np.zeros(len(axe), bool)
    for sec in sections:
        if sec["type"] in ("viaduc", "rampe"):
            aerien |= (s_axe >= sec["pk_debut"]) & (s_axe <= sec["pk_fin"])
    for (genre, ident), e in idx.items():
        t = e.get("tags", {})
        if genre != "way" or t.get("man_made") != "bridge" or e["nodes"][0] != e["nodes"][-1]:
            continue
        poly = geometrie.projeter([(idx[("node", n)]["lon"], idx[("node", n)]["lat"])
                                   for n in e["nodes"] if ("node", n) in idx])
        dedans = geo_outils.dans_polygone(axe, poly) & aerien
        if dedans.sum() < 3:
            continue
        sur_eau = any(geo_outils.dans_polygone(axe[dedans], w).any() for w in eau)
        if not sur_eau:
            continue
        i = np.flatnonzero(dedans)
        resultat.append({"pk_debut": float(s_axe[i[0]]), "pk_fin": float(s_axe[i[-1]]),
                         "osm_way": ident, "nom": t.get("name"),
                         "structure": t.get("bridge:structure"), "wikidata": t.get("wikidata"),
                         "polygone": poly})
    return resultat


# --------------------------------------------------------------------------
# Profil en long (ESTIMÉ, calé sur le sol IGN)
# --------------------------------------------------------------------------

def _lisse(s: np.ndarray, z: np.ndarray, sigma_m: float) -> np.ndarray:
    pas = s[1] - s[0]
    r = int(3 * sigma_m / pas)
    noyau = np.exp(-0.5 * (np.arange(-r, r + 1) * pas / sigma_m) ** 2)
    noyau /= noyau.sum()
    etendu = np.concatenate([np.full(r, z[0]), z, np.full(r, z[-1])])
    return np.convolve(etendu, noyau, mode="valid")


def profil_rail(s: np.ndarray, sol: np.ndarray, stations: list[dict], sections: list[dict],
                ponts: list[dict]) -> tuple[np.ndarray, list[tuple]]:
    """Niveau du rail (NGF) en chaque point de l'axe, par points de contrôle :
    paliers de station (sol − profondeur, ou sol + hauteur de viaduc), portails de
    tunnel, viaduc à hauteur constante au-dessus du sol lissé, pont de Bercy à
    hauteur constante au-dessus du tablier (sol des culées)."""
    sol_l = _lisse(s, sol, 40.0)
    ctrl: list[tuple[float, float, str]] = []

    def type_a(pk: float) -> str:
        return next(x["type"] for x in sections if x["pk_debut"] <= pk <= x["pk_fin"])

    # Pont : sol de référence = interpolation entre les culées (le sol IGN sous le
    # pont est la surface de l'eau ou les berges basses).
    sol_ref = sol_l.copy()
    for p in ponts:
        a, b = p["pk_debut"] - 25.0, p["pk_fin"] + 25.0
        za, zb = np.interp(a, s, sol_l), np.interp(b, s, sol_l)
        m = (s >= a) & (s <= b)
        sol_ref[m] = za + (s[m] - a) / (b - a) * (zb - za)
    pk_st = {st["id"]: st["pk"] for st in stations}
    niveau = (pk_st.get(VIADUC_DE_NIVEAU[0], np.inf), pk_st.get(VIADUC_DE_NIVEAU[1], -np.inf))
    for sec in sections:
        if sec["type"] not in ("viaduc", "pont"):
            continue
        h = HAUTEUR_PONT_M if sec["type"] == "pont" else HAUTEUR_VIADUC_M
        for pk in np.arange(sec["pk_debut"] + 40.0, sec["pk_fin"] - 39.0, 25.0):
            if niveau[0] < pk < niveau[1]:
                continue
            ctrl.append((float(pk), float(np.interp(pk, s, sol_ref)) + h, sec["type"]))
    for a, b in zip(sections, sections[1:]):
        if "tunnel" in (a["type"], b["type"]) and {a["type"], b["type"]} & {"rampe", "tranchee"}:
            pk = a["pk_fin"]
            ctrl.append((pk, float(np.interp(pk, s, sol_l)) - COUVERTURE_PORTAIL_M, "portail"))
    demi = PALIER_STATION_M / 2
    for st in stations:
        genre = situation_station(st, sections)
        z0 = float(np.interp(st["pk"], s, sol_l))
        if genre == "souterraine":
            z = z0 - PROFONDEURS[st["id"]]
        elif genre == "tranchee":
            z = z0 - PROFONDEURS_TRANCHEE.get(st["id"], PROFONDEUR_TRANCHEE_M)
        else:
            z = z0 + HAUTEURS_STATION.get(st["id"], HAUTEUR_VIADUC_M)
        ctrl = [c for c in ctrl if abs(c[0] - st["pk"]) > demi + 10.0]
        ctrl += [(st["pk"] - demi, z, st["id"]), (st["pk"] + demi, z, st["id"])]
    ctrl.sort()
    pks = np.array([c[0] for c in ctrl])
    alts = np.array([c[1] for c in ctrl])
    cible = np.interp(s, pks, alts)
    # Pentes ≤ PENTE_MAX : enveloppes issues des paliers de station (fixes), puis plus
    # grande fonction de pente bornée sous la cible (le viaduc s'abaisse près des rampes).
    g = (PENTE_MAX - 1.0) / 1000.0
    fixes = [(c[0], c[1]) for c in ctrl if c[2] in {st["id"] for st in stations}]
    bas = np.max([z - g * np.abs(s - p) for p, z in fixes], axis=0)
    haut = np.min([z + g * np.abs(s - p) for p, z in fixes], axis=0)
    z = np.clip(cible, bas, haut)
    ds = np.diff(s)
    for i in range(1, len(z)):
        z[i] = min(z[i], z[i - 1] + g * ds[i - 1])
    for i in range(len(z) - 2, -1, -1):
        z[i] = min(z[i], z[i + 1] + g * ds[i])
    return z, ctrl


def situation_station(st: dict, sections: list[dict]) -> str:
    """« souterraine », « tranchee » ou « aerienne » : d'après la section OSM au centre
    du quai, sauf correction tirée des références (SITUATIONS_REFERENCES)."""
    if st["id"] in SITUATIONS_REFERENCES:
        return SITUATIONS_REFERENCES[st["id"]]
    sec = next(x for x in sections if x["pk_debut"] <= st["pk"] <= x["pk_fin"])
    return {"tunnel": "souterraine", "tranchee": "tranchee"}.get(sec["type"], "aerienne")


def segments_profil(s: np.ndarray, rail: np.ndarray) -> list[dict]:
    """Profil en long en tronçons de pente quasi constante (écart < 1 ‰)."""
    pentes = np.diff(rail) / np.diff(s) * 1000
    segments: list[dict] = []
    i0 = 0
    for i in range(1, len(pentes) + 1):
        if i == len(pentes) or abs(pentes[i] - pentes[i0]) >= 1.0:
            p0, p1 = float(s[i0]), float(s[i])
            pente = round(float((rail[i] - rail[i0]) / (p1 - p0) * 1000), 1)
            segments.append({"pk_debut": round(p0, 1), "pk_fin": round(p1, 1),
                             "pente_pour_mille": pente, "estime": True,
                             "methode": "points de contrôle : paliers de station (sol IGN − "
                                        "profondeur estimée, ou + hauteur de viaduc), portails "
                                        "de tunnel, viaduc à 7,5 m et pont de Bercy à 8,5 m "
                                        "au-dessus du sol lissé (estimés) ; pentes ramenées "
                                        "à ≤ 40 ‰"})
            i0 = i
    return segments


# --------------------------------------------------------------------------
# Boucle de Nation
# --------------------------------------------------------------------------

def boucle_nation(res, rep, s1, s2, origine, idx) -> dict:
    """Voies de la boucle de retournement de Nation telles que cartographiées dans OSM."""
    depart, arrivee = s1.arrets[0].noeud, s2.arrets[-1].noeud
    centre = res.coords[depart]
    rel = set(s1.voies) | set(s2.voies)
    voies = []
    for w, v in sorted(res.voies.items()):
        if v["tags"].get("ref") != REF_OSM or w in rel:
            continue
        ns = [n for n in v["nodes"] if n in res.coords]
        if min(reseau_voies._distance(res.coords[n], centre) for n in ns) > 450.0:
            continue
        pts = geometrie.projeter([res.coords[n] for n in ns])
        fin = geometrie.reechantillonner(pts, 5.0)
        extremites_ = []
        for n in (ns[0], ns[-1]):
            pk, dec, hors = rep.mesurer(res.coords[n])
            role = ("quai de départ (sens 1)" if n == depart else
                    "quai d'arrivée (sens 2)" if n == arrivee else
                    "voie 1" if n in s1.noeuds else "voie 2" if n in s2.noeuds else
                    "voie de la boucle")
            extremites_.append({"osm_noeud": n, "relie": role, "pk": round(pk, 1),
                                "decalage_m": round(dec, 1), "hors_axe": hors,
                                "aiguille_osm": res.tags_noeuds.get(n, {}).get("railway")
                                == "switch"})
        voies.append({
            "osm_way": w, "longueur_m": round(float(geometrie.abscisses(pts)[-1]), 0),
            "rayon_min_m": geo_outils.rayon_min(pts), "tunnel": v["tags"].get("tunnel") == "yes",
            "usage_osm": v["tags"].get("usage"), "service_osm": v["tags"].get("service"),
            "debut": extremites_[0], "fin": extremites_[1],
            "points": [[round(float(x - origine[0]), 1), round(float(y - origine[1]), 1)]
                       for x, y in fin]})
    aiguilles = sorted({n for v in voies for n in (v["debut"]["osm_noeud"], v["fin"]["osm_noeud"])
                        if res.tags_noeuds.get(n, {}).get("railway") == "switch"
                        or res.degre(n) >= 3})
    quais = {}
    for nom, n in (("depart", depart), ("arrivee", arrivee)):
        pk, dec, hors = rep.mesurer(res.coords[n])
        quais[nom] = {"osm_noeud": n, "pk": round(pk, 1), "decalage_m": round(dec, 1),
                      "hors_axe": hors, "ref_osm": res.tags_noeuds.get(n, {}).get("ref")}
    return {
        "description": "Boucle de retournement en tunnel au sud-ouest de la station : deux "
                       "voies parallèles en forme de goutte, raccordées au quai d'arrivée "
                       "(voie 2), au quai de départ (voie 1) et à la voie 1 vers Picpus. "
                       "Les deux quais de la ligne 6 sont côte à côte (points d'arrêt OSM "
                       "distants d'environ 8 m).",
        "quais": quais, "voies": voies, "aiguilles_osm": aiguilles,
        "estime": False,
        "remarque": "Topologie OSM telle quelle : la voie issue du quai d'arrivée fait le tour "
                    "de la boucle et rejoint la voie 1 après l'aiguille de la voie qui ramène "
                    "au quai de départ ; dans OSM, le quai de départ n'est donc accessible "
                    "que depuis la voie 1 elle-même. L'itinéraire réel arrivée → boucle → "
                    "départ n'est pas reconstituable sans erreur depuis OSM (à vérifier sur "
                    "un plan de voies RATP). L'axe du jeu commence sur la voie qui arrive au "
                    "quai de départ par l'ouest.",
        "methode": "OSM : voies railway=subway ref=6 hors itinéraires 3328764 / 123912 à moins "
                   "de 450 m du quai de départ ; rayon minimal par ajustement de cercle (2 m, "
                   "fenêtre 26 m)"}


# --------------------------------------------------------------------------
# Franchissements sous le viaduc
# --------------------------------------------------------------------------

TYPES_RUES = ("motorway", "trunk", "primary", "secondary", "tertiary", "unclassified",
              "residential", "living_street", "pedestrian", "service")


def franchissements(idx, axe, s_axe, sections, origine) -> list[dict]:
    """Rues, voies ferrées et cours d'eau croisés par l'axe hors tunnel."""
    aeriennes = [(x["pk_debut"], x["pk_fin"], x["type"]) for x in sections
                 if x["type"] != "tunnel"]
    vus = []
    for (genre, ident), e in idx.items():
        t = e.get("tags", {})
        if genre != "way":
            continue
        if t.get("highway") in TYPES_RUES and (t.get("name") or t.get("highway") != "service"):
            nature = "rue"
        elif t.get("railway") in ("rail", "light_rail", "tram"):
            nature = "voie_ferree"
        elif t.get("waterway") in ("river", "canal"):
            nature = "cours_d_eau"
        else:
            continue
        if t.get("tunnel") == "yes":
            continue
        ns = [n for n in e["nodes"] if ("node", n) in idx]
        if len(ns) < 2:
            continue
        ligne = geometrie.projeter([(idx[("node", n)]["lon"], idx[("node", n)]["lat"]) for n in ns])
        for pk in geo_outils.intersections_axe(axe, s_axe, ligne):
            sec = next((a for a in aeriennes if a[0] <= pk <= a[1]), None)
            if sec is None:
                continue
            nom = t.get("name") or t.get("ref") or nature
            if any(v["nom"] == nom and abs(v["pk"] - pk) < 25.0 for v in vus):
                continue
            vus.append({"pk": round(pk, 1), "nature": nature, "nom": nom,
                        "type_osm": t.get("highway") or t.get("railway") or t.get("waterway"),
                        "section": sec[2], "osm_way": ident})
    return sorted(vus, key=lambda v: v["pk"])


# --------------------------------------------------------------------------
# Construction
# --------------------------------------------------------------------------

def _centre_depuis_arrets(m: dict, arret1: osm.Arret, arret2: osm.Arret,
                          brut: np.ndarray) -> None:
    """Station sans quai OSM : le point d'arrêt OSM est souvent placé à la tête du
    train (Quai de la Gare, Chevaleret : arrêts des deux sens décalés d'environ
    65 m) ; le centre du quai est alors le milieu des deux points d'arrêt."""
    m["centre_depuis_arrets"] = False
    if m["centre_depuis_quais"] or arret1.nom_osm != arret2.nom_osm:
        return
    p2 = geometrie.projeter([(arret2.lon, arret2.lat)])[0]
    pk2 = float(geometrie.projeter_sur_axe(brut, p2)[0])
    if abs(pk2 - m["pk_arret_osm"]) <= ECART_MAX_ARRETS_M:
        m["pk"] = (m["pk_arret_osm"] + pk2) / 2
        m["centre_depuis_arrets"] = True


def corriger_d_apres_references(ligne: dict) -> None:
    """Corrections tirées des fiches de référence (docs/ligne6/stations/) et de
    Wikipédia, à garder même si OSM change. Nation (ligne 6) : « deux voies encadrant
    un quai en îlot » (Wikipédia, photos), donc portes à gauche dans les deux sens
    (circulation à droite). Vérification station par station :
    docs/ligne6/verification_stations.md."""
    pk = {s["id"]: s["pk"] for s in ligne["stations"]}
    remarques = {
        "corvisart": "trémie de sortie du tunnel (place d'Italie) puis remblai au milieu du "
                     "boulevard Auguste-Blanqui ; la moitié est des quais de Corvisart est "
                     "« partiellement au niveau du sol » (Wikipédia « Corvisart »)",
        "saint_jacques": "fin du viaduc, remblai au milieu du boulevard Saint-Jacques (rail "
                         "au-dessus de la rue), puis station Saint-Jacques en « tranchée "
                         "ouverte » ; le tunnel commence au bout ouest des quais (Wikipédia "
                         "« Saint-Jacques » et « Ligne 6 du métro de Paris »)",
    }
    for sec in ligne["sections"]:
        for ident, texte in remarques.items():
            if ident in pk and sec["type"] == "rampe" and sec["pk_debut"] < pk[ident] <= sec["pk_fin"]:
                sec["remarque"] = texte
    for s in ligne["stations"]:
        if s["id"] in ("corvisart", "denfert_rochereau") and s["estime"]["type_quai"]:
            # Pas de quai de la ligne 6 dans OSM ; Wikipédia : « deux quais séparés par
            # les voies » (Corvisart) ; « au nombre de deux par point d'arrêt, ils sont
            # séparés par les voies » (Denfert-Rochereau) : portes à droite.
            s["type_quai"] = "lateral"
            s["cote_quai_sens1"] = "droite"
            s["cote_quai_sens2"] = "droite"
            s["estime"]["type_quai"] = False
            s["estime"]["cotes_quai"] = False
            s["methode_quai"] = ("Wikipédia « " + s["nom"] + " (métro de Paris) » : deux quais "
                                 "latéraux séparés par les voies ; OSM : pas de quai cartographié "
                                 "pour la ligne 6")
        if s["id"] == "nation":
            s["type_quai"] = "central"
            s["cote_quai_sens1"] = "gauche"
            s["cote_quai_sens2"] = "gauche"
            s.setdefault("estime", {})["type_quai"] = False
            s["estime"]["cotes_quai"] = False
            s["methode_quai"] = ("fiche docs/ligne6/stations/nation.md (photos) et Wikipédia "
                                 "« Nation (métro de Paris) » : quai central en îlot ; OSM : "
                                 "un seul quai (616555532) entre les deux voies")


def construire() -> tuple[dict, dict]:
    s1 = osm.lire_itineraire(sources.RELATION_M6_SENS1)
    s2 = osm.lire_itineraire(sources.RELATION_M6_SENS2)
    arrets1 = s1.arrets[:len(STATIONS_OSM)]
    assert [a.nom_osm for a in arrets1] == STATIONS_OSM, [a.nom_osm for a in arrets1]
    arrets2 = s2.arrets[-len(STATIONS_OSM):]
    cartes = cartes_couloir(s1)
    idx = index_cartes(cartes)
    res = reseau_voies.Reseau(cartes)
    coords = _coords(s1, res)
    coords.update({k: v for k, v in _coords(s2, res).items() if k not in coords})

    # Voie 1 : quai de départ de Nation prolongé en arrière sur la boucle, puis
    # itinéraire du sens 1 jusqu'à 700 m après Place d'Italie.
    ligne = set(s1.noeuds) | set(s2.noeuds)
    debut = arrets1[0].noeud
    arriere = extremites.prolongement(_graphe(res), res.coords, debut, ligne - {debut}, 300.0)
    suite = _tronquer(s1.noeuds, coords, debut, arrets1[-1].noeud, 0.0, 700.0)
    noeuds_v1 = arriere[::-1] + suite[1:]
    noeuds_v2 = _tronquer(s2.noeuds, coords, arrets2[0].noeud, None, 700.0, 0.0)
    voie1 = geometrie.projeter([coords[n] for n in noeuds_v1])
    brut = axe_mod.axe_depuis_voie1(voie1, ENTRAXE_M)
    voie2 = geometrie.reechantillonner(geometrie.projeter([coords[n] for n in noeuds_v2]), 2.0)
    quais_rel: dict[int, int] = {}
    mesures = [(a, st_mod.analyser(a, brut, voie2, quais_rel, ENTRAXE_M, PREFIXE,
                                   ECART_MAX_QUAI_M))
               for a in arrets1]
    for (a1, m), a2 in zip(mesures, arrets2[::-1]):
        _centre_depuis_arrets(m, a1, a2, brut)
    pk0, pk_fin = AXE_BRUT_M
    assert pk0 < mesures[0][1]["pk"] - 60.0 and pk_fin > mesures[-1][1]["pk"] + 60.0
    axe = _lisser_bruit(axe_mod.rogner(brut, pk0, pk_fin))
    s = geometrie.abscisses(axe)
    longueur = float(s[-1])
    rep = aiguillages.Repere(axe, brut, pk0)
    origine = ORIGINE_L93

    # Sol (IGN) le long de l'axe.
    lonlat = _vers_lonlat(axe)
    sol = np.array(altitudes_axe(lonlat))
    sol = sol_rue_prolongement(axe, s, sol)
    ref_ngf = REF_NGF_M

    # Stations
    donnees_idfm = idfm.charger()
    zones = idfm.stations_ligne(donnees_idfm, ID)
    stations = []
    for i, (arret, m) in enumerate(mesures):
        ident = st_mod.identifiant(arret.nom_osm)
        pk = float(geometrie.projeter_sur_axe(axe, _point_axe(brut, m["pk"]))[0])
        zone = min(zones, key=lambda z: ((zones[z]["lon"] - arret.lon) * 0.6583) ** 2
                   + (zones[z]["lat"] - arret.lat) ** 2)
        corresp = idfm.correspondances(donnees_idfm, zone, ID)
        type_quai, type_estime = m["type_quai"], m["type_quai"] is None
        cotes_mesurees = m["cote1"] is not None and m["cote2"] is not None
        if type_estime:
            type_quai = "lateral"
        c1, c2 = st_mod.cotes_quai(type_quai)
        if cotes_mesurees:
            c1, c2 = m["cote1"], m["cote2"]
        stations.append({
            "id": ident, "nom": zones[zone]["nom"], "pk": round(pk, 1),
            "type_quai": type_quai, "cote_quai_sens1": c1, "cote_quai_sens2": c2,
            "longueur_quai_m": LONGUEUR_QUAI_DEFAUT, "profondeur_m": None,
            "terminus": i in (0, len(mesures) - 1), "terminus_ligne": i == 0,
            "correspondances": corresp, "style": None,
            "estime": {"profondeur_m": True, "type_quai": type_estime,
                       "longueur_quai_m": True,
                       "pk": not (m["centre_depuis_quais"] or m["centre_depuis_arrets"]),
                       "cotes_quai": not cotes_mesurees},
            "methode": {
                "type_quai": ("OSM : un quai par voie, côtés différents selon la voie (voir "
                              "cote_quai_*) ; « lateral » conventionnel"
                              if type_estime and cotes_mesurees else
                              "estimation : quais non trouvés dans OSM, quais latéraux supposés"
                              if type_estime else "OSM : position des quais par rapport aux voies"),
                "cotes_quai": ("OSM : côté de chaque quai par rapport à sa voie, dans son sens"
                               if cotes_mesurees else "déduit du type de quai"),
                "pk": ("milieu des quais OSM projeté sur l'axe" if m["centre_depuis_quais"]
                       else "milieu des points d'arrêt OSM des deux sens projetés sur l'axe"
                       if m["centre_depuis_arrets"]
                       else "point d'arrêt OSM projeté sur l'axe")},
            "nom_idfm": zones[zone]["nom"], "osm_point_arret": arret.noeud,
        })
    pks = [st["pk"] for st in stations]
    for (arret, m), st in zip(mesures, stations):
        conf = config_st.configurer(arret, st, m["quais"], rep, res,
                                    [p for p in pks if p != st["pk"]], PREFIXE,
                                    QUAIS_PLAUSIBLES_M)
        st["configuration"] = conf
        osm_l = conf["longueur_quai_osm_m"]
        if osm_l is not None and conf["longueur_quai_osm_concordante"] \
                and osm_l >= LONGUEUR_RAME_M:
            st["longueur_quai_m"] = osm_l
            st["estime"]["longueur_quai_m"] = False
            st["methode"]["longueur_quai_m"] = "OSM : longueur des quais (configuration.quais)"
        else:
            raison = ("aucun quai OSM de longueur plausible" if osm_l is None else
                      "mesures OSM discordantes" if not conf["longueur_quai_osm_concordante"]
                      else f"plus court que la rame ({LONGUEUR_RAME_M:g} m)")
            st["methode"]["longueur_quai_m"] = (
                f"{LONGUEUR_QUAI_DEFAUT:g} m par défaut (rame MP89CC 5 voitures de "
                f"{LONGUEUR_RAME_M:g} m) ; OSM : {osm_l if osm_l is not None else '—'} m, "
                f"non retenu ({raison})")

    # Sections
    voies_rel = dict(s1.voies)
    sections = sections_brutes(res, rep, noeuds_v1, coords, voies_rel, longueur)
    eau = environnement.polygones_eau(idx)
    ponts = ponts_sur_eau(idx, axe, s, eau, sections)
    sections = _inserer_ponts(sections, ponts)

    # Profil
    rail, ctrl = profil_rail(s, sol, stations, sections, ponts)
    _completer_sections(sections, s, axe, rail, sol, ponts, eau, ref_ngf, idx)
    for st in stations:
        z_rail = float(np.interp(st["pk"], s, rail))
        z_sol = float(np.interp(st["pk"], s, sol))
        st["situation"] = situation_station(st, sections)
        st["profondeur_m"] = round(z_sol - z_rail, 1)
        st["altitude_rail_ngf_m"] = round(z_rail, 1)
        st["altitude_sol_ngf_m"] = round(z_sol, 1)
        st["style"] = ("terminus" if st["terminus_ligne"] else
                       "aerienne" if st["situation"] != "souterraine" else "classique")
        st["methode"]["profondeur_m"] = (
            "sol IGN (RGE ALTI) − niveau du rail estimé ; négatif = rail au-dessus du sol. "
            + ("Profondeur supposée " + f"{PROFONDEURS[st['id']]:g} m (station de "
               f"{OUVERTURE.get(st['id'], 1909)} sous chaussée)"
               if st["situation"] == "souterraine" else
               "tranchée ouverte, rail supposé "
               f"{PROFONDEURS_TRANCHEE.get(st['id'], PROFONDEUR_TRANCHEE_M):g} m sous la rue"
               if st["situation"] == "tranchee" else
               "viaduc, rail supposé "
               f"{HAUTEURS_STATION.get(st['id'], HAUTEUR_VIADUC_M):g} m au-dessus de la rue"))
        if st["id"] in SITUATIONS_REFERENCES:
            st["methode"]["situation"] = (
                "Wikipédia « Ligne 6 du métro de Paris » : « Saint-Jacques est en tranchée "
                "ouverte » ; OSM : quais level=-1, voie sans tag tunnel / bridge / layer")

    courbes = geometrie.segments_de_courbe(
        s, geometrie.courbure_signee(axe, DEMI_FENETRE_COURBE), RAYON_MAX_COURBE,
        LONGUEUR_MIN_COURBE)
    demi_quai = stations[0]["longueur_quai_m"] / 2
    vitesses = estimations.limites_vitesse(
        longueur, axe_mod.PAS_M, courbes,
        stations[0]["pk"] + demi_quai + estimations.MARGE_TERMINUS_M, longueur + 1.0)

    # Voies, appareils, signaux
    noeuds_v1_axe = [n for n in noeuds_v1 if -400.0 < rep.mesurer(coords[n])[0] < longueur + 400.0]
    noeuds_v2_axe = [n for n in noeuds_v2 if -400.0 < rep.mesurer(coords[n])[0] < longueur + 400.0]
    appareils = aiguillages.construire(res, rep, noeuds_v1_axe, noeuds_v2_axe, REF_OSM)
    appareils = [a for a in appareils if -400.0 < a["pk"] < longueur + 400.0]
    signaux = aiguillages.signaux(res, rep, noeuds_v1_axe, noeuds_v2_axe)
    boucle = boucle_nation(res, rep, s1, s2, origine, idx)

    points = [[round(float(x - origine[0]), 2), round(float(y - origine[1]), 2),
               round(float(z - ref_ngf), 2)] for (x, y), z in zip(axe, rail)]
    aeriennes = [st["id"] for st in stations if st["situation"] == "aerienne"]
    ligne_json = {
        "id": ID, "nom": "Ligne 6", "epoque": "2026", "version_donnees": 2,
        "troncon": {
            "de": stations[0]["id"], "a": stations[-1]["id"],
            "description": "Nation ⇄ Denfert-Rochereau (14 stations), seule partie de la "
                           "ligne 6 construite pour le jeu (prolongement Place d'Italie → "
                           "Denfert-Rochereau ajouté le 04/12/2026, PK antérieurs inchangés)",
            "pk": "PK propres au tronçon : PK 0 = début de l'axe, sur la boucle, "
                  f"{stations[0]['pk']:.0f} m avant le centre du quai de Nation ; PK croissants "
                  "vers Denfert-Rochereau (sens 1). Ce ne "
                  "sont pas les PK RATP de la ligne entière (origine Charles de Gaulle - Étoile).",
            "relations_osm": {"sens1": sources.RELATION_M6_SENS1,
                              "sens2": sources.RELATION_M6_SENS2,
                              "route_master": sources.RELATION_M6_MAITRE},
            "sens1": "Nation → Denfert-Rochereau (voie 1, à droite de l'axe)",
            "sens2": "Denfert-Rochereau → Nation (voie 2)"},
        "sources": [
            "OSM © les contributeurs d'OpenStreetMap (ODbL) : relations route=subway 3328764 "
            "et 123912, route_master 3328765, voies (tags tunnel / bridge / layer), quais, "
            "aiguillages, signaux, bouches, ponts, Seine (API 0.6)",
            "IDFM GTFS « Horaires prévus sur les lignes de transport en commun "
            "d'Île-de-France » (Licence Mobilités) : noms et correspondances",
            "IGN RGE ALTI via le service d'altimétrie de la Géoplateforme (Licence Ouverte "
            "Etalab 2.0) : altitude du sol",
        ],
        "date_extraction": datetime.date.today().isoformat(),
        "origine_lambert93": [origine[0], origine[1]],
        "altitude_reference_ngf_m": ref_ngf,
        "entraxe_voies_m": ENTRAXE_M,
        "axe": {"pas_m": axe_mod.PAS_M, "points": points, "estime_alt": True,
                "sol": [round(float(z - ref_ngf), 2) for z in sol],
                "methode": "voie 1 OSM (quai de départ de Nation prolongé sur la boucle) lissée "
                           "(gauss 8 m) décalée d'un demi-entraxe ; alt = niveau du rail estimé "
                           "(voir profil) ; sol = altitude IGN RGE ALTI au droit de l'axe "
                           f"(après PK {PK_DEBUT_PROLONGEMENT:g} : médiane de l'axe et de points "
                           "à ±16 et ±22 m, niveau de la rue au droit des trémies, du remblai "
                           "et de la tranchée de Saint-Jacques) ; "
                           "alt et sol en m au-dessus de altitude_reference_ngf_m (NGF-IGN69)"},
        "stations": stations,
        "stations_aeriennes": aeriennes,
        "stations_air_libre": [st["id"] for st in stations if st["situation"] != "souterraine"],
        "sections": sections,
        "limites_vitesse": vitesses,
        "courbes": courbes,
        "profil": segments_profil(s, rail),
        "voies_extremites": _voies_extremites(boucle, appareils, stations, longueur),
        "boucle_nation": boucle,
        "aiguillages": appareils,
        "signaux": signaux,
        "franchissements": franchissements(idx, axe, s, sections, origine),
    }
    env = environnement.construire(idx, axe, s, sections, origine, ref_ngf, eau, ponts)
    env["date_extraction"] = ligne_json["date_extraction"]
    corriger_d_apres_references(ligne_json)
    import corridor  # noqa: E402 (même dossier)
    corridor.filtrer(env, ligne_json)
    return ligne_json, env


def altitudes_axe(lonlat: list[tuple[float, float]]) -> list[float]:
    """Sol IGN le long de l'axe. Le cache « m6_axe » (axe Nation → Place d'Italie, avant
    le prolongement) sert pour les premiers points identiques ; seuls les points du
    prolongement vers Denfert-Rochereau sont demandés à l'IGN (cache « m6_axe_suite »)."""
    points = [[round(float(lon), 6), round(float(lat), 6)] for lon, lat in lonlat]
    chemin = sources.DOSSIER_IGN / "altitudes_m6_axe.json"
    commun, z_commun = 0, []
    if chemin.exists():
        cache = json.loads(chemin.read_text(encoding="utf-8"))
        while commun < min(len(points), len(cache["points"])) \
                and cache["points"][commun] == points[commun]:
            commun += 1
        z_commun = cache["z"][:commun]
    if commun == len(points):
        return z_commun
    return z_commun + sources.altitudes_ign(lonlat[commun:], "m6_axe_suite")


def sol_rue_prolongement(axe: np.ndarray, s: np.ndarray, sol: np.ndarray) -> np.ndarray:
    """Au-delà de PK_DEBUT_PROLONGEMENT : médiane du sol IGN au droit de l'axe et de
    quatre points latéraux (niveau de la rue de part et d'autre du terre-plein)."""
    i0 = int(np.searchsorted(s, PK_DEBUT_PROLONGEMENT, side="right"))
    if i0 >= len(axe):
        return sol
    tangente = np.gradient(axe, axis=0)
    tangente /= np.linalg.norm(tangente, axis=1)[:, None]
    normale = np.column_stack([-tangente[:, 1], tangente[:, 0]])
    points = [axe[i] + d * normale[i] for i in range(i0, len(axe)) for d in DECALAGES_SOL_RUE_M]
    z = np.array(sources.altitudes_ign(_vers_lonlat(np.array(points)), "m6_axe_suite_rue"))
    z = z.reshape(len(axe) - i0, len(DECALAGES_SOL_RUE_M))
    resultat = sol.copy()
    resultat[i0:] = np.median(np.column_stack([sol[i0:], z]), axis=1)
    return resultat


def _vers_lonlat(points_l93: np.ndarray) -> list[tuple[float, float]]:
    from pyproj import Transformer
    tr = Transformer.from_crs("EPSG:2154", "EPSG:4326", always_xy=True)
    lon, lat = tr.transform(points_l93[:, 0], points_l93[:, 1])
    return list(zip(lon.tolist(), lat.tolist()))


def _inserer_ponts(sections: list[dict], ponts: list[dict]) -> list[dict]:
    """Remplace par une section « pont » la partie de viaduc sur un pont sur l'eau."""
    for p in ponts:
        nouvelles = []
        for sec in sections:
            a, b = max(sec["pk_debut"], p["pk_debut"]), min(sec["pk_fin"], p["pk_fin"])
            if b <= a:
                nouvelles.append(sec)
                continue
            if sec["pk_debut"] < a:
                nouvelles.append({**sec, "pk_fin": a})
            nouvelles.append({**sec, "pk_debut": a, "pk_fin": b, "type": "pont",
                              "nom": p["nom"], "osm_ouvrage": p["osm_way"],
                              "structure_osm": p["structure"], "wikidata": p["wikidata"]})
            if b < sec["pk_fin"]:
                nouvelles.append({**sec, "pk_debut": b})
        sections = nouvelles
    return sections


def _completer_sections(sections, s, axe, rail, sol, ponts, eau, ref_ngf, idx) -> None:
    for sec in sections:
        m = (s >= sec["pk_debut"] - 1e-6) & (s <= sec["pk_fin"] + 1e-6)
        h = rail[m] - sol[m]
        sec["pk_debut"] = round(sec["pk_debut"], 1)
        sec["pk_fin"] = round(sec["pk_fin"], 1)
        sec["longueur_m"] = round(sec["pk_fin"] - sec["pk_debut"], 1)
        sec["rail_sur_sol_m"] = {"min": round(float(h.min()), 1), "max": round(float(h.max()), 1),
                                 "moyen": round(float(h.mean()), 1)} if m.any() else None
        sec["estime"] = {"type": sec["type"] == "rampe" or sec["type"] == "tranchee",
                         "hauteur": True}
        sec["methode"] = {
            "tunnel": "OSM : tunnel=yes",
            "tranchee": "OSM : ni tunnel ni pont, layer < 0 → tranchée ouverte (déduit)",
            "rampe": "OSM : ni tunnel ni pont, sans layer, entre tunnel et viaduc → trémie / "
                     "rampe d'accès (déduit)",
            "viaduc": "OSM : bridge=viaduct (ou layer > 0)",
            "pont": "OSM : partie du viaduc dans la surface man_made=bridge d'un pont sur l'eau",
        }[sec["type"]]
        if sec["type"] == "pont":
            i0 = int(np.searchsorted(s, sec["pk_debut"]))
            i1 = int(np.searchsorted(s, sec["pk_fin"])) - 1
            cap = geo_outils.cap_deg(axe[i1] - axe[i0])
            ligne_eau = [pk for w in eau for pk in geo_outils.intersections_axe(axe, s, w)
                         if sec["pk_debut"] - 30 <= pk <= sec["pk_fin"] + 30]
            z_eau = float(np.min(sol[m]))
            z_rail = float(np.mean(rail[m]))
            sec.update({
                "franchit": "La Seine",
                "pk_eau": [round(min(ligne_eau), 1), round(max(ligne_eau), 1)] if ligne_eau
                else None,
                "largeur_eau_m": round(max(ligne_eau) - min(ligne_eau), 1) if ligne_eau else None,
                "orientation_sens1_deg": cap,
                "orientation_methode": "cap de l'axe (degrés depuis le nord, sens horaire) en "
                                       "sens 1, de la rive droite (Bercy) vers la rive gauche",
                "altitude_rail_ngf_m": round(z_rail, 1),
                "altitude_eau_ngf_m": round(z_eau, 1),
                "rail_sur_eau_m": round(z_rail - z_eau, 1),
                "tablier": "le métro circule sur le viaduc posé sur le pont routier (pont à "
                           "deux niveaux) ; hauteur du rail au-dessus du tablier routier "
                           f"estimée à {HAUTEUR_PONT_M:g} m",
            })
        elif sec["type"] in ("viaduc", "rampe", "tranchee"):
            sec["hauteur_methode"] = "rail estimé (profil) − sol IGN"


def _voies_extremites(boucle: dict, appareils: list[dict], stations: list[dict],
                      longueur: float) -> list[dict]:
    longueur_boucle = sum(v["longueur_m"] for v in boucle["voies"])
    fin = stations[-1]["pk"]
    italie = next(st["pk"] for st in stations if st["id"] == "place_d_italie")
    raccords = [a for a in appareils if a.get("vers") == "raccord" and abs(a["pk"] - italie) < 500]
    resultat = [{"station": stations[0]["id"], "type": "boucle",
                 "longueur_m": round(longueur_boucle, 0), "estime": False,
                 "methode": "OSM : somme des voies de la boucle de retournement (boucle_nation)"},
                {"station": stations[-1]["id"], "type": "ligne_continue",
                 "longueur_m": round(longueur - fin, 1), "estime": False,
                 "terminus_provisoire_jeu": True,
                 "description": "Denfert-Rochereau n'est pas un terminus réel : la ligne 6 "
                                "continue en tunnel vers Raspail et Charles de Gaulle - Étoile. "
                                "OSM ne cartographie autour de la station (±600 m) ni voie de "
                                "retournement, ni boucle, ni communication entre les voies de "
                                "la ligne 6 : deux voies directes encadrant deux quais "
                                "latéraux. Aiguilles les plus proches : la bretelle double "
                                "entre Place d'Italie et Corvisart (voir aiguillages) ; "
                                "raccordement avec la ligne 4 entre Raspail et Edgar Quinet "
                                "(Wikipédia, hors de l'axe du jeu). Le jeu en fait un terminus "
                                "provisoire de fin de trajet (changement de cabine à quai).",
                 "methode": "OSM : voies railway=subway ref=6 des tuiles m6_couloir_06750 à "
                            "07350 (aucune hors des itinéraires 3328764 / 123912) ; l'axe est "
                            "prolongé au-delà du centre du quai jusqu'à la fin de l'axe"}]
    for a in raccords:
        resultat.append({"station": "place_d_italie", "type": "raccord",
                         "ligne": a.get("ligne"), "pk": a["pk"], "longueur_m": None,
                         "estime": a["estime"], "methode": "OSM : voie de raccordement "
                         "(voir aiguillages)"})
    return resultat


def main() -> None:
    ligne, env = construire()
    SORTIE.parent.mkdir(parents=True, exist_ok=True)
    SORTIE.write_text(json.dumps(ligne, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    SORTIE_ENV.write_text(json.dumps(env, ensure_ascii=False, separators=(",", ":")) + "\n",
                          encoding="utf-8")
    st = ligne["stations"]
    print(f"Écrit {SORTIE} : {len(st)} stations, {st[-1]['pk'] - st[0]['pk']:.0f} m entre "
          f"Nation et {st[-1]['nom']}, {len(ligne['axe']['points'])} points d'axe.")
    print(f"Écrit {SORTIE_ENV} : {SORTIE_ENV.stat().st_size / 1e6:.2f} Mo.")
    for s_ in st:
        print(f"  {s_['pk']:7.1f}  {s_['id']:18s} {s_['situation']:11s} {s_['type_quai']:8s} "
              f"quai {s_['longueur_quai_m']:5.1f} m  prof {s_['profondeur_m']:5.1f}  "
              f"{', '.join(s_['correspondances'])}")
    for sec in ligne["sections"]:
        print(f"  {sec['pk_debut']:7.1f} – {sec['pk_fin']:7.1f}  {sec['type']}"
              f" {sec.get('nom') or ''}")


if __name__ == "__main__":
    main()
