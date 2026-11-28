#!/usr/bin/env python3
"""Régénère tous les sons du jeu dans audio/sons/, manifest.json et sources_sons.json.

Usage : python3 tools/audio_synth/generer_tout.py
Dépendances : numpy, scipy, ffmpeg (décodage des enregistrements réels, téléchargés
dans data/raw/sons/ s'ils manquent : voir sources_reelles.py).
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
import sons_rame  # noqa: E402
import sons_roulement  # noqa: E402
import sons_traction  # noqa: E402
from commun import FREQ, fondu, normaliser_crete  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
DOSSIER_SONS = RACINE / "audio" / "sons"

SONS = {}
for module in (sons_roulement, sons_traction, sons_mecanique, sons_interface,
               sons_musique, sons_quai, sons_rame):
    SONS.update(module.SONS)


def rendre(nom: str):
    """Calcule un son : renvoie (échantillons int16, métadonnées)."""
    x, meta = SONS[nom]()
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x) if meta["boucle"] else x     # pas de composante continue
    if not meta["boucle"]:
        x = fondu(x, 0.0005, 0.012)                   # début et fin à zéro, sans clic
    x = normaliser_crete(x)
    meta = dict(meta)
    if "niveau_rms_dbfs" in meta:
        # Crête normalisée : on corrige le gain pour que la couche sonne au niveau voulu,
        # quelle que soit sa forme (une variante plus « piquée » n'en paraît pas plus forte).
        rms_db = 20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-12)
        meta["gain_db"] = round(meta["gain_db"] + meta.pop("niveau_rms_dbfs") - rms_db, 2)
    return np.round(x * 32767).astype("<i2"), meta


def ecrire_wav(chemin: Path, echantillons: np.ndarray) -> None:
    with wave.open(str(chemin), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(FREQ)
        f.writeframes(echantillons.tobytes())


def generer_tout(dossier: Path = DOSSIER_SONS) -> dict:
    dossier.mkdir(parents=True, exist_ok=True)
    manifeste, origines = {}, {}
    for nom in sorted(SONS):
        echantillons, meta = rendre(nom)
        fichier = nom + ".wav"
        ecrire_wav(dossier / fichier, echantillons)
        entree = {"boucle": bool(meta["boucle"]), "gain_db": float(meta["gain_db"])}
        for cle in ("vitesse_ref_kmh", "lieu"):
            if cle in meta:
                entree[cle] = meta[cle]
        entree["echantillons"] = int(len(echantillons))
        entree["frequence"] = FREQ
        entree["duree_s"] = round(len(echantillons) / FREQ, 4)
        manifeste[fichier] = entree
        origines[fichier] = _origine(meta)
        print(f"  {fichier:28s} {entree['duree_s']:6.2f} s  "
              f"{'boucle' if entree['boucle'] else '      '}  {len(echantillons) * 2 / 1024:7.1f} Kio")
    with open(dossier / "manifest.json", "w", encoding="utf-8") as f:
        json.dump(manifeste, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")
    with open(dossier / "sources_sons.json", "w", encoding="utf-8") as f:
        json.dump(origines, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")
    ecrire_credits(origines)
    return manifeste


ENTETE_CREDITS = """## Sons

Les sons sont produits par les scripts de `tools/audio_synth/` (`python3 tools/audio_synth/generer_tout.py`,
qui réécrit aussi cette section). La provenance de chaque fichier est détaillée dans
`audio/sons/sources_sons.json` (versionné). Aucune annonce, voix, sonnerie ni jingle RATP / IDFM
n'est utilisé : les annonces enregistrées par-dessus la source ont été effacées (traitement
« anti-voix »), et la sonnerie de fermeture, le carillon et les signaux sont des créations originales.

### Sons tirés d'enregistrements réels

Licences vérifiées sur la page de chaque son le 2026-11-28. Fichiers utilisés : aperçus MP3 de
Freesound (les originaux demandent un compte).

"""


def ecrire_credits(origines: dict, chemin: Path = RACINE / "CREDITS.md") -> None:
    """Réécrit la section « Sons » de CREDITS.md : une ligne par son réel."""
    texte = ENTETE_CREDITS
    for fichier, o in sorted(origines.items()):
        for s in o.get("sources", []):
            a, b = s["extrait_s"]
            texte += (f"- `audio/sons/{fichier}` : « {s['titre']} », {s['auteur']}, {s['url']}, "
                      f"licence {s['licence']} — extrait {a}-{b} s ; modifications : "
                      f"{s['modifications']}\n")
    texte += "\n### Sons créés par synthèse pour le projet (licence CC0)\n\n"
    for fichier, o in sorted(origines.items()):
        if o["type"] == "synthese":
            texte += f"- `audio/sons/{fichier}` : créé par synthèse pour le projet — licence CC0\n"
    actuel = chemin.read_text(encoding="utf-8")
    debut, fin = actuel.index("## Sons"), actuel.index("## Polices")
    chemin.write_text(actuel[:debut] + texte + "\n" + actuel[fin:], encoding="utf-8")


def _origine(meta: dict) -> dict:
    """Provenance d'un fichier pour sources_sons.json (licence toujours renseignée)."""
    sources = meta.get("sources", [])
    if not sources:
        return {"type": "synthese", "licence": "CC0 1.0",
                "auteur": "projet metro-simulator (tools/audio_synth)"}
    return {"type": "enregistrement_traite", "licence": " + ".join(
        sorted({s["licence"] for s in sources})), "sources": sources}


if __name__ == "__main__":
    print(f"Génération des sons dans {DOSSIER_SONS}")
    m = generer_tout()
    total = sum(p.stat().st_size for p in DOSSIER_SONS.glob("*.wav"))
    print(f"{len(m)} fichiers, total {total / 1024 / 1024:.2f} Mio")
