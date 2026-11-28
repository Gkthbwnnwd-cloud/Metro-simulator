#!/usr/bin/env python3
"""Tests des sons générés (pytest, ou exécution directe : python3 test_sons.py).

À lancer après generer_tout.py. Vérifie : présence des fichiers du contrat,
format, durées, absence de saturation, boucles continues, fondus des sons
ponctuels, cohérence du manifeste, taille totale et déterminisme.
"""
import json
import sys
import wave
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
DOSSIER = ICI.parents[1] / "audio" / "sons"

# Fichiers exigés par docs/contrats/audio.md : nom -> boucle
CONTRAT = {
    "roulement_pneus": True, "roulement_pneus_grave": True, "moteur_traction": True,
    "freinage": True, "frein_fin_arret": False, "compresseur": True, "joint_rail": False,
    "crissement_courbe": True, "portes_ouverture": False, "sonnerie_fermeture": False,
    "portes_fermeture": False, "klaxon": False, "cran": False, "cran_neutre": False,
    "bip_repere": False, "alerte": False, "urgence": False, "radio_bip": False,
    "carillon_annonce": False, "bouton": False, "ambiance_quai": True,
    "ambiance_tunnel": True, "test_son": False,
}
# Couches supplémentaires déclarées dans le manifeste et gérées par le directeur.
SUPPLEMENTS = {"moteur_traction_haut": True}
TAILLE_MAX = 6 * 1024 * 1024


def _manifeste() -> dict:
    with open(DOSSIER / "manifest.json", encoding="utf-8") as f:
        return json.load(f)


def _lire(nom: str):
    with wave.open(str(DOSSIER / (nom + ".wav")), "rb") as f:
        assert f.getnchannels() == 1, f"{nom} : pas mono"
        assert f.getsampwidth() == 2, f"{nom} : pas 16 bits"
        freq = f.getframerate()
        x = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(np.float64) / 32768
    return x, freq


def _tous():
    return {**CONTRAT, **SUPPLEMENTS}


def test_fichiers_du_contrat_presents():
    for nom in _tous():
        assert (DOSSIER / (nom + ".wav")).is_file(), f"manquant : {nom}.wav"


def test_format_et_durees():
    for nom, boucle in _tous().items():
        x, freq = _lire(nom)
        assert freq in (22050, 32000), f"{nom} : fréquence {freq}"
        duree = len(x) / freq
        if boucle:
            assert 1.5 <= duree <= 30.0, f"{nom} : boucle de {duree:.2f} s"
        else:
            assert 0.03 <= duree <= 4.0, f"{nom} : son ponctuel de {duree:.2f} s"
        if nom == "sonnerie_fermeture":
            assert 1.6 <= duree <= 2.6, "la sonnerie doit durer environ 2 s"


def test_pas_de_saturation_ni_silence():
    for nom in _tous():
        x, _ = _lire(nom)
        crete = np.max(np.abs(x))
        assert crete < 0.99, f"{nom} : crête {crete:.3f} (saturation)"
        assert crete > 0.5, f"{nom} : niveau trop faible ({crete:.3f})"
        assert np.sum(np.abs(x) > 0.98) == 0, f"{nom} : échantillons écrêtés"
        assert abs(np.mean(x)) < 0.01, f"{nom} : composante continue"


def test_boucles_continues_aux_jonctions():
    for nom, boucle in _tous().items():
        if not boucle:
            continue
        x, freq = _lire(nom)
        pas = np.abs(np.diff(x))
        saut = abs(x[0] - x[-1])
        limite = max(np.percentile(pas, 99.9), 1e-3)
        assert saut <= limite, f"{nom} : saut de {saut:.4f} à la jonction (limite {limite:.4f})"
        # Le niveau juste avant et juste après la jonction doit être semblable.
        k = int(0.05 * freq)
        rapport = np.sqrt(np.mean(x[:k] ** 2)) / (np.sqrt(np.mean(x[-k:] ** 2)) + 1e-9)
        assert 0.4 < rapport < 2.5, f"{nom} : niveau différent de part et d'autre ({rapport:.2f})"
        # Un clic se voit dans les aigus (> 7 kHz) : l'énergie aiguë à la jonction ne doit
        # pas dépasser nettement ce qu'on trouve ailleurs dans le fichier.
        clic = _energie_aigue_jonction(x, freq)
        assert clic < 1.3, f"{nom} : clic probable à la jonction (indice {clic:.2f})"


