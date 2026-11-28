"""Téléchargement et décodage des enregistrements réels (catalogue : catalogue_sources.py).

Les fichiers bruts vont dans data/raw/sons/ (ignoré par git) avec sources.json
(URL, auteur, licence, date). Ils sont téléchargés automatiquement s'ils manquent.
Décodage par ffmpeg en flottant, rééchantillonnage de qualité (soxr, 28 bits) vers 44 100 Hz :
aucune perte avant le traitement.
"""
import json
import shutil
import subprocess
import urllib.request
from pathlib import Path

import numpy as np

from catalogue_sources import SOURCES

RACINE = Path(__file__).resolve().parents[2]
DOSSIER_BRUT = RACINE / "data" / "raw" / "sons"
DATE_CONSULTATION = "2026-11-28"
AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"

_cache: dict = {}


def telecharger(ident: str) -> Path:
    """Télécharge un enregistrement s'il manque, met à jour sources.json, renvoie son chemin."""
    info = SOURCES[ident]
    extension = Path(info["fichier"]).suffix
    chemin = DOSSIER_BRUT / (ident + extension)
    if not chemin.is_file() or chemin.stat().st_size < 10000:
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
        fichiers = [p for p in DOSSIER_BRUT.glob(ident + ".*") if p.suffix != ".json"]
        if fichiers:
            liste[fichiers[0].name] = {**info, "date": DATE_CONSULTATION}
    DOSSIER_BRUT.mkdir(parents=True, exist_ok=True)
    with open(DOSSIER_BRUT / "sources.json", "w", encoding="utf-8") as f:
        json.dump(liste, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")


def charger(ident: str, freq: int, stereo: bool = False) -> np.ndarray:
    """Décode l'enregistrement en flottant à la fréquence voulue.

    Mono : tableau (n,). Stéréo : tableau (n, 2) (une source mono est dupliquée).
    """
    cle = (ident, freq, stereo)
    if cle not in _cache:
        chemin = telecharger(ident)
        canaux = "2" if stereo else "1"
        sortie = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(chemin), "-af",
             f"aresample={freq}:resampler=soxr:precision=28", "-ac", canaux,
             "-f", "f32le", "-"], check=True, capture_output=True).stdout
        x = np.frombuffer(sortie, dtype="<f4").astype(np.float64)
        _cache[cle] = x.reshape(-1, 2) if stereo else x
    return _cache[cle]


def reference(ident: str, debut: float, fin: float, modifications: str) -> dict:
    """Entrée de sources_sons.json décrivant l'extrait utilisé et son traitement."""
    info = SOURCES[ident]
    return {"titre": info["titre"], "auteur": info["auteur"], "url": info["page"],
            "licence": info["licence"], "licence_url": info["licence_url"],
            "materiel": info["materiel"], "extrait_s": [debut, fin],
            "format_source": info["format"], "modifications": modifications}


if __name__ == "__main__":
    for nom in SOURCES:
        print(nom, telecharger(nom))
