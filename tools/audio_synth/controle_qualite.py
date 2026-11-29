"""Mesures de propreté d'un son (utilisées par test_sons.py et pour le diagnostic).

- crete_vraie_dbfs : crête après suréchantillonnage ×4 (les crêtes entre échantillons
  saturent aussi les convertisseurs) ;
- aigus_db : part de l'énergie au-dessus de 9 kHz (souffle, « grésillement ») ;
- rapport_signal_bruit_db : niveau du train (60-4 000 Hz) moins le « tapis » de bruit
  permanent dans les aigus (5-16 kHz, 20e centile des trames de 46 ms) ;
- infra_grave_db : part de l'énergie sous 30 Hz (« grognement » des petits haut-parleurs) ;
- saut_jonction : rapport entre le saut fin → début d'une boucle et les sauts ordinaires.
"""
import subprocess
from pathlib import Path

import numpy as np
from scipy import signal


def lire(chemin: Path):
    """Décode WAV ou OGG (ffmpeg) : renvoie (x (n, canaux), fréquence)."""
    sonde = subprocess.run(["ffprobe", "-v", "error", "-show_entries",
                            "stream=sample_rate,channels", "-of", "csv=p=0", str(chemin)],
                           check=True, capture_output=True, text=True).stdout.split(",")
    freq, canaux = int(sonde[0]), int(sonde[1])
    brut = subprocess.run(["ffmpeg", "-v", "error", "-i", str(chemin), "-f", "f32le", "-"],
                          check=True, capture_output=True).stdout
    return np.frombuffer(brut, dtype="<f4").astype(np.float64).reshape(-1, canaux), freq


def crete_vraie_dbfs(x: np.ndarray) -> float:
    sur = signal.resample_poly(x, 4, 1, axis=0)
    return float(20 * np.log10(np.max(np.abs(sur)) + 1e-12))


def _spectre(x, freq):
    mono = x.mean(axis=1) if x.ndim == 2 else x
    n = min(8192, len(mono))
    return signal.welch(mono, freq, nperseg=n)


def aigus_db(x: np.ndarray, freq: int, seuil: float = 9000.0) -> float:
    f, p = _spectre(x, freq)
    return float(10 * np.log10(p[f >= seuil].sum() / (p.sum() + 1e-30) + 1e-30))


def infra_grave_db(x: np.ndarray, freq: int) -> float:
    f, p = _spectre(x, freq)
    return float(10 * np.log10(p[f < 30].sum() / (p.sum() + 1e-30) + 1e-30))


def rapport_signal_bruit_db(x: np.ndarray, freq: int) -> float:
    mono = x.mean(axis=1) if x.ndim == 2 else x
    n = 2048
    f, _, z = signal.stft(mono, freq, nperseg=n, noverlap=n // 2)
    e = np.abs(z) ** 2
    utile = e[(f >= 60) & (f <= 4000)].sum(axis=0)
    tapis = e[(f >= 5000) & (f <= 16000)].sum(axis=0)
    return float(10 * np.log10(np.mean(utile) / (np.percentile(tapis, 20) + 1e-30)))


def saut_jonction(x: np.ndarray) -> float:
    """Saut fin → début rapporté au 99,9e centile des sauts entre échantillons voisins."""
    mono = x.mean(axis=1) if x.ndim == 2 else x
    limite = max(np.percentile(np.abs(np.diff(mono)), 99.9), 1e-4)
    return float(abs(mono[0] - mono[-1]) / limite)


def clic_jonction(x: np.ndarray, freq: int) -> float:
    """Énergie aiguë (> 7 kHz) à la jonction, rapportée à son 99,5e centile ailleurs."""
    mono = x.mean(axis=1) if x.ndim == 2 else x
    n = len(mono)
    y = np.roll(mono, n // 2)                   # la jonction se retrouve au milieu
    spectre = np.fft.rfft(y)
    spectre[np.fft.rfftfreq(n, 1.0 / freq) < 7000] = 0
    aigu = np.fft.irfft(spectre, n)
    e = np.sqrt(np.convolve(aigu * aigu, np.ones(64) / 64, "same"))
    milieu = n // 2
    return float(e[milieu - 32:milieu + 32].max() / (np.percentile(e, 99.5) + 1e-12))


def bilan(chemin: Path) -> dict:
    x, freq = lire(chemin)
    return {"crete": crete_vraie_dbfs(x), "aigus": aigus_db(x, freq),
            "snr": rapport_signal_bruit_db(x, freq), "infra": infra_grave_db(x, freq)}


if __name__ == "__main__":
    import sys
    for p in sys.argv[1:]:
        b = bilan(Path(p))
        print(f"{Path(p).name:38s} crête {b['crete']:6.2f}  >9k {b['aigus']:7.1f}  "
              f"S/B {b['snr']:6.1f}  <30Hz {b['infra']:6.1f}")
