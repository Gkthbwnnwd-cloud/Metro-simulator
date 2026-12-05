#!/usr/bin/env python3
"""Ajoute un enregistrement du JOUEUR (iPhone) au jeu, dans audio/sons/joueur/.

Usage :
  python3 tools/audio_synth/sons_joueur.py <fichier .mov/.m4a/.wav…> <nom_de_couche>
          [--debut S] [--fin S] [--boucle] [--vitesse KMH] [--description "texte"]

Le nom de couche est soit une couche existante (ex. roulement_pneus_moyen, rame_ext_air_libre,
ambiance_viaduc) — le fichier du joueur la REMPLACE alors —, soit un son prévu pour les
enregistrements du joueur (rame_depart_quai_aerien, rame_arrivee_quai_aerien) : voir
docs/ligne6/ajouter_mes_sons.md. Traitement doux et sans grésillement : 44 100 Hz mono 16 bits,
passe-bande 40 Hz - 11 kHz, fondus (ou boucle en fondu long), crête à -1,5 dBFS.
Le fichier audio/sons/joueur/joueur.json décrit chaque son (le directeur du son le lit).
"""
import argparse
import datetime
import json
import re
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from commun import CRETE_MAX, FREQ, fondu  # noqa: E402
from traitement import adoucir, boucler  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
DOSSIER = RACINE / "audio" / "sons" / "joueur"
INDEX = DOSSIER / "joueur.json"


def decoder(chemin: Path, debut=None, fin=None) -> np.ndarray:
    """Piste audio du fichier (vidéo comprise) en mono flottant à 44 100 Hz."""
    cmd = ["ffmpeg", "-v", "error", "-i", str(chemin), "-vn"]
    if debut is not None:
        cmd += ["-ss", str(debut)]
    if fin is not None:
        cmd += ["-to", str(fin)]
    cmd += ["-af", f"aresample={FREQ}:resampler=soxr:precision=28", "-ac", "1", "-f", "f32le", "-"]
    brut = subprocess.run(cmd, check=True, capture_output=True).stdout
    return np.frombuffer(brut, dtype="<f4").astype(np.float64)


def traiter(x: np.ndarray, boucle: bool) -> np.ndarray:
    x = adoucir(x - np.mean(x), aigu=11000, grave=40)
    if boucle:
        x = boucler(x, max(1.5, len(x) / FREQ - 1.2), 1.0)
    else:
        x = fondu(x, 0.25, 0.5)
    return x * (CRETE_MAX / (np.max(np.abs(x)) + 1e-12))


def ecrire(chemin: Path, x: np.ndarray) -> None:
    with wave.open(str(chemin), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(FREQ)
        f.writeframes(np.round(x * 32767).astype("<i2").tobytes())


def ajouter(source: Path, nom: str, debut=None, fin=None, boucle=False, vitesse=None,
            description="", gain_db=-6.0) -> dict:
    DOSSIER.mkdir(parents=True, exist_ok=True)
    x = traiter(decoder(source, debut, fin), boucle)
    ecrire(DOSSIER / (nom + ".wav"), x)
    index = json.loads(INDEX.read_text(encoding="utf-8")) if INDEX.is_file() else {}
    entree = {"boucle": boucle, "gain_db": gain_db, "canaux": 1, "frequence": FREQ,
              "echantillons": int(len(x)), "duree_s": round(len(x) / FREQ, 3),
              "source": re.sub(r"^[0-9a-f]{8}-", "", source.name), "extrait_s": [debut or 0.0, fin or round(len(x) / FREQ, 2)],
              "description": description, "auteur": "le joueur (enregistrement iPhone)",
              "licence": "enregistrement personnel du joueur, utilisé dans le jeu avec son accord",
              "date_ajout": datetime.date.today().isoformat(),
              "modifications": "mono 44,1 kHz, passe-bande 40 Hz - 11 kHz, "
                               + ("boucle en fondu long" if boucle else "fondus") + ", crête -1,5 dBFS"}
    if vitesse is not None:
        entree["vitesse_ref_kmh"] = vitesse
    index[nom + ".wav"] = entree
    INDEX.write_text(json.dumps(index, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return entree


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("source", type=Path)
    p.add_argument("nom")
    p.add_argument("--debut", type=float)
    p.add_argument("--fin", type=float)
    p.add_argument("--boucle", action="store_true")
    p.add_argument("--vitesse", type=float)
    p.add_argument("--gain", type=float, default=-6.0)
    p.add_argument("--description", default="")
    a = p.parse_args()
    e = ajouter(a.source, a.nom, a.debut, a.fin, a.boucle, a.vitesse, a.description, a.gain)
    print(f"{a.nom}.wav : {e['duree_s']} s ajouté dans {DOSSIER}")
