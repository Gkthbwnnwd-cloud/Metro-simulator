# Recherche : commandes de cabine et VoiceOver (agent COMMANDES, 04/12/2026)

## Fidèle (sources publiques)

- **Matériel de la ligne 6** : rames MP 89 CC (conduite manuelle) sur pneus.
  Manipulateur combiné traction / freinage à une main, crans de traction en avant (haut à
  l'écran), freinage en arrière (bas), cran d'urgence au bout de la course.
  Sources : https://fr.wikipedia.org/wiki/MP_89 et https://en.wikipedia.org/wiki/MP_89
- **Vibration dans une page web** : `navigator.vibrate` (API Vibration du W3C) n'est pas
  disponible dans Safari sur iPhone ; le jeu web ne peut donc pas vibrer sur iPhone (le son
  du cran reste). Sources : https://developer.mozilla.org/fr/docs/Web/API/Vibration_API,
  https://caniuse.com/vibration, https://www.w3.org/TR/vibration/
- **VoiceOver** : une page web ne peut pas éteindre VoiceOver ; elle peut seulement ne rien
  lui donner à lire (`aria-hidden`, `inert`, pas de zone `aria-live`, pas de focus déplacé).
  Le joueur coupe VoiceOver par le raccourci d'accessibilité (triple clic sur le bouton
  latéral), décrit dans l'aide de l'iPhone (support.apple.com, « Raccourci accessibilité »).

## Estimé / ressemblant (aucune source libre)

- **Disposition du pupitre** : aucune photo ou plan libre du pupitre MP 89 CC n'a été trouvé
  avec une licence permettant de s'en inspirer précisément. La disposition du jeu (manette à
  gauche, Radio bleue à côté, Portes / Aiguille / Sortir à droite, Urgence en rond rouge)
  suit la demande du joueur et ressemble à un pupitre de métro, sans le copier.
- **Couleurs des boutons** (bleu radio, vert portes, jaune aiguille, rouge sortie et urgence) :
  choix d'accessibilité (couleur + forme + mot + son), pas des couleurs relevées sur la rame.
- **Demande d'aiguille au PCC** (appui = demander, appui long = confirmer) : procédure
  simplifiée pour le jeu ; la vraie procédure d'exploitation RATP n'est pas publique.
- **Conditions de sortie de cabine** (arrêté à quai, portes fermées, neutre, frein de maintien) :
  règle de prudence choisie pour le jeu, non tirée d'un règlement publié.
- Aucun logo, police, son ou voix RATP / IDFM n'est utilisé : icônes dessinées par code,
  sons et voix du projet.
