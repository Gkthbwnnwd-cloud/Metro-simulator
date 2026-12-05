"""Catalogue des enregistrements réels libres (licence vérifiée sur la page de chaque son).

Vérification faite le 2026-11-28 sur la page de chaque son :
- Freesound : licence « Creative Commons 0 » affichée sur la page ; seul l'aperçu MP3
  « -hq » (≈ 180 kbit/s, 48 kHz) est téléchargeable sans compte.
- BigSoundBank (Joseph Sardin) : chaque page indique « License CC0 (public domain) :
  Free and royalty-free » ; page des licences : https://bigsoundbank.com/licenses.html
  (CC0 1.0 universel, aucune attribution exigée, créditée quand même). Fichiers FLAC 24 bits.
« utilise » : employé par les scripts ; sinon, piste notée pour une étape suivante.
"""

BSB_LICENCE = "https://bigsoundbank.com/licenses.html"
CC0 = "https://creativecommons.org/publicdomain/zero/1.0/"


def _bsb(numero, page, titre, materiel, fmt="FLAC 48 kHz / 24 bits", auteur="Joseph Sardin",
         utilise=True, ext="flac"):
    return {"titre": titre, "auteur": f"{auteur} (BigSoundBank)",
            "page": f"https://bigsoundbank.com/{page}",
            "fichier": f"https://bigsoundbank.com/UPLOAD/{ext}/{numero}.{ext}",
            "licence": "CC0 1.0", "licence_url": BSB_LICENCE, "materiel": materiel,
            "format": fmt, "utilise": utilise}


CC_BY_4 = "https://creativecommons.org/licenses/by/4.0/"


def _fs(ident, auteur, titre, materiel, utilise=True, licence="CC0 1.0", licence_url=CC0):
    num, suffixe = ident.split("_")
    return {"titre": titre, "auteur": f"{auteur} (Freesound)",
            "page": f"https://freesound.org/people/{auteur}/sounds/{num}/",
            "fichier": f"https://cdn.freesound.org/previews/{num[:-3]}/{num}_{suffixe}-hq.mp3",
            "licence": licence, "licence_url": licence_url, "materiel": materiel,
            "format": "aperçu MP3 « hq » de Freesound (original non téléchargé)",
            "utilise": utilise}


SOURCES = {
    "fs_141591": _fs("141591_630368", "Mxsmanic",
                     "Paris Métro Line 14 ride between two stations (I)",
                     "MP 89 CA (pneus, même bogie et traction que la MP 89 CC), intérieur, Zoom H4n"),
    "fs_141592": _fs("141592_630368", "Mxsmanic",
                     "Paris Métro Line 14 ride between two stations (II)",
                     "MP 89 CA ; voyageurs bavards : non utilisé", utilise=False),
    "fs_264758": _fs("264758_3200265", "Vurca", "Parisian Metro (ligne 1, Nation)",
                     "ligne 1, quai : piste pour l'étape C (rames croisées)", utilise=False),
    "fs_656616": _fs("656616_10443988", "ValentinPetiteau", "Passing metro - Paris - platform.wav",
                     "arrivée et départ vus du quai : piste pour l'étape C", utilise=False),
    # Vrais sons de la voie (agent VRAIS SONS, 05/12/2026 ; licences vérifiées ce jour-là sur
    # chaque page ; analyse de chaque extrait : docs/ligne6/recherche_son.md § 7).
    "bsb_3040": _bsb(3040, "old-metro-interior-s3040.html", "Old metro interior",
                     "rame ancienne du métro de Paris (roues en acier ; ligne non précisée), intérieur, "
                     "souterrain (mots-clés de la page : Parisian, Subway), "
                     "Neumann KM184 ORTF : joints de rail et appareils de voie"),
    "fs_807112": _fs("807112_15082719", "bit101", "GREENLINE_001",
                     "MBTA Green Line (Boston), rame qui crisse dans une courbe du tunnel du "
                     "centre-ville"),
    "fs_698204": _fs("698204_10586310", "alexdarek", "Tram passing through the switch",
                     "tramway qui part du terminus et franchit lentement une aiguille, à l'air "
                     "libre, Tascam DR100 Mk3"),
    "fs_349145": _fs("349145_2792951", "Yoyodaman234", "Tilt Train Compressor",
                     "compresseur d'air sous la caisse d'un train pendulaire, enregistré de "
                     "l'extérieur, Zoom H6"),
    "bsb_3042": _bsb(3042, "recent-metro-interior-s3042.html", "Recent metro, interior",
                     "rame parisienne récente (modèle non précisé), intérieur, Neumann KM184 ORTF"),
    "bsb_3595": _bsb(3595, "subway-underpass-1-s3595.html", "Subway underpass #1",
                     "rame de la ligne 6 passant sur le viaduc de Bercy, vue de la rue, Zoom H4e",
                     auteur="Joseph Sardin & Axeline T.", utilise=False),
    "bsb_3596": _bsb(3596, "subway-underpass-2-s3596.html", "Subway underpass #2",
                     "rame de la ligne 6 passant sur le viaduc de Bercy (« Paris metro train "
                     "passing by Bercy, where the line runs above ground »), Zoom H4e",
                     fmt="FLAC 48 kHz / 16 bits", auteur="Joseph Sardin & Axeline T."),
    "bsb_3515": _bsb(3515, "crowd-of-50-60-people-1-s3515.html", "Crowd of 50-60 People #1",
                     "brouhaha d'une foule de 50 à 60 personnes en intérieur, Neumann KM184 ORTF"),
    "bsb_1713": _bsb(1713, "little-parisian-street-s1713.html", "Little Parisian Street",
                     "rue de Paris en journée (rue des Croissants), Rode NT5 ORTF"),
    "bsb_1714": _bsb(1714, "wind-from-inside-1-s1714.html", "Wind from inside #1",
                     "vent entendu de l'intérieur d'un bâtiment, Rode NT5"),
    "bsb_0277": _bsb("0277", "train-horn-s0277.html", "Train horn #1",
                     "avertisseur pneumatique de train à deux tons, extérieur",
                     fmt="MP3 44,1 kHz 320 kbit/s (seul format proposé)",
                     auteur="DenisChardonnet", ext="mp3"),
    "bsb_0026": _bsb("0026", "electric-switch-s0026.html", "Electric switch",
                     "interrupteur électrique mécanique, studio",
                     fmt="MP3 44,1 kHz 96 kbit/s (seul format proposé)", ext="mp3"),
    "bsb_3061": _bsb(3061, "industrial-switch-1-s3061.html", "Industrial switch #1",
                     "gros interrupteur industriel (traité par l'auteur : « sound design »)"),
}
