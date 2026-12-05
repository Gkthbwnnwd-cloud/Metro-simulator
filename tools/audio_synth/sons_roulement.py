"""Crissement en courbe serrée (boucle de synthèse, faute d'enregistrement libre).

Le roulement, les freins et les ambiances viennent d'enregistrements réels :
voir sons_rame.py et sons_reels.py. Ici, presque uniquement des raies (pas de « tapis »
de bruit) : le frottement large bande est réduit à un léger grain entre 1,5 et 4 kHz.
"""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, filtrer, modes, nb, norm_rms, passe_bande,
                    phase_bouclable, placer, produit, resonance, rng_pour, temps)


def crissement_courbe():
    """Crissement et grincements en courbe : trois parties, toutes bouclables (4 s).

    - chant aigu des roues de guidage contre la barre (raies 1,9 / 2,64 / 3,37 kHz) qui
      « accroche » par à-coups (collé-glissé : bouffées de 0,2 à 0,8 s, hauteur qui glisse) ;
    - frottement du pneu porteur qui ripe sur la piste (bande 350-1 400 Hz, rugueux : battu à
      28 Hz), la partie grave et « caoutchouc » ;
    - petits claquements du frotteur contre la barre de guidage.
    Le directeur règle le volume (rayon, vitesse excédentaire) et la hauteur (plus aigu quand
    la rame va trop vite). Pas de tapis de bruit large bande (pas de grésillement)."""
    rng = rng_pour("crissement_courbe")
    n = nb(4.0)
    t = temps(n)
    x = np.zeros(n)
    # À-coups du collé-glissé : enveloppe lente seuillée (bouclable).
    accroche = np.clip(1.6 * bruit_lent(n, rng, 2.2) + 0.5, 0.0, 1.0) ** 1.5
    glisse = 1 + 0.012 * bruit_lent(n, rng, 1.2) + 0.006 * np.sin(DEUX_PI * t / 2.0)
    for f0, a in [(1890.0, 1.0), (2640.0, 0.55), (3370.0, 0.3)]:
        amp = np.clip(0.6 + 0.5 * bruit_lent(n, rng, 2.0), 0.05, None)
        x += a * amp * np.sin(phase_bouclable(f0 * glisse))
    chant = norm_rms(x) * (0.25 + 0.75 * accroche)
    ripe = filtrer(bruit(n, rng), produit(passe_bande(350, 1400, 2), resonance(620, 1.5, 1.0)),
                   circulaire=True)
    ripe *= 1 + 0.5 * np.sin(DEUX_PI * 28.0 * t)
    claque = np.zeros(n)
    coup = modes(nb(0.06), [(1150, 0.008, 1.0), (2050, 0.005, 0.6)])
    for _ in range(10):
        placer(claque, coup, float(rng.uniform(0, 4.0)), float(rng.uniform(0.3, 1.0)))
    friction = filtrer(bruit(n, rng), produit(passe_bande(1500, 4000, 2), resonance(2400, 2.5)),
                       circulaire=True)
    y = chant + 0.55 * norm_rms(ripe) + 0.3 * norm_rms(claque) + 0.08 * norm_rms(friction)
    return y, {"boucle": True, "gain_db": -10.0, "niveau_rms_dbfs": -11.0}


def vent_tunnel():
    """Souffle du tunnel à grande vitesse : air poussé par la rame, grave et rugueux,
    avec des rafales lentes (boucle sans couture, filtrage circulaire)."""
    rng = rng_pour("vent_tunnel")
    n = nb(8.0)
    grave = filtrer(bruit(n, rng), produit(passe_bande(60, 700, 2), resonance(140, 1.2, 1.5)),
                    circulaire=True)
    sifflement = filtrer(bruit(n, rng), passe_bande(900, 2600, 2), circulaire=True)
    rafales = np.clip(0.75 + 0.35 * bruit_lent(n, rng, 0.6), 0.3, None)
    x = rafales * (norm_rms(grave) + 0.25 * norm_rms(sifflement))
    return x, {"boucle": True, "gain_db": -8.0, "niveau_rms_dbfs": -18.0}


SONS = {"crissement_courbe": crissement_courbe, "vent_tunnel": vent_tunnel}
