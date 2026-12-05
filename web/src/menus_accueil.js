// Menus du début : chargement, accueil, test du son et de la voix,
// VoiceOver, lecture des menus.
(function () {
  "use strict";

  const S = window.MetroStockage;
  const V = window.MetroVoix;
  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};

  const PHRASE_TEST = "Bonjour ! Ceci est la voix du jeu. Entendez-vous cette voix ?";

  // Réglage Main droitier / gaucher : plus affiché depuis le 04/12/2026 (manette toujours à
  // gauche, décision du joueur). La clé « main » reste enregistrée. Fonction gardée (non appelée).
  M.groupeMain = function () {
    return E.groupeChoix("Main pour conduire", [
      { valeur: "droite", mot: "Droitier", icone: "main", desc: "Levier à droite" },
      { valeur: "gauche", mot: "Gaucher", icone: "main", desc: "Levier à gauche" }
    ], S.reglages().main, function (v) {
      S.changerReglage("main", v);
      window.MetroPont.envoyerReglages();
      E.annoncer(v === "droite" ? "Droitier choisi : levier à droite." : "Gaucher choisi : levier à gauche.");
    }, "titre-main");
  };

  M.chargement = function () {
    E.afficher({
      id: "chargement", titre: "Chargement du jeu…", retour: null, muet: true,
      contenu: [E.el("p", { id: "pourcentage", classe: "enorme", texte: "0 %" }),
        E.para("Patientez un instant.")]
    });
  };

  // Teste le son et la voix. Doit être appelé dans un gestionnaire de toucher.
  // Le résultat (mesure de ce qui sort du jeu) sert à donner la cause probable.
  let dernierTest = null;
  function jouerTest() {
    dernierTest = window.MetroSon.tester();
    V.parler(PHRASE_TEST, { interrompre: true });
  }

  M.accueil = function () {
    E.afficher({
      id: "accueil", titre: "Simulateur de métro", retour: null,
      contenu: [
        E.para("Bienvenue ! Vous allez conduire un métro dans Paris.", "lu"),
        E.grille([E.bouton({ icone: "jouer", mot: "Commencer", classe: "principal enorme-btn", id: "bouton-commencer",
          action: function () {
            // Geste utilisateur : on déverrouille le son et la voix ICI (obligatoire sur iOS).
            window.MetroSon.deverrouiller();
            if (S.premierLancementFait()) {
              window.MetroSon.bip(880);
              M.principal();
            } else {
              M.testSon(true);
            }
          } })])
      ]
    });
  };

  // Écran « Entendez-vous cette voix ? ». jouer = lancer le test tout de suite.
  // suite = après « Oui » (ou « Continuer sans son ») ; retour = bouton Retour.
  // Sert au premier lancement et au bouton « Tester le son » des réglages.
  M.testSon = function (jouer, suite, retour) {
    const apres = suite || function () { M.questionVoiceOver(); };
    const ret = retour || M.accueil;
    E.afficher({
      id: "test_son", titre: "Entendez-vous cette voix ?", retour: ret, muet: true,
      contenu: [
        E.para("Le jeu vient de faire un bip, un son de métro et de dire une phrase.", "lu"),
        E.grille([
          E.bouton({ icone: "oui", mot: "Oui, j'entends", classe: "principal", action: function () { apres(); } }),
          E.bouton({ icone: "non", mot: "Non, rien", action: function () { M.rienEntendu(apres, ret); } }),
          E.bouton({ icone: "son", mot: "Réécouter", action: jouerTest })
        ])
      ]
    });
    if (jouer) jouerTest();
  };

  // « Non, rien » : la cause probable, en très gros, puis les conseils.
  M.rienEntendu = function (suite, retour) {
    const apres = suite || function () { M.questionVoiceOver(); };
    const ret = retour || M.accueil;
    const test = dernierTest || Promise.resolve(null);
    const montrer = function (r) {
      const res = r || { etat: window.MetroSon.etatGlobal(), page: 0, jeu: 0, appareil: window.MetroSon.infosAppareil(),
        secours: window.MetroSon.secours(), webAudio: true, moteur: false };
      const cause = window.MetroSon.causeProbable(res);
      const a = res.appareil || {};
      const contenu = [
        E.para(cause.titre, "enorme lu"),
        E.liste(cause.conseils, true),
        E.para("Jeu ouvert depuis : " + (a.ecranAccueil ? "l'icône de l'écran d'accueil." : "Safari.") +
          " Son : " + (res.etat === "ok" ? "débloqué" : "bloqué") +
          ". Bip : " + (res.page >= 0.01 ? "envoyé" : "muet") + ". Moteur du jeu : " + (res.jeu >= 0.01 ? "envoyé" : "muet") +
          ". Sortie de secours : " + (res.secours ? "activée" : "désactivée") + ".", "petit"),
        E.grille([
          E.bouton({ icone: "recommencer", mot: "Réessayer", classe: "principal", action: function () { M.testSon(true, apres, ret); } }),
          E.bouton({ icone: "son", mot: res.secours ? "Désactiver la sortie de secours" : "Essayer la sortie de secours",
            id: "bouton-secours",
            action: function () {
              window.MetroSon.changerSecours(!window.MetroSon.secours());
              M.testSon(true, apres, ret);
            } }),
          E.bouton({ icone: "ok", mot: "Continuer sans son", action: function () { apres(); } })
        ])
      ];
      E.afficher({ id: "rien_entendu", titre: "Je n'entends rien : cause probable", retour: function () { M.testSon(false, apres, ret); },
        contenu: contenu });
    };
    test.then(montrer, function () { montrer(null); });
  };

  M.questionVoiceOver = function () {
    E.afficher({
      id: "question_voiceover", titre: "VoiceOver est-il activé en ce moment ?", retour: function () { M.testSon(false); },
      contenu: [
        E.para("VoiceOver est la voix de l'iPhone qui lit l'écran quand on le touche.", "lu"),
        E.grille([
          E.bouton({ icone: "oui", mot: "Oui", action: function () { M.aideVoiceOver(); } }),
          E.bouton({ icone: "non", mot: "Non", action: function () { M.questionLecture(M.questionVoiceOver); } })
        ])
      ]
    });
  };

  M.aideVoiceOver = function () {
    const lignes = [
      "La conduite se fait sans VoiceOver.",
      "Pour le couper maintenant, dites : « Dis Siri, désactive VoiceOver ».",
      "Ou faites un triple-clic sur le bouton du côté droit, si le raccourci d'accessibilité est réglé.",
      "Après la partie, pour le rallumer, dites : « Dis Siri, active VoiceOver »."
    ];
    E.afficher({
      id: "aide_voiceover", titre: "Couper VoiceOver pour conduire", retour: M.questionVoiceOver, lire: true,
      texteLu: "Couper VoiceOver pour conduire. " + lignes.join(" ") +
        " Ensuite, touchez le bouton : C'est fait, VoiceOver est coupé.",
      contenu: [
        E.el("div", { classe: "texte-fort" }, lignes.map(function (t) { return E.para(t); })),
        E.grille([E.bouton({ icone: "oui", mot: "C'est fait, VoiceOver est coupé", classe: "principal",
          action: function () { M.questionLecture(M.aideVoiceOver); } })])
      ]
    });
  };

  M.questionLecture = function (retour) {
    function choisir(v) {
      S.changerReglage("lecture_menus", v);
      S.marquerPremierLancement();
      window.MetroPont.envoyerReglages();
      M.principal();
    }
    E.afficher({
      id: "question_lecture", titre: "Le jeu doit-il lire les menus à voix haute ?", retour: retour || M.questionVoiceOver,
      contenu: [E.grille([
        E.bouton({ icone: "son", mot: "Oui, lire chaque écran", desc: "Le titre et les choix sont lus à l'ouverture.",
          action: function () { choisir("annonce"); } }),
        E.bouton({ icone: "lecture", mot: "Lire le bouton touché", desc: "Un toucher pour entendre, un deuxième pour choisir.",
          action: function () { choisir("toucher_pour_lire"); } }),
        E.bouton({ icone: "muet", mot: "Non, ne pas lire", desc: "Le jeu parle seulement pendant la conduite.",
          action: function () { choisir("non"); } })
      ])]
    });
  };
})();
