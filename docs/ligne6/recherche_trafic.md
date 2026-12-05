# Recherche : trafic et perturbations de la ligne 6 (décembre 2026)

Chaque point est classé **fidèle (source)** ou **ressemblant / estimé** (choix de jeu, faute de
source publique). Rien n'est copié des documents RATP / IDFM : seules des valeurs et des faits.

## Intervalles entre rames

| Plage | Jeu | Classement |
|---|---|---|
| Pointe 7 h 30–9 h 30 et 16 h 30–19 h 30 | 2 min | fidèle : 2 à 4 min en journée ([Wikipédia, ligne 6](https://fr.wikipedia.org/wiki/Ligne_6_du_m%C3%A9tro_de_Paris)) ; heures de pointe RATP ([ratp.fr, ligne 6](https://www.ratp.fr/vos-lignes/metro/6)) |
| Journée 5 h 30–16 h 30 | 4 min | fidèle (même source) |
| Soirée 22 h–0 h 30 | 8 min | fidèle : 6 à 8 min en fin de soirée (Wikipédia) |
| Autres heures | 6 min | estimé (entre les deux) |
| Dimanche | × 1,5 | fidèle : 4 à 6 min le dimanche (Wikipédia) |
| Nuit 0 h 30–5 h 30 | 10 min, puis plus de voyageurs | fidèle : 10 min après 0 h 30 les nuits de week-end ; derniers départs 0 h 41 / 0 h 42 (1 h 42 / 1 h 44 le week-end) ; premiers départs 5 h 30 (Wikipédia) |

Temps d'arrêt des rames d'en face : 30 s en pointe, 20 s en journée, 15 s le soir, × 1,3 dans les
grandes correspondances (Nation, Daumesnil, Bercy, Place d'Italie, Denfert-Rochereau) :
**estimé** (ordre de grandeur des vidéos de cabine, aucun chiffre public). Séquence des portes
(déverrouillage, ouverture, sonnerie, fermeture, départ) : **ressemblant**.

## Atelier et rames hors service

- **Fidèle** : la ligne 6 est entretenue à l'**atelier d'Italie** (maintenance courante), relié
  par le raccord des lignes 5 et 6 à l'ouest de Place d'Italie ; la grosse maintenance est à
  Fontenay ([Wikipédia](https://fr.wikipedia.org/wiki/Ligne_6_du_m%C3%A9tro_de_Paris),
  [RATP, ateliers de Fontenay](https://www.ratp.fr/modernisation-ateliers-maintenance-fontenay-sous-bois)).
  **Saint-Fargeau n'est pas l'atelier de la ligne 6** : il sert les lignes 3, 3 bis et 7 bis
  ([techno-science, ateliers du métro](https://www.techno-science.net/fr/definitions/liste-des-ateliers-du-metro-de-paris)).
- **Fidèle** : premier train de Place d'Italie à 5 h 30, sortant de l'atelier ; à Nation, les
  tunnels de la boucle servent de garage aux heures creuses (Wikipédia).
- **Fidèle (OSM)** : double communication du raccord ligne 5 / atelier vers pk 5075–5105 (voie 1)
  dans `data/lines/M6.json`. Les rames « Hors service » quittent la ligne au pk 5090,4.
- **Estimé** : proportion de rames hors service aux entrées / sorties de pointe (25 à 33 %),
  trains de travaux de 1 h 25 à 5 h (locotracteur, wagon, gyrophare orange).

## Où une rame peut faire demi-tour (terminus partiel)

- **Fidèle (OSM, `data/lines/M6.json`)** : entre Nation et Denfert-Rochereau, seules deux
  communications entre voies : bretelle juste avant le quai de **Place d'Italie** (pk 4727,5) et
  communication avant **Corvisart** (pk 5178,2). **Denfert-Rochereau n'a aucune aiguille de la
  ligne 6 à moins de 600 m** : impossible d'y faire demi-tour. Raccords de service avec les lignes
  5, 7, 14 (Dugommier–Bercy), 8 (Bel-Air–Daumesnil) et 4 (Raspail–Edgar Quinet) : Wikipédia ; ils
  ne servent pas au retournement de voyageurs dans le jeu.
- **Fidèle** : en 2008, Place d'Italie–Bercy a été fermé pour travaux (Wikipédia) : le service
  partiel par tronçon existe.
- **Ressemblant** : avant-gare (changement de cabine à quai) ou arrière-gare (à vide, 20 km/h,
  arrêt après la communication), message radio et annonces.
- ⚠️ Le retour à quai après l'arrière-gare est instantané (limite du changement de cabine).

## Procédures d'incident

| Incident | Jeu | Classement |
|---|---|---|
| Signal en panne | arrêt au signal fermé, appel au PCC, autorisation de franchissement, **marche à vue 15 km/h** jusqu'au signal suivant | ressemblant ; la doc du projet donne 30 km/h au plus (10 par mauvaise visibilité), aucune règle RATP publique trouvée : 15 km/h est **estimé**. Principe de marche à vue : [EPSF, guide d'exploitation](https://www.securite-ferroviaire.fr/sites/default/files/reglementations/pdf/2024-04/EXP-GUID-025-V2.pdf) (réseau ferré, transposé) |
| Rame en panne devant | arrêt au signal, attente 2 min 30 à 4 min, reprise | estimé |
| Malaise voyageur | rester à quai, appel aux secours, 1 min 30 | fidèle sur le principe : [RATP, réagir en cas de malaise](https://www.ratp.fr/reagirencasdemalaise) ; durée estimée |
| Signal d'alarme | continuer jusqu'à la prochaine station, vérifier, réarmer, appeler le PCC | fidèle : la rame va à la station suivante pour l'évaluation ([RATP, signal d'alarme](https://www.ratp.fr/en/signal-dalarme)) ; la vraie durée est d'environ 10 min au moins, réduite à 45 s dans le jeu (**estimé**, pour la jouabilité) |
| Colis suspect | station fermée, les trains passent sans s'arrêter (30 km/h), levée de doute 2 min | fidèle sur le principe : [RATP, bagages oubliés](https://www.ratp.fr/en/unattended-luggage) et nouveau protocole au 1/1/2026 ([Sortir à Paris](https://www.sortiraparis.com/en/news/in-paris/articles/339157-lost-luggage-on-trains-ratp-updates-procedures-to-minimize-service-disruptions)) ; dizaines de minutes à 2 h en vrai, 2 min dans le jeu (**estimé**) ; 30 km/h estimé |
| Coupure de courant | plus de traction, annonce, rétablissement après 1 min 40 | ressemblant ; durée estimée |
| Ligne coupée au-delà de Denfert | terminus partiel à Corvisart (ou Place d'Italie), reprise estimée 30 min ou 1 h | ressemblant ; stations possibles fidèles (OSM) |

Sites non joignables depuis l'environnement de recherche : iledefrance-mobilites.fr,
pariszigzag.fr ; ratp.fr/signal-dalarme a répondu 403 (version anglaise lue).
