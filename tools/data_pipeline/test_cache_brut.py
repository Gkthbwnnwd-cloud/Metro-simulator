"""Tests du pipeline qui ont besoin du cache brut data/raw/ (OSM, GTFS IDFM).

Sautés proprement si le cache est absent (cas de l'intégration continue : seul
data/lines/M1.json est versionné). Aucun accès réseau : mode hors ligne forcé.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

os.environ["METRO_HORS_LIGNE"] = "1"
sys.path.insert(0, str(Path(__file__).resolve().parent))

import sources  # noqa: E402

CACHE_PRESENT = (sources.DOSSIER_OSM / f"relation_{sources.RELATION_SENS1}_full.json").exists() \
    and (sources.DOSSIER_IDFM / "desserte_ferree.json").exists()

try:
    import pytest
    pytestmark = pytest.mark.skipif(not CACHE_PRESENT, reason="cache data/raw/ absent")
except ImportError:  # exécution directe sans pytest
    pytest = None


def test_relations_osm_25_arrets_dans_les_deux_sens():
    import osm
    s1 = osm.lire_itineraire(sources.RELATION_SENS1)
    s2 = osm.lire_itineraire(sources.RELATION_SENS2)
    assert len(s1.arrets) == len(s2.arrets) == 25
    assert [a.nom_osm for a in s1.arrets] == [a.nom_osm for a in s2.arrets][::-1]


def test_gtfs_idfm_25_stations_m1():
    import idfm
    assert len(idfm.stations_ligne(idfm.charger())) == 25


def test_reconstruction_hors_ligne_identique_au_fichier_versionne():
    import construire_ligne
    nouveau = construire_ligne.construire()
    versionne = json.loads(construire_ligne.SORTIE.read_text(encoding="utf-8"))
    nouveau.pop("date_extraction", None)
    versionne.pop("date_extraction", None)
    assert [s["id"] for s in nouveau["stations"]] == [s["id"] for s in versionne["stations"]]
    for a, b in zip(nouveau["stations"], versionne["stations"]):
        assert abs(a["pk"] - b["pk"]) < 0.5 and a["type_quai"] == b["type_quai"]
    assert len(nouveau["axe"]["points"]) == len(versionne["axe"]["points"])


def test_reconstruction_hors_ligne_m6_identique():
    chemin = sources.DOSSIER_OSM / f"relation_{sources.RELATION_M6_SENS1}_full.json"
    if not chemin.exists():
        return  # cache de la ligne 6 absent
    import construire_ligne6
    nouveau, _ = construire_ligne6.construire()
    versionne = json.loads(construire_ligne6.SORTIE.read_text(encoding="utf-8"))
    assert [s["id"] for s in nouveau["stations"]] == [s["id"] for s in versionne["stations"]]
    for a, b in zip(nouveau["stations"], versionne["stations"]):
        assert abs(a["pk"] - b["pk"]) < 0.5
    assert len(nouveau["axe"]["points"]) == len(versionne["axe"]["points"])


if __name__ == "__main__":
    if not CACHE_PRESENT:
        print("Cache data/raw/ absent : tests sautés.")
        sys.exit(0)
    for nom, fonction in list(globals().items()):
        if nom.startswith("test_"):
            fonction()
            print(f"OK    {nom}")
