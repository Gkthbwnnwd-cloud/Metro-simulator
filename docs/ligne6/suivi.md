# Suivi des demandes du joueur (ligne 6, Nation ⇄ Place d'Italie)

Légende : ✅ fait · 🔧 en cours · ⏳ prévu (vague) · ⚠️ limite ou simplification à signaler

## Vague 1 : fondations
- ✅ Données OSM / IDFM du tronçon (`data/lines/M6.json`, sections tunnel/tranchée/viaduc/pont, environnement)
- ✅ Fiches de référence des 10 stations, du viaduc et du pont de Bercy (`docs/ligne6/stations/`)
- ✅ Son propre (cause des grésillements corrigée, sons réels CC0, tunnel / station / viaduc distincts)
- ✅ Voix d'annonce et de radio pré-enregistrées (292 phrases, voix libres, effets haut-parleur et radio)
- ✅ Option VoiceOver pendant la conduite · ✅ option « baisser le son quand une voix parle » · ✅ page Crédits
- ✅ Grande manette à gauche façon simulateur (réglage « grande manette » en secours), boutons de base, tableau de bord MP89CC
- ✅ Choix de la ligne et de la rame selon le trajet (MP89CC 5 voitures)

## Vague 2 : le monde de la ligne 6
- ✅ Stations souterraines fidèles (Nation quai central, Picpus, Daumesnil, Dugommier, Bercy, Place d'Italie)
- ✅ Air libre : Bel-Air (tranchée), viaduc Vincent-Auriol, **pont de Bercy**, stations aériennes (Quai de la Gare, Chevaleret, Nationale), Seine, immeubles, rues, voitures, arbres
- ✅ Ciel, jour / nuit, pluie, neige, adhérence
- ✅ Nation et toutes les stations souterraines corrigées (déc. 2026, agent Nation, voir `docs/ligne6/recherche_nation.md`) : exposition réduite (murs gris clair, plus de voûte blanche), adaptation de l'œil tunnel/station, sol de voie continu (plus de vide noir), voie sombre et fine (pistes, rails, barres, traverses), panneau ARRÊT mat hors gabarit, luminaires Mouton réalistes, quai de Nation à 6,5 m (OSM), escalier montant au bout est, panneaux à pictogrammes redessinés (M 1 2 9, RER A, Sortie), pas de heurtoir au bout en boucle
- ⚠️ Nation : positions des trémies estimées sur photos (escaliers absents d'OSM) ; voie de raccordement vers les lignes 1/2 non dessinée au-delà de l'aiguille
- ✅ Détails de vie : rats, affiches originales, objets (travaux : ⏳ vague 3)
- ✅ Menu : ligne 6, sens, station de départ, heure, météo
- ⏳ Rame MP89CC 5 voitures (extérieur, intérieur), cabine et pupitre fidèles en 3D

## Vague 3 : ligne vivante et exploitation
- ✅ Signaux et cantons, panneaux de vitesse (TIV) · ✅ aiguilles commandées (voir « Aiguilles » plus bas)
- ✅ Rames du jeu dans les deux sens (bruit, Doppler, phares, feux rouges), rames devant, alerte 300/200/100 m · ✅ perturbations (voir plus bas) · ⏳ ralentissements
- ✅ Conduite libre sans aide : pas de freinage automatique ni de limiteur ni de veille ; limite affichée pour information ; conséquences réelles (fautes au bilan, collision, déraillement en courbe ou sur aiguille, heurtoir, écran « Accident »)
- ✅ Bouton Radio : appeler le PCC (heure, retard, quai, signal, rame devant, recul après station brûlée) et répondre « Bien reçu »
- ✅ Son vérifié : limiteur + plafond doux, volumes lissés, polyphonie bornée, alerte si son bloqué, souffle du tunnel et joints forts à grande vitesse ; test automatique `tests/web/test_son.js`
- ✅ Stations Nation → Place d'Italie vérifiées une par une (`docs/ligne6/verification_stations.md`)
- ✅ Prolongement Place d'Italie → Denfert-Rochereau (Corvisart, Glacière, Saint-Jacques, Denfert-Rochereau) : données vérifiées, PK existants inchangés, trajets `nation_denfert_rochereau` / `denfert_rochereau_nation` ; menu de départ Nation ⇄ Denfert-Rochereau, annonces vocales, retour au terminus vers le bon trajet, tête de tunnel de Saint-Jacques à la largeur de la station (décembre 2026)
- ✅ Son du jeu rétabli dans le navigateur (bus des voix qui bouclait) ; secours iOS 26 ; bouton « Tester le son » avec cause probable
- ✅ Son de la voie (12/2026) : secousses de la vue presque supprimées (≈ 1 mm) ; joints de piste au rythme et à la hauteur de la vitesse, chocs aux aiguilles, frotteurs, tablier du viaduc ; son selon le lieu (tunnel, station, station aérienne, tranchée, viaduc, fondu tunnel ↔ air libre) ; rames du trafic entendues de la caméra active (Doppler, croisements, souffle, quai / escalier / couloir) ; volume par sous-couche (joints, courbes, vent, freins, rames croisées) ; enregistrements du joueur à Quai de la Gare ; `docs/ligne6/ajouter_mes_sons.md`
- ✅ Bruits des rails audibles sur iPhone (agent SON 2, 05/12/2026) : cause mesurée (99 % de l'énergie des joints sous 300 Hz, inaudible sur un haut-parleur de téléphone ; joints 13 à 18 dB SOUS le roulement ; mélange qui crêtait à 1,07 dans le limiteur) ; nouveau choc de joint (caisse / bogie / galet 300 Hz-4 kHz), joints jamais sautés, 5 à 12 dB au-dessus du roulement de 10 à 85 km/h, plus forts, plus rapides et plus aigus avec la vitesse ; roulement +21 dB de 10 à 70 km/h ; survitesse (au-delà de la limite) : grondement + vibrations de caisse + léger tremblement de la vue ; crissement / grincements en courbe selon rayon et excès de vitesse ; aiguilles 4 à 17 dB au-dessus du roulement ; tablier du viaduc audible ; tableau vrai / synthétisé dans `docs/ligne6/recherche_son.md` ; tests `tests/unit/test_son_rails.gd`
- ✅ Vrais sons de la voie (agent VRAIS SONS, 05/12/2026) : joints (5 lieux) et chocs d'aiguille tirés de vrais enregistrements (métro de Paris en tunnel, BigSoundBank 3040 ; tramway sur aiguille, Freesound 698204), vrai crissement en courbe (MBTA Green Line, Freesound 807112), vrai roulement acier aux aiguilles, vrai souffle du tunnel (MP 89), vrai compresseur, vrai grondement du viaduc de Bercy ; même système (rythme, force et hauteur selon la vitesse, version par lieu ; écho du tunnel / de la voûte / du viaduc calculé sur les vrais chocs) ; extraits mono 32 kHz ; restent synthétisés : frotteur, verrouillage d'aiguille au terminus, signaux ; tableau vrai / synthétisé dans `docs/ligne6/recherche_son.md` § 7 ; ⚠️ Wikimedia Commons (MP 89 de Lodaï, CC BY-SA) inaccessible (erreur 429)
- ✅ Station dépassée : jamais de retour automatique ; le PCC dit de poursuivre ; recul au levier sur autorisation radio (150 m, 10 km/h au plus)
- ⏳ Radio PCC encore plus fréquente (incidents, obstacles, vent, travaux)
- ⏳ Séquence d'arrêt complète, horloge, ponctualité, note de fin de trajet
- ⏳ Aller Nation → Place d'Italie puis retour ; terminus : sortir et changer de cabine (⚠️ Place d'Italie n'est pas un vrai terminus de la ligne 6 ; à Nation, la vraie ligne fait demi-tour par une boucle)

- ✅ Conduite libre : plus de déraillement (secousses fortes et chocs en courbe trop vite, aiguille talonnée = faute), bouton vert Ouvrir/Fermer, feux visibles de loin, réglage « Voix du jeu / VoiceOver / Aucune »
- ✅ Bel-Air : plus de sol dans le gabarit devant les têtes de tunnel (test automatique)
- ✅ Décor (agent DÉCOR, décembre 2026) : audit automatique sur toute la ligne (gabarit, caméra dans les deux sens, trous, herbe en tunnel, objets flottants) ; plus d'immeubles, rues ni trottoirs dans les tunnels ou sur les voies ; ponts de rue sur les tranchées ; plaques PK, TIV, signaux, heurtoir, réverbères posés ; murs de tranchée sans vagues ; voie chargée plus loin devant à l'air libre (`docs/ligne6/recherche_decor.md`)
- ⏳ Décor : sol manquant à côté des voies juste avant et après les quais de Nation ; z-fighting (≈ 270 cas relevés par l'audit, non traités) ; balises au sol
- ✅ Vidéos du joueur à Quai de la Gare (4/12/2026) : bande d'éveil beige sable à pastilles (et non jaune), bord de quai blanc, ballast de granit gris foncé ; rames du trafic en deux livrées (verte, rénovée blanc et bleu ciel), soufflets noirs entre voitures (test `test_livrees.gd`)
- ✅ Couleurs et lumière (agent COULEURS ET LUMIÈRE, 05/12/2026, `docs/ligne6/recherche_couleurs.md`) : les 14 stations ont leur style relu sur leur fiche (sièges rouge-orangé à Bel-Air, rouges à Chevaleret, bancs bordeaux à Nationale, blancs à Quai de la Gare ; bancs de Bercy plus noirs) ; plaques du nom bleu émail lisibles (plus de cartouche noir) ; vitres des rames montrant l'intérieur éclairé ; nuit : quais aériens éclairés presque comme en souterrain (Bel-Air et Saint-Jacques n'étaient plus que des ombres), rame à quai éclairée, halo de la ville et éclairage public sur le viaduc, projecteurs bleus sur les verrières ; test `test_couleurs_l6.gd`. ⏳ Sol des quais encore très sombre : exposition globale, partie de l'agent PIÉTON 2
- ✅ Commandes de cabine (agent COMMANDES, 04/12/2026) : manipulateur toujours à gauche (son et vibration de cran, neutre au doigt levé), Radio bleue à côté, colonne de droite Portes vert / Aiguille jaune (demander, appui long = confirmer) / Sortir carré rouge, Urgence rond rouge séparée ; tableau de bord à 6 voyants et tachymètre gradué
- ✅ Réglages web : « Désactiver VoiceOver pendant la conduite » (Oui par défaut, une seule voix), difficulté Facile / Réaliste, 5 nouveaux volumes (joints, courbes, vent, freins, rames croisées) ; radio et sécurité prioritaires dans la file des voix
- ⏳ Sortir de la cabine : le carré rouge appelle la sortie piéton, à brancher quand `BranchementPieton` sera dans `main.gd` (bouton « Sortir » de `boutons_cabine.gd` à retirer)
- ⏳ Saint-Jacques : annonce et voyageur malvoyant avec canne blanche
- ✅ Rames d'en face : arrêt à quai, portes qui s'ouvrent et se ferment (sonnerie), temps d'arrêt selon l'heure ; intervalles réels selon l'heure (sources : `docs/ligne6/recherche_trafic.md`) ; rames « Hors service » vers l'atelier d'Italie (⚠️ pas Saint-Fargeau, qui sert les lignes 3, 3 bis, 7 bis) ; trains de travaux la nuit avec gyrophare ; état des rames exposé au son et à la vue à pied (`docs/contrats/trafic.md`)
- ✅ Perturbations réalistes (menu « Incidents » : aucun, au hasard, ou un incident précis) : ligne coupée au-delà de Denfert-Rochereau → terminus partiel à Corvisart ou Place d'Italie (seules stations où le demi-tour est possible, d'après les aiguilles OSM ; ⚠️ Denfert ne le peut pas), signal en panne (marche à vue), rame en panne devant, malaise, signal d'alarme, colis suspect, coupure de courant ; radio PCC, annonces vocales, écrans de quai, partie « Incidents » au bilan, rappels du PCC nommés au bilan
- ⚠️ Couleurs des signaux du décor pas encore liées aux cantons ; perturbations non sauvegardées ; les autres rames ne sont pas touchées par une interruption
- ✅ Sortir de la cabine (agent PIÉTON, 12/2026) : le carré rouge fait sortir (`BranchementPieton` dans `main.gd`), petit bouton « Sortir » retiré ; bouton « Courant » à gauche du carré rouge
- ✅ Saint-Jacques : annonce radio du PCC, personne malvoyante animée (canne blanche qui balaie, montée lente, en tête de train) ; fermer avant sa montée = faute au bilan (`fermeture_malvoyant`)
- ⏳ Trains hors service vers l'atelier, trains de travaux la nuit, intervalles selon l'heure
- ✅ Aiguilles (agent AIGUILLES, 05/12/2026, `docs/ligne6/recherche_aiguilles.md`) : bouton jaune « Aiguille » qui agit tout de suite (Dévier / Normale, voix courte, moteur, lames animées) ; la rame suit vraiment la voie déviée (bretelles de Place d'Italie et Corvisart, voies de service) ; départ à contre-voie après le changement de cabine à Place d'Italie, bretelle à dévier ; talonnage, voie déviée trop vite et itinéraire erroné au bilan ; chocs de pointe et de cœur pour le son ; levier à pied près de chaque aiguille (procédure de secours : courant coupé, PCC, verrou, levier, rendu), voyant dit à la voix ; sons du moteur, du verrou, du levier et des lames (synthèse CC0) ; menu « Garage et dépôt » : rentrer à l'atelier d'Italie (A8), demi-tour à Place d'Italie · ⚠️ atelier et raccordements non dessinés au-delà de l'aiguille ; procédure à la main reconstituée (aucun règlement public trouvé)

## Vague 4 : hors de la cabine et voyageurs
- ✅ Sortir de la cabine à l'arrêt (portes fermées, frein serré, cabine verrouillée, bruits de porte et de pas), joystick à la place du manipulateur, regard au doigt, bancs, lampe, écrans d'information, souffle des rames, annonces de quai ; retour par « Entrer en cabine » ; la rame ne part pas sans le conducteur, retard compté et signalé par le PCC (`retard_pieton`)
- ✅ Changement de cabine à pied à Nation et Denfert-Rochereau (« Cette rame ne prend plus de voyageurs », marche le long de la rame, clé, essais) ; pause au terminus : café, collègues, cahier, toilettes, repas, rappel radio et sonnerie de départ (local du personnel raconté, pas dessiné)
- ✅ À pied, 2e vague (PIÉTON 2) : sortie à tout moment rame arrêtée (frein de maintien d'office, coupure du courant demandée d'office hors quai), glissement de caméra par la porte de cabine (0,85 s / 0,7 s au retour) ; vue à la 3e personne (petit personnage en gilet orange, caméra qui ne traverse ni murs ni rames), bouton « Vue » pour la 1re personne ; joystick 1,4 m/s, course au bord ; vue au doigt immédiate et multitouch, réglage « Vitesse de la vue à pied » (`sensibilite_vue`) ; pas ≈ 1,9 pas/s selon le sol ; voyageurs qui laissent 1,3 m et ne cachent pas la vue ; rames éclairées et lumière d'appoint à pied (Corvisart et stations aériennes la nuit) ; Nation : trémies à parapets, escaliers praticables, traversée du quai central (`docs/ligne6/recherche_pieton.md`)
- ⏳ Entrer dans les voitures voyageurs
- ✅ Voies dangereuses : 750 V mortels sans coupure, rame qui arrive, chute du quai ; coupure du courant demandée au PCC ; niches de refuge tous les 50 m en tunnel (on s'y abrite)
- ✅ Voyageurs animés qui attendent, descendent, montent, retiennent une porte ; affluence selon l'heure, le jour et la station ; arrivées continues ; temps d'arrêt allongé par la foule
- ⏳ PMR en fauteuil, poussettes, valises animées ; palette
- ✅ Pauses avec les collègues (au terminus, racontées)

## Vague 5 : jeu complet
- ⏳ Incidents aléatoires (malaise, signal d'alarme, panne de signalisation)
- ⏳ Tutoriel court, niveaux de difficulté
- ⏳ Caméras (cabine, extérieure, quai, intérieure, libre)
- ⏳ Performances iPhone, mode qualité réduite, sauvegarde automatique (existante, à étendre)
- ⏳ Accessibilité complète vérifiée (VoiceOver, contraste, voix) sur toutes les nouveautés

## Corrections de l'agent BUGS (5 décembre 2026, `docs/ligne6/recherche_bugs.md`)
- ✅ Plantage en conduite (retour au menu d'accueil sur iPhone = page rechargée par Safari, mémoire) : chaque phrase de voix restait décodée en mémoire (bogue Godot 4.7) ; la voix joue désormais en flux, qualité « auto » plafonnée à « normal » sur téléphone
- ✅ Demi-tour à l'arrêt au terminus partiel (perturbation « interruption ») : erreur de script à chaque image corrigée (core/exploitation.gd) ; essai fumée aller-retour + demi-tour (`tests/unit/test_fumee_trajet.gd`, `tests/fumee/trajet_complet.gd`)
- ✅ Une seule voix : plus de clip pendant que la synthèse parle encore ; aucun texte dit deux fois de suite
- ✅ Portes fermables quand le joueur veut : plus d'attente imposée, plus de faute ni de rappel liés aux voyageurs (Saint-Jacques reste une scène)
- ✅ Rampe de 39 ‰ vers le viaduc de Quai de la Gare : au cran T1 la rame ne démarre pas ; le jeu le dit désormais (« prenez un cran de traction plus fort »)
- ⚠️ Bruitages (audio/**, agent SON) encore décodés en mémoire (borné, ~110 Mo mesurés) : à alléger si des plantages persistent

## Demandes au joueur (photos / sons qu'il peut faire)
- Vidéo de la traversée du pont de Bercy (deux sens), sièges de Daumesnil / Bel-Air / Place d'Italie, sorties sur les quais, carreaux de Nation
- Sons MP89CC sur la ligne 6 (mode d'emploi : `docs/ligne6/ajouter_mes_sons.md`) : klaxon, portes sans sonnerie, cabine à 20/40/60 km/h en tunnel et sur le viaduc, démarrage et freinage, crans, compresseur, crissements
