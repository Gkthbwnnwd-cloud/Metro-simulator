#!/usr/bin/env python3
"""Régénère tous les sons du jeu dans audio/sons/, manifest.json et sources_sons.json.

Usage : python3 tools/audio_synth/generer_tout.py
        python3 tools/audio_synth/generer_tout.py --niveaux   (niveau dans la bande d'un
        haut-parleur de téléphone, « niveau_tel_dbfs », recalculé dans manifest.json)
        python3 tools/audio_synth/generer_tout.py --seulement nom1,nom2   (ces sons seulement,
        manifest.json et sources_sons.json mis à jour pour eux ; les autres fichiers intacts)
Dépendances : numpy, scipy, ffmpeg (avec libvorbis et soxr). Les enregistrements réels sont
téléchargés dans data/raw/sons/ s'ils manquent (voir sources_reelles.py).
Format : 44 100 Hz, 16 bits ; WAV mono pour la cabine et les sons ponctuels (boucles à
l'échantillon près), OGG Vorbis stéréo qualité 7 pour les longues ambiances.
Déterministe : chaque son a sa propre graine fixe (dérivée de son nom).
"""
import json
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import sons_interface  # noqa: E402
import sons_mecanique  # noqa: E402
import sons_musique  # noqa: E402
import sons_rame  # noqa: E402
import sons_reels  # noqa: E402
import sons_roulement  # noqa: E402
import sons_traction  # noqa: E402
import sons_voie  # noqa: E402
from commun import CRETE_MAX, FREQ, fondu  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
DOSSIER_SONS = RACINE / "audio" / "sons"
QUALITE_OGG = 7
CRETE_OGG = 10 ** (-2.5 / 20)     # marge : le codage avec pertes remonte un peu les crêtes

SONS = {}
for module in (sons_traction, sons_mecanique, sons_interface, sons_musique, sons_roulement,
               sons_rame, sons_reels, sons_voie):
    SONS.update(module.SONS)


def rendre(nom: str):
    """Calcule un son : renvoie (échantillons int16 (n,) ou (n, 2), métadonnées).

    Un son peut demander une fréquence d'écriture plus basse (meta « frequence », ex. 32 000 Hz
    pour les courts extraits réels de la voie : moins de mémoire sur l'iPhone). Le calcul se
    fait toujours à 44 100 Hz, puis rééchantillonnage polyphasé de qualité."""
    x, meta = SONS[nom]()
    x = np.asarray(x, dtype=np.float64)
    fs = int(meta.get("frequence", FREQ))
    if fs != FREQ:
        from math import gcd
        from scipy.signal import resample, resample_poly
        if meta["boucle"]:       # FFT : rééchantillonnage circulaire, la jonction reste continue
            x = resample(x, int(round(len(x) * fs / FREQ)), axis=0)
        else:
            g = gcd(fs, FREQ)
            x = resample_poly(x, fs // g, FREQ // g, axis=0)
    x = x - np.mean(x, axis=0) if meta["boucle"] else x     # pas de composante continue
    if not meta["boucle"]:
        x = fondu(x, 0.0005, 0.012) if x.ndim == 1 else np.stack(
            [fondu(x[:, c], 0.0005, 0.012) for c in range(2)], axis=1)
    crete = CRETE_OGG if meta.get("stereo") else CRETE_MAX
    x = x * (crete / (np.max(np.abs(x)) + 1e-12))
    meta = dict(meta)
    if "niveau_rms_dbfs" in meta:
        # Normalisation RMS : le fichier a sa crête à -1,5 dBFS (meilleure résolution) et
        # gain_db ramène la couche au niveau RMS visé, quelle que soit sa forme.
        rms_db = 20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-12)
        meta["gain_db"] = round(meta["gain_db"] + meta.pop("niveau_rms_dbfs") - rms_db, 2)
    return np.round(x * 32767).astype("<i2"), meta


