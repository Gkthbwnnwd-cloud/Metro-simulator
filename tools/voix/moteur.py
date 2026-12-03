"""Synthèse Piper déterministe, avec cache.

Les modèles (voix libres rhasspy/piper-voices, huggingface.co) sont téléchargés une fois
dans le cache, vérifiés (SHA-256), puis « graine fixée » : les deux nœuds
RandomNormalLike du réseau reçoivent une graine, et une session neuve est ouverte pour
chaque phrase. La même phrase donne donc toujours exactement le même son.

Cache : $METRO_VOIX_CACHE, sinon ~/.cache/metro_voix (hors du dépôt).
"""
import hashlib
import json
import os
import shutil
import urllib.request
from pathlib import Path

import numpy as np

BASE = "https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/"
GRAINE = 6.0  # graine du bruit du réseau (toutes les voix)

# Modèles : chemin dans piper-voices, SHA-256 du .onnx, licence (MODEL_CARD lue le 2026-11-28).
MODELES = {
    "siwis": {"chemin": "siwis/medium/fr_FR-siwis-medium",
              "sha256": "b1d946fd68d0347155fa59bce0a018924abbef3c1561181db45ca463d83963ef"},
    "upmc": {"chemin": "upmc/medium/fr_FR-upmc-medium",
             "sha256": "5fb1f33170653efe62f5d209d7c89743c5402e24e6010cb0b66cd39ec836e315"},
}

# Voix du jeu : modèle, locuteur, réglages Piper (diction lente et posée).
#  length_scale > 1 : plus lent ; noise_scale bas : timbre stable ; noise_w : rythme régulier.
VOIX = {
    # Annonces en station et dans la rame : voix féminine calme et posée.
    "annonce": {"modele": "siwis", "locuteur": None,
                "length_scale": 1.22, "noise_scale": 0.42, "noise_w_scale": 0.5},
    # Guidage (crans, distances, conseils) : même voix, un peu plus vive, sans effet.
    "guidage": {"modele": "siwis", "locuteur": None,
                "length_scale": 1.06, "noise_scale": 0.42, "noise_w_scale": 0.5},
    # Régulateur du PCC à la radio : voix masculine.
    "pcc": {"modele": "upmc", "locuteur": 1,
            "length_scale": 1.12, "noise_scale": 0.45, "noise_w_scale": 0.55},
    # Régulateur qui hausse le ton (faute grave) : même voix, plus rapide et plus tendue.
    "pcc_cri": {"modele": "upmc", "locuteur": 1,
                "length_scale": 0.98, "noise_scale": 0.6, "noise_w_scale": 0.6},
    # Seconde voix du PCC (poste énergie, régulatrice de relève) : voix féminine, la plus
    # nette à la radio (la voix « jessica » d'upmc, essayée, était trop peu compréhensible).
    "pcc2": {"modele": "siwis", "locuteur": None,
             "length_scale": 1.12, "noise_scale": 0.42, "noise_w_scale": 0.5},
}


def dossier_cache() -> Path:
    d = Path(os.environ.get("METRO_VOIX_CACHE", Path.home() / ".cache" / "metro_voix"))
    d.mkdir(parents=True, exist_ok=True)
    return d


def _sha256(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for bloc in iter(lambda: f.read(1 << 20), b""):
            h.update(bloc)
    return h.hexdigest()


def _telecharger(url: str, dest: Path) -> None:
    tmp = dest.with_suffix(dest.suffix + ".part")
    with urllib.request.urlopen(url, timeout=120) as r, open(tmp, "wb") as f:
        shutil.copyfileobj(r, f)
    tmp.replace(dest)


def modele_local(nom: str) -> Path:
    """Chemin du modèle « graine fixée » (téléchargé et préparé si besoin)."""
    info = MODELES[nom]
    d = dossier_cache() / "modeles"
    d.mkdir(exist_ok=True)
    brut = d / (Path(info["chemin"]).name + ".onnx")
    pret = d / (Path(info["chemin"]).name + ".graine.onnx")
    if pret.exists() and (d / (pret.name + ".json")).exists():
        return pret
    if not brut.exists() or _sha256(brut) != info["sha256"]:
        print(f"[voix] téléchargement du modèle {nom}…")
        _telecharger(BASE + info["chemin"] + ".onnx", brut)
        _telecharger(BASE + info["chemin"] + ".onnx.json", d / (brut.name + ".json"))
        if _sha256(brut) != info["sha256"]:
            raise RuntimeError(f"empreinte inattendue pour le modèle {nom}")
    import onnx
    from onnx import helper
    m = onnx.load(str(brut))

    def graines(g):
        for nd in g.node:
            if nd.op_type == "RandomNormalLike":
                nd.attribute.append(helper.make_attribute("seed", GRAINE))
            for a in nd.attribute:
                if a.type == onnx.AttributeProto.GRAPH:
                    graines(a.g)
    graines(m.graph)
    onnx.save(m, str(pret))
    shutil.copy(d / (brut.name + ".json"), d / (pret.name + ".json"))
    return pret


def cle(voix: str, texte: str) -> str:
    v = VOIX[voix]
    brut = json.dumps([MODELES[v["modele"]]["sha256"], v, texte, GRAINE], sort_keys=True)
    return hashlib.sha256(brut.encode("utf-8")).hexdigest()[:24]


def synthetiser(voix: str, texte: str):
    """Renvoie (signal float32, taux) de la phrase dite par `voix` (cache disque)."""
    d = dossier_cache() / "phrases"
    d.mkdir(exist_ok=True)
    f = d / (cle(voix, texte) + ".npz")
    if f.exists():
        z = np.load(f)
        return z["x"], int(z["taux"])
    from piper import PiperVoice, SynthesisConfig
    v = VOIX[voix]
    pv = PiperVoice.load(str(modele_local(v["modele"])))  # session neuve : bruit reproductible
    cfg = SynthesisConfig(speaker_id=v["locuteur"], length_scale=v["length_scale"],
                          noise_scale=v["noise_scale"], noise_w_scale=v["noise_w_scale"])
    morceaux = []
    for ch in pv.synthesize(texte, cfg):
        morceaux.append(ch.audio_float_array)
        morceaux.append(np.zeros(int(0.18 * ch.sample_rate), dtype=np.float32))  # pause entre phrases
    x = np.concatenate(morceaux[:-1]).astype(np.float32)
    taux = pv.config.sample_rate
    np.savez_compressed(f, x=x, taux=taux)
    return x, taux
