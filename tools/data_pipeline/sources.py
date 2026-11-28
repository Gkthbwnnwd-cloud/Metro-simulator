"""Téléchargement et cache des données brutes (OSM, IDFM) dans data/raw/.

Toutes les fonctions relisent d'abord le cache : une fois data/raw/ rempli,
le pipeline tourne sans réseau. Overpass étant souvent injoignable depuis
l'environnement de travail, on utilise l'API OSM 0.6 (api.openstreetmap.org).
"""
from __future__ import annotations

import json
import os
import time
import urllib.request
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
DOSSIER_BRUT = RACINE / "data" / "raw"
DOSSIER_OSM = DOSSIER_BRUT / "osm"
DOSSIER_IDFM = DOSSIER_BRUT / "idfm"

API_OSM = "https://api.openstreetmap.org/api/0.6"
URL_GTFS_IDFM = "https://eu.ftp.opendatasoft.com/stif/GTFS/IDFM-gtfs.zip"

# Relations OSM de la ligne 1 (route=subway, ref=1, réseau Métro de Paris).
RELATION_SENS1 = 3328692   # La Défense (Grande Arche) → Château de Vincennes
RELATION_SENS2 = 123784    # Château de Vincennes → La Défense (Grande Arche)
RELATION_MAITRE = 3328695  # route_master

# Relations OSM de la ligne 6 (route=subway, ref=6) : seul le tronçon
# Nation ⇄ Place d'Italie est exploité (construire_ligne6.py).
RELATION_M6_SENS1 = 3328764   # Nation → Charles de Gaulle - Étoile
RELATION_M6_SENS2 = 123912    # Charles de Gaulle - Étoile → Nation
RELATION_M6_MAITRE = 3328765  # route_master
RELATION_SEINE = 10837211     # multipolygone natural=water « La Seine »

# Altitudes du sol : service d'altimétrie de l'IGN (Géoplateforme), RGE ALTI.
URL_ALTI_IGN = "https://data.geopf.fr/altimetrie/1.0/calcul/alti/rest/elevation.json"
RESSOURCE_ALTI_IGN = "ign_rge_alti_wld"
DOSSIER_IGN = DOSSIER_BRUT / "ign"

HORS_LIGNE = os.environ.get("METRO_HORS_LIGNE", "") == "1"
ENTETE = {"User-Agent": "metro-simulator-data-pipeline/1.0 (usage ponctuel)"}


class CacheAbsent(RuntimeError):
    """Levée quand une donnée n'est pas en cache et que le réseau est interdit."""


def _telecharger(url: str, destination: Path, essais: int = 4) -> None:
    if HORS_LIGNE:
        raise CacheAbsent(f"Hors ligne et absent du cache : {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    derniere_erreur: Exception | None = None
    for essai in range(essais):
        try:
            requete = urllib.request.Request(url, headers=ENTETE)
            with urllib.request.urlopen(requete, timeout=180) as reponse:
                contenu = reponse.read()
            temporaire = destination.with_suffix(destination.suffix + ".part")
            temporaire.write_bytes(contenu)
            temporaire.replace(destination)
            return
        except Exception as erreur:  # réseau instable : on réessaie
            derniere_erreur = erreur
            time.sleep(2 + 3 * essai)
    raise RuntimeError(f"Échec du téléchargement {url} : {derniere_erreur}")


def json_en_cache(url: str, nom: str) -> dict:
    """Renvoie le JSON de `url`, mis en cache sous data/raw/osm/<nom>."""
    chemin = DOSSIER_OSM / nom
    if not chemin.exists():
        _telecharger(url, chemin)
    return json.loads(chemin.read_text(encoding="utf-8"))


def relation_complete(identifiant: int) -> dict:
    return json_en_cache(f"{API_OSM}/relation/{identifiant}/full.json",
                         f"relation_{identifiant}_full.json")


def relation_seule(identifiant: int) -> dict:
    return json_en_cache(f"{API_OSM}/relation/{identifiant}.json",
                         f"relation_{identifiant}.json")


def voies_du_noeud(identifiant: int) -> dict:
    """Voies (ways) passant par un nœud, avec leurs listes de nœuds."""
    return json_en_cache(f"{API_OSM}/node/{identifiant}/ways.json",
                         f"noeud_{identifiant}_ways.json")


def noeuds(identifiants: list[int], nom: str) -> dict:
    liste = ",".join(str(i) for i in sorted(set(identifiants)))
    return json_en_cache(f"{API_OSM}/nodes.json?nodes={liste}", nom)


def carte_autour(lon: float, lat: float, nom: str, demi_m: float = 150.0) -> dict:
    """Tous les objets OSM d'un petit rectangle centré sur (lon, lat)."""
    dlat = demi_m / 111_200.0
    dlon = demi_m / (111_200.0 * 0.6583)  # cos(48,85°)
    bbox = f"{lon - dlon:.6f},{lat - dlat:.6f},{lon + dlon:.6f},{lat + dlat:.6f}"
    return json_en_cache(f"{API_OSM}/map.json?bbox={bbox}", f"carte_{nom}.json")


def altitudes_ign(points_lonlat, nom: str, lot: int = 100) -> list[float]:
    """Altitude du sol (m, NGF-IGN69, RGE ALTI) en chaque point (lon, lat).

    Résultat mis en cache dans data/raw/ign/altitudes_<nom>.json avec les points
    demandés : le cache n'est relu que si les points sont identiques."""
    points = [[round(float(lon), 6), round(float(lat), 6)] for lon, lat in points_lonlat]
    chemin = DOSSIER_IGN / f"altitudes_{nom}.json"
    if chemin.exists():
        cache = json.loads(chemin.read_text(encoding="utf-8"))
        if cache["points"] == points:
            return cache["z"]
    if HORS_LIGNE:
        raise CacheAbsent(f"Hors ligne et absent du cache : {chemin}")
    z: list[float] = []
    for i in range(0, len(points), lot):
        morceau = points[i:i + lot]
        lons = "|".join(f"{p[0]:.6f}" for p in morceau)
        lats = "|".join(f"{p[1]:.6f}" for p in morceau)
        url = (f"{URL_ALTI_IGN}?lon={lons}&lat={lats}&resource={RESSOURCE_ALTI_IGN}"
               "&zonly=true")
        temporaire = DOSSIER_IGN / f"_lot_{nom}.json"
        _telecharger(url, temporaire)
        z += [float(v) for v in json.loads(temporaire.read_text())["elevations"]]
        temporaire.unlink()
    DOSSIER_IGN.mkdir(parents=True, exist_ok=True)
    chemin.write_text(json.dumps({"ressource": RESSOURCE_ALTI_IGN, "points": points, "z": z}),
                      encoding="utf-8")
    return z


def chemin_gtfs() -> Path:
    """Chemin du GTFS IDFM complet (~145 Mo), téléchargé si absent."""
    chemin = DOSSIER_IDFM / "IDFM-gtfs.zip"
    if not chemin.exists():
        _telecharger(URL_GTFS_IDFM, chemin, essais=2)
    return chemin
