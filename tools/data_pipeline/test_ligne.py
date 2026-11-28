"""Validation de data/lines/M1.json selon docs/contrats/donnees_ligne.md.

N'utilise QUE data/lines/M1.json (aucun réseau, aucun cache brut) : exécutable
en intégration continue. Lancement : python3 -m pytest tools/data_pipeline/
ou python3 tools/data_pipeline/test_ligne.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

CHEMIN = Path(__file__).resolve().parents[2] / "data" / "lines" / "M1.json"

ORDRE_M1 = [
    "la_defense", "esplanade_de_la_defense", "pont_de_neuilly", "les_sablons",
    "porte_maillot", "argentine", "charles_de_gaulle_etoile", "george_v",
    "franklin_d_roosevelt", "champs_elysees_clemenceau", "concorde", "tuileries",
    "palais_royal_musee_du_louvre", "louvre_rivoli", "chatelet", "hotel_de_ville",
    "saint_paul", "bastille", "gare_de_lyon", "reuilly_diderot", "nation",
    "porte_de_vincennes", "saint_mande", "berault", "chateau_de_vincennes",
]
CLES = ["id", "nom", "epoque", "version_donnees", "sources", "origine_lambert93",
        "entraxe_voies_m", "axe", "stations", "limites_vitesse", "courbes", "profil",
        "voies_extremites", "aiguillages", "signaux"]
CLES_STATION = ["id", "nom", "pk", "type_quai", "cote_quai_sens1", "cote_quai_sens2",
                "longueur_quai_m", "profondeur_m", "terminus", "correspondances",
                "style", "estime"]
_cache: dict = {}


def ligne() -> dict:
    if "l" not in _cache:
        _cache["l"] = json.loads(CHEMIN.read_text(encoding="utf-8"))
    return _cache["l"]


def longueur_axe() -> float:
    l_ = ligne()
    return (len(l_["axe"]["points"]) - 1) * l_["axe"]["pas_m"]


def test_cles_du_schema():
    l_ = ligne()
    for cle in CLES:
        assert cle in l_, f"clé manquante : {cle}"
    assert l_["id"] == "M1" and l_["epoque"] == "2010"
    assert len(l_["origine_lambert93"]) == 2
    for st in l_["stations"]:
        for cle in CLES_STATION:
            assert cle in st, f"{st.get('id')} : clé manquante {cle}"
        assert isinstance(st["correspondances"], list)


def test_25_stations_dans_l_ordre_exact():
    ids = [s["id"] for s in ligne()["stations"]]
    assert len(ids) == 25
    assert ids == ORDRE_M1, ids


def test_pk_croissants_et_dans_l_axe():
    pks = [s["pk"] for s in ligne()["stations"]]
    assert all(a < b for a, b in zip(pks, pks[1:]))
    assert pks[0] >= 0 and pks[-1] <= longueur_axe()


def test_terminus():
    st = ligne()["stations"]
    assert [s["id"] for s in st if s["terminus"]] == ["la_defense", "chateau_de_vincennes"]


def test_longueur_totale_16_6_km():
    st = ligne()["stations"]
    longueur = st[-1]["pk"] - st[0]["pk"]
    assert abs(longueur - 16600) <= 0.02 * 16600, longueur


def test_interstations_300_1500():
    pks = [s["pk"] for s in ligne()["stations"]]
    for a, b in zip(pks, pks[1:]):
        assert 300 <= b - a <= 1500, (a, b)


def test_berault_entre_vincennes_et_saint_mande():
    st = {s["id"]: s for s in ligne()["stations"]}
    assert st["saint_mande"]["pk"] < st["berault"]["pk"] < st["chateau_de_vincennes"]["pk"]
    for a, b in (("berault", "chateau_de_vincennes"), ("saint_mande", "berault")):
        d = st[b]["pk"] - st[a]["pk"]
        assert 400 <= d <= 800, (a, b, d)


def test_limites_vitesse_couvrent_tout_l_axe():
    lim = ligne()["limites_vitesse"]
    assert abs(lim[0]["pk_debut"]) < 1e-6
    assert abs(lim[-1]["pk_fin"] - longueur_axe()) <= 0.5
    for a, b in zip(lim, lim[1:]):
        assert abs(a["pk_fin"] - b["pk_debut"]) < 1e-6, "trou ou chevauchement"
    for v in lim:
        assert v["pk_fin"] > v["pk_debut"]
        assert 0 < v["kmh"] <= 70
        assert v.get("estime") is True and v.get("methode")


def test_rayons_et_pentes():
    for c in ligne()["courbes"]:
        assert c["rayon_m"] >= 40, c
        assert c["sens"] in ("gauche", "droite")
        assert c["pk_fin"] > c["pk_debut"]
    for p in ligne()["profil"]:
        assert abs(p["pente_pour_mille"]) <= 40, p
        assert p.get("estime") is True and p.get("methode")


def test_profil_couvre_l_axe_et_colle_aux_altitudes():
    l_ = ligne()
    prof, pts, pas = l_["profil"], l_["axe"]["points"], l_["axe"]["pas_m"]
    assert abs(prof[0]["pk_debut"]) < 1e-6 and abs(prof[-1]["pk_fin"] - longueur_axe()) <= 0.5
    for a, b in zip(prof, prof[1:]):
        assert abs(a["pk_fin"] - b["pk_debut"]) < 1e-6
    for p in prof:  # altitude de l'axe cohérente avec la pente déclarée
        i0, i1 = math.ceil(p["pk_debut"] / pas), math.floor(p["pk_fin"] / pas)
        if i1 - i0 >= 4:
            pente = (pts[i1][2] - pts[i0][2]) / ((i1 - i0) * pas) * 1000
            assert abs(pente - p["pente_pour_mille"]) < 1.5, (p, pente)


def test_quais():
    for s in ligne()["stations"]:
        assert s["type_quai"] in ("lateral", "central")
        assert s["cote_quai_sens1"] in ("droite", "gauche")
        assert s["cote_quai_sens2"] in ("droite", "gauche")
        attendu = "droite" if s["type_quai"] == "lateral" else "gauche"
        assert s["cote_quai_sens1"] == attendu == s["cote_quai_sens2"], s["id"]
        assert 60 <= s["longueur_quai_m"] <= 130
        assert s["style"] in ("classique", "aerienne", "terminus", "renovee")


def test_styles_particuliers():
    st = {s["id"]: s for s in ligne()["stations"]}
    assert st["bastille"]["style"] == "aerienne"
    assert st["la_defense"]["style"] == st["chateau_de_vincennes"]["style"] == "terminus"


def test_points_axe_reguliers_sans_saut():
    pts = ligne()["axe"]["points"]
    pas = ligne()["axe"]["pas_m"]
    for a, b in zip(pts, pts[1:]):
        d = math.hypot(b[0] - a[0], b[1] - a[1])
        assert abs(d - pas) <= 0.5, (a, b, d)
        assert len(a) == 3


def test_origine_proche_du_centre():
    pts = ligne()["axe"]["points"]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    assert abs((min(xs) + max(xs)) / 2) < 2000 and abs((min(ys) + max(ys)) / 2) < 2000


def test_voies_extremites():
    ve = ligne()["voies_extremites"]
    stations = {v["station"] for v in ve}
    assert {"la_defense", "chateau_de_vincennes"} <= stations
    for v in ve:
        assert v["longueur_m"] > 0 and v["type"]


def test_correspondances_principales():
    st = {s["id"]: s for s in ligne()["stations"]}
    assert "RER A" in st["la_defense"]["correspondances"]
    assert {"M4", "M7", "M11", "M14", "RER A"} <= set(st["chatelet"]["correspondances"])
    assert {"M2", "M6", "M9", "RER A"} <= set(st["nation"]["correspondances"])
    assert st["berault"]["correspondances"] == []
    # Époque 2010 : le T3 n'atteint Porte de Vincennes qu'en 2012.
    assert not any(c.startswith("T3") for c in st["porte_de_vincennes"]["correspondances"])


PROTOTYPE = ("saint_mande", "berault", "chateau_de_vincennes")


def test_aiguillages_schema():
    l_ = ligne()
    longueur = longueur_axe()
    for a in l_["aiguillages"]:
        assert a["type"] in ("simple", "croisement", "bretelle"), a
        assert a["voie"] in (0, 1, 2) and a["cote"] in ("gauche", "droite", None), a
        assert isinstance(a["estime"], bool) and a.get("methode"), a
        if not a["hors_axe"]:
            assert 0 <= a["pk"] <= longueur, a
        if a["type"] == "bretelle":
            assert a["voie"] == 0
            assert abs(a["pk"] - (a["pk_voie1"] + a["pk_voie2"]) / 2) < 0.2
            assert 12 <= a["longueur_m"] <= 160
        if a["type"] == "simple":
            assert a["vers"] in ("atelier", "voie_de_service", "raccord", "inconnu")
            assert a["voie"] in (1, 2)
    pks = [a["pk"] for a in l_["aiguillages"]]
    assert pks == sorted(pks)


def test_aiguillages_connus():
    app = ligne()["aiguillages"]
    st = {s["id"]: s for s in ligne()["stations"]}
    # Arrière-gare de La Défense : bretelles avant le quai (PK < 0).
    assert sum(a["type"] == "bretelle" and a["pk"] < 0 for a in app) >= 2
    # Château de Vincennes : communication voie 1 → voie 2 au-delà du quai.
    cdv = st["chateau_de_vincennes"]["pk"]
    assert any(a["type"] == "bretelle" and abs(a["pk"] - cdv) < 100 for a in app)
    # Accès à l'atelier de Porte-Maillot et raccord avec la ligne 9.
    assert any(a.get("vers") == "atelier" for a in app)
    assert any(a.get("ligne") == "M9" for a in app)


def test_signaux_schema():
    sig = ligne()["signaux"]
    assert isinstance(sig, list)
    for s in sig:
        assert s["voie"] in (1, 2) and s["sens"] in (1, 2), s
        assert s["type"] in ("principal", "avertissement", "limitation_vitesse",
                             "manoeuvre", "inconnu"), s
        assert 0 <= s["pk"] <= longueur_axe() or s["hors_axe"]
        if "vitesse_kmh" in s:
            assert 0 < s["vitesse_kmh"] <= 80


def test_configuration_stations_prototype():
    st = {s["id"]: s for s in ligne()["stations"]}
    for ident in PROTOTYPE:
        c = st[ident].get("configuration")
        assert c, f"{ident} : configuration absente"
        assert c["voies_a_quai"] >= 2, ident
        assert {q["voie"] for q in c["quais"]} == {1, 2}, ident
        for q in c["quais"]:
            assert q["plausible"] == (75 <= q["longueur_m"] <= 110)
            assert q["pk_fin"] > q["pk_debut"]
        lq = c["longueur_quai_osm_m"]
        assert lq is None or 75 <= lq <= 110
        if not c["longueur_quai_osm_concordante"]:
            assert st[ident]["estime"]["longueur_quai_m"] is True
        assert c["sorties"], f"{ident} : aucune sortie"
        for s in c["sorties"]:
            assert abs(s["distance_centre_m"]) < 250, s
            assert s["cote"] in ("gauche", "droite")
            assert abs(s["pk_surface"] - st[ident]["pk"] - s["distance_centre_m"]) < 0.2
        for a in c["acces_quai"]:
            assert a["type"] in ("escalier", "escalier_mecanique", "ascenseur")
            assert a["voie"] in (1, 2) and abs(a["distance_centre_m"]) < 150
        assert c["tags_osm"].get("wikidata", "").startswith("Q")
    for s in st.values():
        if s["id"] not in PROTOTYPE:
            assert "configuration" not in s


def test_berault_sorties_osm():
    c = {s["id"]: s for s in ligne()["stations"]}["berault"]["configuration"]
    assert sorted(s["ref"] for s in c["sorties"]) == ["1", "2", "3", "4"]
    assert c["tags_osm"]["wikidata"] == "Q1019487"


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
