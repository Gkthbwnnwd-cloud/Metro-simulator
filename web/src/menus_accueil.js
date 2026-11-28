// Menus du début : chargement, accueil, test du son et de la voix,
// VoiceOver, lecture des menus.
(function () {
  "use strict";

  const S = window.MetroStockage;
  const V = window.MetroVoix;
  const E = window.MetroEcrans;
  const M = window.MetroMenus = window.MetroMenus || {};

  const PHRASE_TEST = "Bonjour ! Ceci est la voix du jeu. Entendez-vous cette voix ?";

  // Réglage Main droitier / gaucher (visible dès l'accueil et dans le menu principal).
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

  // Teste la voix et le son. Doit être appelé dans un gestionnaire de toucher.
  function jouerTest() {
    window.MetroSon.deverrouiller();
    window.MetroSon.bip(880);
    V.parler(PHRASE_TEST, { interrompre: false });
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
          } })]),
        M.groupeMain()
      ]
    });
  };

  // Écran « Entendez-vous cette voix ? ». jouer = lancer le test tout de suite.
  M.testSon = function (jouer) {
    E.afficher({
      id: "test_son", titre: "Entendez-vous cette voix ?", retour: M.accueil, muet: true,
      contenu: [
        E.para("Le jeu vient de faire un bip et de dire une phrase.", "lu"),
        E.grille([
          E.bouton({ icone: "oui", mot: "Oui, j'entends", classe: "principal", action: function () { M.questionVoiceOver(); } }),
          E.bouton({ icone: "non", mot: "Non, rien", action: function () { M.rienEntendu(); } }),
          E.bouton({ icone: "son", mot: "Réécouter", action: jouerTest })
        ])
      ]
    });
    if (jouer) jouerTest();
  };

  M.rienEntendu = function () {
    const contenu = [
      E.liste([
        "Montez le volume : appuyez plusieurs fois sur le bouton du haut, sur le côté gauche de l'iPhone.",
        "Bouton silencieux : c'est le petit interrupteur au-dessus des boutons de volume. " +
          "Poussez-le pour ne plus voir d'orange.",
        "Écouteurs Bluetooth : le son part peut-être dans des écouteurs. Mettez-les, ou coupez le Bluetooth.",
        "Puis touchez « Réessayer »."
      ], true)
    ];
    const etatSon = window.MetroSon.etat();
    if (etatSon !== "running") {
      contenu.push(E.para("Le son est encore bloqué par l'iPhone. Touchez « Réessayer » : " +
        "cela le débloque souvent. Sinon, fermez le jeu et ouvrez-le de nouveau.", "alerte"));
    }
    if (!V.disponible()) {
      contenu.push(E.para("Cet appareil ne sait pas lire à voix haute. Le jeu affichera tout en très gros.", "alerte"));
    }
    contenu.push(E.grille([
      E.bouton({ icone: "recommencer", mot: "Réessayer", classe: "principal", action: function () { M.testSon(true); } }),
      E.bouton({ icone: "ok", mot: "Continuer sans son", action: function () { M.questionVoiceOver(); } })
    ]));
    E.afficher({ id: "rien_entendu", titre: "Je n'entends rien : vérifiez…", retour: function () { M.testSon(false); },
      muet: true, contenu: contenu });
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
