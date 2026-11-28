"""Sons mécaniques ponctuels : fin d'arrêt, joints, portes, avertisseur."""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, env_ad, env_trapeze, filtrer, modes, nb,
                    norm_rms, passe_bande, phase_libre, produit, resonance,
                    rng_pour, temps)


def _souffle(rng, n, bas, haut, enveloppe):
    """Jet d'air comprimé : bruit filtré multiplié par une enveloppe."""
    return norm_rms(filtrer(bruit(n, rng), passe_bande(bas, haut, 2))) * enveloppe


def frein_fin_arret():
    """Dernier grincement des freins au moment de l'arrêt, puis détente d'air."""
    rng = rng_pour("frein_fin_arret")
    n = nb(1.7)
    t = temps(n)
    f = 2150.0 - 230.0 * np.clip(t / 0.7, 0, 1) + 15.0 * bruit_lent(n, rng, 8.0, False)
    ph = phase_libre(f)
    env = env_trapeze(n, 0.0, 0.06, 0.78, 0.25)
    grince = (np.sin(ph) + 0.25 * np.sin(2 * ph)) * env * (0.8 + 0.2 * bruit_lent(n, rng, 15.0, False))
    frotte = _souffle(rng, n, 900, 4000, env * 0.5)
    tassement = modes(n, [(68, 0.12, 1.0), (140, 0.07, 0.4)], debut=0.74)
    air = _souffle(rng, n, 2200, 8500, env_ad(n, 0.03, 0.28, debut=0.8))
    x = 0.8 * grince + 0.25 * frotte + 0.9 * norm_rms(tassement) * 0.5 + 0.35 * air
    return x, {"boucle": False, "gain_db": -7.0}


def joint_rail():
    """Petit choc sourd d'un joint de barre de guidage sous le pneu."""
    rng = rng_pour("joint_rail")
    n = nb(0.25)
    x = modes(n, [(85, 0.05, 1.0), (140, 0.035, 0.6), (410, 0.018, 0.25), (1250, 0.006, 0.12)])
    clic = filtrer(bruit(n, rng), passe_bande(1500, 6000, 2)) * np.exp(-temps(n) / 0.003)
    x = x * (1 - np.exp(-temps(n) / 0.0012))             # attaque arrondie (caoutchouc)
    return x + 0.04 * norm_rms(clic), {"boucle": False, "gain_db": -6.0}


def _glissement(rng, n, debut, fin):
    """Roulement des galets du vantail sur son rail : grave avec un léger grain."""
    env = env_trapeze(n, debut, 0.12, fin, 0.15)
    gronde = filtrer(bruit(n, rng), produit(passe_bande(60, 500, 2), resonance(180, 1.5)))
    grain = 1 + 0.5 * np.sin(DEUX_PI * 31.0 * temps(n))
    return norm_rms(gronde) * grain * env


def portes_ouverture():
    """Ouverture pneumatique : clic d'électrovanne, souffle, glissement, butée amortie."""
    rng = rng_pour("portes_ouverture")
    n = nb(2.0)
    vanne = modes(n, [(2100, 0.004, 1.0), (3300, 0.003, 0.5), (900, 0.01, 0.4)])
    souffle = _souffle(rng, n, 1500, 7500, env_trapeze(n, 0.01, 0.04, 0.55, 0.4))
    glisse = _glissement(rng, n, 0.1, 1.35)
    butee = modes(n, [(110, 0.08, 1.0), (235, 0.05, 0.5), (600, 0.02, 0.2)], debut=1.33)
    detente = _souffle(rng, n, 1000, 5000, env_ad(n, 0.05, 0.15, debut=1.4))
    x = 0.5 * vanne + 0.45 * souffle + 0.5 * glisse + 0.5 * butee + 0.15 * detente
    return x, {"boucle": False, "gain_db": -4.0}


def portes_fermeture():
    """Fermeture : souffle, glissement rapide, puis claquement net des vantaux."""
    rng = rng_pour("portes_fermeture")
    n = nb(1.7)
    vanne = modes(n, [(1900, 0.004, 1.0), (3100, 0.003, 0.5)])
    souffle = _souffle(rng, n, 1500, 7500, env_trapeze(n, 0.01, 0.04, 0.45, 0.3))
    glisse = _glissement(rng, n, 0.06, 0.98)
    claque = modes(n, [(75, 0.12, 1.0), (152, 0.07, 0.7), (262, 0.05, 0.5), (720, 0.02, 0.3),
                       (1800, 0.008, 0.2)], debut=1.0)
    rebond = modes(n, [(160, 0.04, 0.4), (900, 0.01, 0.2)], debut=1.045)
    impact = _souffle(rng, n, 400, 6000, env_ad(n, 0.001, 0.012, debut=1.0))
    detente = _souffle(rng, n, 1500, 6000, env_ad(n, 0.04, 0.12, debut=1.1))
    x = (0.4 * vanne + 0.4 * souffle + 0.5 * glisse + 1.0 * claque + 0.5 * rebond
         + 0.3 * impact + 0.15 * detente)
    return x, {"boucle": False, "gain_db": -3.0}


def klaxon():
    """Avertisseur à deux tons simultanés (tierce mineure), timbre de trompe."""
    rng = rng_pour("klaxon")
    n = nb(1.0)
    t = temps(n)
    attaque = 1 - 0.03 * np.exp(-t / 0.03)                # la note « monte » en démarrant
    x = np.zeros(n)
    for f0 in (311.1, 370.0):
        ph = phase_libre(f0 * attaque * (1 + 0.002 * bruit_lent(n, rng, 6.0, False)))
        for h in range(1, int(9000 / f0)):
            x += np.sin(h * ph) / h
    x = filtrer(x, produit(resonance(720, 1.2), passe_bande(200, 5000, 1)))
    x = np.tanh(1.5 * norm_rms(x)) * env_trapeze(n, 0.0, 0.03, 0.98, 0.09)
    return x, {"boucle": False, "gain_db": -3.0}


SONS = {
    "frein_fin_arret": frein_fin_arret,
    "joint_rail": joint_rail,
    "portes_ouverture": portes_ouverture,
    "portes_fermeture": portes_fermeture,
    "klaxon": klaxon,
}