def _energie_aigue_jonction(x: np.ndarray, freq: int) -> float:
    n = len(x)
    milieu = n // 2
    y = np.roll(x, milieu)                      # la jonction se retrouve au milieu
    spectre = np.fft.rfft(y)
    spectre[np.fft.rfftfreq(n, 1.0 / freq) < 7000] = 0
    aigu = np.fft.irfft(spectre, n)
    e = np.sqrt(np.convolve(aigu * aigu, np.ones(64) / 64, "same"))
    return float(e[milieu - 32:milieu + 32].max() / (np.percentile(e, 99.5) + 1e-12))


def test_sons_ponctuels_sans_clic():
    for nom, boucle in _tous().items():
        if boucle:
            continue
        x, _ = _lire(nom)
        assert abs(x[0]) < 0.01 and abs(x[-1]) < 0.01, f"{nom} : début ou fin non nuls"


def test_manifeste_coherent():
    m = _manifeste()
    for nom, boucle in _tous().items():
        entree = m.get(nom + ".wav")
        assert entree is not None, f"{nom}.wav absent du manifeste"
        assert entree["boucle"] == boucle, f"{nom} : boucle attendue {boucle}"
        x, freq = _lire(nom)
        assert entree["echantillons"] == len(x), f"{nom} : nombre d'échantillons faux"
        assert entree["frequence"] == freq, f"{nom} : fréquence fausse"
        assert -30.0 <= entree["gain_db"] <= 0.0, f"{nom} : gain_db hors bornes"
    assert m["roulement_pneus.wav"]["vitesse_ref_kmh"] == 40
    assert m["moteur_traction.wav"]["vitesse_ref_kmh"] == 40


def test_taille_totale():
    total = sum(p.stat().st_size for p in DOSSIER.glob("*.wav"))
    assert total < TAILLE_MAX, f"total {total / 1048576:.2f} Mio > 6 Mio"


def test_signaux_distincts():
    """Les signaux d'interface ne doivent pas se ressembler (spectres différents)."""
    noms = ["cran", "cran_neutre", "bip_repere", "alerte", "urgence", "radio_bip", "bouton"]
    spectres = {}
    for nom in noms:
        x, _ = _lire(nom)
        s = np.abs(np.fft.rfft(x, 8192))
        bandes = np.add.reduceat(s, np.geomspace(1, 4096, 25).astype(int))
        spectres[nom] = bandes / (np.linalg.norm(bandes) + 1e-12)
    for i, a in enumerate(noms):
        for b in noms[i + 1:]:
            similarite = float(np.dot(spectres[a], spectres[b]))
            assert similarite < 0.95, f"{a} et {b} trop semblables ({similarite:.2f})"


def test_deterministe():
    from generer_tout import rendre
    for nom in ("cran", "joint_rail", "moteur_traction"):
        a, _ = rendre(nom)
        b, _ = rendre(nom)
        x, _ = _lire(nom)
        assert np.array_equal(a, b), f"{nom} : deux rendus différents"
        assert np.array_equal(a.astype(np.float64) / 32768, x), f"{nom} : fichier périmé"


if __name__ == "__main__":
    echecs = 0
    for nom_test, fonction in sorted(globals().items()):
        if nom_test.startswith("test_") and callable(fonction):
            try:
                fonction()
                print(f"OK     {nom_test}")
            except AssertionError as e:
                echecs += 1
                print(f"ÉCHEC  {nom_test} : {e}")
    sys.exit(1 if echecs else 0)