def niveau_telephone(echantillons: np.ndarray, boucle: bool, fs: int = FREQ) -> float:
    """Niveau (dBFS) du fichier dans la bande qu'un haut-parleur de téléphone restitue
    (300 Hz - 5 kHz) : RMS pour une boucle, RMS maximal sur 25 ms pour un son ponctuel (un
    choc s'entend par sa pointe). Sert au directeur et aux tests de mixage (manifeste)."""
    from scipy.signal import butter, sosfilt
    x = echantillons.astype(np.float64) / 32768.0
    if x.ndim == 2:
        x = x.mean(axis=1)
    b = sosfilt(butter(4, [300, 5000], btype="band", fs=fs, output="sos"), x)
    if boucle:
        return round(float(10 * np.log10(np.mean(b * b) + 1e-20)), 2)
    w = int(0.025 * fs)
    e = np.convolve(b * b, np.ones(w) / w, "same")
    return round(float(10 * np.log10(np.max(e) + 1e-20)), 2)


def mettre_a_jour_niveaux(dossier: Path = DOSSIER_SONS) -> None:
    """Ajoute « niveau_tel_dbfs » à chaque entrée du manifeste d'après les fichiers présents."""
    import subprocess as sp
    m = json.loads((dossier / "manifest.json").read_text(encoding="utf-8"))
    for fichier, e in m.items():
        fs = int(e.get("frequence", FREQ))
        brut = sp.run(["ffmpeg", "-v", "quiet", "-i", str(dossier / fichier), "-f", "s16le",
                       "-ac", "1", "-ar", str(fs), "-"], capture_output=True, check=True).stdout
        e["niveau_tel_dbfs"] = niveau_telephone(np.frombuffer(brut, dtype="<i2"), e["boucle"], fs)
    (dossier / "manifest.json").write_text(json.dumps(m, ensure_ascii=False, indent=2, sort_keys=True)
                                           + "\n", encoding="utf-8")


def ecrire_wav(chemin: Path, echantillons: np.ndarray, fs: int = FREQ) -> None:
    with wave.open(str(chemin), "wb") as f:
        f.setnchannels(1 if echantillons.ndim == 1 else echantillons.shape[1])
        f.setsampwidth(2)
        f.setframerate(fs)
        f.writeframes(echantillons.tobytes())


def ecrire_ogg(chemin: Path, echantillons: np.ndarray) -> None:
    with tempfile.TemporaryDirectory() as dossier:
        tmp = Path(dossier) / "son.wav"
        ecrire_wav(tmp, echantillons)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(tmp), "-c:a", "libvorbis",
                        "-q:a", str(QUALITE_OGG), "-map_metadata", "-1", "-fflags", "+bitexact",
                        str(chemin)], check=True)


def _ecrire_son(nom: str, dossier: Path):
    """Calcule et écrit un son ; renvoie (fichier, entrée du manifeste, métadonnées)."""
    echantillons, meta = rendre(nom)
    stereo = echantillons.ndim == 2
    fs = int(meta.get("frequence", FREQ))
    fichier = nom + (".ogg" if stereo else ".wav")
    if stereo:
        ecrire_ogg(dossier / fichier, echantillons)
    else:
        ecrire_wav(dossier / fichier, echantillons, fs)
    entree = {"boucle": bool(meta["boucle"]), "gain_db": float(meta["gain_db"])}
    for cle in ("vitesse_ref_kmh", "lieu"):
        if cle in meta:
            entree[cle] = meta[cle]
    entree["canaux"] = 2 if stereo else 1
    entree["echantillons"] = int(len(echantillons))
    entree["frequence"] = fs
    entree["duree_s"] = round(len(echantillons) / fs, 4)
    entree["niveau_tel_dbfs"] = niveau_telephone(echantillons, entree["boucle"], fs)
    return fichier, entree, meta


