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
- ✅ Détails de vie : rats, affiches originales, objets (travaux : ⏳ vague 3)
- ✅ Menu : ligne 6, sens, station de départ, heure, météo
- ⏳ Rame MP89CC 5 voitures (extérieur, intérieur), cabine et pupitre fidèles en 3D

## Vague 3 : ligne vivante et exploitation
- ✅ Signaux et cantons, panneaux de vitesse (TIV) · ⏳ aiguilles commandées
- ✅ Rames du jeu dans les deux sens (bruit, Doppler, phares, feux rouges), rames devant, alerte 300/200/100 m · ✅ perturbations (voir plus bas) · ⏳ ralentissements
- ✅ Conduite libre sans aide : pas de freinage automatique ni de limiteur ni de veille ; limite affichée pour information ; conséquences réelles (fautes au bilan, collision, déraillement en courbe ou sur aiguille, heurtoir, écran « Accident »)
- ✅ Bouton Radio : appeler le PCC (heure, retard, quai, signal, rame devant, recul après station brûlée) et répondre « Bien reçu »
- ✅ Son vérifié : limiteur + plafond doux, volumes lissés, polyphonie bornée, alerte si son bloqué, souffle du tunnel et joints forts à grande vitesse ; test automatique `tests/web/test_son.js`
- ✅ Stations Nation → Place d'Italie vérifiées une par une (`docs/ligne6/verification_stations.md`)
- ✅ Prolongement Place d'Italie → Denfert-Rochereau (Corvisart, Glacière, Saint-Jacques, Denfert-Rochereau) : données vérifiées, PK existants inchangés, trajets `nation_denfert_rochereau` / `denfert_rochereau_nation` ; menu de départ Nation ⇄ Denfert-Rochereau, annonces vocales, retour au terminus vers le bon trajet, tête de tunnel de Saint-Jacques à la largeur de la station (décembre 2026)
- ✅ Son du jeu rétabli dans le navigateur (bus des voix qui bouclait) ; secours iOS 26 ; bouton « Tester le son » avec cause probable
- ✅ Station dépassée : jamais de retour automatique ; le PCC dit de poursuivre ; recul au levier sur autorisation radio (150 m, 10 km/h au plus)
- ⏳ Radio PCC encore plus fréquente (incidents, obstacles, vent, travaux)
- ⏳ Séquence d'arrêt complète, horloge, ponctualité, note de fin de trajet
- ⏳ Aller Nation → Place d'Italie puis retour ; terminus : sortir et changer de cabine (⚠️ Place d'Italie n'est pas un vrai terminus de la ligne 6 ; à Nation, la vraie ligne fait demi-tour par une boucle)

- ✅ Conduite libre : plus de déraillement (secousses fortes et chocs en courbe trop vite, aiguille talonnée = faute), bouton vert Ouvrir/Fermer, feux visibles de loin, réglage « Voix du jeu / VoiceOver / Aucune »
- ✅ Bel-Air : plus de sol dans le gabarit devant les têtes de tunnel (test automatique)
- ✅ Vidéos du joueur à Quai de la Gare (4/12/2026) : bande d'éveil beige sable à pastilles (et non jaune), bord de quai blanc, ballast de granit gris foncé ; rames du trafic en deux livrées (verte, rénovée blanc et bleu ciel), soufflets noirs entre voitures (test `test_livrees.gd`)
- ⏳ Saint-Jacques : annonce et voyageur malvoyant avec canne blanche
- ✅ Rames d'en face : arrêt à quai, portes qui s'ouvrent et se ferment (sonnerie), temps d'arrêt selon l'heure ; intervalles réels selon l'heure (sources : `docs/ligne6/recherche_trafic.md`) ; rames « Hors service » vers l'atelier d'Italie (⚠️ pas Saint-Fargeau, qui sert les lignes 3, 3 bis, 7 bis) ; trains de travaux la nuit avec gyrophare ; état des rames exposé au son et à la vue à pied (`docs/contrats/trafic.md`)
- ✅ Perturbations réalistes (menu « Incidents » : aucun, au hasard, ou un incident précis) : ligne coupée au-delà de Denfert-Rochereau → terminus partiel à Corvisart ou Place d'Italie (seules stations où le demi-tour est possible, d'après les aiguilles OSM ; ⚠️ Denfert ne le peut pas), signal en panne (marche à vue), rame en panne devant, malaise, signal d'alarme, colis suspect, coupure de courant ; radio PCC, annonces vocales, écrans de quai, partie « Incidents » au bilan, rappels du PCC nommés au bilan
- ⚠️ Couleurs des signaux du décor pas encore liées aux cantons ; perturbations non sauvegardées ; les autres rames ne sont pas touchées par une interruption

## Vague 4 : hors de la cabine et voyageurs
- ⏳ Sortir de la cabine à l'arrêt, joystick + regard, entrer dans les voitures, marcher dans la station
- ⏳ Voies interdites et dangereuses : coupure du courant demandée à la radio, sinon cris et sanction
- ⏳ Voyageurs qui montent et descendent, PMR, fauteuils, poussettes, valises, personnes âgées ; palette ; reproches radio si fermeture trop rapide
- ⏳ Pauses avec les collègues (boire, discuter)

## Vague 5 : jeu complet
- ⏳ Incidents aléatoires (malaise, signal d'alarme, panne de signalisation)
- ⏳ Tutoriel court, niveaux de difficulté
- ⏳ Caméras (cabine, extérieure, quai, intérieure, libre)
- ⏳ Performances iPhone, mode qualité réduite, sauvegarde automatique (existante, à étendre)
- ⏳ Accessibilité complète vérifiée (VoiceOver, contraste, voix) sur toutes les nouveautés

## Demandes au joueur (photos / sons qu'il peut faire)
- Vidéo de la traversée du pont de Bercy (deux sens), sièges de Daumesnil / Bel-Air / Place d'Italie, sorties sur les quais, carreaux de Nation
- Sons MP89CC sur la ligne 6 : klaxon, portes sans sonnerie, cabine à 20/40/60 km/h en tunnel et sur le viaduc, démarrage et freinage, crans, compresseur, crissements
