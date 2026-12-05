#!/usr/bin/env python3
"""Tests des sons générés (pytest, ou exécution directe : python3 test_sons.py).

À lancer après generer_tout.py. Vérifie : présence des fichiers du contrat (variantes de
lieu et de vitesse comprises), format, durées, crête vraie < -1 dBFS, PROPRETÉ (rapport
signal / bruit, souffle aigu, infra-grave), boucles continues (WAV et OGG décodés),
fondus des sons ponctuels, manifeste, licences, taille totale et déterminisme.
"""
import json
import sys
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))
from controle_qualite import (aigus_db, clic_jonction, crete_vraie_dbfs,  # noqa: E402
                              infra_grave_db, lire, rapport_signal_bruit_db, saut_jonction)

DOSSIER = ICI.parents[1] / "audio" / "sons"
CREDITS = ICI.parents[1] / "CREDITS.md"

# Fichiers exigés par docs/contrats/audio.md : nom -> boucle
PONCTUELS = ["frein_fin_arret", "joint_rail", "portes_ouverture", "sonnerie_fermeture",
             "portes_fermeture", "klaxon", "cran", "cran_neutre", "bip_repere", "alerte",
             "urgence", "radio_bip", "carillon_annonce", "bouton", "test_son",
             "chuintement_air", "rame_croisee_viaduc", "frotteur_rampe", "croisement_tunnel"]
PONCTUELS += [f"joint_piste_{l}" for l in ("tunnel", "station", "air_libre", "viaduc", "tranchee")]
PONCTUELS += [f"aiguille_choc_{l}" for l in ("tunnel", "station", "air_libre")]
BOUCLES = ["moteur_traction_haut", "freinage_electrique", "freinage", "compresseur",
           "crissement_courbe", "ventilation_cabine", "ambiance_quai", "ambiance_tunnel",
           "ambiance_viaduc", "roulement_fer", "vibration_viaduc", "rame_ext_air_libre",
           "rame_ext_souterrain", "rame_ext_etouffee"]
AVEC_VARIANTES = ["roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
                  "roulement_pneus_grave", "roues_guidage", "moteur_traction"]
STEREO = ["ambiance_quai", "ambiance_tunnel", "ambiance_viaduc"]
CONTRAT = {nom: False for nom in PONCTUELS}
CONTRAT.update({nom: True for nom in BOUCLES})
for _base in AVEC_VARIANTES:
    for _suffixe in ("", "_station", "_air_libre"):
        CONTRAT[_base + _suffixe] = True
SELON_VITESSE = AVEC_VARIANTES + ["freinage_electrique"]
# Doivent être des enregistrements réels (demande du joueur).
REELS = ["roulement_pneus_moyen", "roues_guidage", "klaxon", "portes_ouverture",
         "portes_fermeture", "cran", "cran_neutre", "ambiance_quai", "ambiance_tunnel",
         "ambiance_viaduc", "ventilation_cabine", "freinage", "frein_fin_arret"]
# Demande du joueur (12/2026) : de vrais sons aussi pour les joints, les aiguilles (par lieu),
# le crissement en courbe, le roulement acier des aiguilles et le souffle du tunnel.
REELS += [f"joint_piste_{l}" for l in ("tunnel", "station", "air_libre", "viaduc", "tranchee")]
REELS += [f"aiguille_choc_{l}" for l in ("tunnel", "station", "air_libre")]
REELS += ["crissement_courbe", "roulement_fer", "vent_tunnel", "compresseur", "vibration_viaduc"]
EN_32_KHZ = [n for n in REELS if n.startswith(("joint_piste", "aiguille_choc"))]
EN_32_KHZ += ["crissement_courbe", "roulement_fer", "compresseur"]
LICENCES_ADMISES = {"CC0 1.0", "CC BY 3.0", "CC BY 4.0"}
TAILLE_MAX = 25 * 1024 * 1024
# Propreté des couches qui jouent en continu (seuils : l'ancienne version A1 échouait,
# roues_guidage S/B 15 dB, aigus -24 dB). La rue du viaduc est naturellement plus « ouverte ».
SB_MIN, AIGUS_MAX, SB_MIN_VILLE, AIGUS_MAX_VILLE = 35.0, -40.0, 24.0, -25.0
INFRA_MAX = -20.0


def _fichier(nom: str) -> Path:
    return DOSSIER / (nom + (".ogg" if nom in STEREO else ".wav"))


_lus: dict = {}


def _lire(nom: str):
    if nom not in _lus:
        _lus[nom] = lire(_fichier(nom))
    return _lus[nom]


def _manifeste() -> dict:
    return json.loads((DOSSIER / "manifest.json").read_text(encoding="utf-8"))


def test_fichiers_du_contrat_presents():
    for nom in CONTRAT:
        assert _fichier(nom).is_file(), f"manquant : {_fichier(nom).name}"


