"""Crissement en courbe serrée et souffle du tunnel : VRAIS enregistrements (12/2026).

Avant décembre 2026, ces deux boucles étaient de synthèse ; le joueur a demandé de vrais sons
partout où c'est possible (recherche : docs/ligne6/recherche_son.md § 7).

Le roulement, les freins et les ambiances viennent aussi d'enregistrements réels :
voir sons_rame.py et sons_reels.py.
"""
from commun import filtrer, passe_bande
from sons_rame import _couche
from sources_reelles import charger, reference
from traitement import adoucir, boucler, extrait


CRISSEMENT = ("fs_807112", 2.9, 6.45)   # chant stable 1,57 / 2,81 kHz (+ harmonique 5,6 kHz)


def crissement_courbe():
    """VRAI crissement de roues dans une courbe serrée de tunnel : rame de la MBTA Green Line
    à Boston « qui crisse en prenant un virage » (Freesound 807112, CC0). Analyse : raies
    stables 1,57 et 2,81 kHz (crissement de roue typique), aucune voix ni annonce, aucun
    écrêtage. Gardé : 2,9-6,45 s (chant le plus régulier), bande 600-4 800 Hz (le roulement
    grave est déjà ailleurs ; pas d'aigus au-delà de la bande d'un téléphone), boucle de 2,8 s
    en fondu. Le directeur règle le volume (rayon, vitesse, survitesse) et la hauteur."""
    ident, a, b = CRISSEMENT
    x = adoucir(extrait(charger(ident, 44100), a, b), aigu=4800, grave=600)
    x = filtrer(x, passe_bande(600, 4800, 4))
    y = boucler(x, 2.8, 0.6)
    return y, {"boucle": True, "gain_db": -10.0, "niveau_rms_dbfs": -11.0, "frequence": 32000,
               "sources": [reference(ident, a, b, "chant de crissement le plus régulier, mono, "
                                     "passe-bande 600-4 800 Hz, boucle en fondu de 0,6 s")]}


def vent_tunnel():
    """Souffle et grondement de l'air dans le tunnel à grande vitesse : la bande grave
    (60-900 Hz) du VRAI roulement le plus rapide de la MP 89 CA en tunnel (Freesound 141591,
    ≈ 57 km/h), nettoyée et rendue à vitesse constante, boucle de 8 s."""
    x, meta = _couche("rapide", (60, 900), 8.0, -18.0)
    meta = dict(meta)
    meta["gain_db"] = -8.0
    meta["sources"] = [dict(s, modifications=s["modifications"] + " ; seulement le grondement "
                            "de l'air et du tunnel (60-900 Hz)") for s in meta["sources"]]
    return x, meta


SONS = {"crissement_courbe": crissement_courbe, "vent_tunnel": vent_tunnel}
