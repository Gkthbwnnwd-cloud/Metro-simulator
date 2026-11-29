"""Construit data/lines/M1.json (ligne 1, La Défense ↔ Château de Vincennes, vers 2010).

Usage : python3 tools/data_pipeline/construire_ligne.py [--hors-ligne] [--ligne M1|M6]
(--ligne M6 : tronçon Nation ⇄ Place d'Italie, voir construire_ligne6.py)
Sources : OSM (API 0.6, relations 3328692 / 123784) et GTFS IDFM, en cache dans
data/raw/. Avec --hors-ligne (ou METRO_HORS_LIGNE=1), aucun accès réseau.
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
import estimations  # noqa: E402
import extremites  # noqa: E402
import geometrie  # noqa: E402
import idfm  # noqa: E402
import osm  # noqa: E402
import reseau_voies  # noqa: E402
import sources  # noqa: E402
import stations as st_mod  # noqa: E402

ENTRAXE_M = 3.3
SORTIE = sources.RACINE / "data" / "lines" / "M1.json"
DEMI_FENETRE_COURBE = 5          # 11 points = 50 m
RAYON_MAX_COURBE = 1500.0
LONGUEUR_MIN_COURBE = 15.0
RAYON_MIN_ADMIS = 40.0
LONGUEUR_TRAIN_M = 90.0   # MP89 / MP05 à 6 voitures

# Identifiants imposés par le jeu et noms « vers 2010 » quand ils diffèrent d'IDFM.
NOMS_2010 = {"la_defense": "La Défense (Grande Arche)", "porte_maillot": "Porte Maillot"}
ALIAS_ID = {"la_defense_grande_arche": "la_defense"}


def _axe_brut() -> tuple[np.ndarray, osm.Itineraire, osm.Itineraire, dict]:
    s1 = osm.lire_itineraire(sources.RELATION_SENS1)
    s2 = osm.lire_itineraire(sources.RELATION_SENS2)
    voie1, info = axe_mod.voie_sens1_prolongee(s1, s2)
    return axe_mod.axe_depuis_voie1(voie1, ENTRAXE_M), s1, s2, info


def _lisser_bruit(axe: np.ndarray) -> np.ndarray:
    """Relisse localement les zones de rayon < 40 m (bruit de tracé OSM)."""
    for _ in range(6):
        k = geometrie.courbure_signee(axe, DEMI_FENETRE_COURBE)
        bruit = np.abs(k) > 1.0 / RAYON_MIN_ADMIS
        if not bruit.any():
            break
        idx = np.flatnonzero(np.convolve(bruit, np.ones(13), mode="same") > 0)
        lisse = geometrie.lisser(axe, 10.0, axe_mod.PAS_M)
        axe = axe.copy()
        axe[idx] = lisse[idx]
        axe = geometrie.reechantillonner(axe, axe_mod.PAS_M)
    return axe


def _plages_air_libre(s1: osm.Itineraire, axe: np.ndarray,
                      ponts: bool = False) -> list[tuple[float, float, str]]:
    """Tronçons de la voie 1 hors tunnel dans OSM (pont de Neuilly, Bastille) ;
    avec `ponts`, seulement les ouvrages bridge=yes."""
    plages: list[list[float]] = []
    for voie in s1.voies.values():
        if voie["tags"].get("tunnel") == "yes":
            continue
        if ponts and voie["tags"].get("bridge") != "yes":
            continue
        pts = geometrie.projeter([(s1.elements[("node", n)]["lon"], s1.elements[("node", n)]["lat"])
                                  for n in voie["nodes"]])
        pks = [geometrie.projeter_sur_axe(axe, p)[0] for p in pts]
        plages.append([min(pks), max(pks)])
    plages.sort()
    fusion: list[list[float]] = []
    for p in plages:
        if p[1] - p[0] < 1.0 or p[0] <= 1.0 or p[1] >= geometrie.abscisses(axe)[-1] - 1.0:
            continue
        if fusion and p[0] <= fusion[-1][1] + 5.0:
            fusion[-1][1] = max(fusion[-1][1], p[1])
        else:
            fusion.append(list(p))
    return [(a, b, "seine" if a < 4000 else "bastille") for a, b in fusion]


def _nom_et_correspondances(donnees: dict, ident: str, lon: float, lat: float,
                            nom_osm: str) -> tuple[str, list[str], str]:
    zones = idfm.stations_ligne(donnees)
    def dist(z: dict) -> float:
        return ((z["lon"] - lon) * 0.6583) ** 2 + (z["lat"] - lat) ** 2
    zone = min(zones, key=lambda z: dist(zones[z]))
    nom_idfm = zones[zone]["nom"]
    corresp = idfm.correspondances(donnees, zone)
    corresp = [c for c in corresp if c not in idfm.POSTERIEURES_2010.get(ident, set())]
    return NOMS_2010.get(ident, nom_idfm), corresp, nom_idfm


def _voies_extremites(s1, s2, pk_ld_quai_ouest: float) -> list[dict]:
    """La Défense : voie au-delà du quai jusqu'au bout de l'itinéraire OSM.
    Château de Vincennes : voie d'accès aux ateliers de Fontenay (OSM)."""
    ligne = set(s1.noeuds) | set(s2.noeuds)
    fin = s1.noeuds[-1]
    graphe, brut = extremites.collecter("est", s1.points[-1])
    chemin = extremites.prolongement(graphe, brut["coords"], fin, ligne - {fin}, 5000.0)
    faisceau = {n for v in brut["voies"].values() if v["tags"].get("service") == "yard"
                for n in v["nodes"]}
    cumul, avant_faisceau = 0.0, None
    for a, b in zip(chemin, chemin[1:]):
        cumul += extremites._distance(brut["coords"][a], brut["coords"][b])
        if avant_faisceau is None and b in faisceau:
            avant_faisceau = cumul
    return [
        {"station": "la_defense", "type": "arriere_gare",
         "longueur_m": round(pk_ld_quai_ouest, 0), "estime": False,
         "methode": "OSM : voie de l'itinéraire 3328692 à l'ouest du quai (aiguilles de retournement)"},
        {"station": "chateau_de_vincennes", "type": "arriere_gare",
         "longueur_m": round((avant_faisceau or 0.0), 0), "estime": True,
         "methode": "OSM : voie unique en tunnel au-delà du point d'arrêt jusqu'au début "
                    "du faisceau de l'atelier (service=yard) ; limite d'arrière-gare supposée"},
        {"station": "chateau_de_vincennes", "type": "acces_atelier",
         "longueur_m": round(cumul, 0), "estime": False,
         "methode": "OSM : « Voie d'accès aux Ateliers de Fontenay » jusqu'au heurtoir le plus éloigné"},
    ]