def generer_tout(dossier: Path = DOSSIER_SONS) -> dict:
    dossier.mkdir(parents=True, exist_ok=True)
    for ancien in list(dossier.glob("*.wav")) + list(dossier.glob("*.ogg")):
        ancien.unlink()
    manifeste, origines = {}, {}
    for nom in sorted(SONS):
        fichier, entree, meta = _ecrire_son(nom, dossier)
        manifeste[fichier] = entree
        origines[fichier] = _origine(meta)
        taille = (dossier / fichier).stat().st_size / 1024
        print(f"  {fichier:36s} {entree['duree_s']:6.2f} s  "
              f"{'boucle' if entree['boucle'] else '      '}  {taille:7.1f} Kio")
    for chemin, donnees in (("manifest.json", manifeste), ("sources_sons.json", origines)):
        with open(dossier / chemin, "w", encoding="utf-8") as f:
            json.dump(donnees, f, ensure_ascii=False, indent=2, sort_keys=True)
            f.write("\n")
    ecrire_credits(origines)
    return manifeste


def generer_seulement(noms, dossier: Path = DOSSIER_SONS) -> dict:
    """Régénère seulement les sons `noms` (préfixes acceptés) et met leurs entrées à jour."""
    choisis = sorted(n for n in SONS if any(n == x or n.startswith(x) for x in noms))
    lire = lambda c: json.loads((dossier / c).read_text(encoding="utf-8"))  # noqa: E731
    manifeste, origines = lire("manifest.json"), lire("sources_sons.json")
    for nom in choisis:
        fichier, entree, meta = _ecrire_son(nom, dossier)
        manifeste[fichier] = entree
        origines[fichier] = _origine(meta)
        print(f"  {fichier:36s} {entree['duree_s']:6.2f} s  {'boucle' if entree['boucle'] else ''}")
    for chemin, donnees in (("manifest.json", manifeste), ("sources_sons.json", origines)):
        with open(dossier / chemin, "w", encoding="utf-8") as f:
            json.dump(donnees, f, ensure_ascii=False, indent=2, sort_keys=True)
            f.write("\n")
    ecrire_credits(origines)
    return manifeste


ENTETE_CREDITS = """## Sons

Les sons sont produits par les scripts de `tools/audio_synth/` (`python3 tools/audio_synth/generer_tout.py`,
qui réécrit aussi cette section). La provenance de chaque fichier est détaillée dans
`audio/sons/sources_sons.json` (versionné). Aucune annonce, voix, sonnerie ni jingle RATP / IDFM
n'est utilisé : les extraits sont choisis sans annonce, la sonnerie de porte enregistrée sous
une source est retirée par filtrage, et la sonnerie de fermeture, le carillon et les signaux
sont des créations originales.

### Sons tirés d'enregistrements réels

Licences vérifiées sur la page de chaque son le 2026-11-28, et le 2026-12-05 pour les vrais
sons de la voie (joints, aiguilles, crissement en courbe, roulement acier) : toutes CC0 1.0
(attribution non exigée, donnée quand même). BigSoundBank : https://bigsoundbank.com/licenses.html —
« Additional sounds: Joseph SARDIN - BigSoundBank.com ».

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
    joueur = DOSSIER_SONS / "joueur" / "joueur.json"
    if joueur.is_file():
        texte += ("\n### Enregistrements du joueur\n\nEnregistrés par le joueur avec son iPhone et "
                  "utilisés dans le jeu avec son accord (tools/audio_synth/sons_joueur.py).\n\n")
        for fichier, e in sorted(json.loads(joueur.read_text(encoding="utf-8")).items()):
            texte += (f"- `audio/sons/joueur/{fichier}` : {e.get('description', '')} — {e['auteur']}, "
                      f"fichier {e.get('source', '?')} ; modifications : {e.get('modifications', '')}\n")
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
    if len(sys.argv) > 1 and sys.argv[1] == "--niveaux":
        mettre_a_jour_niveaux()
        sys.exit(0)
    if len(sys.argv) > 2 and sys.argv[1] == "--seulement":
        generer_seulement(sys.argv[2].split(","))
        sys.exit(0)
    print(f"Génération des sons dans {DOSSIER_SONS}")
    m = generer_tout()
    total = sum(p.stat().st_size for p in DOSSIER_SONS.iterdir() if p.suffix in (".wav", ".ogg"))
    print(f"{len(m)} fichiers, total {total / 1024 / 1024:.2f} Mio")
