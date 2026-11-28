"""GTFS Île-de-France Mobilités : noms officiels et correspondances ferrées.

Le GTFS complet (~145 Mo zippé, stop_times ~950 Mo) est lu en flux une seule
fois ; le résultat utile (zones d'arrêt desservies par chaque ligne de métro,
RER et tramway) est mis en cache dans data/raw/idfm/desserte_ferree.json.
"""
from __future__ import annotations

import csv
import io
import json
import zipfile

import sources

CACHE = sources.DOSSIER_IDFM / "desserte_ferree.json"
AGENCE_RER = "IDFM:71"   # RER A à E (RATP / SNCF) ; Transilien exclu
DISTANCE_CORRESPONDANCE_M = 250.0  # zones d'arrêt reliées par transfers.txt

# Lignes ouvertes (à ces stations) après 2010 : retirées pour l'époque « 2010 ».
POSTERIEURES_2010 = {
    "porte_de_vincennes": {"T3a", "T3b"},   # tramway T3 prolongé en décembre 2012
    "porte_maillot": {"RER E", "T3b"},      # RER E : mai 2024 ; T3b : avril 2023
    "la_defense": {"RER E"},                # RER E : mai 2024
}


def _lire(z: zipfile.ZipFile, nom: str):
    with z.open(nom) as flux:
        yield from csv.DictReader(io.TextIOWrapper(flux, "utf-8-sig"))


def _libelle(route: dict) -> str | None:
    court, genre = route["route_short_name"], route["route_type"]
    if genre == "1":
        return f"M{court}"
    if genre == "0" and court.upper().startswith("T"):
        return court
    if genre == "2" and route["agency_id"] == AGENCE_RER:
        return f"RER {court}"
    return None


def construire_cache() -> dict:
    z = zipfile.ZipFile(sources.chemin_gtfs())
    libelles = {r["route_id"]: lib for r in _lire(z, "routes.txt")
                if (lib := _libelle(r))}
    voyage_ligne = {t["trip_id"]: libelles[t["route_id"]]
                    for t in _lire(z, "trips.txt") if t["route_id"] in libelles}
    arrets = {s["stop_id"]: s for s in _lire(z, "stops.txt")}
    desserte: dict[str, set[str]] = {}
    with z.open("stop_times.txt") as flux:
        lecteur = csv.reader(io.TextIOWrapper(flux, "utf-8-sig"))
        entete = next(lecteur)
        i_voyage, i_arret = entete.index("trip_id"), entete.index("stop_id")
        deja: set[tuple[str, str]] = set()
        for ligne in lecteur:
            lib = voyage_ligne.get(ligne[i_voyage])
            if lib is None:
                continue
            cle = (lib, ligne[i_arret])
            if cle in deja:
                continue
            deja.add(cle)
            parent = arrets.get(ligne[i_arret], {}).get("parent_station") or ligne[i_arret]
            desserte.setdefault(lib, set()).add(parent)
    utiles = {p for ps in desserte.values() for p in ps}
    zones = {i: {"nom": arrets[i]["stop_name"], "lon": float(arrets[i]["stop_lon"]),
                 "lat": float(arrets[i]["stop_lat"])} for i in utiles if i in arrets}
    parent_de = {i: (s.get("parent_station") or i) for i, s in arrets.items()}
    liens: set[tuple[str, str]] = set()
    for t in _lire(z, "transfers.txt"):
        a, b = parent_de.get(t["from_stop_id"]), parent_de.get(t["to_stop_id"])
        if a in utiles and b in utiles and a != b:
            liens.add(tuple(sorted((a, b))))
    donnees = {"desserte": {k: sorted(v) for k, v in desserte.items()},
               "zones": zones, "liens_correspondance": sorted(liens),
               "fichier": sources.URL_GTFS_IDFM}
    CACHE.write_text(json.dumps(donnees, ensure_ascii=False), encoding="utf-8")
    return donnees


def charger() -> dict:
    if CACHE.exists():
        return json.loads(CACHE.read_text(encoding="utf-8"))
    return construire_cache()


def stations_ligne(donnees: dict, ligne: str = "M1") -> dict[str, dict]:
    """Zones d'arrêt de la ligne : {id_zone: {nom, lon, lat}}."""
    return {z: donnees["zones"][z] for z in donnees["desserte"][ligne]}


def correspondances(donnees: dict, zone: str, ligne: str = "M1") -> list[str]:
    """Lignes de métro, RER et tram à la zone d'arrêt `zone` ou à une zone
    reliée par une correspondance (transfers.txt) — hors `ligne` elle-même."""
    nom = _normaliser(donnees["zones"][zone]["nom"])
    voisines = {b if a == zone else a for a, b in donnees["liens_correspondance"]
                if zone in (a, b)}
    # Les liens de transfers.txt incluent des stations voisines à pied (ex.
    # Argentine ↔ Porte Maillot) : on ne garde que les zones de même nom
    # (ex. « Châtelet » ↔ « Châtelet - Les Halles »).
    zones = {zone} | {v for v in voisines
                      if _normaliser(donnees["zones"][v]["nom"]).startswith(nom)}
    lignes = {lib for lib, ps in donnees["desserte"].items() if zones & set(ps)}
    lignes.discard(ligne)
    return sorted(lignes, key=_ordre)


def _normaliser(nom: str) -> str:
    import unicodedata
    return unicodedata.normalize("NFKD", nom).encode("ascii", "ignore").decode().lower()


def _ordre(lib: str) -> tuple:
    famille = 0 if lib.startswith("M") else 1 if lib.startswith("RER") else 2
    chiffres = "".join(c for c in lib if c.isdigit())
    return (famille, int(chiffres) if chiffres else 0, lib)
