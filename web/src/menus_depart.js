// Menu de départ (bouton « Conduire ») : ligne, puis pour la ligne 6 le sens, la station
// de départ, l'heure, la météo, un résumé et « Commencer ». Le dernier choix est mémorisé.
// Commande envoyée : docs/contrats/pont_web.md (« demarrer » avec station_depart, heure_s, meteo,
// perturbation). Sur l'écran « Prêt à partir », le bouton « Incidents » choisit le mode de jeu
// (docs/contrats/trafic.md, § Perturbations) ; sans choix : « Service normal ».
(function () {
  "use strict";

  const S = window.MetroStockage;
  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};
  const P = function () { return window.MetroPont; };
  // Trajets de la ligne 6 et noms des stations (inclus par tools/web/assembler_shell.py).
  const D = window.MetroDepartDonnees || {};

  M.SENS_L6 = [
    { trajet: "nation_denfert_rochereau", mot: "Vers Denfert-Rochereau", vers: "Denfert-Rochereau", desc: "De Nation à Denfert-Rochereau : toute la ligne du jeu." },
    { trajet: "denfert_rochereau_nation", mot: "Vers Nation", vers: "Nation", desc: "De Denfert-Rochereau à Nation : toute la ligne du jeu." },
    { trajet: "nation_place_italie", mot: "Nation – Place d'Italie", vers: "Place d'Italie", desc: "Trajet court, de Nation à Place d'Italie." },
    { trajet: "place_italie_nation", mot: "Place d'Italie – Nation", vers: "Nation", desc: "Trajet court, de Place d'Italie à Nation." }
  ];
  M.HEURES = [
    { valeur: "maintenant", mot: "Maintenant", desc: "L'heure de votre iPhone." },
    { valeur: 21600, mot: "6 h", desc: "Tôt le matin." },
    { valeur: 28800, mot: "8 h", desc: "Heure de pointe : beaucoup de voyageurs." },
    { valeur: 43200, mot: "12 h", desc: "Midi." },
    { valeur: 64800, mot: "18 h", desc: "Heure de pointe : beaucoup de voyageurs." },
    { valeur: 79200, mot: "22 h", desc: "Le soir, il fait nuit." },
    { valeur: 3600, mot: "1 h", desc: "Le dernier métro de la nuit." }
  ];
  M.METEOS = [
    { valeur: "saison", mot: "Selon la saison", icone: "saison", desc: "Le temps habituel en ce moment de l'année." },
    { valeur: "soleil", mot: "Soleil", icone: "soleil" },
    { valeur: "nuageux", mot: "Nuageux", icone: "nuage" },
    { valeur: "pluie", mot: "Pluie", icone: "pluie", desc: "Les rails glissent : freinez plus tôt." },
    { valeur: "neige", mot: "Neige", icone: "neige", desc: "Les rails glissent beaucoup." }
  ];

  // Modes de jeu : incidents (core/exploitation_perturbation.gd). « normal » par défaut.
  M.INCIDENTS = [
    { valeur: "normal", mot: "Service normal", icone: "train", desc: "Comme dans la vraie vie : rarement, un incident au hasard." },
    { valeur: "hasard", mot: "Incidents fréquents", icone: "aide", desc: "Un à trois incidents au hasard pendant le trajet." },
    { valeur: "interruption", mot: "Ligne coupée : terminus partiel", icone: "aide",
      desc: "La ligne est coupée plus loin. Votre rame devient terminus à Place d'Italie ou à Corvisart, les seules stations du jeu où le demi-tour est possible : les voyageurs descendent, puis vous faites demi-tour. À Denfert-Rochereau, le demi-tour est impossible." },
    { valeur: "signal_panne", mot: "Signal en panne", icone: "aide", desc: "Arrêt au signal, appel du PCC, puis marche à vue à 15 kilomètres heure." },
    { valeur: "rame_panne", mot: "Rame en panne devant vous", icone: "aide", desc: "Attente au signal derrière une rame immobilisée." },
    { valeur: "malaise", mot: "Malaise d'un voyageur", icone: "aide", desc: "À quai : prévenir le PCC, garder la rame, attendre les secours." },
    { valeur: "signal_alarme", mot: "Signal d'alarme", icone: "aide", desc: "Continuer jusqu'à la station, aller voir, réarmer, rendre compte." },
    { valeur: "colis_suspect", mot: "Colis suspect", icone: "aide", desc: "Une station est fermée : la traverser sans s'arrêter, à 30 kilomètres heure." },
    { valeur: "coupure_courant", mot: "Coupure de courant", icone: "aide", desc: "Plus de traction : arrêter le train et attendre le retour du courant." }
  ];

  let choix = {}; // départ en cours de choix : { ligne, trajet, station, heure, meteo }

  function trouver(liste, cle, v) { return liste.filter(function (x) { return x[cle] === v; })[0]; }
  function sens(c) { return trouver(M.SENS_L6, "trajet", c.trajet); }
  // Stations où l'on peut partir : toutes, sauf le terminus d'arrivée.
  function stationsDepart(trajet) { return D[trajet] ? D[trajet].stations.slice(0, -1) : []; }
  function station(c) { return trouver(stationsDepart(c.trajet), "id", c.station); }

  // Départ complet et valable (sert pour « Même départ que la dernière fois »).
  M.departValide = function (c) {
    return !!(c && c.ligne === "M6" && sens(c) && station(c) && trouver(M.HEURES, "valeur", c.heure) &&
      trouver(M.METEOS, "valeur", c.meteo));
  };

  // Mode d'incidents choisi (« normal » si absent ou inconnu : anciens départs mémorisés).
  function incident(c) { return trouver(M.INCIDENTS, "valeur", c && c.incidents) || M.INCIDENTS[0]; }

  // « Départ de Bercy vers Place d'Italie, 8 h, pluie » (+ « , incident : … » hors service normal)
  M.texteDepart = function (c) {
    const h = trouver(M.HEURES, "valeur", c.heure);
    const m = trouver(M.METEOS, "valeur", c.meteo);
    const i = incident(c);
    return "Départ de " + station(c).nom + " vers " + sens(c).vers + ", " +
      (h.valeur === "maintenant" ? "maintenant" : h.mot) + ", " +
      (m.valeur === "saison" ? "météo selon la saison" : m.mot.toLowerCase()) +
      (i.valeur === "normal" ? "" : ", incident : " + i.mot.toLowerCase());
  };

  // Météo « Selon la saison » : le temps habituel du mois (le même toute la journée).
  M.meteoSelonSaison = function (date) {
    const mois = date.getMonth();
    const jour = date.getDate();
    if (mois === 11 || mois <= 1) return jour % 4 === 0 ? "neige" : "nuageux";
    if (mois <= 4) return ["nuageux", "soleil", "pluie"][jour % 3];
    if (mois <= 7) return jour % 5 === 0 ? "pluie" : "soleil";
    return jour % 2 === 0 ? "pluie" : "nuageux";
  };

  function memoriser(cle, v) {
    choix[cle] = v;
    S.ecrireDernierDepart(choix);
  }

  // Boutons de choix ; celui du dernier choix est mis en avant (« Votre dernier choix »).
  function boutons(options, actuelle, icone, quandChoix) {
    return options.map(function (op) {
      const dernier = op.valeur === actuelle;
      const desc = [op.desc, dernier ? "Votre dernier choix." : ""].filter(Boolean).join(" ");
      return E.bouton({ icone: op.icone || icone, mot: op.mot, desc: desc || null, classe: dernier ? "principal" : "",
        action: function () { quandChoix(op.valeur); } });
    });
  }

  M.conduire = function () {
    choix = S.lireDernierDepart();
    const l6 = E.bouton({ icone: "ligne", mot: "Ligne 6 : Nation ⇄ Denfert-Rochereau", classe: "principal",
      desc: "Quatorze stations et deux viaducs, dont celui au-dessus de la Seine.", id: "bouton-ligne-6",
      action: function () { memoriser("ligne", "M6"); M.departSens(); } });
    // La flèche ⇄ est cachée à VoiceOver (lue sinon « flèche gauche droite »).
    const mot = l6.querySelector(".mot");
    mot.textContent = "Ligne 6 : Nation ";
    mot.appendChild(E.el("span", { "aria-hidden": "true", texte: "⇄ " }));
    mot.appendChild(document.createTextNode("Denfert-Rochereau"));
    const liste = [l6, E.bouton({ icone: "train", mot: "Ligne 1 : prototype", id: "bouton-ligne-1",
      desc: "Château de Vincennes, Bérault et Saint-Mandé.",
      action: function () { memoriser("ligne", "M1"); M.trajetsLigne1(); } })];
    if (M.departValide(choix)) {
      liste.push(E.bouton({ icone: "reprendre", mot: "Même départ que la dernière fois", id: "bouton-meme-depart",
        desc: M.texteDepart(choix) + ".", action: M.departResume }));
    }
    E.afficher({ id: "choix_ligne", titre: "Choisissez une ligne", retour: M.principal,
      contenu: [E.grille(liste, "une-colonne")] });
  };

  M.departSens = function () {
    const options = M.SENS_L6.map(function (s) { return { valeur: s.trajet, mot: s.mot, desc: s.desc }; });
    E.afficher({ id: "depart_sens", titre: "Dans quel sens ?", retour: M.conduire,
      contenu: [E.para("Ligne 6, entre Nation et Denfert-Rochereau.", "lu"),
        E.grille(boutons(options, choix.trajet, "sens", function (v) {
          memoriser("trajet", v);
          if (!station(choix)) memoriser("station", stationsDepart(v)[0].id);
          M.departStation();
        }), "deux")] });
  };

  M.departStation = function () {
    const liste = stationsDepart(choix.trajet);
    const options = liste.map(function (s, i) {
      const n = liste.length - i;
      return { valeur: s.id, mot: s.nom, desc: i === 0 ? "Tout le trajet, depuis le terminus." :
        (n === 1 ? "Un seul arrêt" : n + " arrêts") + " jusqu'à " + sens(choix).vers + "." };
    });
    E.afficher({ id: "depart_station", titre: "Station de départ", retour: M.departSens,
      contenu: [E.para(sens(choix).mot + ". Les stations sont dans l'ordre du trajet.", "lu"),
        E.grille(boutons(options, choix.station, "station", function (v) {
          memoriser("station", v);
          M.departHeure();
        }), "quatre")] });
  };

  M.departHeure = function () {
    E.afficher({ id: "depart_heure", titre: "À quelle heure ?", retour: M.departStation,
      contenu: [E.grille(boutons(M.HEURES, choix.heure, "horloge", function (v) {
        memoriser("heure", v);
        M.departMeteo();
      }), "quatre")] });
  };

  M.departMeteo = function () {
    E.afficher({ id: "depart_meteo", titre: "Quel temps fait-il ?", retour: M.departHeure,
      contenu: [E.grille(boutons(M.METEOS, choix.meteo, "nuage", function (v) {
        memoriser("meteo", v);
        M.departResume();
      }), "quatre")] });
  };

  M.departResume = function () {
    const texte = M.texteDepart(choix) + ".";
    E.afficher({ id: "depart_resume", titre: "Prêt à partir", retour: M.departMeteo,
      contenu: [E.para(texte, "lu texte-fort"), E.grille([E.bouton({ icone: "jouer", mot: "Commencer",
        classe: "principal enorme-btn", id: "bouton-commencer-trajet", action: M.commencerDepart }),
      E.bouton({ icone: "aide", mot: "Incidents : " + incident(choix).mot, id: "bouton-incidents",
        desc: "Choisir un incident à vivre pendant le trajet.", action: M.departIncidents })])] });
  };

  // Mode de jeu : service normal, incidents fréquents ou un incident précis.
  M.departIncidents = function () {
    E.afficher({ id: "depart_incidents", titre: "Quels incidents ?", retour: M.departResume,
      contenu: [E.para("Chaque incident suit la vraie procédure : radio du PCC, annonces aux voyageurs, bilan.", "lu"),
        E.grille(boutons(M.INCIDENTS, incident(choix).valeur, "aide", function (v) {
          memoriser("incidents", v);
          M.departResume();
        }), "deux")] });
  };

  // Envoie la commande « demarrer » avec la station, l'heure (en secondes) et la météo.
  M.commencerDepart = function () {
    const maintenant = new Date();
    const heure = choix.heure === "maintenant" ?
      maintenant.getHours() * 3600 + maintenant.getMinutes() * 60 : choix.heure;
    const meteo = choix.meteo === "saison" ? M.meteoSelonSaison(maintenant) : choix.meteo;
    S.ecrireDernierDepart(choix);
    P().demarrer(choix.trajet, { station_depart: choix.station, heure_s: heure, meteo: meteo,
      perturbation: incident(choix).valeur });
  };

  // Nom lisible d'un trajet (bilan).
  M.nomTrajet = function (id) { return D[id] ? D[id].nom.replace("→", "vers") : null; };
})();
