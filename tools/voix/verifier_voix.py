#!/usr/bin/env python3
"""Vérifie les voix fabriquées : spectrogramme, crête, niveau, bande, intelligibilité.

    python3 tools/voix/verifier_voix.py --sortie /tmp/voix [--asr]

- un spectrogramme PNG par fichier dans --sortie (matplotlib) ;
- crête < -1 dBFS, niveau des passages parlés à ±1,5 dB de la cible ;
- énergie hors bande faible pour « quai » (> 5 kHz) et « radio » (> 3,4 kHz) ;
- --asr : retranscription par faster-whisper (modèle « small ») et taux de mots
  reconnus, pour s'assurer que chaque message reste compréhensible après effet.
Code de sortie 1 si un fichier est hors normes.
"""
import argparse
import json
import sys
import unicodedata
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
import effets  # noqa: E402

RACINE = ICI.parents[1]
CATALOGUE = RACINE / "data" / "voix" / "catalogue.json"
BANDES = {"quai": 5000.0, "radio": 3400.0, "radio_cri": 3400.0}


def part_hors_bande(x, coupure):
    s = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1.0 / effets.TAUX)
    return float(s[f > coupure * 1.25].sum() / (s.sum() + 1e-20))


def spectrogramme(x, titre, chemin):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(figsize=(6, 2.4), dpi=80)
    ax.specgram(x, NFFT=512, Fs=effets.TAUX, noverlap=384, cmap="magma", vmin=-120)
    ax.set_title(titre[:80], fontsize=7)
    ax.set_ylim(0, 8000)
    ax.set_xlabel("s", fontsize=7)
    ax.tick_params(labelsize=6)
    fig.tight_layout()
    fig.savefig(chemin)
    plt.close(fig)


def _mots(t):
    t = unicodedata.normalize("NFD", t.lower())
    t = "".join(c if c.isalnum() else " " for c in t if unicodedata.category(c) != "Mn")
    return t.split()


def score_mots(attendu, obtenu):
    a, o = _mots(attendu), set(_mots(obtenu))
    return sum(1 for m in a if m in o) / max(len(a), 1)


def main():
    import soundfile as sf
    ap = argparse.ArgumentParser()
    ap.add_argument("--sortie", required=True)
    ap.add_argument("--asr", action="store_true")
    ap.add_argument("--modele_asr", default="")
    args = ap.parse_args()
    out = Path(args.sortie)
    out.mkdir(parents=True, exist_ok=True)
    cat = json.loads(CATALOGUE.read_text(encoding="utf-8"))["messages"]
    asr = None
    if args.asr:
        from faster_whisper import WhisperModel
        from scipy.signal import resample_poly
        asr = WhisperModel("small", device="cpu", compute_type="int8",
                           download_root=args.modele_asr or None)
    rapport, fautes = {}, []
    for id_, e in cat.items():
        x, taux = sf.read(str(RACINE / "audio" / "voix" / (id_ + ".ogg")), dtype="float64")
        crete = 20 * np.log10(np.abs(x).max() + 1e-12)
        niveau = effets.rms_parole_db(x)
        r = {"crete_db": round(crete, 2), "rms_parole_db": round(niveau, 2), "duree_s": round(len(x) / taux, 2)}
        if taux != effets.TAUX or x.ndim != 1:
            fautes.append(f"{id_} : format {taux} Hz / {x.ndim} canaux")
        if crete >= -1.0:
            fautes.append(f"{id_} : crête {crete:.2f} dBFS")
        if abs(niveau - effets.CIBLE_RMS_DB) > 1.5:
            fautes.append(f"{id_} : niveau {niveau:.1f} dBFS")
        if e["effet"] in BANDES:
            r["hors_bande"] = round(part_hors_bande(x, BANDES[e["effet"]]), 5)
            if r["hors_bande"] > 0.01:
                fautes.append(f"{id_} : énergie hors bande {r['hors_bande']:.3f}")
        if asr is not None:
            y = resample_poly(x, 1, 2).astype(np.float32)  # 32 -> 16 kHz
            segs, _ = asr.transcribe(y, language="fr", beam_size=5)
            r["asr"] = " ".join(s.text.strip() for s in segs)
            r["mots_reconnus"] = round(score_mots(e["texte"], r["asr"]), 2)
        spectrogramme(x, f"{id_} [{e['voix']}/{e['effet']}] {e['texte']}", out / (id_ + ".png"))
        rapport[id_] = r
    (out / "rapport.json").write_text(json.dumps(rapport, ensure_ascii=False, indent=1), encoding="utf-8")
    niv = [r["rms_parole_db"] for r in rapport.values()]
    print(f"{len(rapport)} fichiers ; niveau parole {min(niv):.1f} .. {max(niv):.1f} dBFS ; "
          f"crête max {max(r['crete_db'] for r in rapport.values()):.2f} dBFS")
    if asr is not None:
        sc = sorted((r["mots_reconnus"], k) for k, r in rapport.items())
        print(f"mots reconnus : moyenne {np.mean([s for s, _ in sc]):.2f}, plus faibles : {sc[:8]}")
    for f in fautes:
        print("HORS NORME : " + f)
    return 1 if fautes else 0


if __name__ == "__main__":
    sys.exit(main())
