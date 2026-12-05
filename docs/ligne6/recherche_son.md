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

---

# Mise à jour du 05/12/2026 (agent SON 2) : « on n'entend pas bien les rails »

## 1. Mesure : ce qu'on entendait vraiment

Méthode : le **vrai** `AudioDirector` tourne sans haut-parleur à vitesse constante (8 s,
60 images/s, traction 0,4, limite 70 km/h) dans chaque lieu ; on relève le `volume_db` et la
hauteur de chaque lecteur et de chaque son ponctuel lancé ; un script Python **rejoue les vrais
fichiers** avec ces gains et hauteurs et mesure chaque groupe **dans la bande 300 Hz - 5 kHz** (ce
que rend le haut-parleur d'un iPhone 13, presque rien sous 200-300 Hz). Émergence des joints =
pointe (25 ms) des joints moins le niveau médian de tout le reste, dans cette bande. Contrôle dans
Chromium : `tests/web/test_son.js` enregistre la sortie réelle du jeu après le limiteur
(`MetroSon.analyserBandes`, `SON_WAV=x.wav` pour garder l'enregistrement).

AVANT la correction, cabine en tunnel, dBFS dans la bande 300 Hz - 5 kHz :

| km/h | roulement | joints | moteurs | ventilation | ambiance | émergence des joints | crête du mélange |
|---|---|---|---|---|---|---|---|
| 10 | -34 | **-63** | -42 | -40 | -41 | **-15 dB** | 0,30 |
| 30 | -21 | **-53** | -39 | -40 | -37 | **-18 dB** | 0,87 |
| 50 | -15 | **-45** | — | -40 | -34 | **-18 dB** | **1,07** |
| 70 | -15 | **-40** | — | -40 | -29 | **-14 dB** | 0,93 |
| 85 | -15 | **-37** | — | -40 | -28 | **-13 dB** | 0,92 |

Station : émergence -9 à -14 dB ; viaduc -5 à -11 dB ; tranchée -14 à -19 dB.

**Causes** (communes à toute la ligne, tous lieux, deux sens) :
1. **Choc de joint trop grave** : 99 % de son énergie sous 300 Hz (modes 72 / 118 / 240 Hz, le
   « clic » à 5 %). Sur un haut-parleur de téléphone : rien. Même défaut pour le tablier du viaduc.
2. **Joints 13 à 18 dB sous le roulement** (gain -6 dB, force 0,15 à 0,9).
3. **Mélange trop chaud** : crêtes 0,9 à 1,07 → le limiteur de `web/src/son.js` (seuil -3 dBFS,
   20:1, relâchement 150 ms) travaillait sans arrêt et **écrasait chaque choc**.
4. **Le roulement ne montait plus après 50 km/h** et rien ne changeait en survitesse.
5. **Polyphonie** : 10 lecteurs, un joint était **sauté** quand tous étaient pris.
6. Grincement en courbe à peine audible (-40 dB à 30-50 km/h sur R = 150 m).

Moteurs, ventilation et ambiance n'étaient pas trop forts : le défaut venait des joints et de la
crête du mélange.

## 2. Changements

- **Nouveau choc de joint** (synthèse, `sons_voie._joint_sec`) : « toum » du pneu (78 / 125 Hz),
  **« tok » de la caisse et du bogie 340-1 450 Hz**, clic métallique du galet de guidage sur
  l'éclisse de la barre (1,9 / 2,75 / 3,6 kHz, 7 ms après), rebond de suspension à 45 ms. Réponse
  de chaque lieu pré-calculée comme avant (tunnel, voûte, viaduc avec tablier et échos des
  façades, tranchée avec échos courts, air libre sec).
- **Joints selon la vitesse** (`MixageRame`) : un joint tous les 15 m (estimé) ; motif 2 essieux
  (2 m) puis bogie suivant (10 m) ; force 0,22 à 10 km/h → 1,0 à 70 km/h (+25 % en survitesse) ;
  hauteur 0,8 (sourd) → 1,3 (sec) → 1,5. À 10 km/h : un joint toutes les **5,4 s**, doux ; à
  70 km/h : 1,3 joint par seconde, fort et aigu.
- **Joints jamais sautés** : 12 lecteurs ponctuels ; sans lecteur libre (ou à 32 sons), un choc
  de voie reprend le lecteur du **plus ancien choc** (déjà dans sa traîne).
- **Roulement** : 0,18 → 1 de 0 à 70 km/h, × 0,65 ; grave de caisse × 0,45 ; **marge de -4 dB**
  sur tous les bruits (pas les signaux) : le limiteur reste au repos.
- **Survitesse** (limite de la voie + 2 km/h, pleine à +15 ; `main.gd` transmet `limite_kmh`) :
  boucle `grondement_survitesse` (roulement réel le plus rapide, caisse 180 / 420 Hz, claquements
  de panneaux 280-2 300 Hz, battement du lacet 4,3 / 7,1 Hz), rails plus forts, joints plus forts et
  plus secs, crissement en courbe ; **léger tremblement de la vue** (≤ 0,9 mm, 3 à 5 Hz).
- **Courbes** : `crissement_courbe` refait (roues de guidage par à-coups de collé-glissé, pneu qui
  ripe 350-1 400 Hz, claquements du frotteur) ; volume selon le rayon (< 400 m, rayons de
  `M6.json`), la vitesse, l'accélération latérale au-delà de 0,65 m/s² et la survitesse.
- **Aiguilles** : choc métallique +4 dB, force qui suit la vitesse (0,55 à 1,6).
- **Lieux** : tablier du viaduc avec tôle et poutres (310-940 Hz) et rivets ; tranchée plus ouverte.

## 3. Après la correction (mêmes mesures, dBFS dans la bande 300 Hz - 5 kHz)

| lieu | km/h | roulement | joints | survitesse | moteurs | ventilation | ambiance | tablier | émergence | crête |
|---|---|---|---|---|---|---|---|---|---|---|
| tunnel | 10 | -43 | -42 | — | -46 | -44 | -45 | — | +12 | 0,19 |
| tunnel | 30 | -29 | -33 | — | -43 | -44 | -41 | — | +8 | 0,36 |
| tunnel | 50 | -22 | -27 | — | — | -44 | -38 | — | +6 | 0,58 |
| tunnel | 70 | -21 | -24 | — | — | -44 | -33 | — | +7 | 0,68 |
| tunnel | 85 | -21 | -22 | -20 | — | -44 | -32 | — | +5 | 0,96 |
| station | 10 | -44 | -43 | — | -46 | -44 | -39 | — | +9 | 0,18 |
| station | 30 | -32 | -34 | — | -45 | -44 | -39 | — | +8 | 0,31 |
| station | 50 | -26 | -28 | — | — | -44 | -39 | — | +7 | 0,51 |
| station | 70 | -24 | -26 | — | — | -44 | -38 | — | +7 | 0,67 |
| station | 85 | -24 | -23 | -20 | — | -44 | -37 | — | +4 | 0,91 |
| viaduc | 10 | -46 | -45 | — | -46 | -44 | -41 | -63 | +10 | 0,17 |
| viaduc | 30 | -33 | -36 | — | -46 | -44 | -41 | -38 | +9 | 0,33 |
| viaduc | 50 | -28 | -31 | — | — | -44 | -41 | -34 | +8 | 0,48 |
| viaduc | 70 | -28 | -28 | — | — | -44 | -38 | -34 | +9 | 0,60 |
| viaduc | 85 | -27 | -26 | -20 | — | -44 | -37 | -34 | +5 | 0,88 |
| tranchée | 10 | -43 | -45 | — | -46 | -44 | -45 | — | +11 | 0,18 |
| tranchée | 30 | -30 | -36 | — | -44 | -44 | -44 | — | +7 | 0,34 |
| tranchée | 50 | -24 | -31 | — | — | -44 | -42 | — | +5 | 0,50 |
| tranchée | 70 | -23 | -28 | — | — | -44 | -37 | — | +6 | 0,61 |
| tranchée | 85 | -23 | -25 | -20 | — | -44 | -36 | — | +4 | 0,88 |

« 85 km/h » = 15 km/h au-dessus d'une limite de 70. Les moteurs s'effacent au-dessus de 40 km/h
(enregistrés vers 23 km/h, étirement borné à 0,6..1,6). Les voix ne sont pas dans ce tableau :
une seule à la fois, et elles baissent tous les bruits de 12 dB pendant qu'elles parlent.
Aiguilles (lames + cœur) : +4 à +17 dB au-dessus du reste. Courbe de 150 m : grincement -33 dB
à 30 km/h, -23 dB à 70 km/h (au niveau du roulement), davantage en survitesse.

Dans Chromium (`test_son.js`, sortie réelle à 70-80 km/h sur le viaduc de Bercy) : bande
300-5 000 Hz -20 à -33 dB contre -25 à -46 dB sous 300 Hz ; crête 0,86, aucun écrêtage ;
polyphonie ≤ 38 sources. Les joints se voient au spectrogramme (traits verticaux jusqu'à 6 kHz) ;
le décompte automatique des chocs est seulement informatif (la voix « trop vite… » et les rames
croisées s'y mêlent).

Limite honnête : ce sont des **mesures de signal**, pas une écoute ; le haut-parleur de
l'iPhone 13 est approché par la bande 300 Hz - 5 kHz. **À confirmer à l'oreille par le joueur.**

## 4. Enregistrements libres cherchés (05/12/2026)

| Enregistrement | Matériel | Licence | Décision |
|---|---|---|---|
| [Mp89-ca-19-SL-PC.ogg](https://commons.wikimedia.org/wiki/File:Mp89-ca-19-SL-PC.ogg) (Lodaï, 131 s, intérieur, départ → pleine vitesse → arrivée, ligne 14) | MP 89 CA | CC BY-SA 4.0 | **meilleur candidat** ; **pas intégré** : téléchargement refusé par Wikimedia (erreur 429) depuis l'environnement de l'agent ; fichier dérivé à publier en CC BY-SA ; annonces de la ligne 14 à retirer |
| [Mp89-arrivé-int.ogg](https://commons.wikimedia.org/wiki/File:Mp89-arriv%C3%A9-int.ogg) (Lodaï, 35 s) | MP 89 CA, arrivée en souterrain | CC BY-SA 4.0 | candidat (même blocage) |
| [Depart-mp89ca.ogg](https://commons.wikimedia.org/wiki/File:Depart-mp89ca.ogg) (Lodaï, 26 s) | MP 89 CA, départ en extérieur | CC BY-SA 4.0 | candidat |
| [Arrivée et départ d'une rame MP 59](https://commons.wikimedia.org/wiki/File:Arriv%C3%A9e_et_d%C3%A9part_d%27une_rame_MP_59.ogg) (Litlok, ligne 11) | MP 59 | CC BY-SA 4.0 | vu du quai, autre matériel : non |
| [Arrivée et départ d'une rame MP 05](https://commons.wikimedia.org/wiki/File:Arriv%C3%A9e_et_d%C3%A9part_d%27une_rame_MP05.flac) (Litlok, ligne 14) | MP 05 | CC BY-SA 4.0 | vu du quai : non |
| [Machine-départ-nation-ligne-6.oga](https://commons.wikimedia.org/wiki/File:Machine-d%C3%A9part-nation-ligne-6.oga) | signal de départ RATP | CC BY 4.0 | **non** : son officiel RATP |
| Freesound / Openverse : Montréal (MR-73), Lyon, Marseille | — | — | rien de libre et clairement identifié |

## 5. Vidéos du joueur : voix de passants ?

Extraits intégrés (`audio/sons/joueur/rame_depart_quai_aerien.wav` 11,9 s,
`rame_arrivee_quai_aerien.wav` 3,9 s) et `.mov` d'origine, fenêtres de 1 s : modulation
« syllabique » 3-8 Hz de la bande 300-3 400 Hz, voisement (F0 85-300 Hz) et variation de F0.
Témoin positif : foule BigSoundBank 3515 (35 % de fenêtres « parole probable ») ; témoins
négatifs : roulement Freesound 141591 (4 %), passage BSB 3596 (0 %). Départ : 2 fenêtres sur 44
(5 %, comme un roulement seul), au passage de la rame ; arrivée : 0 sur 12. Spectrogramme :
aucune strie syllabique ni harmonique glissante de voix ; seulement les raies des onduleurs
(≈ 350 / 700 / 1 200 Hz), la bosse du passage et un sifflement bref à 3,2 kHz à l'arrivée (frein
ou oiseau). **Aucun passage douteux trouvé, rien retiré** ; à confirmer à l'oreille par le joueur.

## 6. Tableau honnête : chaque son

| Son (fichier) | Origine | Source et licence |
|---|---|---|
| Roulement des pneus lent / moyen / rapide, grave de caisse, « rails » (roues de guidage), variantes de lieu | **vrai enregistrement modifié** (souffle réduit, vitesse rendue constante, bandes, boucles, lieu pré-calculé) | Freesound 141591, Mxsmanic, MP 89 CA ligne 14, CC0 |
| Moteurs, onduleurs, freinage électrique, frottement de fin de freinage, fin d'arrêt, détente d'air, ventilation | **vrai enregistrement modifié** | Freesound 141591, CC0 |
| `grondement_survitesse` | **enregistrement modifié + synthèse** (claquements de panneaux et battement synthétisés) | Freesound 141591 CC0 + projet CC0 |
| `roulement_fer` (aiguilles) | ~~enregistrement modifié (résonances acier ajoutées)~~ → **vrai** depuis le § 7 | voir § 7 |
| `joint_piste_*` (joints, 5 lieux) | ~~synthèse~~ → **vrai** depuis le § 7 | voir § 7 |
| `aiguille_choc_*` (roues de sécurité, lames et cœur) | ~~synthèse~~ → **vrai** depuis le § 7 | voir § 7 |
| `frotteur_rampe` | **synthèse** (toujours) | projet, CC0 |
| `crissement_courbe`, `vibration_viaduc`, `vent_tunnel`, `compresseur` | ~~synthèse~~ → **vrais** depuis le § 7 | voir § 7 |
| Ambiances tunnel / quai / viaduc | **vrais enregistrements modifiés** (lieu pré-calculé) | BigSoundBank 3042, 3515, 1713, 1714, CC0 |
| Portes, klaxon, crans du manipulateur | **vrais enregistrements modifiés** (sonnerie d'origine retirée des portes) | BigSoundBank 3042, 0277, 0026, 3061, CC0 |
| Rames du trafic vues de l'extérieur, croisement sur le viaduc | **vrais enregistrements** (ligne 6, viaduc de Bercy), modifiés | BigSoundBank 3595 / 3596, CC0 |
| `croisement_tunnel` | **enregistrement modifié + synthèse** (coup de pression) | BigSoundBank 3596 CC0 + projet |
| Départ / arrivée vus du quai aérien | **vrais enregistrements du joueur** (Quai de la Gare), fondus seulement | le joueur |
| Sonnerie de fermeture, carillon, bips, alertes, radio, bouton, test | **synthèse** (compositions originales) | projet, CC0 |

Rien de RATP / IDFM n'est copié ; crédits dans la page Crédits seulement.

---

# 7. Mise à jour du 05/12/2026 (agent VRAIS SONS) : de vrais enregistrements partout où c'est possible

Demande du joueur : « de vrais sons enregistrés, pas des sons fabriqués », réalisme complet dans
les courbes et aux aiguillages en tunnel (grincement, choc d'aiguille, écho et résonance du
tunnel), le son suit toujours la vitesse et l'endroit.

## 7.1 Où j'ai cherché

- **Freesound** (pages publiques ; aperçus « HQ » mp3 publics, même œuvre et même licence que
  l'original) : une quarantaine de recherches (« rail joint », « clickety clack », « train switch »,
  « railway points », « metro squeal », « wheel squeal », « flange squeal », « metro interior »,
  « metro paris », « montreal metro », « metro marseille », « metro mexico », « metro santiago »,
  « sapporo subway », « VAL », « TGV », « TER », « train air compressor »…). Licences relues sur la
  page de chaque son retenu (CC0 ou CC BY 4.0 seulement ; rien en NC / ND).
- **BigSoundBank** (CC0) : recherches « metro », « train », « tram », « rail », « subway ».
- **Wikimedia Commons** : API et téléchargement (`upload.wikimedia.org`) refusés avec une
  **erreur 429** depuis l'environnement de l'agent (un seul essai espacé, User-Agent honnête) ;
  rien contourné. Les fichiers de Lodaï (MP 89 CA, CC BY-SA 4.0, § 4) restent à intégrer plus
  tard.
- archive.org et Sonniss : rien de plus précis que Freesound / BigSoundBank pour ces bruits.

## 7.2 Analyse (je ne peux pas écouter)

Chaque fichier candidat est décodé (ffmpeg) et analysé en Python (numpy / scipy) :
spectrogramme (vérifié à l'œil, image par image), niveau dans la bande 300 Hz - 5 kHz, souffle
5-10 kHz, écrêtage, **chocs** (pointe de 8 ms dans la bande téléphone au-dessus de la médiane
glissante d'1 s : émergence, fond, centroïde, part au-dessus de 300 Hz, chocs voisins), **raies
de crissement** (raie étroite > 18 dB au-dessus du voisinage, 0,8-8 kHz) et **voix probable**
(modulation syllabique 3-8 Hz + voisement 85-300 Hz ; témoins : foule BigSoundBank 3515 = 18 %
des secondes, trajet bavard Freesound 141592 = 2 %). Sont rejetés : tout passage avec buzzer de
portes, sonnerie, annonce ou voix, tout choc pendant un arrêt en station (portes, voyageurs),
tout extrait écrêté.

Pièges évités grâce à l'analyse :
- Freesound 141591 (MP 89, ligne 14) : ses seuls chocs nets (75-97 s) tombent **pendant l'arrêt
  en station** (avant la détente d'air de 98 s) : portes ou voyageurs, pas la voie → rejetés.
- BigSoundBank 2727 (« Train car ») : nombreux chocs nets, mais **train arrêté** (fond à -48 dB) :
  bagages, portes, pas des joints → rejeté.
- BigSoundBank 3040 : le buzzer de fermeture des portes (raies 300-3 000 Hz à 37-40 s et
  101,6-104,8 s) et les claquements de portes qui suivent (105-108 s) sont exclus.
- Métros sur pneus (Marseille 399530, Santiago 420824 / 450288, Mexico 645672, Montréal
  850806) : très peu de chocs, tous sourds (centroïde 170-250 Hz, 90 % de l'énergie sous 300 Hz) :
  c'est ce qu'on attend du pneu, mais inaudible sur un haut-parleur d'iPhone et trop rare pour
  en tirer un bon extrait.

## 7.3 Ce qui est retenu (chaque son → vrai ou synthétisé)

| Son du jeu | Origine maintenant | Source, extrait, licence | Fidèle / ressemblant |
|---|---|---|---|
| `joint_piste_tunnel / _station / _air_libre / _viaduc / _tranchee` | **VRAI** choc de joint | BigSoundBank 3040 « Old metro interior » (Joseph Sardin, CC0), 125,875-126,235 s : rame du métro de Paris qui accélère en souterrain (ligne non précisée) ; les chocs y vont **par paires espacées de 0,22-0,25 s** (les deux essieux d'un bogie sur un joint) ; choc isolé, émergence 15 dB | RESSEMBLANT : roues en acier (la ligne 6 roule sur pneus : choc adouci, passe-bas 4,5 kHz) |
| `aiguille_choc_tunnel / _station` | **VRAI** choc acier sur appareil de voie | BigSoundBank 3040, 30,47-30,95 s (approche de station, choc le plus net : 21 dB) | FIDÈLE dans le principe : sur la ligne 6, aux aiguilles, ce sont des roues **en acier** (roues de sécurité) qui touchent les rails |
| `aiguille_choc_air_libre` | **VRAI** | Freesound 698204 « Tram passing through the switch » (alexdarek, CC0), 12,52-12,80 s, tramway qui franchit lentement une aiguille à l'air libre | RESSEMBLANT (tramway, pas MP 89) |
| `crissement_courbe` | **VRAI** crissement en courbe | Freesound 807112 « GREENLINE_001 » (bit101, CC0) : « MBTA Green Line in downtown Boston screeching as it rounds a corner » (tunnel du centre de Boston), 2,9-6,45 s : raies stables 1,57 et 2,81 kHz, aucune voix ; bande 600-4 800 Hz, boucle de 2,8 s | RESSEMBLANT (roues en acier ; sur pneus, le grincement vient des roues de guidage et du pneu qui ripe) |
| `roulement_fer` (zone d'aiguille) | **VRAI** roulement acier sur rail | BigSoundBank 3040, 62-79 s (palier sans choc ni voix), bande 120-5 000 Hz, boucle de 4 s ; vitesse de référence **estimée** 40 km/h | FIDÈLE (rame de Paris en souterrain) |
| `vent_tunnel` | **VRAI** (grave du roulement réel) | Freesound 141591 (MP 89 CA ligne 14, CC0), 131-148 s, bande 60-900 Hz | FIDÈLE (MP 89 en tunnel) |
| `vibration_viaduc` | **VRAI** | BigSoundBank 3595 « Subway underpass #1 » (CC0) : **rame de la ligne 6 sur le viaduc de Bercy**, bande 45-1 100 Hz (grondement du tablier), boucle de 2 s | FIDÈLE (bon viaduc, bonne ligne) mais entendu de la rue, pas de la cabine |
| `compresseur` | **VRAI** | Freesound 349145 « Tilt Train Compressor » (Yoyodaman234, CC0), 6-28 s, compresseur sous la caisse d'un train, passe-bas 2,5 kHz (à travers le plancher) | RESSEMBLANT (pas une MP 89) |
| Écho et résonance du tunnel, voûte de station, tablier et façades du viaduc, murs de la tranchée sur les chocs | **calcul** appliqué aux vrais chocs (Safari n'a pas d'effet en temps réel : réponses pré-calculées comme avant) | — | ESTIMÉ. Les chocs du tunnel ont en plus leur **vraie** acoustique de tunnel (enregistrés en tunnel) |
| `frotteur_rampe` (frotteur qui quitte la barre de guidage) | **synthèse** (inchangé) | aucun enregistrement libre d'un frotteur de métro sur pneus trouvé | ESTIMÉ |
| `joint_rail` (lames d'aiguille qui se verrouillent au terminus) | **synthèse** (inchangé) | seul candidat : levier d'aiguille manuel de 1971 (Freesound 334139, CC BY 4.0) : pas le même bruit qu'un moteur d'aiguille → refusé | ESTIMÉ |
| `grondement_survitesse` | vrai roulement MP 89 + claquements de caisse **synthétisés** (inchangé) | Freesound 141591 | RESSEMBLANT |
| `croisement_tunnel` | vrai passage (BSB 3596) + coup de pression **synthétisé** (inchangé) | BigSoundBank 3596 | RESSEMBLANT |
| `choc` (collision), sonnerie de fermeture, carillon, bips, alertes, radio, bouton, test | **synthèse** (inchangé) : signaux et compositions originales, jamais de son RATP | projet, CC0 | — |
| Tout le reste (roulement des pneus, moteurs, freins, portes, klaxon, crans, ambiances, rames du trafic, enregistrements du joueur) | **vrais** (inchangé, voir § 6) | | |

Traitement des chocs réels : extrait de 0,3 à 0,5 s, passe-haut 40 Hz, passe-bas, puis une
**enveloppe qui suit la décroissance naturelle du choc** (0,07 s pour un joint, 0,12 s pour une
aiguille) : le bruit de roulement enregistré autour s'éteint avec le choc au lieu de s'arrêter
net (le jeu a déjà son propre roulement). Le jeu garde **le même système** qu'avant : un joint
tous les 15 m (estimé), motif 2 essieux puis bogie suivant, force 0,22 → 1,0 et hauteur 0,8 → 1,5
selon la vitesse, plus fort en survitesse ; aux aiguilles, chocs aux lames et au cœur (positions
OSM) ; crissement selon le rayon, la vitesse, l'accélération latérale et la survitesse ; une
version de chaque choc par lieu.

Mémoire de l'iPhone : les nouveaux extraits sont en WAV **mono 32 kHz**, courts (0,3 à 1,4 s pour
les chocs, 2 à 8 s pour les boucles) ; ces 13 fichiers pèsent 2,1 Mo au total (contre 2,6 Mo
pour les anciens ; `vent_tunnel` et `vibration_viaduc` restent à 44,1 kHz).

## 7.4 Mesures après le passage aux vrais sons

Méthode : le vrai `AudioDirector` tourne sans haut-parleur à vitesse constante dans chaque
lieu ; niveau « téléphone » = `volume_db` du lecteur + niveau du fichier dans la bande
300 Hz - 5 kHz (manifeste) ; joints et aiguilles = pointe la plus forte (25 ms), roulement =
somme des boucles de roulement. Script : même calcul que `tests/unit/test_son_rails.gd`.
« Avant » = sons synthétisés du § 2 mesurés de la même façon (les chiffres du § 3 venaient
d'un rejeu Python, pas comparables un à un).

| lieu | km/h | roulement (dB) | joints avant → vrais | émergence des joints avant → vrais | aiguilles : émergence avant → vrais |
|---|---|---|---|---|---|
| tunnel | 10 | -39.2 | -24.2 → **-26.2** | +15.0 → **+13.0** dB | +18.4 → **+20.9** dB |
| tunnel | 30 | -28.2 | -19.7 → **-21.7** | +8.5 → **+6.5** dB | +10.2 → **+12.7** dB |
| tunnel | 50 | -25.7 | -16.8 → **-18.8** | +8.9 → **+6.9** dB | +9.8 → **+12.3** dB |
| tunnel | 70 | -23.1 | -14.6 → **-16.6** | +8.6 → **+6.5** dB | +8.9 → **+11.4** dB |
| tunnel | 85 | -23.1 | -12.6 → **-14.7** | +10.5 → **+8.5** dB | +9.8 → **+12.3** dB |
| station | 10 | -41.3 | -26.6 → **-25.6** | +14.8 → **+15.7** dB | +20.0 → **+21.4** dB |
| station | 30 | -30.8 | -22.1 → **-21.2** | +8.7 → **+9.6** dB | +12.3 → **+13.7** dB |
| station | 50 | -28.3 | -19.1 → **-18.2** | +9.2 → **+10.1** dB | +12.0 → **+13.3** dB |
| station | 70 | -25.7 | -17.0 → **-16.0** | +8.7 → **+9.7** dB | +11.0 → **+12.4** dB |
| station | 85 | -25.7 | -15.0 → **-14.1** | +10.7 → **+11.6** dB | +11.9 → **+13.3** dB |
| viaduc | 10 | -43.7 | -26.0 → **-24.3** | +17.7 → **+19.4** dB | +24.3 → **+21.8** dB |
| viaduc | 30 | -33.9 | -21.6 → **-19.8** | +12.4 → **+14.1** dB | +17.3 → **+14.8** dB |
| viaduc | 50 | -31.7 | -18.6 → **-16.9** | +13.1 → **+14.8** dB | +17.2 → **+14.7** dB |
| viaduc | 70 | -29.2 | -16.4 → **-14.7** | +12.7 → **+14.5** dB | +16.3 → **+13.8** dB |
| viaduc | 85 | -29.2 | -14.5 → **-12.8** | +14.6 → **+16.4** dB | +17.2 → **+14.6** dB |
| tranchee | 10 | -42.7 | -26.1 → **-25.7** | +16.6 → **+17.0** dB | +21.9 → **+24.4** dB |
| tranchee | 30 | -32.4 | -21.6 → **-21.2** | +10.8 → **+11.2** dB | +14.4 → **+16.9** dB |
| tranchee | 50 | -30.1 | -18.7 → **-18.3** | +11.4 → **+11.8** dB | +14.2 → **+16.7** dB |
| tranchee | 70 | -27.5 | -16.5 → **-16.1** | +11.0 → **+11.4** dB | +13.3 → **+15.8** dB |
| tranchee | 85 | -27.5 | -14.6 → **-14.2** | +13.0 → **+13.4** dB | +14.2 → **+16.7** dB |

Le nouveau mélange garde l'équilibre voulu par le joueur (joints nettement au-dessus du
roulement, de +6 à +19 dB ; aiguilles +11 à +24 dB), à ±2 dB de l'ancien. Crissement en courbe
(boucle réelle normalisée au même niveau RMS) : identique à avant, -43 dB (R = 300 m, 30 km/h)
→ -25 dB (R ≤ 150 m à 70 km/h, au niveau du roulement), plus aigu et plus fort en survitesse.


Limite honnête : mesures de signal, pas une écoute. **À confirmer à l'oreille par le joueur**,
surtout : le choc de joint (roues en acier adouci, alors que la ligne 6 roule sur pneus) et le
crissement (tramway / métro léger de Boston, pas une MP 89).