def construire() -> dict:
    brut, s1, s2, info = _axe_brut()
    voie2 = geometrie.reechantillonner(geometrie.projeter(s2.points), 2.0)
    quais_rel = {q: k for k, it in ((1, s1), (2, s2)) for a in it.arrets for q in a.quais}
    mesures = [(a, st_mod.analyser(a, brut, voie2, quais_rel, ENTRAXE_M)) for a in s1.arrets]
    pk0 = mesures[0][1]["pk"] - axe_mod.MARGE_TERMINUS_M
    pk_fin = mesures[-1][1]["pk"] + axe_mod.MARGE_TERMINUS_M
    axe = _lisser_bruit(axe_mod.rogner(brut, pk0, pk_fin))
    s = geometrie.abscisses(axe)
    longueur = float(s[-1])
    donnees_idfm = idfm.charger()
    rep = aiguillages.Repere(axe, brut, pk0)
    reseau = reseau_voies.Reseau(reseau_voies.cartes_ligne([s1, s2]))
    voie1 = s1.noeuds + info["noeuds_prolongement"][1:]

    stations = []
    for i, (arret, m) in enumerate(mesures):
        ident = st_mod.identifiant(arret.nom_osm)
        ident = ALIAS_ID.get(ident, ident)
        pk = float(geometrie.projeter_sur_axe(axe, _point_axe(brut, m["pk"]))[0])
        nom, corresp, nom_idfm = _nom_et_correspondances(donnees_idfm, ident, arret.lon,
                                                         arret.lat, arret.nom_osm)
        type_quai, type_estime = m["type_quai"], m["type_quai"] is None
        if type_estime:
            type_quai = "lateral"  # quais non cartographiés : disposition type de 1900
        c1, c2 = st_mod.cotes_quai(type_quai)
        terminus = i in (0, len(mesures) - 1)
        stations.append({
            "id": ident, "nom": nom, "pk": round(pk, 1), "type_quai": type_quai,
            "cote_quai_sens1": c1, "cote_quai_sens2": c2,
            "longueur_quai_m": st_mod.LONGUEUR_QUAI_DEFAUT,
            "profondeur_m": estimations.PROFONDEURS[ident], "terminus": terminus,
            "correspondances": corresp, "style": estimations.style(ident, terminus),
            "estime": {"profondeur_m": True, "type_quai": type_estime,
                       "longueur_quai_m": True, "pk": not m["centre_depuis_quais"]},
            "methode": {
                "profondeur_m": estimations.METHODE_PROFONDEUR,
                "type_quai": ("estimation : aucun quai de la ligne 1 dans OSM, quais latéraux "
                              "comme les stations de 1900" if type_estime else
                              "OSM : position des quais par rapport aux voies"),
                "longueur_quai_m": "90 m par défaut (longueur des trains MP89 ; emprises OSM "
                                   "des quais trop imprécises pour conclure)",
                "pk": ("point d'arrêt OSM projeté sur l'axe" if not m["centre_depuis_quais"]
                       else "milieu des quais OSM projeté sur l'axe")},
            "nom_idfm": nom_idfm,
        })
    pks = [st["pk"] for st in stations]
    for (arret, m), st in zip(mesures, stations):
        if st["id"] not in config_st.STATIONS_PROTOTYPE:
            continue
        conf = config_st.configurer(arret, st, m["quais"], rep, reseau,
                                    [p for p in pks if p != st["pk"]])
        st["configuration"] = conf
        osm_l = conf["longueur_quai_osm_m"]
        if osm_l is not None and conf["longueur_quai_osm_concordante"] \
                and osm_l >= LONGUEUR_TRAIN_M:
            st["longueur_quai_m"] = osm_l
            st["estime"]["longueur_quai_m"] = False
            st["methode"]["longueur_quai_m"] = "OSM : longueur des quais (configuration.quais)"
        elif osm_l is not None:
            raison = ("mesures OSM discordantes" if not conf["longueur_quai_osm_concordante"]
                      else f"plus court qu'un train de {LONGUEUR_TRAIN_M:g} m")
            st["methode"]["longueur_quai_m"] += (
                f" ; OSM donne {osm_l:g} m (configuration.longueur_quai_osm_m) : non retenu, "
                f"{raison}")

    courbes = geometrie.segments_de_courbe(
        s, geometrie.courbure_signee(axe, DEMI_FENETRE_COURBE), RAYON_MAX_COURBE,
        LONGUEUR_MIN_COURBE)
    demi_quai = st_mod.LONGUEUR_QUAI_DEFAUT / 2
    vitesses = estimations.limites_vitesse(
        longueur, axe_mod.PAS_M, courbes,
        stations[0]["pk"] + demi_quai + estimations.MARGE_TERMINUS_M,
        stations[-1]["pk"] - demi_quai - estimations.MARGE_TERMINUS_M)
    air_libre = _plages_air_libre(s1, axe)
    profil, altitude = estimations.profil(
        longueur, estimations.points_de_controle(stations, _plages_air_libre(s1, axe, True)))
    alt = altitude(s)
    origine = axe_mod.origine_ronde(axe)
    points = [[round(float(x - origine[0]), 2), round(float(y - origine[1]), 2), round(float(z), 2)]
              for (x, y), z in zip(axe, alt)]
    pk_ld_ouest = mesures[0][1]["pk"] - demi_quai
    return {
        "id": "M1", "nom": "Ligne 1", "epoque": "2010", "version_donnees": 2,
        "sources": [
            "OSM © les contributeurs d'OpenStreetMap (ODbL) : relations route=subway 3328692 "
            "et 123784, route_master 3328695, quais, voies, aiguillages, signaux et bouches "
            "de métro (API 0.6)",
            "IDFM GTFS « Horaires prévus sur les lignes de transport en commun "
            "d'Île-de-France » (Licence Mobilités) : noms et correspondances",
        ],
        "date_extraction": datetime.date.today().isoformat(),
        "origine_lambert93": [origine[0], origine[1]],
        "entraxe_voies_m": ENTRAXE_M,
        "axe": {"pas_m": axe_mod.PAS_M, "points": points, "estime_alt": True,
                "methode": "voie 1 OSM lissée (gauss 8 m) décalée d'un demi-entraxe ; "
                           "altitude = profil estimé"},
        "stations": stations,
        "limites_vitesse": vitesses,
        "courbes": courbes,
        "profil": profil,
        "voies_extremites": _voies_extremites(s1, s2, pk_ld_ouest),
        "plages_air_libre": [{"pk_debut": round(a, 1), "pk_fin": round(b, 1), "lieu": g}
                             for a, b, g in air_libre],
        "aiguillages": aiguillages.construire(reseau, rep, voie1, s2.noeuds),
        "signaux": aiguillages.signaux(reseau, rep, voie1, s2.noeuds),
    }


def _point_axe(axe: np.ndarray, pk: float) -> np.ndarray:
    s = geometrie.abscisses(axe)
    return np.array([np.interp(pk, s, axe[:, 0]), np.interp(pk, s, axe[:, 1])])


def main() -> None:
    ligne = construire()
    SORTIE.parent.mkdir(parents=True, exist_ok=True)
    texte = json.dumps(ligne, ensure_ascii=False, indent=1)
    SORTIE.write_text(texte + "\n", encoding="utf-8")
    st = ligne["stations"]
    print(f"Écrit {SORTIE} : {len(st)} stations, {st[-1]['pk'] - st[0]['pk']:.0f} m entre terminus, "
          f"{len(ligne['axe']['points'])} points d'axe.")
    for s_ in st:
        print(f"  {s_['pk']:8.1f}  {s_['id']:30s} {s_['type_quai']:8s} {', '.join(s_['correspondances'])}")


if __name__ == "__main__":
    if "--ligne" in sys.argv and sys.argv[sys.argv.index("--ligne") + 1].upper() == "M6":
        import construire_ligne6
        construire_ligne6.main()
    else:
        main()
