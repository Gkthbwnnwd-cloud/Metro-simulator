# Recherche : le son de la ligne 6 (MP89CC sur pneus)

Recherche du 04/12/2026 (agent SON). Complète `docs/ligne6/sources_recherche_2026-12.md` (§ 4,
sons libres) et `docs/contrats/audio.md`.

## Ce qu'on sait du roulement sur pneus (sources)

| Fait | Source | Statut |
|---|---|---|
| La ligne 6 roule sur **pistes en profilés d'acier** (poutrelles lisses ou rainurées), pas sur béton | [Métro sur pneumatiques (fr.wikipedia)](https://fr.wikipedia.org/wiki/M%C3%A9tro_sur_pneumatiques) | FIDÈLE |
| Les **barres de guidage** portent le courant (750 V), capté par des **frotteurs** | idem | FIDÈLE |
| Les **roues de sécurité en acier** (un peu plus petites que les pneus) ne touchent les rails **qu'aux aiguilles** (les boudins guident la rame dans l'appareil) | idem | FIDÈLE |
| Ligne 6 passée sur pneus en 1974 **pour réduire le bruit et les vibrations du viaduc** (≈ 45 % aérien) | idem ; [Ligne 6 (techno-science)](https://www.techno-science.net/glossaire-definition/Ligne-6-du-metro-de-Paris.html) | FIDÈLE |
| Les défauts locaux (aiguilles, joints) sont les sources de bruit et de vibration les plus marquées d'un métro | article de synthèse sur les vibrations en transport urbain ([PMC7216096](https://pmc.ncbi.nlm.nih.gov/articles/PMC7216096)) — rail en général | RESSEMBLANT (pas propre aux pneus) |
| Mesures de bruit « métro pneus » sur le viaduc de la ligne 6 (boulevard Pasteur) | [PPBE de Paris (préfecture IDF)](https://www.prefectures-regions.gouv.fr/ile-de-france/Documents-publications/Consultations/PLAN-DE-PREVENTION-DU-BRUIT-DANS-L-ENVIRONNEMENT-DES-INFRASTRUCTURES-DE-TRANSPORT-FERROVIAIRE) | chiffres détaillés non trouvés |

Vidéos de référence (écoute seulement, rien n'est copié) : celles listées dans
`sources_recherche_2026-12.md` § 3 (MP89 à Nationale, Bercy ↔ Quai de la Gare sur le pont).

## Les deux vidéos du joueur (Quai de la Gare, station aérienne)

Audio extrait avec ffmpeg (PCM 48 kHz mono de l'iPhone), analysé au spectrogramme :

- **IMG_2794 (rame qui repart, 11,9 s)** : on voit nettement la **porteuse des onduleurs
  vers 1 200 Hz** à l'arrêt puis les **raies des moteurs qui montent** (≈ 500 → 800 Hz et
  1 100 → 1 400 Hz) entre 2 et 5 s — exactement ce que le jeu avait déjà mesuré sur
  l'enregistrement de la ligne 14 (« porteuse ≈ 1 190 Hz ») : confirmation. Ensuite, le passage
  de la rame (bosse 150-500 Hz vers 6-8 s) puis l'éloignement.
- **IMG_2795 (MP89 vert qui arrive, 3,9 s)** : montée régulière du roulement, énergie surtout
  entre 150 et 2 000 Hz, peu d'aigus.
- **Rythme des joints** : autocorrélation de l'enveloppe (trois bandes) : **aucun claquement
  périodique net**, seulement des coups sourds irréguliers. C'est cohérent avec le pneu : les
  joints de piste s'entendent comme des « toum » étouffés, pas comme le « tac-tac » d'un métro
  fer. Le jeu les garde discrets et graves.
- **Voix** : aucune structure de parole (formants, harmoniques glissantes) vue au
  spectrogramme ; **à confirmer à l'oreille par le joueur** (je ne peux pas écouter).
- Utilisés tels quels (fondus, crête -1,5 dBFS) comme sons « départ / arrivée vus du quai d'une
  station aérienne » (`audio/sons/joueur/`).

## Ce que le jeu fait, et à quel point c'est fidèle

| Son | Comment | Statut |
|---|---|---|
| Roulement des pneus, roues de guidage, moteurs, onduleurs, freins électrique puis mécanique, air, ventilation | enregistrement réel MP 89 (Freesound 141591, CC0), déjà en place | FIDÈLE (rame sœur MP 89 CA, ligne 14) |
| Départ / arrivée vus du quai aérien | **enregistrements du joueur** à Quai de la Gare | FIDÈLE |
| Rame de la ligne 6 vue de l'extérieur (boucle) et croisement sur le viaduc | BigSoundBank 3595 / 3596 (CC0), viaduc de Bercy | FIDÈLE (lieu et ligne) |
| Joints de piste : choc sourd, rythme = vitesse / 15 m, motif « ta-tac … ta-tac » (2 essieux × 2 bogies) | synthèse | ESTIMÉ : espacement 15 m, empattement 2 m, entraxe 10 m non sourcés |
| Choc des roues de sécurité aux aiguilles (lames, cœur), roulement acier sur l'appareil, frotteur qui quitte / retrouve la barre | synthèse (choc), réel retraité (roulement acier) ; positions des aiguilles d'après OSM (`M6.json`) | principe FIDÈLE, timbre ESTIMÉ |
| Grondement du tablier métallique du viaduc | synthèse (modes 47-415 Hz) | ESTIMÉ |
| Écho du tunnel, de la voûte, des façades et de la Seine (viaduc), des murs (tranchée) | réponses pré-calculées par lieu (Safari : pas d'effet en temps réel) | ESTIMÉ (distances plausibles : façades ≈ 25 m, quais ≈ 50 m) |
| Croisement en tunnel (coup de pression + souffle) | passage réel (3596) dans un tunnel pré-calculé + coup de pression synthétique | RESSEMBLANT |
| Doppler, atténuation 1/d, étouffement (fond du quai, escalier, couloir, cabine) | calcul physique simple | FIDÈLE dans le principe, réglages ESTIMÉS |

## Ce qui manque encore

- Aucun enregistrement libre **en cabine de MP89CC sur la ligne 6** trouvé (le roulement vient
  de la ligne 14) ; ni de joints ou d'aiguilles de la ligne 6 isolés. Les enregistrements du
  joueur sont le meilleur moyen de combler cela : voir `docs/ligne6/ajouter_mes_sons.md`.
- Les fichiers Commons CC BY 4.0 « à bord d'un MP 73 » (Philt3r) ne sont pas utilisés : autre
  matériel, et ils contiennent des annonces.
