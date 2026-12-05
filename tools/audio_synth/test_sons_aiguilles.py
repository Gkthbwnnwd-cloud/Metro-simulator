#!/usr/bin/env python3
"""Tests des sons de manœuvre des aiguilles (audio/sons/aiguilles/, agent AIGUILLES)."""
import json
import sys
import tempfile
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
import sons_levier_aiguille as sla  # noqa: E402
from controle_qualite import crete_vraie_dbfs, infra_grave_db, lire  # noqa: E402

DOSSIER = ICI.parents[1] / "audio" / "sons" / "aiguilles"
NOMS = ["moteur_aiguille", "verrou_aiguille", "levier_aiguille", "lames_aiguille"]


def test_fichiers_presents_et_decrits():
    m = json.loads((DOSSIER / "aiguilles.json").read_text(encoding="utf-8"))
    fichiers = {p.name for p in DOSSIER.iterdir() if p.suffix == ".wav"}
    assert fichiers == {n + ".wav" for n in NOMS} == set(m)
    for e in m.values():
        assert e["licence"] == "CC0 1.0" and e["description"]


def test_format_niveau_sans_clic():
    for nom in NOMS:
        x, freq = lire(DOSSIER / f"{nom}.wav")
        assert freq == 44100 and x.shape[1] == 1, nom
        assert 0.3 < len(x) / freq < 5.0, f"{nom} : durée"
        assert crete_vraie_dbfs(x) < -1.0, f"{nom} : crête"
        assert infra_grave_db(x, freq) <= -20.0, f"{nom} : infra-grave"
        assert np.all(np.abs(x[0]) < 0.01) and np.all(np.abs(x[-1]) < 0.01), f"{nom} : début ou fin non nuls"


def test_moteur_dure_comme_la_manoeuvre():
    x, freq = lire(DOSSIER / "moteur_aiguille.wav")
    assert 3.8 <= len(x) / freq <= 4.6   # Aiguilles.DUREE_MANOEUVRE = 4 s


def test_deterministe():
    with tempfile.TemporaryDirectory() as d:
        sla.generer(Path(d))
        for nom in NOMS:
            a, _ = lire(Path(d) / f"{nom}.wav")
            b, _ = lire(DOSSIER / f"{nom}.wav")
            assert np.array_equal(a, b), f"{nom} : régénéré différent"


if __name__ == "__main__":
    for k, f in sorted(globals().items()):
        if k.startswith("test_") and callable(f):
            f()
            print("ok", k)
