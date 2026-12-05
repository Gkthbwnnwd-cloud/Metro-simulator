# Recherche : couleurs et lumière de la ligne 6 (Nation ⇄ Denfert-Rochereau)

Agent COULEURS ET LUMIÈRE, 5 décembre 2026. Demande du joueur : « toutes les couleurs identiques
à la réalité, chaque endroit bien éclairé, dans toutes les stations, en cabine comme à pied, de
jour comme de nuit ». Rien n'est copié : photos et textes servent seulement de référence ; pas de
police Parisine, pas de logo.

## Sources

| Source | Ce qui en est tiré | Statut |
|---|---|---|
| [Aménagement des stations du métro de Paris (fr.wikipedia)](https://fr.wikipedia.org/wiki/Am%C3%A9nagement_des_stations_du_m%C3%A9tro_de_Paris) | plaques : « inscrit en blanc sur une tôle émaillée de bleu » ; carreaux de faïence blanche biseautés « afin de refléter au maximum la lumière » ; Motte : luminaire « assorti à la couleur des sièges coque » ; Mouton : « carrelage plan de divers tons orangés » ; LED dans toutes les stations depuis 2015 ; Renouveau : « lampes, en général blanches » ; ligne 6 aérienne : « une verrière recouvrant entièrement la station » | FIDÈLE |
| [Ligne 6 (fr.wikipedia)](https://fr.wikipedia.org/wiki/Ligne_6_du_m%C3%A9tro_de_Paris) | stations aériennes et en tranchée ; MP 73 retirés (dernier jour prévu le 8/07/2026) : **uniquement des MP 89 CC** en décembre 2026 | FIDÈLE |
| [MP 89 (fr.wikipedia)](https://fr.wikipedia.org/wiki/MP_89) | MP 89 CC rénovés pour la ligne 6 : « la livrée RATP d'origine est conservée » + rames en livrée IDFM | FIDÈLE (les teintes exactes ne sont pas écrites) |
| [RATP — les LED mettent en lumière les économies d'énergie](https://www.ratp.fr/decouvrir/coulisses/modernisation-du-reseau/les-led-mettent-en-lumiere-les-economies-denergie), [Signify 2013](https://www.signify.com/global/about/news/press-release-archive/2013/20130227-paris-metro-halves-energy-use-with-led-lighting-from-philips) | tout le réseau en LED (250 000 points lumineux), qualité de lumière jugée inchangée par 92 % des voyageurs ; cahier des charges cité : 100 lux au sol et 100 lux aux murs (couloir de Châtelet, 3000 K) | FIDÈLE pour l'existence ; la température des quais (≈ 4000 K) reste **estimée** (aucune source publique) |
| Fiches `docs/ligne6/stations/*.md` (photos Commons Chabe01 2022-2024 et autres, listées dans `references_sources.md`) | couleur des sièges station par station, sol gris foncé, bande claire, plafonniers bleu-gris, projecteurs bleus la nuit | FIDÈLE (photos et Wikipédia relus) |
| Vidéos du joueur à Quai de la Gare (4/12/2026) | livrées verte et IDFM des MP 89, bande d'éveil beige sable | FIDÈLE |

## Couleurs retenues, station par station

| Station | Sièges | Rampes / bandeau | Murs | Statut |
|---|---|---|---|---|
| Nation | Motte blancs | style Mouton (deux rampes) | carreaux plats beige-ocre alignés | fidèle (teinte beige estimée sur photo) |
| Picpus | Motte bleus | Gaudin blanc | blanc biseauté, voûte peinte | fidèle (bleu exact estimé) |
| Bel-Air | **rouge-orangé (corrigé : étaient blancs)** | réglettes sous marquise | blanc biseauté | fidèle couleur ; modèle de siège estimé |
| Daumesnil | rouges | Motte rouge | blanc biseauté, débouchés rouges | fidèle |
| Dugommier | Motte verts | Gaudin blanc | blanc biseauté, périmètre beige | fidèle |
| Bercy | **bancs à lattes bois verni (corrigé : sortaient presque noirs)** | deux bandeaux-tubes | voûte carrelée blanche | fidèle ; teinte du vernis estimée |
| Quai de la Gare | Motte blancs (écrit explicitement) | suspensions bleu-gris | blanc biseauté | fidèle |
| Chevaleret | **Motte rouges (corrigé : étaient blancs)** | suspensions bleu-gris | blanc biseauté | fidèle |
| Nationale | **bancs à lattes rouge bordeaux (corrigé : étaient des coques blanches)** | suspensions bleu-gris | blanc biseauté | fidèle |
| Place d'Italie | Akiko bleus | Motte bleu, bordure bleue | voûte carrelée | fidèle |
| Corvisart | Motte gris | tubes suspendus | blanc biseauté | fidèle |
| Glacière | Motte rouges | plafonniers bleus | blanc biseauté | fidèle |
| Saint-Jacques | Motte gris | tubes sous marquises | meulière sous verre | fidèle |
| Denfert-Rochereau | Motte orange | Motte orange | voûte carrelée, débouchés marron | fidèle |

Toutes les stations : **plaque du nom bleu émail à lettres blanches** (corrigé : le cartouche était
presque noir, 0,07/0,09/0,13 ; maintenant 0,10/0,19/0,42, qui sort bleu marine une fois éclairé).

## Rames MP 89 CC

- Vitres latérales : l'intérieur, éclairé jour et nuit, se voit à travers le verre (corrigé : un
  bandeau noir pur courait le long de la rame sur le quai). Rames hors service : vitres sombres.
- Livrées verte et IDFM inchangées (vidéos du joueur). **Estimé** : teinte exacte du vert jade et
  du bleu ciel (aucune référence chiffrée publique).

## Lumière

- Stations souterraines : lumière blanche neutre (rampes ≈ 4000 K, teinte des styles vérifiée par
  test : rouge ≥ vert ≥ bleu, bleu entre 80 et 95 % du rouge). Niveau inchangé (réglé par l'agent
  Nation, `test_eclairage_exposition.gd`).
- **Nuit, stations aériennes** (corrigé) : sous verrière l'éclairage de nuit vaut 0,50 (avant 0,37)
  et sous marquise 0,42 (avant 0,20, Bel-Air et Saint-Jacques presque noirs), pour 0,62 en
  souterrain. La rame à quai est éclairée par la station (elle sortait noire à côté du piéton).
- **Nuit, viaduc et ville** (corrigé) : halo urbain orangé et éclairage public renvoyé par la
  chaussée (blanc chaud) ; avant, la lumière de nuit (0,035) laissait viaduc et murs noirs.
  **Estimé** : niveaux (aucune mesure publique des boulevards Vincent-Auriol et Auguste-Blanqui).
- **Projecteurs bleus** sur la charpente des stations sous verrière, allumés la nuit seulement
  (Wikipédia, fiches Quai de la Gare, Glacière, Nationale) : petits blocs bleus, discrets.

## Mesures sur captures du jeu exporté (Chromium, iPhone 13 paysage)

Script : captures en cabine au départ puis à pied (dos à la cabine, puis trois quarts de tour),
dans chaque station et les deux sens à 12 h, et dans les stations aériennes à 22 h ; luminance
moyenne et part de pixels quasi noirs (< 20/255) au centre de l'image.

| Cas (part de pixels quasi noirs, luminance moyenne /255) | Avant | Après |
|---|---|---|
| Picpus 12 h, quai à pied vers l'arrière (rame à côté) | 29,9 % (vitres noires) | 16,3 % |
| Quai de la Gare 12 h, même vue | 15,8 %, moy. 67 | 2,5 %, moy. 84 |
| Bel-Air 12 h, même vue | 14,8 %, moy. 76 | 1,1 %, moy. 92 |
| Stations sous verrière 22 h, face à la rame | 100 % noir (moy. 0) | 0,4 %, moy. 68 |
| Bel-Air et Saint-Jacques 22 h, face à la rame | 100 % noir / vue ratée | 0,4 %, moy. 52 |
| Stations sous verrière 22 h, vue du quai | 50 à 52 %, moy. 29-31 | 16 à 19 %, moy. 79-80 |
| Bel-Air 22 h, vue du quai | 51,8 %, moy. 32 | 14,9 %, moy. 86 |
| Bel-Air 22 h, mur de fond | 31,2 %, moy. 37 | 27,3 %, moy. 76 |
| Stations souterraines 12 h (inchangé, déjà réglé) | murs ≈ 105-115 | idem |

Restent sombres : la vue cabine de nuit vers le viaduc (ciel noir, 53 à 64 % de pixels noirs :
normal la nuit) et le sol des quais (voir ci-dessous).

## Ce qui reste (signalé, pas corrigé ici)

- **Sol des quais très sombre** (≈ 16 à 30/255 alors que le carrelage blanc sort à ≈ 115) : la
  cause commune est l'exposition globale (le shader écrit des valeurs linéaires affichées telles
  quelles) ; c'est la partie de l'agent PIÉTON 2 (`monde.gdshader`, `adapter_exposition`), non
  touchée ici pour ne pas corriger deux fois.
- Pose du carrelage : la texture pose les carreaux biseautés 7,5 × 15 cm **à joints alignés**
  (grille), comme sur les photos de quais ; la fiche commune parle de joints décalés : **à vérifier**
  sur une photo de près.
- Couleur de la charpente métallique du viaduc Vincent-Auriol (gris-vert) : **probable**, non
  mesurée.
