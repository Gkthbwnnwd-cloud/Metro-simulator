#!/usr/bin/env python3
"""Tests des voix pré-enregistrées (pytest, ou exécution directe).

Sans dépendance hors numpy : l'en-tête OGG Vorbis est lu à la main (taux, canaux).
Si soundfile est installé, les niveaux sont aussi vérifiés (crête, niveau homogène).
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
RACINE = ICI.parents[1]
DOSSIER = RACINE / "audio" / "voix"
CAT = json.loads((RACINE / "data" / "voix" / "catalogue.json").read_text(encoding="utf-8"))
MESSAGES = CAT["messages"]
VOIX = {"annonce", "guidage", "pcc", "pcc2", "pcc_cri"}
EFFETS = {"aucun", "rame", "quai", "radio", "radio_cri"}
LIGNE6 = ["Nation", "Picpus", "Bel-Air", "Daumesnil", "Dugommier", "Bercy", "Quai de la Gare",
          "Chevaleret", "Nationale", "Place d'Italie"]


def entete_vorbis(chemin: Path):
    """(taux, canaux) lus dans le paquet d'identification Vorbis de la première page OGG."""
    b = chemin.read_bytes()[:200]
    assert b[:4] == b"OggS", f"{chemin.name} : pas un fichier OGG"
    i = b.index(b"\x01vorbis")
    canaux = b[i + 11]
    taux = struct.unpack("<I", b[i + 12:i + 16])[0]
    return taux, canaux


def test_chaque_id_a_son_fichier():
    manquants = [i for i in MESSAGES if not (DOSSIER / (i + ".ogg")).exists()]
    assert not manquants, f"fichiers manquants : {manquants[:10]}"
    orphelins = [f.name for f in DOSSIER.glob("*.ogg") if f.stem not in MESSAGES]
    assert not orphelins, f"fichiers hors catalogue : {orphelins[:10]}"


def test_format_ogg_32k_mono():
    for i in MESSAGES:
        assert entete_vorbis(DOSSIER / (i + ".ogg")) == (32000, 1), i


def test_champs_du_catalogue():
    for i, e in MESSAGES.items():
        assert e["texte"].strip(), i
        assert e["voix"] in VOIX and e["effet"] in EFFETS, i
        assert e["priorite"] in (0, 1, 2, 3), i
        assert 0.3 < e["duree_s"] < 15.0, f"{i} : durée {e['duree_s']}"


def test_stations_ligne6_et_ligne1():
    textes = {e["texte"] for e in MESSAGES.values()}
    for nom in LIGNE6:
        assert nom + "." in textes and f"Prochaine station : {nom}." in textes, nom
    m1 = json.loads((RACINE / "data/lines/M1.json").read_text(encoding="utf-8"))
    for s in m1["stations"]:
        assert s["nom"] + "." in textes, s["nom"]


def test_guidage_et_radio_couverts():
    textes = {e["texte"] for e in MESSAGES.values()}
    for t in ["Neutre", "Manipulateur relâché", "Traction 1", "Traction 4", "Freinage 1", "Freinage 4",
              "Repère dans 100 mètres", "50 mètres", "20 mètres", "10 mètres", "5 mètres",
              "Le train entre en station.", "Bien reçu."]:
        assert t in textes, t
    radio = [e for e in MESSAGES.values() if e["effet"].startswith("radio")]
    assert len(radio) >= 50
    assert any(e["voix"] == "pcc_cri" for e in radio)


def test_niveaux_si_soundfile():
    try:
        import soundfile as sf
    except ImportError:
        return
    niveaux = []
    import effets
    for i in MESSAGES:
        x, taux = sf.read(str(DOSSIER / (i + ".ogg")), dtype="float64")
        assert 20 * np.log10(np.abs(x).max()) < -1.0, f"{i} : crête trop haute"
        niveaux.append(effets.rms_parole_db(x))
    assert max(niveaux) - min(niveaux) < 3.0, "niveaux inégaux"


def test_taille_totale():
    taille = sum(f.stat().st_size for f in DOSSIER.glob("*.ogg"))
    assert taille < 12_000_000, f"{taille / 1e6:.1f} Mo"


if __name__ == "__main__":
    for nom, f in list(globals().items()):
        if nom.startswith("test_") and callable(f):
            f()
            print("ok  ", nom)
