#!/usr/bin/env python3
"""Écoute de contrôle « visuelle » : un spectrogramme PNG par son de audio/sons/.

Usage : python3 tools/audio_synth/spectres.py <dossier_de_sortie>
Chaque image montre le spectrogramme (0-20 kHz, échelle -100..0 dB), la forme d'onde et,
pour une boucle, la jonction fin → début au centre (un clic y ferait une ligne verticale).
À regarder : pas de bande de bruit large et uniforme (« tapis »), pas de crête à 0 dBFS,
pas de trait vertical au milieu d'une boucle.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from scipy import signal  # noqa: E402

DOSSIER = Path(__file__).resolve().parents[2] / "audio" / "sons"


def lire(chemin: Path) -> tuple:
    """Décode un WAV ou un OGG en mono flottant (ffmpeg), renvoie (x, fréquence)."""
    sortie = subprocess.run(["ffmpeg", "-v", "error", "-i", str(chemin), "-ac", "1",
                             "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(sortie, dtype="<f4").astype(np.float64), 44100


def dessiner(chemin: Path, sortie: Path, boucle: bool) -> None:
    x, fs = lire(chemin)
    if boucle:
        x = np.roll(x, len(x) // 2)               # la jonction se retrouve au centre
    n = 2048 if len(x) > 8192 else 256
    f, t, z = signal.stft(x, fs, nperseg=n, noverlap=n * 3 // 4)
    db = 20 * np.log10(np.abs(z) + 1e-10)
    db -= db.max()
    fig, ax = plt.subplots(2, 1, figsize=(10, 5.5), gridspec_kw={"height_ratios": [3, 1]})
    ax[0].pcolormesh(t, f / 1000, db, vmin=-100, vmax=0, cmap="magma", shading="auto")
    ax[0].set_ylabel("kHz")
    crete = 20 * np.log10(np.max(np.abs(x)) + 1e-12)
    titre = f"{chemin.name}  crête {crete:.1f} dBFS" + ("  (jonction au centre)" if boucle else "")
    ax[0].set_title(titre)
    ax[1].plot(np.arange(len(x)) / fs, x, lw=0.3)
    ax[1].set_ylim(-1, 1)
    fig.tight_layout()
    fig.savefig(sortie / (chemin.stem + ".png"), dpi=65)
    plt.close(fig)


if __name__ == "__main__":
    cible = Path(sys.argv[1])
    cible.mkdir(parents=True, exist_ok=True)
    manifeste = json.loads((DOSSIER / "manifest.json").read_text(encoding="utf-8"))
    for fichier, info in sorted(manifeste.items()):
        dessiner(DOSSIER / fichier, cible, bool(info["boucle"]))
    print(f"{len(manifeste)} spectrogrammes dans {cible}")
