#!/usr/bin/env python3
"""Sons de la manœuvre des aiguilles (agent AIGUILLES), recréés par synthèse — licence CC0.

Usage : python3 tools/audio_synth/sons_levier_aiguille.py
Écrit dans audio/sons/aiguilles/ (sous-dossier : le manifeste de audio/sons/ ne change pas) :
- moteur_aiguille.wav : moteur électrique d'aiguille commandé par le PCC (≈ 4 s, comme
  Aiguilles.DUREE_MANOEUVRE) : déclic du relais, ronronnement du moteur et du réducteur,
  frottement des lames sur les coussinets, choc de fin de course et verrouillage ;
- verrou_aiguille.wav : verrou / cale de sécurité posé ou retiré (claquement métallique) ;
- levier_aiguille.wav : levier de manœuvre à main (cliquet, effort, butée) ;
- lames_aiguille.wav : lames qui glissent sur les coussinets et viennent contre le rail.
Aucun son officiel ni enregistrement protégé : tout est calculé ici (modes amortis, bruit
filtré). Inspiration : sons d'aiguillages d'OpenBVE et de Metrostroi (moteur, verrou),
écoutés pour l'idée seulement, rien n'est copié.
Le fichier audio/sons/aiguilles/aiguilles.json décrit chaque son (licence, durée).
"""
import json
import sys
import wave
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
from commun import (CRETE_MAX, FREQ, DEUX_PI, bruit, env_ad, env_trapeze, filtrer,  # noqa: E402
                    fondu, modes, nb, norm_rms, passe_bande, placer, resonance, rng_pour,
                    somme, temps)

DOSSIER = ICI.parents[1] / "audio" / "sons" / "aiguilles"


def _choc_metal(rng, n, debut, force=1.0, grave=1.0):
    """Choc acier contre acier : quelques modes aigus amortis + bruit bref."""
    x = modes(n, [(820 * grave, 0.05, 1.0), (1930 * grave, 0.03, 0.55), (3410 * grave, 0.018, 0.3),
                  (5200 * grave, 0.01, 0.15), (160, 0.06, 0.6)], debut)
    clic = filtrer(bruit(n, rng), passe_bande(1800, 9000, 2)) * env_ad(n, 0.0005, 0.004, debut)
    return force * (x + 0.25 * norm_rms(clic, 0.3))


def moteur_aiguille():
    rng = rng_pour("moteur_aiguille")
    duree = 4.2
    n = nb(duree)
    t = temps(n)
    x = np.zeros(n)
    x += 0.5 * _choc_metal(rng, n, 0.02, 0.4, 1.4)                # relais / embrayage
    env = env_trapeze(n, 0.12, 0.35, 3.55, 0.25)
    f = 92.0 + 6.0 * np.clip((t - 0.12) / 0.4, 0, 1)                 # le moteur prend sa vitesse
    phase = DEUX_PI * np.cumsum(f) / FREQ
    moteur = (np.sin(phase) + 0.45 * np.sin(2 * phase) + 0.25 * np.sin(3 * phase + 0.3)
              + 0.12 * np.sin(7 * phase))
    reducteur = 0.18 * np.sin(DEUX_PI * 640 * t + 0.4 * np.sin(DEUX_PI * 11 * t))
    frottement = filtrer(bruit(n, rng), somme(passe_bande(600, 3500, 2), resonance(1250, 6, 0.6)))
    frottement = norm_rms(frottement, 0.22) * (0.7 + 0.3 * np.sin(DEUX_PI * 2.3 * t) ** 2)
    x += env * (0.55 * moteur + reducteur + frottement)
    x += _choc_metal(rng, n, 3.62, 1.0, 0.9)                         # lame contre le rail
    x += 0.7 * _choc_metal(rng, n, 3.78, 0.8, 1.25)                  # verrouillage
    x = filtrer(x, passe_bande(45, 9000, 2))
    return x, {"description": "Moteur électrique d'aiguille commandé à distance (relais, moteur, lames, verrouillage)"}


