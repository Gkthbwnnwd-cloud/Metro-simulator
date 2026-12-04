"""Validation de data/lines/M6.json et M6_environnement.json (ligne 6, tronçon
Nation ⇄ Denfert-Rochereau) et des trajets M6 de data/trajets.json.

Aucun réseau, aucun cache brut : exécutable en intégration continue.
Lancement : python3 -m pytest tools/data_pipeline/ ou python3 tools/data_pipeline/test_ligne6.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
CHEMIN = RACINE / "data" / "lines" / "M6.json"
CHEMIN_ENV = RACINE / "data" / "lines" / "M6_environnement.json"
ORDRE_ITALIE = ["nation", "picpus", "bel_air", "daumesnil", "dugommier", "bercy",
                "quai_de_la_gare", "chevaleret", "nationale", "place_d_italie"]
PROLONGEMENT = ["corvisart", "glaciere", "saint_jacques", "denfert_rochereau"]
ORDRE = ORDRE_ITALIE + PROLONGEMENT
# PK du jeu de Nation à Place d'Italie avant le prolongement (03/12/2026) : figés, les
# signaux, aiguillages, l'environnement et le cache IGN en dépendent.
PK_FIGES = [84.1, 589.0, 1108.1, 1557.7, 2060.7, 2753.9, 3454.9, 3869.0, 4302.9, 4782.6]
TYPES_SECTION = {"tunnel", "tranchee", "rampe", "viaduc", "pont"}
_cache: dict = {}


def ligne() -> dict:
    if "l" not in _cache:
        _cache["l"] = json.loads(CHEMIN.read_text(encoding="utf-8"))
    return _cache["l"]


def env() -> dict:
    if "e" not in _cache:
        _cache["e"] = json.loads(CHEMIN_ENV.read_text(encoding="utf-8"))
    return _cache["e"]


def longueur_axe() -> float:
    return (len(ligne()["axe"]["points"]) - 1) * ligne()["axe"]["pas_m"]


def stations() -> dict:
    return {s["id"]: s for s in ligne()["stations"]}


def section_a(pk: float) -> dict:
    return next(s for s in ligne()["sections"] if s["pk_debut"] <= pk <= s["pk_fin"])


def test_schema_v2():
    l_ = ligne()
    for cle in ("id", "nom", "epoque", "version_donnees", "sources", "origine_lambert93",
                "entraxe_voies_m", "axe", "stations", "limites_vitesse", "courbes", "profil",
                "voies_extremites", "aiguillages", "signaux", "sections", "troncon",
                "altitude_reference_ngf_m", "boucle_nation"):
        assert cle in l_, cle
    assert l_["id"] == "M6" and l_["version_donnees"] == 2
    assert any("ODbL" in s for s in l_["sources"])
    for st in l_["stations"]:
        for cle in ("id", "nom", "pk", "type_quai", "cote_quai_sens1", "cote_quai_sens2",
                    "longueur_quai_m", "profondeur_m", "terminus", "correspondances",
                    "style", "estime", "situation"):
            assert cle in st, (st["id"], cle)


def test_quatorze_stations_dans_l_ordre():
    assert [s["id"] for s in ligne()["stations"]] == ORDRE
    noms = [s["nom"] for s in ligne()["stations"][-4:]]
    assert noms == ["Corvisart", "Glacière", "Saint-Jacques", "Denfert-Rochereau"]


def test_pk_nation_place_d_italie_inchanges():
    """Le prolongement ne déplace aucun PK existant ni l'origine des coordonnées."""
    assert [s["pk"] for s in ligne()["stations"][:10]] == PK_FIGES
    assert ligne()["origine_lambert93"] == [654000.0, 6860000.0]
    assert ligne()["altitude_reference_ngf_m"] == 44.0
    assert ligne()["axe"]["points"][0][:2] == [1556.64, 1019.48]   # début de l'axe (Nation)


def test_pk_croissants_dans_l_axe_et_nation_cote_pk0():
    pks = [s["pk"] for s in ligne()["stations"]]
    assert all(a < b for a, b in zip(pks, pks[1:]))
    assert 0 <= pks[0] <= 150 and pks[-1] <= longueur_axe()


def test_distances_plausibles():
    pks = [s["pk"] for s in ligne()["stations"]]
    assert 4400 <= pks[9] - pks[0] <= 5100, pks[9] - pks[0]
    assert 6300 <= pks[-1] - pks[0] <= 6900, pks[-1] - pks[0]
    assert 100 <= longueur_axe() - pks[-1] <= 150   # axe prolongé après Denfert-Rochereau
    for a, b in zip(pks, pks[1:]):
        assert 350 <= b - a <= 900, (a, b)