def test_format_et_durees():
    for nom, boucle in CONTRAT.items():
        x, freq = _lire(nom)
        # 44,1 kHz ; les courts extraits réels de la voie, mono, à 32 kHz (mémoire de l'iPhone).
        attendue = 32000 if nom in EN_32_KHZ else 44100
        assert freq == attendue, f"{nom} : fréquence {freq} (attendue {attendue})"
        assert x.shape[1] == (2 if nom in STEREO else 1), f"{nom} : {x.shape[1]} canaux"
        duree = len(x) / freq
        if boucle:
            assert 1.5 <= duree <= 30.0, f"{nom} : boucle de {duree:.2f} s"
        else:
            assert 0.03 <= duree <= 10.0, f"{nom} : son ponctuel de {duree:.2f} s"
        if nom == "sonnerie_fermeture":
            assert 1.6 <= duree <= 2.6, "la sonnerie doit durer environ 2 s"


def test_crete_sous_moins_1_dbfs():
    for nom in CONTRAT:
        x, _ = _lire(nom)
        crete = crete_vraie_dbfs(x)
        assert crete < -1.0, f"{nom} : crête vraie {crete:.2f} dBFS (≥ -1 dBFS)"
        assert crete > -8.0, f"{nom} : niveau trop faible ({crete:.1f} dBFS)"
        assert np.all(np.abs(np.mean(x, axis=0)) < 0.01), f"{nom} : composante continue"


def test_proprete_des_couches_continues():
    """Aucun « tapis » de souffle, aucun grésillement aigu, aucun grognement infra-grave."""
    for nom, boucle in CONTRAT.items():
        if not boucle:
            continue
        x, freq = _lire(nom)
        ville = nom == "ambiance_viaduc"
        sb, aigus = rapport_signal_bruit_db(x, freq), aigus_db(x, freq)
        assert sb >= (SB_MIN_VILLE if ville else SB_MIN), f"{nom} : signal/bruit {sb:.1f} dB"
        assert aigus <= (AIGUS_MAX_VILLE if ville else AIGUS_MAX), f"{nom} : aigus {aigus:.1f} dB"
        infra = infra_grave_db(x, freq)
        assert infra <= INFRA_MAX, f"{nom} : infra-grave {infra:.1f} dB (grognement)"


def test_ponctuels_sans_infra_grave():
    for nom in PONCTUELS:
        x, freq = _lire(nom)
        assert infra_grave_db(x, freq) <= INFRA_MAX, f"{nom} : infra-grave"


def test_boucles_continues_aux_jonctions():
    for nom, boucle in CONTRAT.items():
        if not boucle:
            continue
        x, freq = _lire(nom)
        assert saut_jonction(x) <= 1.0, f"{nom} : saut à la jonction ({saut_jonction(x):.2f})"
        k = int(0.05 * freq)
        avant, apres = np.sqrt(np.mean(x[-k:] ** 2)), np.sqrt(np.mean(x[:k] ** 2))
        assert 0.4 < apres / (avant + 1e-9) < 2.5, f"{nom} : niveau différent à la jonction"
        clic = clic_jonction(x, freq)
        assert clic < 1.3, f"{nom} : clic probable à la jonction (indice {clic:.2f})"


def test_sons_ponctuels_sans_clic():
    for nom in PONCTUELS:
        x, _ = _lire(nom)
        assert np.all(np.abs(x[0]) < 0.01) and np.all(np.abs(x[-1]) < 0.01), \
            f"{nom} : début ou fin non nuls"


def test_manifeste_coherent():
    m = _manifeste()
    for nom, boucle in CONTRAT.items():
        entree = m.get(_fichier(nom).name)
        assert entree is not None, f"{nom} absent du manifeste"
        assert entree["boucle"] == boucle, f"{nom} : boucle attendue {boucle}"
        x, freq = _lire(nom)
        assert abs(entree["echantillons"] - len(x)) <= (0 if nom not in STEREO else 1), \
            f"{nom} : nombre d'échantillons faux ({entree['echantillons']} / {len(x)})"
        assert entree["frequence"] == freq and entree["canaux"] == x.shape[1], nom
        assert -30.0 <= entree["gain_db"] <= 0.0, f"{nom} : gain_db hors bornes"
    for nom in SELON_VITESSE:
        ref = m[nom + ".wav"].get("vitesse_ref_kmh", 0)
        assert 10 <= ref <= 90, f"{nom} : vitesse de référence {ref} km/h invraisemblable"
    refs = [m[f"roulement_pneus_{v}.wav"]["vitesse_ref_kmh"] for v in ("lent", "moyen", "rapide")]
    assert refs == sorted(refs) and refs[2] / refs[0] < 1.6 ** 2, f"vitesses mal étagées {refs}"
    fichiers = {p.name for p in DOSSIER.iterdir() if p.suffix in (".wav", ".ogg")}
    assert fichiers == set(m), f"manifeste et dossier différents : {fichiers ^ set(m)}"


