"""Sons réels hors traction : portes, avertisseur, manipulateur, ambiances de lieu.

Toutes les sources sont CC0 (voir catalogue_sources.py, pages vérifiées le 2026-11-28).
- portes : rame parisienne récente (BigSoundBank 3042). La sonnerie de fermeture enregistrée
  par-dessus (≈ 1 924 Hz et harmoniques) est retirée par encoches : le jeu joue sa propre
  sonnerie, composée pour lui (sons_musique.py).
- klaxon : avertisseur pneumatique de train à deux tons (BigSoundBank 277).
- cran / cran_neutre : vrais clics d'interrupteurs mécaniques (BigSoundBank 26 et 3061).
- ambiances STÉRÉO (OGG) : quai = brouhaha réel d'une foule (aucune annonce) dans une
  voûte de station pré-calculée ; tunnel = souffle d'une voiture en tunnel (raies retirées)
  avec écho de tunnel ; viaduc = rue de Paris + vent, sec et ouvert.
- rame_croisee_viaduc : vraie rame de la ligne 6 sur le viaduc de Bercy (mono, étape C).
"""
import numpy as np

from commun import (convoluer_circulaire, filtrer, fondu, norm_rms, passe_bande, produit,
                    resonance, rng_pour, somme)
from lieux import par_canal, ri_station, ri_tunnel
from sources_reelles import charger, reference
from traitement import adoucir, boucler, coupe_raies, debruiter, extrait, partie_tonale

SONNERIE_ENREGISTREE = [1924.0 * k for k in range(1, 6)]


def _x(ident, debut=None, fin=None, stereo=False):
    x = charger(ident, 44100, stereo)
    return x if debut is None else extrait(x, debut, fin)


def _ponctuel(x, entree, sortie, gain_db, sources):
    return fondu(x - np.mean(x), entree, sortie), {"boucle": False, "gain_db": gain_db,
                                                    "sources": sources}


def portes_ouverture():
    x = adoucir(debruiter(_x("bsb_3042", 28.85, 31.4), plancher_db=-10), aigu=12000, grave=50)
    return _ponctuel(x, 0.01, 0.3, -4.0, [reference(
        "bsb_3042", 28.85, 31.4, "souffle réduit au-dessus de 3 kHz, passe-haut 50 Hz, fondus")])


def portes_fermeture():
    x = coupe_raies(_x("bsb_3042", 45.0, 46.75), SONNERIE_ENREGISTREE, 70.0)
    x = adoucir(debruiter(x, plancher_db=-10), aigu=12000, grave=50)
    return _ponctuel(x, 0.02, 0.35, -3.0, [reference(
        "bsb_3042", 45.0, 46.75, "sonnerie d'origine retirée (encoches 1 924 Hz et harmoniques), "
        "souffle réduit, passe-haut 50 Hz, fondus")])


def klaxon():
    x = adoucir(_x("bsb_0277"), aigu=10000, grave=80)
    return _ponctuel(x, 0.005, 0.2, -3.0, [reference(
        "bsb_0277", 0.0, 1.83, "passe-bande doux 80-10 000 Hz, fondus")])


def cran():
    x = adoucir(_x("bsb_0026", 0.30, 0.42), aigu=14000, grave=150)
    return _ponctuel(x, 0.001, 0.04, -4.0, [reference(
        "bsb_0026", 0.30, 0.42, "un clic isolé, passe-bande 150-14 000 Hz (bande parasite "
        "du MP3 vers 19 kHz retirée), fondus")])


def cran_neutre():
    x = adoucir(_x("bsb_3061", 0.0, 0.30), aigu=12000, grave=80)
    return _ponctuel(x, 0.001, 0.12, -4.0, [reference(
        "bsb_3061", 0.0, 0.30, "attaque du clic seule (traîne coupée), passe-bande 80-12 000 Hz")])


def rame_croisee_viaduc():
    x = adoucir(_x("bsb_3596"), aigu=12000, grave=35)
    return _ponctuel(x, 0.3, 1.0, -4.0, [reference(
        "bsb_3596", 0.0, 8.53, "mono, passe-bande 35-12 000 Hz, fondus")])


# ------------------------------------------------------------------ ambiances (stéréo)

def _reverb(x, nom, ri_de, part):
    """Réverbération pré-calculée, différente sur chaque canal (largeur stéréo)."""
    canaux = []
    for c in range(2):
        ri = ri_de(rng_pour(f"{nom}_{c}"))
        canaux.append(convoluer_circulaire(x[:, c], ri))
    mouille = np.stack(canaux, axis=1)
    return norm_rms(x) * (1 - part) + norm_rms(mouille) * part


def ambiance_quai():
    sec = par_canal(adoucir, _x("bsb_3515", 20.0, 46.0, True), 6000.0, 90.0)
    x = boucler(sec, 24.0, 1.5)
    voute = produit(passe_bande(80, 6000, 1), somme(lambda f: 0.6 + 0 * f,
                                                    resonance(320, 2.0, 0.6)))
    x = par_canal(filtrer, _reverb(x, "ambiance_quai", ri_station, 0.75), voute, True)
    return x, {"boucle": True, "gain_db": -12.0, "niveau_rms_dbfs": -22.0, "stereo": True,
               "sources": [reference("bsb_3515", 20.0, 46.0, "passe-bande doux 90-6 000 Hz, "
                                     "boucle 24 s, voûte de station pré-calculée (75 %)")]}


def ambiance_tunnel():
    sec = _x("bsb_3042", 62.0, 88.0, True)
    sec = par_canal(lambda c: adoucir(c - partie_tonale(c, 80, 3000, 5.0), 1800.0, 30.0), sec)
    x = _reverb(boucler(sec, 24.0, 1.5), "ambiance_tunnel", ri_tunnel, 0.6)
    return x, {"boucle": True, "gain_db": -10.0, "niveau_rms_dbfs": -20.0, "stereo": True,
               "sources": [reference("bsb_3042", 62.0, 88.0, "raies du moteur retirées (seul "
                                     "le souffle reste), passe-bas doux 1 800 Hz, boucle 24 s, "
                                     "écho de tunnel pré-calculé")]}


def ambiance_viaduc():
    ville = par_canal(adoucir, _x("bsb_1713", 55.0, 81.0, True), 11000.0, 60.0)
    vent = par_canal(adoucir, _x("bsb_1714", 20.0, 46.0, True), 2500.0, 40.0)
    x = boucler(norm_rms(ville) + 0.45 * norm_rms(vent), 24.0, 1.5)
    return x, {"boucle": True, "gain_db": -10.0, "niveau_rms_dbfs": -21.0, "stereo": True,
               "sources": [reference("bsb_1713", 55.0, 81.0, "passe-bande doux 60-11 000 Hz, "
                                     "mêlé au vent, boucle 24 s, aucun écho (air libre)"),
                           reference("bsb_1714", 20.0, 46.0, "vent, passe-bas doux 2 500 Hz, "
                                     "-7 dB sous la ville")]}


SONS = {"portes_ouverture": portes_ouverture, "portes_fermeture": portes_fermeture,
        "klaxon": klaxon, "cran": cran, "cran_neutre": cran_neutre,
        "rame_croisee_viaduc": rame_croisee_viaduc, "ambiance_quai": ambiance_quai,
        "ambiance_tunnel": ambiance_tunnel, "ambiance_viaduc": ambiance_viaduc}
