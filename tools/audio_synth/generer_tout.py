#!/usr/bin/env python3
"""Régénère tous les sons du jeu dans audio/sons/ et le fichier manifest.json.

Usage : python3 tools/audio_synth/generer_tout.py
Déterministe : chaque son a sa propre graine fixe (dérivée de son nom).
"""
import json
import sys
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import sons_interface  # noqa: E402
import sons_mecanique  # noqa: E402
import sons_musique  # noqa: E402
import sons_quai  # noqa: E402
import sons_roulement  # noqa: E402
import sons_traction  # noqa: E402
from commun import FREQ, fondu, normaliser_crete  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
DOSSIER_SONS = RACINE / "audio" / "sons"

SONS = {}
for module in (sons_roulement, sons_traction, sons_mecanique, sons_interface,
               sons_musique, sons_quai):
    SONS.update(module.SONS)


def rendre(nom: str):
    """Calcule un son : renvoie (échantillons int16, métadonnées)."""
    x, meta = SONS[nom]()
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x) if meta["boucle"] else x     # pas de composante continue
    if not meta["boucle"]:
        x = fondu(x, 0.0005, 0.012)                   # début et fin à zéro, sans clic
    x = normaliser_crete(x)
    return np.round(x * 32767).astype("<i2"), meta


def ecrire_wav(chemin: Path, echantillons: np.ndarray) -> None:
    with wave.open(str(chemin), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(FREQ)
        f.writeframes(echantillons.tobytes())


def generer_tout(dossier: Path = DOSSIER_SONS) -> dict:
    dossier.mkdir(parents=True, exist_ok=True)
    manifeste = {}
    for nom in sorted(SONS):
        echantillons, meta = rendre(nom)
        fichier = nom + ".wav"
        ecrire_wav(dossier / fichier, echantillons)
        entree = {"boucle": bool(meta["boucle"]), "gain_db": float(meta["gain_db"])}
        if "vitesse_ref_kmh" in meta:
            entree["vitesse_ref_kmh"] = meta["vitesse_ref_kmh"]
        entree["echantillons"] = int(len(echantillons))
        entree["frequence"] = FREQ
        entree["duree_s"] = round(len(echantillons) / FREQ, 4)
        manifeste[fichier] = entree
        print(f"  {fichier:28s} {entree['duree_s']:6.2f} s  "
              f"{'boucle' if entree['boucle'] else '      '}  {len(echantillons) * 2 / 1024:7.1f} Kio")
    with open(dossier / "manifest.json", "w", encoding="utf-8") as f:
        json.dump(manifeste, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")
    return manifeste


if __name__ == "__main__":
    print(f"Génération des sons dans {DOSSIER_SONS}")
    m = generer_tout()
    total = sum(p.stat().st_size for p in DOSSIER_SONS.glob("*.wav"))
    print(f"{len(m)} fichiers, total {total / 1024 / 1024:.2f} Mio")