def test_interstations_verifiees():
    """Interstations (centre à centre) comparées le 03/12/2026 (04/12/2026 pour le
    prolongement) à OSM : moyenne des points d'arrêt des deux sens
    (docs/ligne6/verification_stations.md), à ±12 m."""
    reference = [507.0, 520.7, 450.8, 508.3, 688.0, 701.4, 414.2, 437.4, 476.2,
                 523.6, 550.4, 511.4, 361.4]
    pks = [s["pk"] for s in ligne()["stations"]]
    for (a, b), ref, ident in zip(zip(pks, pks[1:]), reference, ORDRE[1:]):
        assert abs((b - a) - ref) <= 12.0, (ident, b - a, ref)


def test_quais_des_autres_lignes_ecartes():
    """Nation : seul le quai en îlot de la ligne 6 (pas celui de la ligne 1) ;
    Place d'Italie : pas le quai du terminus de la ligne 5."""
    st = stations()
    assert [q["osm_way"] for q in st["nation"]["configuration"]["quais"]] == [616555532]
    assert 616555540 not in [q["osm_way"] for q in st["nation"]["configuration"]["quais"]]
    assert 1123450010 not in [q["osm_way"] for q in st["place_d_italie"]["configuration"]["quais"]]


def test_axe_regulier_et_sol():
    l_ = ligne()
    pts, pas = l_["axe"]["points"], l_["axe"]["pas_m"]
    for a, b in zip(pts, pts[1:]):
        assert abs(math.hypot(b[0] - a[0], b[1] - a[1]) - pas) <= 0.5
    assert len(l_["axe"]["sol"]) == len(pts)


def test_sections_couvrent_l_axe():
    sec = ligne()["sections"]
    assert abs(sec[0]["pk_debut"]) < 1e-6 and abs(sec[-1]["pk_fin"] - longueur_axe()) <= 0.6
    for a, b in zip(sec, sec[1:]):
        assert abs(a["pk_fin"] - b["pk_debut"]) < 0.11, (a, b)
        assert a["type"] != b["type"] or a.get("nom") != b.get("nom")
    for s in sec:
        assert s["type"] in TYPES_SECTION and s["pk_fin"] > s["pk_debut"]


def test_pont_de_bercy_entre_bercy_et_quai_de_la_gare():
    st = stations()
    ponts = [s for s in ligne()["sections"] if s["type"] == "pont"
             and st["bercy"]["pk"] < s["pk_debut"] < s["pk_fin"] < st["quai_de_la_gare"]["pk"]]
    assert len(ponts) == 1
    p = ponts[0]
    assert p["nom"] == "Pont de Bercy" and p["franchit"] == "La Seine"
    assert 100 <= p["pk_fin"] - p["pk_debut"] <= 250
    assert 5 <= p["rail_sur_eau_m"] <= 25
    assert 0 <= p["orientation_sens1_deg"] < 360
    assert p["pk_debut"] <= p["pk_eau"][0] < p["pk_eau"][1] <= p["pk_fin"] + 1


def test_situation_des_stations():
    st = stations()
    for ident in ("quai_de_la_gare", "chevaleret", "nationale", "glaciere"):
        assert st[ident]["situation"] == "aerienne" and st[ident]["profondeur_m"] < 0
        assert section_a(st[ident]["pk"])["type"] in ("viaduc", "pont")
    for ident in ("nation", "picpus", "daumesnil", "dugommier", "bercy", "place_d_italie",
                  "denfert_rochereau"):
        assert st[ident]["situation"] == "souterraine" and st[ident]["profondeur_m"] > 0
    assert st["bel_air"]["situation"] == "tranchee"
    assert set(ligne()["stations_aeriennes"]) == {"quai_de_la_gare", "chevaleret", "nationale",
                                                  "corvisart", "glaciere"}
    assert set(ligne()["stations_air_libre"]) == set(ligne()["stations_aeriennes"]) \
        | {"bel_air", "saint_jacques"}


def test_prolongement_corvisart_a_denfert():
    """Wikipédia et OSM (docs/ligne6/verification_stations.md) : Corvisart en remblai au
    bout du viaduc (rail juste au-dessus de la rue), Glacière sur le viaduc, Saint-Jacques
    en tranchée ouverte (tunnel au bout ouest des quais), Denfert-Rochereau souterraine et
    plus profonde ; quatre stations à deux quais latéraux (portes à droite)."""
    st = stations()
    for ident in PROLONGEMENT:
        s = st[ident]
        assert s["type_quai"] == "lateral" and not s["estime"]["type_quai"], ident
        assert s["cote_quai_sens1"] == s["cote_quai_sens2"] == "droite", ident
        assert s["style"] in ("aerienne", "classique") and s["correspondances"] is not None
    assert st["corvisart"]["situation"] == "aerienne" and -3 < st["corvisart"]["profondeur_m"] < 0
    assert st["glaciere"]["profondeur_m"] < -5
    assert st["saint_jacques"]["situation"] == "tranchee"
    assert 1.5 <= st["saint_jacques"]["profondeur_m"] <= 5
    assert section_a(st["saint_jacques"]["pk"] + 38.0)["type"] != "tunnel"
    assert section_a(st["saint_jacques"]["pk"] + 50.0)["type"] == "tunnel"
    assert st["denfert_rochereau"]["profondeur_m"] >= 9
    assert st["denfert_rochereau"]["correspondances"] == ["M4", "RER B"]
    assert st["denfert_rochereau"]["terminus"] and not st["place_d_italie"]["terminus"]
    # Sections : tunnel de Place d'Italie, trémie, viaduc, remblai/tranchée, tunnel.
    types = [section_a(pk)["type"] for pk in (5000, 5200, 5600, 6300, 6700)]
    assert types == ["tunnel", "rampe", "viaduc", "rampe", "tunnel"], types
    fin = [v for v in ligne()["voies_extremites"] if v["station"] == "denfert_rochereau"]
    assert fin and fin[0]["type"] == "ligne_continue" and fin[0]["terminus_provisoire_jeu"]


