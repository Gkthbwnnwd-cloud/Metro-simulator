#!/usr/bin/env python3
"""Fabrique toutes les voix pré-enregistrées du jeu.

    pip install piper-tts onnx soundfile numpy scipy
    python3 tools/voix/generer_voix.py            # tout (cache : seules les nouveautés)
    python3 tools/voix/generer_voix.py --forcer   # réencode tout

Sorties :
- audio/voix/<id>.ogg   : OGG Vorbis mono 32 kHz, crête < -1 dBFS, niveau homogène ;
- data/voix/catalogue.json : id -> texte, voix, effet, priorité, clé, durée réelle (s).

Déterministe : synthèse à graine fixée (voir moteur.py) et cache par empreinte ;
un fichier n'est réécrit que si son texte, sa voix, ses réglages ou son effet changent.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
import effets  # noqa: E402
import moteur  # noqa: E402
import phrases  # noqa: E402

RACINE = ICI.parents[1]
DOSSIER_OGG = RACINE / "audio" / "voix"
CATALOGUE = RACINE / "data" / "voix" / "catalogue.json"
VERSION_EFFETS = 3  # à augmenter quand effets.py change


def empreinte(entree: dict) -> str:
    brut = json.dumps([moteur.cle(entree["voix"], phrases.prononcer(entree["texte"])),
                       entree["effet"], VERSION_EFFETS, effets.TAUX], sort_keys=True)
    return hashlib.sha256(brut.encode("utf-8")).hexdigest()[:16]


def graine(id_: str) -> int:
    return int(hashlib.sha256(id_.encode("utf-8")).hexdigest()[:8], 16)


def fabriquer(id_: str, e: dict) -> np.ndarray:
    x, taux = moteur.synthetiser(e["voix"], phrases.prononcer(e["texte"]))
    return effets.appliquer(effets.vers_taux(x, taux), e["effet"], graine(id_))


def ecrire_ogg(chemin: Path, y: np.ndarray) -> None:
    import soundfile as sf
    sf.write(str(chemin), y.astype(np.float32), effets.TAUX, format="OGG", subtype="VORBIS",
             compression_level=0.45)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    ap.add_argument("--forcer", action="store_true", help="réécrit tous les fichiers")
    ap.add_argument("--seulement", default="", help="préfixe d'id à fabriquer (essais)")
    args = ap.parse_args()
    import soundfile as sf
    DOSSIER_OGG.mkdir(parents=True, exist_ok=True)
    CATALOGUE.parent.mkdir(parents=True, exist_ok=True)
    ancien = {}
    if CATALOGUE.exists():
        ancien = json.loads(CATALOGUE.read_text(encoding="utf-8")).get("messages", {})
    cat = phrases.catalogue()
    sortie = {}
    faits = 0
    for n, (id_, e) in enumerate(cat.items()):
        if args.seulement and not id_.startswith(args.seulement):
            if id_ in ancien:
                sortie[id_] = ancien[id_]
            continue
        emp = empreinte(e)
        ogg = DOSSIER_OGG / (id_ + ".ogg")
        prec = ancien.get(id_, {})
        if args.forcer or not ogg.exists() or prec.get("empreinte") != emp:
            y = fabriquer(id_, e)
            ecrire_ogg(ogg, y)
            faits += 1
            print(f"[{n + 1}/{len(cat)}] {id_} : {e['texte']}", flush=True)
        info = sf.info(str(ogg))
        sortie[id_] = dict(e, duree_s=round(info.frames / info.samplerate, 3), empreinte=emp)
    # Fichiers orphelins (id retiré du catalogue)
    if not args.seulement:
        for f in DOSSIER_OGG.glob("*.ogg"):
            if f.stem not in sortie:
                f.unlink()
    voix = {k: {"modele": v["modele"], "locuteur": v["locuteur"], "length_scale": v["length_scale"],
                "noise_scale": v["noise_scale"], "noise_w_scale": v["noise_w_scale"]}
            for k, v in moteur.VOIX.items()}
    doc = {"_info": "Généré par tools/voix/generer_voix.py — ne pas modifier à la main.",
           "taux_hz": effets.TAUX, "voix": voix, "messages": dict(sorted(sortie.items()))}
    CATALOGUE.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    taille = sum(f.stat().st_size for f in DOSSIER_OGG.glob("*.ogg"))
    print(f"{len(sortie)} messages, {faits} fabriqués, {taille / 1e6:.2f} Mo dans audio/voix/")
    return 0


if __name__ == "__main__":
    sys.exit(main())
