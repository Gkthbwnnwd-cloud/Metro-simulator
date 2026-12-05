// Écran Réglages : cinq sections (Conduite, Affichage, Voix et son, Image, Accessibilité) puis Crédits,
// chacune sur son écran avec Retour. Boutons − / +, choix à état et Oui / Non. Chaque changement est dit à voix haute, écrit dans
// la zone aria-live et envoyé au jeu (commande « reglages »).
(function () {
  "use strict";

  const S = window.MetroStockage;
  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};
  const PAS = 0.25;

  // Description des réglages, rangés en petites sections (un écran chacune).
  const LISTE = [
    { cle: "difficulte", titre: "Difficulté", icone: "etoile", section: "conduite",
      choix: [["facile", "Facile"], ["realiste", "Réaliste"]],
      aide: "Facile : notation indulgente, et à pied le jeu avertit avant un danger. Réaliste : notation stricte, " +
        "et à pied la voie sous tension ne pardonne pas. Dans les deux cas : aucune aide automatique pendant la conduite." },
    { cle: "mode_commande", titre: "Mode de commande", icone: "commande", section: "conduite",
      choix: [["complet", "Complet"], ["simple", "Simple"]] },
    { cle: "manette_style", titre: "Manette", icone: "commande", section: "conduite",
      choix: [["simulateur", "Comme le simulateur"], ["grande", "Grande manette"]],
      aide: "Grande manette : plus facile à toucher." },
    { cle: "taille_menus", titre: "Taille du texte des menus", icone: "texte", section: "affichage",
      choix: [["petite", "Petite"], ["normale", "Normale"], ["grande", "Grande"], ["tres_grande", "Très grande"]] },
    { cle: "taille_interface", titre: "Taille de l'interface de conduite", icone: "interface", section: "affichage",
      choix: [["tres_petite", "Très petite"], ["petite", "Petite"], ["moyenne", "Moyenne"], ["grande", "Grande"]] },
    { cle: "transparence_panneaux", titre: "Transparence des panneaux", icone: "transparence", section: "affichage",
      choix: [["opaque", "Opaque"], ["legere", "Légère"], ["moyenne", "Moyenne"], ["forte", "Forte"]] },
    { cle: "contour_trains", titre: "Contour lumineux des trains", icone: "oeil", section: "affichage", bascule: true },
    { cle: "formes_signaux", titre: "Formes sur les signaux", icone: "forme", section: "affichage", bascule: true },
    { cle: "source_voix", titre: "Voix pendant la conduite", icone: "lecture", section: "voix",
      choix: [["jeu", "Voix du jeu"], ["voiceover", "VoiceOver"], ["aucune", "Aucune"]],
      aide: "Une seule voix à la fois. VoiceOver : le jeu se tait et VoiceOver lit ses messages. Aucune : sous-titres seulement." },
    { cle: "lecture_menus", titre: "Lecture des menus", icone: "lecture", section: "voix",
      choix: [["annonce", "Lire chaque écran"], ["toucher_pour_lire", "Lire le bouton touché"], ["non", "Ne pas lire"]] },
    { cle: "debit_voix", titre: "Vitesse de la voix", icone: "son", section: "voix", curseur: true },
    { cle: "sous_titres", titre: "Sous-titres de la voix", icone: "soustitres", section: "voix", bascule: true },
    { cle: "volume_moteurs", titre: "Moteurs", icone: "son", section: "voix", curseur: true },
    { cle: "volume_roulement", titre: "Roulement", icone: "son", section: "voix", curseur: true },
    { cle: "volume_ambiance", titre: "Ambiance", icone: "son", section: "voix", curseur: true },
    { cle: "volume_voix", titre: "Voix", icone: "son", section: "voix", curseur: true },
    { cle: "volume_reperes", titre: "Repères sonores", icone: "son", section: "voix", curseur: true },
    { cle: "volume_joints", titre: "Joints de rail", icone: "son", section: "voix", curseur: true },
    { cle: "volume_courbes", titre: "Courbes", icone: "son", section: "voix", curseur: true },
    { cle: "volume_vent", titre: "Vent du tunnel", icone: "son", section: "voix", curseur: true },
    { cle: "volume_freins", titre: "Freins", icone: "son", section: "voix", curseur: true },
    { cle: "volume_rames_croisees", titre: "Rames croisées", icone: "son", section: "voix", curseur: true },
    { cle: "qualite_graphique", titre: "Qualité graphique", icone: "image", section: "image",
      choix: [["auto", "Automatique"], ["economie", "Économie"], ["normal", "Normale"], ["beau", "Belle"]] },
    { cle: "luminosite_tunnel", titre: "Lumière du tunnel", icone: "soleil", section: "image", curseur: true },
    { cle: "puissance_phares", titre: "Puissance des phares", icone: "phare", section: "image", curseur: true },
    { cle: "secousses_camera", titre: "Secousses de l'image", icone: "camera", section: "image", bascule: true },
    { cle: "sensibilite_vue", titre: "Vitesse de la vue à pied", icone: "camera", section: "image", curseur: true },
    { cle: "economie_batterie", titre: "Économie de batterie", icone: "batterie", section: "image", bascule: true },
    { cle: "voiceover_conduite", titre: "Désactiver VoiceOver pendant la conduite", icone: "lecture",
      section: "accessibilite", voCoupe: true,
      aide: "Oui (conseillé) : pendant la conduite, VoiceOver n'a rien à lire ; vous n'entendez que la voix du jeu " +
        "et la radio. Non : les commandes de conduite deviennent des boutons lus par VoiceOver, par-dessus le jeu. " +
        "Pour que l'écran réponde directement au doigt, coupez aussi VoiceOver sur l'iPhone (triple clic sur le bouton latéral)." },
    { cle: "baisser_sons_voix", titre: "Baisser le son du jeu quand une voix parle", icone: "son",
      section: "accessibilite", bascule: true }
  ];

  // Sections : bouton dans l'écran Réglages, puis un écran avec Retour.
  const SECTIONS = [
    { id: "conduite", mot: "Conduite", titre: "Réglages de conduite", icone: "train" },
    { id: "affichage", mot: "Affichage", titre: "Réglages d'affichage", icone: "interface" },
    { id: "voix", mot: "Voix et son", titre: "Réglages de la voix et du son", icone: "son" },
    { id: "image", mot: "Image", titre: "Réglages de l'image", icone: "image" },
    { id: "accessibilite", mot: "Accessibilité", titre: "Réglages d'accessibilité", icone: "oeil" }
  ];

  function reglagesDe(section) { return LISTE.filter(function (d) { return d.section === section; }); }

  // Description lue d'une section : la liste de ses réglages, en minuscules après le premier.
  function resume(section) {
    const t = reglagesDe(section).map(function (d) { return d.titre; });
    return t.map(function (x, i) { return i ? x.charAt(0).toLowerCase() + x.slice(1) : x; }).join(", ") + ".";
  }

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
      const p = S.plage(d.cle);
      const apres = Math.round(Math.min(p.max, Math.max(p.min, avant + sens * PAS)) * 100) / 100;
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

  // « Désactiver VoiceOver pendant la conduite » : Oui = voiceover_conduite faux (et la voix du
  // jeu si les messages allaient à VoiceOver) ; Non = voiceover_conduite vrai (couche VoiceOver).
  function blocVoiceOver(d, r) {
    const options = [{ valeur: true, mot: "Oui", icone: "oui" }, { valeur: false, mot: "Non", icone: "non" }];
    const groupe = E.groupeChoix(d.titre, options, S.voiceOverCoupe(r), function (coupe, op) {
      const avant = S.reglages();
      const changements = { voiceover_conduite: !coupe };
      if (coupe && avant.source_voix === "voiceover") changements.source_voix = "jeu";
      S.changerReglages(changements);
      E.appliquerApparence();
      window.MetroPont.envoyerReglages();
      E.annoncer(d.titre + " : " + op.mot + "." + (coupe ? " Pendant la conduite, seule la voix du jeu parle." :
        " Les commandes de conduite seront lues par VoiceOver."));
    }, "r-" + d.cle);
    groupe.className = "reglage";
    groupe.setAttribute("data-cle", d.cle);
    groupe.insertBefore(E.para(d.aide, "petit"), groupe.lastChild);
    return groupe;
  }

  // Difficulté : règle aussi danger_voie et notation (S.DIFFICULTES).
  function blocDifficulte(d, r) {
    const options = d.choix.map(function (c) { return { valeur: c[0], mot: c[1], icone: d.icone }; });
    const groupe = E.groupeChoix(d.titre, options, r.difficulte, function (v, op) {
      S.changerReglages(Object.assign({ difficulte: v }, S.DIFFICULTES[v]));
      window.MetroPont.envoyerReglages();
      E.annoncer(d.titre + " : " + op.mot + ".");
    }, "r-" + d.cle);
    groupe.className = "reglage";
    groupe.setAttribute("data-cle", d.cle);
    groupe.insertBefore(E.para(d.aide, "petit"), groupe.lastChild);
    return groupe;
  }

  function blocChoix(d, r) {
    if (d.voCoupe) return blocVoiceOver(d, r);
    if (d.cle === "difficulte") return blocDifficulte(d, r);
    const options = d.bascule
      ? [{ valeur: true, mot: "Oui", icone: "oui" }, { valeur: false, mot: "Non", icone: "non" }]
      : d.choix.map(function (c) { return { valeur: c[0], mot: c[1], icone: d.icone }; });
    const groupe = E.groupeChoix(d.titre, options, r[d.cle], function (v, op) {
      changer(d.cle, v, d.titre + " : " + op.mot + ".");
    }, "r-" + d.cle);
    groupe.className = "reglage";
    groupe.setAttribute("data-cle", d.cle);
    if (d.aide) groupe.insertBefore(E.para(d.aide, "petit"), groupe.lastChild);
    return groupe;
  }

  // « Écouter un exemple » : le bip de test et une phrase, aux volumes choisis (sans le jeu).
  function boutonExemple() {
    return E.grille([E.bouton({ icone: "son", mot: "Écouter un exemple", id: "bouton-exemple", action: function () {
      const r = S.reglages();
      window.MetroSon.deverrouiller();
      window.MetroSon.bip(880, r.volume_reperes);
      window.MetroVoix.parler("Exemple de son et de voix, aux volumes choisis.", { interrompre: true });
    } })]);
  }

  // Écran d'une section. retour = fonction de retour de l'écran Réglages.
  M.sectionReglages = function (id, retour) {
    const sec = SECTIONS.filter(function (x) { return x.id === id; })[0];
    const r = S.reglages();
    const liste = reglagesDe(id);
    const noms = liste.map(function (d) { return d.titre; }).join(", ");
    const contenu = liste.map(function (d) { return d.curseur ? blocCurseur(d, r) : blocChoix(d, r); });
    if (id === "voix") contenu.push(boutonExemple());
    E.afficher({ id: "reglages_" + id, titre: sec.titre, retour: function () { M.reglages(retour); },
      texteLu: sec.titre + ". " + liste.length + " réglages : " + noms + ". Chaque réglage a ses boutons. " +
        (id === "voix" ? "En bas : Écouter un exemple. " : "") + "Le bouton Retour est en haut.",
      contenu: contenu });
  };

  M.reglages = function (retour) {
    const ret = retour || M.principal;
    const sections = E.grille(SECTIONS.map(function (sec) {
      return E.bouton({ icone: sec.icone, mot: sec.mot, desc: resume(sec.id), id: "section-" + sec.id,
        action: function () { M.sectionReglages(sec.id, ret); } });
    }));
    const autres = E.grille([
      E.bouton({ icone: "son", mot: "Tester le son", id: "bouton-tester-son", action: function () {
        const ici = function () { M.reglages(ret); };
        M.testSon(true, function () { E.annoncer("Le son marche."); ici(); }, ici);
      } }),
      E.bouton({ icone: "poubelle", mot: "Réinitialiser les réglages", action: function () {
        M.confirmer("Remettre tous les réglages comme au début ?", function () {
          S.reinitialiserReglages();
          E.appliquerApparence();
          window.MetroPont.envoyerReglages();
          M.reglages(ret);
          E.annoncer("Les réglages sont remis comme au début.");
        }, function () { M.reglages(ret); });
      } })
    ]);
    // Crédits : discret, tout en bas (jamais pendant la conduite).
    const credits = E.grille([E.bouton({ icone: "etoile", mot: "Crédits", classe: "discret", id: "bouton-credits",
      action: function () { M.credits(function () { M.reglages(ret); }); } })]);
    E.afficher({ id: "reglages", titre: "Réglages", retour: ret,
      texteLu: "Réglages. Cinq sections : Conduite, Affichage, Voix et son, Image, Accessibilité. " +
        "Puis : Tester le son, Réinitialiser les réglages, Crédits. Le bouton Retour est en haut.",
      contenu: [E.para("Choisissez une section.", "lu"), sections, autres, credits] });
  };

  M.LISTE_REGLAGES = LISTE;
  M.SECTIONS_REGLAGES = SECTIONS;
})();
