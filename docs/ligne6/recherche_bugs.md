# Recherche : plantages sur iPhone, voix superposées, portes (agent BUGS, 5 décembre 2026)

## 1. « Le jeu plante et revient au menu d'accueil »

### Fidèle (sources)
- Sur iPhone, Safari met chaque page dans un processus « WebContent ». Quand ce processus
  dépasse sa mémoire (limite non publiée, qui dépend de la RAM et de la charge : ~1,5 Go
  « souple » d'après un ingénieur WebKit, parfois bien moins), iOS le tue (jetsam) et Safari
  **recharge la page** ; après plusieurs fois : « Un problème est survenu à plusieurs reprises ».
  Pour ce jeu, une page rechargée = écran de chargement puis **menu d'accueil**.
  - https://bugs.webkit.org/show_bug.cgi?id=300782 (rechargement en boucle, pages WebGL lourdes)
  - https://bugs.webkit.org/show_bug.cgi?id=256703 (application Wasm tuée sur iOS)
  - https://developer.apple.com/forums/thread/133449 (limite variable selon l'appareil)
  - https://discussions.unity.com/t/webgl-memory-increment-issue-and-crash-on-ios/894771
- Godot 4.3+ joue les sons sur le web en mode « échantillon » par défaut (sans fils
  d'exécution) : le son est décodé en PCM 32 bits dans le navigateur (Web Audio).
  https://godotengine.org/article/progress-report-web-export-in-4-3/
- Bogue Godot : en mode « échantillon », la mémoire augmente à chaque changement de flux d'un
  lecteur ; plantage sur mobile ; mémoire stable en mode « flux ». Corrigé seulement en 4.8
  (le jeu est en 4.7.2). https://github.com/godotengine/godot/issues/106098

### Mesuré dans ce dépôt (Chromium, jeu exporté, scratchpad/bugs/trajet_web.js)
- Mémoire WASM stable (100 → 121 Mo), nœuds et objets Godot stables sur un aller-retour
  complet (essai sans affichage tests/fumee/trajet_complet.gd : 600 à 900 nœuds, 3 000 objets,
  aucun orphelin, aucune erreur de script).
- **Sons enregistrés par le moteur (PCM) : +1 à chaque nouvelle phrase de voix**, 76 → 111 Mo
  en deux minutes, et ils ne sont jamais libérés même quand le flux l'est (garder 6 clips au
  lieu de tous ne change rien). Les 390 phrases du catalogue font 1 687 s : jusqu'à ~216 Mo de
  PCM supplémentaires sur une longue partie, en plus des ~110 Mo des bruitages.
- Correction : la voix joue en mode « flux » (accessibility/guide_vocal.gd).

### Seulement estimé
- La limite exacte de l'iPhone 13 (4 Go de RAM) n'est pas connue ; la qualité « auto » montait
  en « beau » (MSAA 4× sur un écran de densité 3 : ~100 Mo de mémoire graphique en plus,
  estimation 2532 × 1170 × 4 échantillons × 8 octets). Elle est désormais plafonnée à
  « normal » sur téléphone.
- Les bruitages (64 fichiers, audio/**, agent SON) restent en mode échantillon : leur coût est
  borné (~110 Mo de PCM mesurés quand presque tous ont joué) mais pourrait être réduit
  (mono, 22 kHz, ou mode flux pour les longues ambiances).

## 2. Une autre voix en même temps que les annonces et la radio

### Mesuré
- Deux canaux de voix : clips pré-enregistrés (lecteur Godot) et synthèse de l'iPhone
  (speechSynthesis, phrases sans clip). Le chien de garde de la file (0,6 s + 13 caractères/s
  + 2 s) passait au message suivant avant la fin réelle de la synthèse (plus lente, ou débit
  réduit) ; le message suivant, s'il avait un clip, était joué **pendant** que la synthèse
  parlait encore. Compté dans Chromium : jusqu'à 15 instants avec deux voix en 2 minutes.
- Correction : file unique, chien de garde calé sur le délai de secours de la page (4 s + 95 ms
  par caractère, divisé par le débit), tout nouveau message coupe l'autre canal, horloge réelle,
  textes identiques rapprochés (8 s) dits une seule fois ; voix.js ne relance plus une phrase
  coupée pendant son délai de 60 ms.

- Vérification après correction (Chromium, jeu exporté, 5 décembre 2026) : un chevauchement
  n'est compté que s'il est vu sur deux télémétries successives (la télémétrie part toutes les
  0,25 s de jeu et peut précéder, dans la même image, le changement de voix). Jour Nation →
  Denfert, aller-retour : 21 instants bruts sur 3 131 relevés, tous d'une seule télémétrie en
  retard ; nuit (22 h) Denfert → Nation, aller-retour avec marche jusqu'à la cabine arrière :
  16 bruts, **0 confirmé** sur 2 889 relevés. Mémoire stable : WASM 121 Mo, 59 à 61
  échantillons (bruitages seulement), 0 erreur de console.

## 2 bis. Rame immobile dans une rampe (blocage vu de nuit à l'essai fumée)
- Mesuré (moteur du jeu, tests/unit/test_bugs_plantages.gd) : rampe de 39 ‰ entre Bercy et
  Quai de la Gare (montée vers le viaduc). Rame arrêtée, 10 s de traction : T1 (33 %) 0 m,
  T2 (50 %) 9 m, T4 36 m. Fidèle dans l'esprit : un cran faible ne suffit pas à démarrer en
  forte rampe ; les chiffres exacts du MP89 ne sont pas vérifiés (seulement ressemblant).
- Le conducteur n'avait aucun retour : après 3 s immobile en traction, le jeu dit maintenant
  « La rame ne démarre pas dans la rampe : prenez un cran de traction plus fort. »

## 3. Portes
- Demande du joueur : aucune attente ni faute liée aux voyageurs. Pas de source externe : c'est
  un choix de jeu (seulement ressemblant : sur la vraie ligne, le conducteur ferme quand le
  quai est dégagé et le temps de stationnement écoulé).