def verrou_aiguille():
    rng = rng_pour("verrou_aiguille")
    n = nb(0.7)
    x = _choc_metal(rng, n, 0.01, 0.6, 1.1)
    x += _choc_metal(rng, n, 0.09, 1.0, 0.85)
    x += 0.3 * filtrer(bruit(n, rng), passe_bande(2500, 7000, 2)) * env_ad(n, 0.002, 0.03, 0.12)
    x = filtrer(x, passe_bande(70, 10000, 2))
    return x, {"description": "Verrou et cale d'aiguille posés ou retirés (claquement d'acier)"}


def levier_aiguille():
    rng = rng_pour("levier_aiguille")
    n = nb(1.6)
    x = np.zeros(n)
    for i, p in enumerate(np.linspace(0.05, 0.95, 9)):                # cliquet du levier
        c = modes(nb(0.06), [(2600 + 90 * i, 0.006, 1.0), (4700, 0.003, 0.4)])
        placer(x, 0.35 * c, float(p), circulaire=False)
    effort = filtrer(bruit(n, rng), somme(passe_bande(180, 1200, 2), resonance(420, 4, 0.5)))
    x += norm_rms(effort, 0.12) * env_trapeze(n, 0.03, 0.2, 1.0, 0.15)  # grincement de l'axe
    x += _choc_metal(rng, n, 1.05, 1.0, 0.7)                          # butée de fin de course
    x = filtrer(x, passe_bande(60, 10000, 2))
    return x, {"description": "Levier de manœuvre à main : cliquet, effort sur l'axe, butée"}


def lames_aiguille():
    rng = rng_pour("lames_aiguille")
    duree = 2.6
    n = nb(duree)
    t = temps(n)
    glisse = filtrer(bruit(n, rng), somme(passe_bande(300, 4000, 2), resonance(900, 5, 0.8),
                                          resonance(2300, 8, 0.5)))
    rugueux = 1.0 + 0.35 * np.sign(np.sin(DEUX_PI * 17 * t)) * np.exp(-((t - 1.0) ** 2))
    x = norm_rms(glisse, 0.3) * env_trapeze(n, 0.05, 0.3, 2.05, 0.25) * rugueux
    x += _choc_metal(rng, n, 2.1, 1.0, 0.8)                           # lame plaquée contre le rail
    x = filtrer(x, passe_bande(80, 9500, 2))
    return x, {"description": "Lames d'aiguille qui glissent sur les coussinets puis viennent contre le rail"}


SONS = {"moteur_aiguille": moteur_aiguille, "verrou_aiguille": verrou_aiguille,
        "levier_aiguille": levier_aiguille, "lames_aiguille": lames_aiguille}


def rendre(nom):
    x, meta = SONS[nom]()
    x = fondu(np.asarray(x, dtype=np.float64), 0.0005, 0.02)
    x = x * (CRETE_MAX / (np.max(np.abs(x)) + 1e-12))
    return np.round(x * 32767).astype("<i2"), meta


def generer(dossier: Path = DOSSIER) -> dict:
    np.seterr(over="ignore")  # env_ad : exp masquée avant le début du son
    dossier.mkdir(parents=True, exist_ok=True)
    manifeste = {}
    for nom in sorted(SONS):
        e, meta = rendre(nom)
        with wave.open(str(dossier / f"{nom}.wav"), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(FREQ)
            f.writeframes(e.tobytes())
        manifeste[f"{nom}.wav"] = {"boucle": False, "duree_s": round(len(e) / FREQ, 3),
                                   "description": meta["description"],
                                   "licence": "CC0 1.0", "auteur": "créé par synthèse pour le projet",
                                   "script": "tools/audio_synth/sons_levier_aiguille.py"}
    (dossier / "aiguilles.json").write_text(json.dumps(manifeste, ensure_ascii=False, indent=2,
                                                       sort_keys=True) + "\n", encoding="utf-8")
    return manifeste


if __name__ == "__main__":
    for k, v in generer().items():
        print(f"{k} : {v['duree_s']} s")
