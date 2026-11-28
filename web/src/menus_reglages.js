// Écran Réglages : toutes les clés du contrat, avec de gros boutons − / +
// et des choix Oui / Non. Chaque changement est dit à voix haute, écrit dans
// la zone aria-live et envoyé au jeu (commande « reglages »).
(function () {
  "use strict";

  const S = window.MetroStockage;
  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};
  const PAS = 0.25;

  // Description des réglages, dans l'ordre d'affichage.
  const LISTE = [
    { cle: "main", titre: "Main pour conduire", icone: "main",
      choix: [["droite", "Droitier"], ["gauche", "Gaucher"]] },
    { cle: "mode_commande", titre: "Mode de commande", icone: "commande",
      choix: [["complet", "Complet"], ["simple", "Simple"]] },
    { cle: "taille_texte", titre: "Taille du texte", icone: "texte",
      choix: [["grand", "Grand"], ["tres_grand", "Très grand"]] },
    { cle: "lecture_menus", titre: "Lecture des menus", icone: "lecture",
      choix: [["annonce", "Lire chaque écran"], ["toucher_pour_lire", "Lire le bouton touché"], ["non", "Ne pas lire"]] },
    { cle: "debit_voix", titre: "Vitesse de la voix", icone: "son", curseur: true },
    { cle: "luminosite_tunnel", titre: "Lumière du tunnel", icone: "soleil", curseur: true },
    { cle: "puissance_phares", titre: "Puissance des phares", icone: "phare", curseur: true },
    { cle: "contour_trains", titre: "Contour lumineux des trains", icone: "oeil", bascule: true },
    { cle: "formes_signaux", titre: "Formes sur les signaux", icone: "forme", bascule: true },
    { cle: "secousses_camera", titre: "Secousses de l'image", icone: "camera", bascule: true },
    { cle: "economie_batterie", titre: "Économie de batterie", icone: "batterie", bascule: true },
    { cle: "notation", titre: "Notation des arrêts", icone: "etoile",
      choix: [["indulgente", "Indulgente"], ["stricte", "Stricte"]] }
  ];

  function pourcent(v) { return Math.round(v * 100) + " %"; }
  function pourcentDit(v) { return Math.round(v * 100) + " pour cent"; }

  function changer(cle, valeur, phrase) {
    S.changerReglage(cle, valeur);
    E.appliquerApparence();
    window.MetroPont.envoyerReglages();
    E.annoncer(phrase);
  }

  function blocCurseur(d, r) {
    const idT = "r-" + d.cle;
    const valeur = E.el("p", { classe: "valeur", id: "v-" + d.cle, texte: pourcent(r[d.cle]) });
    function pas(sens) {
      const avant = S.reglages()[d.cle];
      const apres = Math.round(Math.min(S.CURSEUR_MAX, Math.max(S.CURSEUR_MIN, avant + sens * PAS)) * 100) / 100;
      valeur.textContent = pourcent(apres);
      if (apres === avant) {
        E.annoncer(d.titre + " : " + pourcentDit(apres) + (sens > 0 ? ", c'est le maximum." : ", c'est le minimum."));
        return;
      }
      changer(d.cle, apres, d.titre + " : " + pourcentDit(apres) + ".");
    }
    return E.el("section", { classe: "reglage", "aria-labelledby": idT }, [
      E.el("h2", { id: idT, html: window.MetroIcones.icone(d.icone) + "<span>" + d.titre + "</span>" }),
      valeur,
      E.grille([
        E.bouton({ icone: "moins", mot: "Moins", id: "moins-" + d.cle, action: function () { pas(-1); } }),
        E.bouton({ icone: "plus", mot: "Plus", id: "plus-" + d.cle, action: function () { pas(1); } })
      ], "deux")
    ]);
  }

  function blocChoix(d, r) {
    const options = d.bascule
      ? [{ valeur: true, mot: "Oui", icone: "oui" }, { valeur: false, mot: "Non", icone: "non" }]
      : d.choix.map(function (c) { return { valeur: c[0], mot: c[1], icone: d.icone }; });
    const groupe = E.groupeChoix(d.titre, options, r[d.cle], function (v, op) {
      changer(d.cle, v, d.titre + " : " + op.mot + ".");
    }, "r-" + d.cle);
    groupe.className = "reglage";
    groupe.setAttribute("data-cle", d.cle);
    return groupe;
  }

  M.reglages = function (retour) {
    const r = S.reglages();
    const blocs = LISTE.map(function (d) { return d.curseur ? blocCurseur(d, r) : blocChoix(d, r); });
    const autres = E.grille([
      E.bouton({ icone: "son", mot: "Tester le son et la voix", action: function () {
        window.MetroSon.deverrouiller();
        window.MetroSon.bip(880);
        window.MetroVoix.parler("Ceci est la voix du jeu, à la vitesse choisie.", { interrompre: true });
      } }),
      E.bouton({ icone: "poubelle", mot: "Réinitialiser les réglages", action: function () {
        M.confirmer("Remettre tous les réglages comme au début ?", function () {
          S.reinitialiserReglages();
          E.appliquerApparence();
          window.MetroPont.envoyerReglages();
          M.reglages(retour);
          E.annoncer("Les réglages sont remis comme au début.");
        }, function () { M.reglages(retour); });
      } })
    ]);
    E.afficher({ id: "reglages", titre: "Réglages", retour: retour || M.principal,
      texteLu: "Réglages. Chaque réglage a ses boutons. Le bouton Retour est en haut.",
      contenu: blocs.concat([autres]) });
  };

  M.LISTE_REGLAGES = LISTE;
})();
