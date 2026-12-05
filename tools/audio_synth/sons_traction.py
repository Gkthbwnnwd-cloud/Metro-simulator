"""Compresseur d'air : VRAI enregistrement (12/2026, demande du joueur : de vrais sons partout
où c'est possible).

Aucun enregistrement libre du compresseur d'une MP 89 n'a été trouvé ; on prend le plus proche
trouvé sous licence libre : un compresseur d'air sous la caisse d'un train pendulaire,
enregistré de l'extérieur (Freesound 349145, Yoyodaman234, CC0). Analyse : régime stable de
3 à 30 s, raies de machine et battement régulier, aucune voix, aucun écrêtage. Entendu de la
cabine, à travers le plancher : passe-bas doux 2 500 Hz.
Les moteurs et onduleurs viennent d'un enregistrement réel de MP 89 : voir sons_rame.py.
"""
from commun import filtrer, passe_bande
from sources_reelles import charger, reference
from traitement import adoucir, boucler, debruiter, extrait

COMPRESSEUR = ("fs_349145", 6.0, 28.0)


def compresseur():
    ident, a, b = COMPRESSEUR
    x = adoucir(debruiter(extrait(charger(ident, 44100), a, b)), aigu=2500, grave=40)
    x = filtrer(x, passe_bande(40, 4000, 4))
    y = boucler(x, 6.0, 1.0)
    return y, {"boucle": True, "gain_db": -12.0, "niveau_rms_dbfs": -24.0, "frequence": 32000,
               "sources": [reference(ident, a, b, "régime stable, mono, souffle réduit, passe-bas "
                                     "doux 2 500 Hz (entendu à travers le plancher), boucle de "
                                     "6 s en fondu long")]}


SONS = {"compresseur": compresseur}
