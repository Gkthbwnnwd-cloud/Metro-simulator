// Menus du jeu : menu principal, trajets de la ligne 1, mode de commande,
// « Comment jouer », pause, bilan de trajet, confirmation Oui / Non.
(function () {
  "use strict";

  const S = window.MetroStockage;
  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};
  const P = function () { return window.MetroPont; };

  // Trajets du prototype 1A (docs/contrats/pont_web.md).
  M.TRAJETS = [
    { id: "vincennes_saint_mande", mot: "Château de Vincennes vers Saint-Mandé",
      desc: "Départ : Château de Vincennes. Arrêt à Bérault. Arrivée : Saint-Mandé." },
    { id: "saint_mande_vincennes", mot: "Saint-Mandé vers Château de Vincennes",
      desc: "Départ : Saint-Mandé. Arrêt à Bérault. Arrivée : Château de Vincennes." }
  ];

  M.principal = function () {
    const boutons = [];
    if (S.lireSauvegarde() !== "") {
      boutons.push(E.bouton({ icone: "reprendre", mot: "Reprendre", desc: "Continuer la partie sauvegardée.",
        classe: "principal", id: "bouton-reprendre", action: function () { P().reprendreSauvegarde(); } }));
    }
    const mode = S.reglages().mode_commande;
    boutons.push(
      E.bouton({ icone: "train", mot: "Conduire", desc: "Choisir un trajet.", classe: boutons.length ? "" : "principal",
        action: function () { M.conduire(); } }),
      E.bouton({ icone: "commande", mot: "Mode de commande : " + (mode === "simple" ? "simple" : "complet"),
        action: M.modeCommande }),
      E.bouton({ icone: "reglages", mot: "Réglages", action: function () { M.reglages(M.principal); } }),
      E.bouton({ icone: "aide", mot: "Comment jouer", action: M.commentJouer })
    );
    E.afficher({ id: "principal", titre: "Menu principal", retour: M.accueil,
      contenu: [E.grille(boutons)] });
  };

  // Trajets de la ligne 1 (prototype). Le choix de la ligne est dans menus_depart.js (M.conduire).
  M.trajetsLigne1 = function () {
    E.afficher({ id: "conduire", titre: "Choisissez un trajet", retour: function () { M.conduire(); },
      contenu: [E.grille(M.TRAJETS.map(function (t) {
        return E.bouton({ icone: "train", mot: t.mot, desc: t.desc, action: function () { P().demarrer(t.id); } });
      }), "une-colonne")] });
  };

  M.modeCommande = function () {
    E.afficher({ id: "mode_commande", titre: "Mode de commande", retour: M.principal,
      contenu: [E.groupeChoix("Choisissez le mode", [
        { valeur: "complet", mot: "Complet", icone: "commande",
          desc: "Le levier pour avancer et freiner, les portes, et les autres boutons." },
        { valeur: "simple", mot: "Simple", icone: "commande",
          desc: "Trois gros boutons seulement : Avancer, Freiner, Portes." }
      ], S.reglages().mode_commande, function (v) {
        S.changerReglage("mode_commande", v);
        P().envoyerReglages();
        E.annoncer("Mode " + v + " choisi.");
      })] });
  };

  // Interface de conduite « grande vue » (docs/contrats/interface_conduite.md).
  const AIDE = [
    "Vous conduisez un métro d'une station à la suivante. La vue de la cabine occupe tout l'écran.",
    "En haut, un bandeau fin : la vitesse, la limite dans un petit rond rouge, la prochaine station " +
      "et sa distance. Le bouton Pause est à droite du bandeau.",
    "Pour voir la vitesse et la distance en très gros, gardez le doigt une demi-seconde sur le bandeau du haut. " +
      "Cette loupe reste trois secondes.",
    "À gauche, le manipulateur : posez le doigt, glissez vers le haut pour la traction, vers le bas pour freiner. " +
      "Chaque cran fait un petit bruit. Si vous levez le doigt, il revient au neutre : le train ne tire plus.",
    "Au-dessus du manipulateur, le gros bouton rond rouge : freinage d'urgence. " +
      "À côté du manipulateur, en bas, le bouton bleu Radio : appeler le PCC, ou répondre Bien reçu.",
    "À droite, de bas en haut : le bouton vert des portes, qui ouvre puis referme ; le bouton jaune Aiguille, " +
      "pour demander l'aiguille au PCC, puis la confirmer en gardant le doigt appuyé ; le carré rouge Sortir, " +
      "pour descendre de la cabine à une station, train arrêté, portes fermées.",
    "En mode simple, le manipulateur est remplacé par deux boutons : Avancer et Freiner.",
    "En bas, le tableau de bord (voyants, heure, retard) et une rangée de petits boutons : Aide, Répéter, Caméra et Menu. " +
      "Gardez le doigt sur un bouton : son nom s'affiche en grand et il est dit à voix haute.",
    "Vue dégagée cache tous les boutons pour bien voir la voie. Touchez l'écran n'importe où pour les faire revenir.",
    "Arrêtez le train au repère, au bout du quai. Puis ouvrez et fermez les portes.",
    "Le bouton Aide dit toujours ce qu'il faut faire. Le bouton Pause arrête le jeu. " +
      "La taille des boutons de conduite se règle dans Réglages, section Affichage."
  ];

  // Conduire avec VoiceOver (réglage « VoiceOver pendant la conduite », web/src/conduite_vo.js).
  const AIDE_VO = [
    "Par défaut, VoiceOver est désactivé pendant la conduite : vous n'entendez que la voix du jeu et la radio. " +
      "Conduire avec VoiceOver : dans Réglages, section Accessibilité, mettez « Désactiver VoiceOver pendant la conduite » " +
      "sur Non. Pendant le trajet, l'écran du jeu est alors couvert de commandes invisibles que VoiceOver lit.",
    "Le manipulateur est un curseur, sur toute la hauteur du côté gauche de l'écran. Touchez-le une fois, puis " +
      "balayez un doigt vers le haut pour plus de traction, vers le bas pour freiner. VoiceOver dit le cran : " +
      "Traction 2, Neutre, Freinage 1.",
    "Balayez vers la droite pour passer aux boutons : Portes, Urgence, Aide, Répéter, État du train, Klaxon, " +
      "Phares, Caméra, Radio, Aiguille, Sortir et Pause. Touchez deux fois pour activer un bouton.",
    "État du train lit la vitesse, la limite, la prochaine station et sa distance. Les alertes importantes " +
      "sont lues toutes seules. Bien reçu répond à la radio ou à un message d'erreur.",
    "Sans VoiceOver, laissez ce réglage sur Oui : l'écran du jeu répond alors directement au doigt."
  ];

  M.commentJouer = function () {
    const tout = AIDE.concat(AIDE_VO);
    E.afficher({ id: "comment_jouer", titre: "Comment jouer", retour: M.principal, lire: true,
      texteLu: "Comment jouer. " + tout.join(" "),
      contenu: [E.el("div", { classe: "texte-fort" }, tout.map(function (t) { return E.para(t); })),
        E.grille([E.bouton({ icone: "son", mot: "Réécouter", action: function () {
          window.MetroVoix.parler(tout.join(" "), { interrompre: true });
        } })])] });
  };

  // Menu Pause. silencieux = page cachée (pas de voix).
  M.pause = function (silencieux) {
    E.afficher({ id: "pause", titre: "Pause", retour: P().continuer, motRetour: "Retour au jeu", muet: !!silencieux,
      contenu: [E.grille([
        E.bouton({ icone: "jouer", mot: "Continuer", classe: "principal", action: function () { P().continuer(); } }),
        E.bouton({ icone: "reglages", mot: "Réglages", action: function () { M.reglages(M.pause); } }),
        E.bouton({ icone: "recommencer", mot: "Recommencer le trajet", action: function () {
          M.confirmer("Recommencer le trajet depuis le début ?", function () { P().recommencer(); }, M.pause);
        } }),
        E.bouton({ icone: "maison", mot: "Menu principal", action: function () {
          M.confirmer("Revenir au menu principal ? La partie reste sauvegardée.", function () {
            P().quitterVersMenu();
            M.principal();
          }, M.pause);
        } })
      ])] });
  };

  // ----- Bilan de trajet -----
  const LIBELLES = {
    trajet: "Trajet", note: "Note", note_globale: "Note générale", arrets: "Arrêts", erreurs: "Erreurs",
    station: "Station", ecart_m: "Écart (mètres)", duree_s: "Durée (secondes)", score: "Score",
    retard_s: "Retard (secondes)", conseils: "Conseils", texte: "Résumé", note_moyenne: "Note moyenne",
    message: "Message", conseil: "Conseil", explication: "Explication", nom: "Nom"
  };

  function libelle(k) {
    if (LIBELLES[k]) return LIBELLES[k];
    const t = String(k).replace(/_/g, " ");
    return t.charAt(0).toUpperCase() + t.slice(1);
  }

  function valeurTexte(k, v) {
    if (k === "trajet") {
      const t = M.TRAJETS.filter(function (x) { return x.id === v; })[0];
      if (t) return t.mot;
      if (M.nomTrajet && M.nomTrajet(v)) return M.nomTrajet(v);
    }
    if (typeof v === "boolean") return v ? "oui" : "non";
    if (typeof v === "number") return String(Math.round(v * 10) / 10).replace(".", ",");
    if (v && typeof v === "object") {
      return Object.keys(v).map(function (c) { return libelle(c) + " : " + valeurTexte(c, v[c]); }).join(", ");
    }
    return String(v);
  }

  // Transforme le résumé reçu en lignes de texte simples.
  M.lignesBilan = function (resume) {
    // Le jeu fournit un bilan déjà rédigé en phrases simples.
    if (resume && Array.isArray(resume.bilan)) {
      return resume.bilan.map(function (l) { return { titre: String(l.titre || ""), elements: (l.elements || []).map(String) }; });
    }
    const lignes = [];
    Object.keys(resume || {}).forEach(function (k) {
      const v = resume[k];
      if (Array.isArray(v)) {
        lignes.push({ titre: libelle(k) + (v.length ? " :" : " : aucune"), elements: v.map(function (x) {
          return valeurTexte(k, x);
        }) });
      } else {
        lignes.push({ titre: libelle(k) + " : " + valeurTexte(k, v), elements: [] });
      }
    });
    return lignes;
  };

  M.bilan = function (resume) {
    const lignes = M.lignesBilan(resume);
    const blocs = lignes.map(function (l) {
      const bloc = E.el("div", { classe: "bloc-bilan" }, [E.el("h2", { texte: l.titre })]);
      if (l.elements.length) bloc.appendChild(E.liste(l.elements));
      return bloc;
    });
    const texte = lignes.map(function (l) { return l.titre + " " + l.elements.join(". "); }).join(". ");
    const rejouer = P().etat.dernierTrajet || (resume && resume.trajet) || M.TRAJETS[0].id;
    function versMenu() { P().quitterVersMenu(); M.principal(); }
    const accident = !!(resume && resume.accident && resume.accident.code);
    const titre = accident ? "Accident" : "Trajet terminé";
    E.afficher({ id: "bilan", titre: titre, retour: versMenu, motRetour: "Menu principal",
      texteLu: titre + ". " + texte + ". Choix : Rejouer, ou Menu principal.",
      contenu: blocs.concat([E.grille([
        E.bouton({ icone: "recommencer", mot: "Rejouer", classe: "principal",
          action: function () { P().demarrer(rejouer, P().etat.dernierOptions); } }),
        E.bouton({ icone: "maison", mot: "Menu principal", action: versMenu })
      ])]) });
  };

  // ----- Confirmation générique (toujours lue à voix haute) -----
  M.confirmer = function (question, siOui, siNon) {
    E.afficher({ id: "confirmation", titre: question, retour: siNon, motRetour: "Retour", lire: true,
      texteLu: question + " Choix : Oui, ou Non.",
      contenu: [E.grille([
        E.bouton({ icone: "oui", mot: "Oui", classe: "principal enorme-btn", id: "bouton-oui", action: siOui }),
        E.bouton({ icone: "non", mot: "Non", classe: "enorme-btn", id: "bouton-non", action: siNon })
      ], "deux")] });
  };
})();