def test_quais():
    for s in ligne()["stations"]:
        assert s["type_quai"] in ("lateral", "central")
        assert s["cote_quai_sens1"] in ("droite", "gauche")
        assert s["cote_quai_sens2"] in ("droite", "gauche")
        assert 70 <= s["longueur_quai_m"] <= 110, s["id"]
        assert s["style"] in ("classique", "aerienne", "terminus", "renovee")


def test_vitesses_courbes_pentes():
    l_ = ligne()
    lim = l_["limites_vitesse"]
    assert abs(lim[0]["pk_debut"]) < 1e-6 and abs(lim[-1]["pk_fin"] - longueur_axe()) <= 0.5
    for a, b in zip(lim, lim[1:]):
        assert abs(a["pk_fin"] - b["pk_debut"]) < 1e-6
    assert all(0 < v["kmh"] <= 70 and v["estime"] for v in lim)
    assert all(c["rayon_m"] >= 40 for c in l_["courbes"])
    prof, pts, pas = l_["profil"], l_["axe"]["points"], l_["axe"]["pas_m"]
    for p in prof:
        assert abs(p["pente_pour_mille"]) <= 40, p
        i0, i1 = math.ceil(p["pk_debut"] / pas), math.floor(p["pk_fin"] / pas)
        if i1 - i0 >= 4:
            pente = (pts[i1][2] - pts[i0][2]) / ((i1 - i0) * pas) * 1000
            assert abs(pente - p["pente_pour_mille"]) < 1.5, (p, pente)


def test_aiguillages_et_boucle():
    l_ = ligne()
    for a in l_["aiguillages"]:
        assert a["type"] in ("simple", "croisement", "bretelle")
        assert a["voie"] in (0, 1, 2) and a["cote"] in ("gauche", "droite", None)
    assert any(a.get("vers") == "raccord" for a in l_["aiguillages"])
    b = l_["boucle_nation"]
    assert len(b["voies"]) >= 2 and all(len(v["points"]) >= 2 for v in b["voies"])
    assert any(v["type"] == "boucle" for v in l_["voies_extremites"])


def test_environnement_non_vide_et_compact():
    e = env()
    assert CHEMIN_ENV.stat().st_size < 3_000_000
    assert e["origine_lambert93"] == ligne()["origine_lambert93"]
    assert len(e["batiments"]) > 100 and len(e["rues"]) > 50
    assert e["eau"] and e["arbres"] and e["terrain"]
    assert any(p.get("porte_la_ligne_6") for p in e["ponts"])
    for b in e["batiments"][:200]:
        assert len(b["p"]) >= 6 and len(b["p"]) % 2 == 0 and b["h"] > 0


def test_trajets_m6():
    t = json.loads((RACINE / "data" / "trajets.json").read_text(encoding="utf-8"))
    assert "vincennes_saint_mande" in t and "saint_mande_vincennes" in t
    assert t["nation_place_italie"]["stations"] == ORDRE_ITALIE
    assert t["place_italie_nation"]["stations"] == ORDRE_ITALIE[::-1]
    assert t["nation_denfert_rochereau"]["stations"] == ORDRE
    assert t["denfert_rochereau_nation"]["stations"] == ORDRE[::-1]
    assert t["nation_denfert_rochereau"]["sens"] == 1 and t["denfert_rochereau_nation"]["sens"] == -1
    for cle in ("nation_place_italie", "place_italie_nation", "nation_denfert_rochereau",
                "denfert_rochereau_nation"):
        assert t[cle]["ligne"] == "M6" and t[cle]["rame"] == "MP89CC_5"


def _lancer() -> int:
    tests = [(n, f) for n, f in globals().items() if n.startswith("test_") and callable(f)]
    echecs = 0
    for nom, fonction in tests:
        try:
            fonction()
            print(f"OK    {nom}")
        except AssertionError as erreur:
            echecs += 1
            print(f"ÉCHEC {nom} : {erreur}")
    print(f"{len(tests) - echecs}/{len(tests)} tests réussis")
    return 1 if echecs else 0


if __name__ == "__main__":
    sys.exit(_lancer())
