// Page « Crédits » (Réglages → Crédits, tout en bas ; jamais pendant la conduite).
// Les données viennent de web/src/credits.json, produit par tools/web/generer_credits.py à partir
// de CREDITS.md, et incluses dans la page par tools/web/assembler_shell.py
// (window.MetroCreditsDonnees). Sans données incluses, la page essaie de lire credits.json.
(function () {
  "use strict";

  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};

  function afficher(donnees, retour) {
    const sections = (donnees && Array.isArray(donnees.sections)) ? donnees.sections : [];
    const blocs = sections.map(function (s) {
      return E.el("section", { classe: "bloc-bilan" }, [E.el("h2", { texte: String(s.titre || "") })]
        .concat((s.lignes || []).map(function (l) { return E.para(String(l)); })));
    });
    if (!blocs.length) blocs.push(E.para("Les crédits ne sont pas disponibles pour le moment."));
    const noms = sections.map(function (s) { return s.titre; }).join(", ");
    E.afficher({ id: "credits", titre: "Crédits", retour: retour,
      texteLu: "Crédits. Les sources des sons, des polices et des images du jeu" +
        (noms ? " : " + noms : "") + ". Faites défiler pour lire. Le bouton Retour est en haut.",
      contenu: blocs });
  }

  M.credits = function (retour) {
    const ret = retour || function () { M.reglages(); };
    if (window.MetroCreditsDonnees) { afficher(window.MetroCreditsDonnees, ret); return; }
    let fini = false;
    try {
      fetch("credits.json").then(function (r) { return r.json(); })
        .then(function (d) { fini = true; afficher(d, ret); })
        .catch(function () { if (!fini) afficher(null, ret); });
    } catch (e) { afficher(null, ret); }
  };
})();
