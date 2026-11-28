"""Enregistrements réels libres utilisés pour les sons de la rame (MP89, pneus).

Les fichiers bruts vont dans data/raw/sons/ (ignoré par git) avec sources.json
(URL, auteur, licence, date). Ils sont téléchargés automatiquement s'ils manquent.

Licences vérifiées sur la page de chaque son le 2026-11-28. Sans compte Freesound,
seuls les aperçus MP3 (≈ 128 kbit/s) sont téléchargeables : on les utilise pour
l'instant ; les aigus au-dessus de ~11 kHz sont de toute façon coupés à 22 050 Hz.
"""
import json
import shutil
import subprocess
import urllib.request
from pathlib import Path

import numpy as np

RACINE = Path(__file__).resolve().parents[2]
DOSSIER_BRUT = RACINE / "data" / "raw" / "sons"
DATE_CONSULTATION = "2026-11-28"
AGENT = "Mozilla/5.0 (compatible; metro-simulator-audio)"

# id -> description. « utilise » : employé par sons_rame.py (les autres sont des
# pistes notées pour plus tard : rames croisées, quais, ligne 1).
SOURCES = {
    "fs_141591": {
        "titre": "Paris Métro Line 14 ride between two stations (I)",
        "auteur": "Mxsmanic (Freesound)",
        "page": "https://freesound.org/people/Mxsmanic/sounds/141591/",
        "fichier": "https://cdn.freesound.org/previews/141/141591_630368-hq.mp3",
        "licence": "CC0 1.0",
        "licence_url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "materiel": "MP 89 CA (pneus), intérieur de la voiture, Zoom H4n",
        "format": "aperçu MP3 Freesound (original 96 kHz / 24 bits non téléchargé)",
        "utilise": True,
    },
    "fs_141592": {
        "titre": "Paris Métro Line 14 ride between two stations (II)",
        "auteur": "Mxsmanic (Freesound)",
        "page": "https://freesound.org/people/Mxsmanic/sounds/141592/",
        "fichier": "https://cdn.freesound.org/previews/141/141592_630368-hq.mp3",
        "licence": "CC0 1.0",
        "licence_url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "materiel": "MP 89 CA (pneus) ; voyageurs bavards : non utilisé",
        "format": "aperçu MP3 Freesound",
        "utilise": False,
    },
    "fs_264758": {
        "titre": "Parisian Metro (ligne 1, Nation)",
        "auteur": "Vurca (Freesound)",
        "page": "https://freesound.org/people/Vurca/sounds/264758/",
        "fichier": "https://cdn.freesound.org/previews/264/264758_3200265-hq.mp3",
        "licence": "CC0 1.0",
        "licence_url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "materiel": "ligne 1 (MP 89 CC / MP 05), quai : piste pour l'étape C",
        "format": "aperçu MP3 Freesound",
        "utilise": False,
    },
    "bsb_3595": {
        "titre": "Subway underpass #1 (métro aérien à Bercy)",
        "auteur": "Joseph Sardin & Axeline T. (BigSoundBank)",
        "page": "https://bigsoundbank.com/subway-underpass-1-s3595.html",
        "fichier": "https://bigsoundbank.com/UPLOAD/flac/3595.flac",
        "licence": "CC0 1.0",
        "licence_url": "https://bigsoundbank.com/licenses.html",
        "materiel": "ligne 6 (MP 73, pneus) en viaduc, vue de l'extérieur : piste pour l'étape C",
        "format": "FLAC 48 kHz / 24 bits",
        "utilise": False,
    },
}

_cache: dict = {}


def telecharger(ident: str) -> Path:
    """Télécharge un enregistrement s'il manque, met à jour sources.json, renvoie son chemin."""
    info = SOURCES[ident]
    extension = Path(info["fichier"]).suffix
    chemin = DOSSIER_BRUT / (ident + extension)
    if not chemin.is_file() or chemin.stat().st_size == 0:
        DOSSIER_BRUT.mkdir(parents=True, exist_ok=True)
        requete = urllib.request.Request(info["fichier"], headers={"User-Agent": AGENT})
        with urllib.request.urlopen(requete, timeout=300) as rep, open(chemin, "wb") as f:
            shutil.copyfileobj(rep, f)
    ecrire_sources_json()
    return chemin


def ecrire_sources_json() -> None:
    """Liste des fichiers bruts présents (data/raw/sons/sources.json, non versionné)."""
    liste = {}
    for ident, info in SOURCES.items():
        fichiers = list(DOSSIER_BRUT.glob(ident + ".*"))
        if fichiers:
            liste[fichiers[0].name] = {**info, "date": DATE_CONSULTATION}
    DOSSIER_BRUT.mkdir(parents=True, exist_ok=True)
    with open(DOSSIER_BRUT / "sources.json", "w", encoding="utf-8") as f:
        json.dump(liste, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")


def charger(ident: str, freq: int) -> np.ndarray:
    """Décode l'enregistrement en mono flottant à la fréquence voulue (ffmpeg)."""
    cle = (ident, freq)
    if cle not in _cache:
        chemin = telecharger(ident)
        sortie = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(chemin), "-ac", "1", "-ar", str(freq),
             "-f", "f32le", "-"], check=True, capture_output=True).stdout
        _cache[cle] = np.frombuffer(sortie, dtype="<f4").astype(np.float64)
    return _cache[cle]


def reference(ident: str, debut: float, fin: float, modifications: str) -> dict:
    """Entrée de sources_sons.json décrivant l'extrait utilisé et son traitement."""
    info = SOURCES[ident]
    return {"titre": info["titre"], "auteur": info["auteur"], "url": info["page"],
            "licence": info["licence"], "licence_url": info["licence_url"],
            "extrait_s": [debut, fin], "format_source": info["format"],
            "modifications": modifications}


if __name__ == "__main__":
    for nom in SOURCES:
        print(nom, telecharger(nom))