def test_variantes_de_lieu_bien_distinctes():
    """Tunnel, station et air libre doivent nettement différer (spectre et traîne)."""
    m = _manifeste()
    for base in AVEC_VARIANTES:
        noms = {"tunnel": base, "station": base + "_station", "air_libre": base + "_air_libre"}
        spectres = {}
        for lieu, nom in noms.items():
            assert m[nom + ".wav"].get("lieu") == lieu, f"{nom} : lieu mal déclaré"
            assert m[nom + ".wav"]["vitesse_ref_kmh"] == m[base + ".wav"]["vitesse_ref_kmh"]
            x, _ = _lire(nom)
            s = np.abs(np.fft.rfft(x[:65536, 0], 65536))
            bandes = np.add.reduceat(s, np.geomspace(1, 32768, 40).astype(int))
            spectres[lieu] = 20 * np.log10(bandes / bandes.sum() + 1e-12)
        for a, b in (("tunnel", "station"), ("tunnel", "air_libre"), ("station", "air_libre")):
            ecart = float(np.mean(np.abs(spectres[a] - spectres[b])))
            assert ecart > 1.5, f"{base} : variantes {a} et {b} trop proches ({ecart:.2f} dB)"


def test_licences_et_sons_reels():
    """sources_sons.json couvre chaque fichier ; chaque son réel est crédité dans CREDITS.md."""
    origines = json.loads((DOSSIER / "sources_sons.json").read_text(encoding="utf-8"))
    credits = CREDITS.read_text(encoding="utf-8")
    assert set(origines) == set(_manifeste()), "sources_sons.json incomplet"
    for nom in REELS:
        assert origines[_fichier(nom).name]["type"] == "enregistrement_traite", \
            f"{nom} devrait venir d'un enregistrement réel"
    for fichier, o in origines.items():
        assert o["type"] in ("synthese", "enregistrement_traite"), fichier
        for licence in o["licence"].split(" + "):
            assert licence in LICENCES_ADMISES, f"{fichier} : licence {licence} non admise"
        if o["type"] == "synthese":
            continue
        assert f"audio/sons/{fichier}" in credits, f"{fichier} absent de CREDITS.md"
        for src in o["sources"]:
            for cle in ("titre", "auteur", "url", "licence", "modifications", "extrait_s"):
                assert src.get(cle), f"{fichier} : champ {cle} manquant"
            assert src["url"] in credits, f"{src['url']} absent de CREDITS.md"


def test_taille_totale():
    total = sum(p.stat().st_size for p in DOSSIER.iterdir() if p.suffix in (".wav", ".ogg"))
    assert total < TAILLE_MAX, f"total {total / 1048576:.2f} Mio > 25 Mio"


def test_signaux_distincts():
    """Les signaux d'interface ne doivent pas se ressembler (spectres différents)."""
    noms = ["cran", "cran_neutre", "bip_repere", "alerte", "urgence", "radio_bip", "bouton"]
    spectres = {}
    for nom in noms:
        x, _ = _lire(nom)
        s = np.abs(np.fft.rfft(x[:, 0], 16384))
        bandes = np.add.reduceat(s, np.geomspace(1, 8192, 25).astype(int))
        spectres[nom] = bandes / (np.linalg.norm(bandes) + 1e-12)
    for i, a in enumerate(noms):
        for b in noms[i + 1:]:
            similarite = float(np.dot(spectres[a], spectres[b]))
            assert similarite < 0.95, f"{a} et {b} trop semblables ({similarite:.2f})"


def test_deterministe():
    from generer_tout import rendre
    noms = ["bip_repere", "joint_rail", "frotteur_rampe"]
    brut = ICI.parents[1] / "data" / "raw" / "sons"
    # Sons réels : seulement si la source est là (pas de téléchargement pendant les tests).
    for nom, source in (("cran", "bsb_0026"), ("compresseur", "fs_349145"),
                        ("joint_piste_tunnel", "bsb_3040")):
        if any(brut.glob(source + ".*")):
            noms.append(nom)
    for nom in noms:
        a, _ = rendre(nom)
        b, _ = rendre(nom)
        x, _ = _lire(nom)
        assert np.array_equal(a, b), f"{nom} : deux rendus différents"
        assert np.array_equal(a.astype(np.float64) / 32768, x[:, 0]), f"{nom} : fichier périmé"


if __name__ == "__main__":
    echecs = 0
    for nom_test, fonction in sorted(globals().items()):
        if nom_test.startswith("test_") and callable(fonction):
            try:
                fonction()
                print(f"OK     {nom_test}")
            except AssertionError as e:
                echecs += 1
                print(f"ÉCHEC  {nom_test} : {e}")
    sys.exit(1 if echecs else 0)
