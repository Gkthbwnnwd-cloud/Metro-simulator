# Crédits

## Sons

Les sons sont produits par les scripts de `tools/audio_synth/` (`python3 tools/audio_synth/generer_tout.py`,
qui réécrit aussi cette section). La provenance de chaque fichier est détaillée dans
`audio/sons/sources_sons.json` (versionné). Aucune annonce, voix, sonnerie ni jingle RATP / IDFM
n'est utilisé : les extraits sont choisis sans annonce, la sonnerie de porte enregistrée sous
une source est retirée par filtrage, et la sonnerie de fermeture, le carillon et les signaux
sont des créations originales.

### Sons tirés d'enregistrements réels

Licences vérifiées sur la page de chaque son le 2026-11-28, et le 2026-12-05 pour les vrais
sons de la voie (joints, aiguilles, crissement en courbe, roulement acier) : toutes CC0 1.0
(attribution non exigée, donnée quand même). BigSoundBank : https://bigsoundbank.com/licenses.html —
« Additional sounds: Joseph SARDIN - BigSoundBank.com ».

- `audio/sons/aiguille_choc_air_libre.wav` : « Tram passing through the switch », alexdarek (Freesound), https://freesound.org/people/alexdarek/sounds/698204/, licence CC0 1.0 — extrait 12.52-12.8 s ; modifications : un choc (roues de tramway sur une aiguille, à l'air libre), mono, passe-bande 40-5 000 Hz, bruit de fond éteint avec le choc (enveloppe 0,12 s), fondus ; à l'air libre : graves de paroi allégés, rien au-dessus de 6 kHz
- `audio/sons/aiguille_choc_station.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 30.47-30.95 s ; modifications : un choc (roues en acier d'une rame de Paris sur un appareil de voie, en tunnel), mono, passe-bande 40-7 000 Hz, bruit de fond éteint avec le choc (enveloppe 0,12 s), fondus ; voûte de station ajoutée par calcul (traîne 1,8 s)
- `audio/sons/aiguille_choc_tunnel.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 30.47-30.95 s ; modifications : un choc (roues en acier d'une rame de Paris sur un appareil de voie, en tunnel), mono, passe-bande 40-7 000 Hz, bruit de fond éteint avec le choc (enveloppe 0,12 s), fondus ; réponse du tunnel ajoutée par calcul (réverbération courte et sombre)
- `audio/sons/ambiance_quai.ogg` : « Crowd of 50-60 People #1 », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/crowd-of-50-60-people-1-s3515.html, licence CC0 1.0 — extrait 20.0-46.0 s ; modifications : passe-bande doux 90-6 000 Hz, boucle 24 s, voûte de station pré-calculée (75 %)
- `audio/sons/ambiance_tunnel.ogg` : « Recent metro, interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/recent-metro-interior-s3042.html, licence CC0 1.0 — extrait 62.0-88.0 s ; modifications : raies du moteur retirées (seul le souffle reste), passe-bas doux 1 800 Hz, boucle 24 s, écho de tunnel pré-calculé
- `audio/sons/ambiance_viaduc.ogg` : « Little Parisian Street », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/little-parisian-street-s1713.html, licence CC0 1.0 — extrait 55.0-81.0 s ; modifications : passe-bande doux 60-11 000 Hz, mêlé au vent, boucle 24 s, aucun écho (air libre)
- `audio/sons/ambiance_viaduc.ogg` : « Wind from inside #1 », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/wind-from-inside-1-s1714.html, licence CC0 1.0 — extrait 20.0-46.0 s ; modifications : vent, passe-bas doux 2 500 Hz, -7 dB sous la ville
- `audio/sons/chuintement_air.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 98.2-99.75 s ; modifications : passe-bande 500-10 000 Hz, souffle de fond réduit, fondus
- `audio/sons/compresseur.wav` : « Tilt Train Compressor », Yoyodaman234 (Freesound), https://freesound.org/people/Yoyodaman234/sounds/349145/, licence CC0 1.0 — extrait 6.0-28.0 s ; modifications : régime stable, mono, souffle réduit, passe-bas doux 2 500 Hz (entendu à travers le plancher), boucle de 6 s en fondu long
- `audio/sons/cran.wav` : « Electric switch », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/electric-switch-s0026.html, licence CC0 1.0 — extrait 0.3-0.42 s ; modifications : un clic isolé, passe-bande 150-14 000 Hz (bande parasite du MP3 vers 19 kHz retirée), fondus
- `audio/sons/cran_neutre.wav` : « Industrial switch #1 », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/industrial-switch-1-s3061.html, licence CC0 1.0 — extrait 0.0-0.3 s ; modifications : attaque du clic seule (traîne coupée), passe-bande 80-12 000 Hz
- `audio/sons/crissement_courbe.wav` : « GREENLINE_001 », bit101 (Freesound), https://freesound.org/people/bit101/sounds/807112/, licence CC0 1.0 — extrait 2.9-6.45 s ; modifications : chant de crissement le plus régulier, mono, passe-bande 600-4 800 Hz, boucle en fondu de 0,6 s
- `audio/sons/croisement_tunnel.wav` : « Subway underpass #2 », Joseph Sardin & Axeline T. (BigSoundBank), https://bigsoundbank.com/subway-underpass-2-s3596.html, licence CC0 1.0 — extrait 0.8-6.6 s ; modifications : mono, passe-bande 40-9 000 Hz, tunnel pré-calculé (traîne 1 s), coup de pression et souffle d'air ajoutés au croisement, fondus
- `audio/sons/frein_fin_arret.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 159.6-163.4 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz
- `audio/sons/freinage.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 157.0-161.3 s ; modifications : raies des moteurs retirées, bande 200-3 500 Hz, souffle réduit, boucle
- `audio/sons/freinage_electrique.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 153.0-161.4 s ; modifications : seules les raies des moteurs gardées (l'annonce enregistrée par-dessus disparaît), vitesse constante, boucle
- `audio/sons/grondement_survitesse.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 131.0-148.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 90-2500 Hz ; caisse renforcée (180 / 420 Hz), claquements de panneaux de synthèse ajoutés, battement du lacet (survitesse)
- `audio/sons/joint_piste_air_libre.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 125.875-126.235 s ; modifications : un choc de joint (roues en acier, en tunnel), mono, passe-bande 40-4 500 Hz (pneu : choc plus sourd), bruit de fond éteint avec le choc (enveloppe 0,07 s), fondus ; à l'air libre : graves de paroi allégés, rien au-dessus de 6 kHz
- `audio/sons/joint_piste_station.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 125.875-126.235 s ; modifications : un choc de joint (roues en acier, en tunnel), mono, passe-bande 40-4 500 Hz (pneu : choc plus sourd), bruit de fond éteint avec le choc (enveloppe 0,07 s), fondus ; voûte de station ajoutée par calcul (traîne 1,8 s)
- `audio/sons/joint_piste_tranchee.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 125.875-126.235 s ; modifications : un choc de joint (roues en acier, en tunnel), mono, passe-bande 40-4 500 Hz (pneu : choc plus sourd), bruit de fond éteint avec le choc (enveloppe 0,07 s), fondus ; échos courts des deux murs ajoutés par calcul
- `audio/sons/joint_piste_tunnel.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 125.875-126.235 s ; modifications : un choc de joint (roues en acier, en tunnel), mono, passe-bande 40-4 500 Hz (pneu : choc plus sourd), bruit de fond éteint avec le choc (enveloppe 0,07 s), fondus ; réponse du tunnel ajoutée par calcul (réverbération courte et sombre)
- `audio/sons/joint_piste_viaduc.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 125.875-126.235 s ; modifications : un choc de joint (roues en acier, en tunnel), mono, passe-bande 40-4 500 Hz (pneu : choc plus sourd), bruit de fond éteint avec le choc (enveloppe 0,07 s), fondus ; vibration du tablier métallique (modes 58-415 Hz) et échos des façades ajoutés par calcul
- `audio/sons/klaxon.wav` : « Train horn #1 », DenisChardonnet (BigSoundBank), https://bigsoundbank.com/train-horn-s0277.html, licence CC0 1.0 — extrait 0.0-1.83 s ; modifications : passe-bande doux 80-10 000 Hz, fondus
- `audio/sons/moteur_traction.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 104.0-108.2 s ; modifications : raies des moteurs isolées (souffle retiré), vitesse rendue constante, boucle ; variante « tunnel » pré-calculée
- `audio/sons/moteur_traction_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 104.0-108.2 s ; modifications : raies des moteurs isolées (souffle retiré), vitesse rendue constante, boucle ; variante « air_libre » pré-calculée
- `audio/sons/moteur_traction_haut.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 102.1-104.8 s ; modifications : raies des onduleurs isolées, boucle
- `audio/sons/moteur_traction_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 104.0-108.2 s ; modifications : raies des moteurs isolées (souffle retiré), vitesse rendue constante, boucle ; variante « station » pré-calculée
- `audio/sons/portes_fermeture.wav` : « Recent metro, interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/recent-metro-interior-s3042.html, licence CC0 1.0 — extrait 45.0-46.75 s ; modifications : sonnerie d'origine retirée (encoches 1 924 Hz et harmoniques), souffle réduit, passe-haut 50 Hz, fondus
- `audio/sons/portes_ouverture.wav` : « Recent metro, interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/recent-metro-interior-s3042.html, licence CC0 1.0 — extrait 28.85-31.4 s ; modifications : souffle réduit au-dessus de 3 kHz, passe-haut 50 Hz, fondus
- `audio/sons/rame_croisee_viaduc.wav` : « Subway underpass #2 », Joseph Sardin & Axeline T. (BigSoundBank), https://bigsoundbank.com/subway-underpass-2-s3596.html, licence CC0 1.0 — extrait 0.0-8.53 s ; modifications : mono, passe-bande 35-12 000 Hz, fondus
- `audio/sons/rame_ext_air_libre.wav` : « Subway underpass #1 », Joseph Sardin & Axeline T. (BigSoundBank), https://bigsoundbank.com/subway-underpass-1-s3595.html, licence CC0 1.0 — extrait 2.0-4.45 s ; modifications : plateau du passage, mono, passe-bande 40-4 300 Hz (aucun souffle aigu), boucle
- `audio/sons/rame_ext_etouffee.wav` : « Subway underpass #1 », Joseph Sardin & Axeline T. (BigSoundBank), https://bigsoundbank.com/subway-underpass-1-s3595.html, licence CC0 1.0 — extrait 2.0-4.45 s ; modifications : plateau du passage, mono, passe-bas 600 Hz (son à travers un mur, un escalier ou la caisse d'une rame), boucle
- `audio/sons/rame_ext_souterrain.wav` : « Subway underpass #1 », Joseph Sardin & Axeline T. (BigSoundBank), https://bigsoundbank.com/subway-underpass-1-s3595.html, licence CC0 1.0 — extrait 2.0-4.45 s ; modifications : plateau du passage, mono, voûte de station souterraine pré-calculée (traîne 1,8 s), passe-bas 7 kHz, boucle
- `audio/sons/roues_guidage.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 700-5000 Hz ; variante « tunnel » pré-calculée
- `audio/sons/roues_guidage_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 700-5000 Hz ; variante « air_libre » pré-calculée
- `audio/sons/roues_guidage_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 700-5000 Hz ; variante « station » pré-calculée
- `audio/sons/roulement_fer.wav` : « Old metro interior », Joseph Sardin (BigSoundBank), https://bigsoundbank.com/old-metro-interior-s3040.html, licence CC0 1.0 — extrait 62.0-79.0 s ; modifications : palier sans choc, mono, réduction douce du souffle au-dessus de 3 kHz, passe-bande 120-5 000 Hz, boucle en fondu long
- `audio/sons/roulement_pneus_grave.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 30-260 Hz ; variante « tunnel » pré-calculée
- `audio/sons/roulement_pneus_grave_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 30-260 Hz ; variante « air_libre » pré-calculée
- `audio/sons/roulement_pneus_grave_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 30-260 Hz ; variante « station » pré-calculée
- `audio/sons/roulement_pneus_lent.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 104.0-108.2 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « tunnel » pré-calculée
- `audio/sons/roulement_pneus_lent_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 104.0-108.2 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « air_libre » pré-calculée
- `audio/sons/roulement_pneus_lent_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 104.0-108.2 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « station » pré-calculée
- `audio/sons/roulement_pneus_moyen.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « tunnel » pré-calculée
- `audio/sons/roulement_pneus_moyen_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « air_libre » pré-calculée
- `audio/sons/roulement_pneus_moyen_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 114.5-126.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « station » pré-calculée
- `audio/sons/roulement_pneus_rapide.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 131.0-148.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « tunnel » pré-calculée
- `audio/sons/roulement_pneus_rapide_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 131.0-148.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « air_libre » pré-calculée
- `audio/sons/roulement_pneus_rapide_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 131.0-148.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 40-7000 Hz ; variante « station » pré-calculée
- `audio/sons/vent_tunnel.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 131.0-148.0 s ; modifications : réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue constante, boucle en fondu long ; bande 60-900 Hz ; seulement le grondement de l'air et du tunnel (60-900 Hz)
- `audio/sons/ventilation_cabine.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, licence CC0 1.0 — extrait 33.0-46.5 s ; modifications : souffle réduit, passe-bas doux 6 kHz, boucle
- `audio/sons/vibration_viaduc.wav` : « Subway underpass #1 », Joseph Sardin & Axeline T. (BigSoundBank), https://bigsoundbank.com/subway-underpass-1-s3595.html, licence CC0 1.0 — extrait 2.0-4.45 s ; modifications : plateau du passage, mono, seulement la bande 45-1 100 Hz (grondement du tablier métallique), boucle

### Sons créés par synthèse pour le projet (licence CC0)

- `audio/sons/alerte.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/bip_repere.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/bouton.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/carillon_annonce.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/choc.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/frotteur_rampe.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/joint_rail.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/radio_bip.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/sonnerie_fermeture.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/test_son.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/urgence.wav` : créé par synthèse pour le projet — licence CC0

### Enregistrements du joueur

Enregistrés par le joueur avec son iPhone et utilisés dans le jeu avec son accord (tools/audio_synth/sons_joueur.py).

- `audio/sons/joueur/rame_arrivee_quai_aerien.wav` : MP89 vert arrivant à Quai de la Gare (station aérienne), entendu du quai — le joueur (enregistrement iPhone), fichier IMG_2795.mov ; modifications : mono 44,1 kHz, passe-bande 40 Hz - 11 kHz, fondus, crête -1,5 dBFS
- `audio/sons/joueur/rame_depart_quai_aerien.wav` : Rame qui repart de Quai de la Gare (station aérienne), entendue du quai : onduleurs qui montent, passage, éloignement — le joueur (enregistrement iPhone), fichier IMG_2794.mov ; modifications : mono 44,1 kHz, passe-bande 40 Hz - 11 kHz, fondus, crête -1,5 dBFS

## Polices

- `assets/fonts/atkinson-hyperlegible-{latin,latin-ext}-{400,700}-normal.woff2` : **Atkinson Hyperlegible**,
  police conçue par le Braille Institute of America pour les personnes malvoyantes.
  © 2020 Braille Institute of America, Inc. — licence **SIL Open Font License 1.1**
  (texte complet : `assets/fonts/OFL_AtkinsonHyperlegible.txt`).
  Source : paquet npm `@fontsource/atkinson-hyperlegible` 5.3.0 (https://fontsource.org/fonts/atkinson-hyperlegible).
  Utilisée par les menus HTML (`web/shell.html`, incluse en base64 par `tools/web/assembler_shell.py`)
  et par l'interface de conduite Godot.

## Sons des aiguilles

Créés par synthèse pour le projet (tools/audio_synth/sons_levier_aiguille.py), licence CC0 ;
aucun son officiel ni enregistrement protégé.

- `audio/sons/aiguilles/moteur_aiguille.wav` : moteur électrique d'aiguille commandé à distance (relais, moteur, lames, verrouillage)
- `audio/sons/aiguilles/verrou_aiguille.wav` : verrou et cale d'aiguille posés ou retirés
- `audio/sons/aiguilles/levier_aiguille.wav` : levier de manœuvre à main (cliquet, effort, butée)
- `audio/sons/aiguilles/lames_aiguille.wav` : lames qui glissent sur les coussinets puis viennent contre le rail

## Voix

Toutes les voix du jeu sont des voix de synthèse **libres**, fabriquées par
`tools/voix/generer_voix.py` (Piper, https://github.com/rhasspy/piper, licence MIT) puis
traitées pour le projet (haut-parleur de quai, rame, radio). Liste des phrases :
`data/voix/catalogue.json`. Aucune voix ni annonce RATP / IDFM n'est utilisée ou imitée.
Licences vérifiées dans le MODEL_CARD de chaque modèle le 2026-11-28
(https://huggingface.co/rhasspy/piper-voices).

- Annonces (quai, rame) et guidage : modèle `fr_FR-siwis-medium` (rhasspy/piper-voices,
  version 2025 entraînée avec Piper 1.5), entraîné sur la *SIWIS French Speech Synthesis
  Database* (P.-E. Honnet, A. Lazaridis, P. N. Garner, J. Yamagishi ; Idiap / University of
  Edinburgh, https://datashare.is.ed.ac.uk/handle/10283/2353) — licence **CC BY 4.0**.
  Fichiers concernés : `audio/voix/*.ogg` dont la voix est « annonce », « guidage » ou
  « pcc2 » (seconde voix radio : poste énergie, régulatrice de relève).
- Régulateur du PCC (voix « pcc » et « pcc_cri ») : modèle `fr_FR-upmc-medium`, locuteur
  « pierre », entraîné sur les données *UPMC Pierre* de MaryTTS
  (https://github.com/marytts/upmc-pierre-data) — licence **CC BY-SA 4.0**. Les fichiers
  `audio/voix/pcc_*.ogg` (hors `pcc2_*`) sont donc eux aussi diffusés sous licence
  CC BY-SA 4.0 (partage dans les mêmes conditions).
- Modifications : diction ralentie (réglages Piper dans `tools/voix/moteur.py`), filtrage,
  compression, réverbération et bips radio pré-calculés (`tools/voix/effets.py`).

## Textures et modèles

Tout le décor 3D (tunnels, stations, voies, quais, panneaux, cabine) est **généré par code**
pour le projet (`world/`, `trains/`) : géométrie calculée à l'exécution, éclairage simulé dans
`world/environment/monde.gdshader`. Aucune image ni modèle extérieur — licence **CC0**.

Textures de `assets/textures/` : **créées par code** pour le projet
(`python3 tools/textures/generer_textures.py`, numpy + Pillow, graines fixes), aucune photo
ni banque d'images — licence **CC0** :

- `maconnerie.png`, `maconnerie_normales.png` : voûte de tunnel en moellons, joints, suie, coulures d'humidité (1024 px = 1,8 m)
- `carrelage.png`, `carrelage_normales.png` : carrelage blanc biseauté 15 × 7,5 cm des stations (1024 px = 1,2 m)
- `beton.png` : béton de radier (512 px = 2 m)
- `acier.png` : acier des rails et barres de guidage, légère rouille (512 px = 1 m)
- `bois.png` : bois de traverse créosoté (512 px = 1 m)
- `dalles.png` : dalles de quai 30 × 30 cm (512 px = 1,2 m)
- `piste.png` : piste de roulement des pneus (512 px = 1 m)

Air libre de la ligne 6 (viaduc, pont de Bercy, immeubles, Seine, ciel) : **aucune texture de
plus** ; façades, fenêtres, toits, eau, verrières, ciel, nuages, pluie et neige sont dessinés
par des shaders originaux du projet (`world/exterieur/`, `world/viaduc/`, `world/environment/`),
licence **CC0**. Emprises et hauteurs des immeubles, rues, arbres, Seine : © les contributeurs
d'OpenStreetMap (ODbL) ; altitudes du sol : IGN RGE ALTI (Licence Ouverte Etalab 2.0).

- Aucun logo, police, pictogramme ni charte graphique RATP / IDFM : les cartouches de nom
  de station (bleu foncé, filet jaune, texte blanc) et le repère d'arrêt « STOP » sont des
  créations originales du projet. Les textes 3D utilisent Atkinson Hyperlegible (voir « Polices »).
