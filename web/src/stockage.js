// Stockage local : réglages, sauvegarde de partie, drapeaux.
// Tout accès à localStorage / sessionStorage est protégé par try/catch :
// en navigation privée ou si le stockage est bloqué, le jeu marche quand même
// (les valeurs restent alors en mémoire pour la session).
(function () {
  "use strict";

  const CLE_REGLAGES = "metro_reglages";
  const CLE_SAUVEGARDE = "metro_sauvegarde";
  const CLE_PREMIER = "metro_premier_lancement_fait";
  const CLE_DEPART = "metro_dernier_depart"; // dernier départ choisi (menu Conduire)

  // Valeurs par défaut : docs/contrats/pont_web.md
  const DEFAUTS = Object.freeze({
    main: "droite",
    mode_commande: "complet",
    luminosite_tunnel: 1.0,
    puissance_phares: 1.0,
    contour_trains: false,
    formes_signaux: true,
    debit_voix: 1.0,
    taille_texte: "grand",          // ancien réglage, gardé pour compatibilité (plus affiché)
    taille_interface: "petite",
    transparence_panneaux: "legere",
    sous_titres: false,
    qualite_graphique: "auto",
    taille_menus: "normale",
    notation: "indulgente",
    lecture_menus: "annonce",
    economie_batterie: false,
    secousses_camera: true,
    // Volume de chaque couche sonore (1.0 = normal, de 0 à 1.5).
    volume_moteurs: 1.0,
    volume_roulement: 1.0,
    volume_ambiance: 1.0,
    volume_voix: 1.0,
    volume_reperes: 1.0,
    // Couches ajoutées le 04/12/2026 (convenues avec l'agent SON) : joints de rail, crissement
    // en courbe, vent du tunnel, freins, rames croisées.
    volume_joints: 1.0,
    volume_courbes: 1.0,
    volume_vent: 1.0,
    volume_freins: 1.0,
    volume_rames_croisees: 1.0,
    // Difficulté (« Facile » / « Réaliste ») : regroupe danger_voie (à pied) et notation.
    difficulte: "facile",
    danger_voie: "facile",
    // À pied : sensibilité de la vue au doigt (1 = normal, de 0,5 à 2).
    sensibilite_vue: 1.0,
    // Accessibilité : commandes de conduite pour VoiceOver (couche HTML par-dessus le jeu),
    // et baisse du son du jeu pendant que la voix parle.
    voiceover_conduite: false,
    manette_style: "simulateur",     // « Comme le simulateur » ou « Grande manette »
    baisser_sons_voix: true,
    // Une seule voix pendant la conduite : la voix du jeu, VoiceOver (le texte va dans une
    // zone lue par VoiceOver, le jeu se tait) ou aucune (sous-titres seulement).
    source_voix: "jeu"
  });

  // Valeurs permises pour les réglages à choix.
  const CHOIX = Object.freeze({
    main: ["droite", "gauche"],
    mode_commande: ["complet", "simple"],
    taille_texte: ["grand", "tres_grand"],
    taille_interface: ["tres_petite", "petite", "moyenne", "grande"],
    transparence_panneaux: ["opaque", "legere", "moyenne", "forte"],
    qualite_graphique: ["auto", "economie", "normal", "beau"],
    taille_menus: ["petite", "normale", "grande", "tres_grande"],
    notation: ["indulgente", "stricte"],
    lecture_menus: ["non", "annonce", "toucher_pour_lire"],
    manette_style: ["simulateur", "grande"],
    source_voix: ["jeu", "voiceover", "aucune"],
    difficulte: ["facile", "realiste"],
    danger_voie: ["facile", "realiste"]
  });
  // Difficulté → valeurs des réglages qu'elle regroupe (sans changer leur sens).
  const DIFFICULTES = Object.freeze({
    facile: Object.freeze({ danger_voie: "facile", notation: "indulgente" }),
    realiste: Object.freeze({ danger_voie: "realiste", notation: "stricte" })
  });

  // « Désactiver VoiceOver pendant la conduite » (affiché Oui par défaut) : ni la couche
  // VoiceOver (voiceover_conduite = false) ni les messages du jeu lus par VoiceOver
  // (source_voix différent de "voiceover"). Pendant la conduite, la page ne donne alors rien
  // à lire à VoiceOver : seule la voix du jeu parle.
  function voiceOverCoupe(r) {
    return !r.voiceover_conduite && r.source_voix !== "voiceover";
  }
  const CURSEUR_MIN = 0.5;
  const CURSEUR_MAX = 2.0;
  // Plages des volumes (les autres curseurs vont de CURSEUR_MIN à CURSEUR_MAX).
  const VOLUME_MIN = 0;
  const VOLUME_MAX = 1.5;

  // Plage permise d'un réglage chiffré : { min, max }.
  function plage(cle) {
    if (/^volume_/.test(cle)) return { min: VOLUME_MIN, max: VOLUME_MAX };
    if (cle === "sensibilite_vue") return { min: 0.5, max: 2.0 };
    return { min: CURSEUR_MIN, max: CURSEUR_MAX };
  }

  const memoire = {}; // secours si localStorage est indisponible

  function lire(cle, stockage) {
    try {
      const s = stockage || window.localStorage;
      const v = s.getItem(cle);
      if (v !== null) return v;
    } catch (e) { /* stockage bloqué */ }
    return Object.prototype.hasOwnProperty.call(memoire, cle) ? memoire[cle] : null;
  }

  function ecrire(cle, valeur, stockage) {
    memoire[cle] = valeur;
    try { (stockage || window.localStorage).setItem(cle, valeur); return true; } catch (e) { return false; }
  }

  function effacer(cle, stockage) {
    delete memoire[cle];
    try { (stockage || window.localStorage).removeItem(cle); } catch (e) { /* rien */ }
  }

  // Vérifie et corrige une valeur ; renvoie la valeur par défaut si elle est invalide.
  function valider(cle, v) {
    const defaut = DEFAUTS[cle];
    if (CHOIX[cle]) return CHOIX[cle].indexOf(v) >= 0 ? v : defaut;
    if (typeof defaut === "boolean") return typeof v === "boolean" ? v : defaut;
    if (typeof defaut === "number") {
      const n = Number(v);
      if (typeof v !== "number" && typeof v !== "string") return defaut;
      if (v === "" || !isFinite(n)) return defaut;
      const p = plage(cle);
      return Math.round(Math.min(p.max, Math.max(p.min, n)) * 100) / 100;
    }
    return defaut;
  }

  function reglages() {
    const r = Object.assign({}, DEFAUTS);
    try {
      const brut = lire(CLE_REGLAGES);
      const obj = brut ? JSON.parse(brut) : {};
      Object.keys(DEFAUTS).forEach(function (cle) {
        if (obj && Object.prototype.hasOwnProperty.call(obj, cle)) r[cle] = valider(cle, obj[cle]);
      });
      // Migration : anciens réglages sans « taille_menus ». Qui avait choisi « Très grand »
      // garde des menus plus grands que la nouvelle taille normale.
      if (obj && !Object.prototype.hasOwnProperty.call(obj, "taille_menus") && r.taille_texte === "tres_grand") {
        r.taille_menus = "grande";
      }
      // Migration : anciens réglages sans « difficulte » : déduite de notation et danger_voie
      // (rien n'est réécrit ; ces deux clés gardent leur valeur).
      if (obj && !Object.prototype.hasOwnProperty.call(obj, "difficulte")) {
        r.difficulte = (r.notation === "stricte" || r.danger_voie === "realiste") ? "realiste" : "facile";
      }
    } catch (e) { /* réglages illisibles : valeurs par défaut */ }
    return r;
  }

  function changerReglage(cle, valeur) {
    if (!Object.prototype.hasOwnProperty.call(DEFAUTS, cle)) return reglages();
    const r = reglages();
    r[cle] = valider(cle, valeur);
    ecrire(CLE_REGLAGES, JSON.stringify(r));
    return r;
  }

  function reinitialiserReglages() {
    ecrire(CLE_REGLAGES, JSON.stringify(DEFAUTS));
    return reglages();
  }

  window.MetroStockage = {
    DEFAUTS: DEFAUTS,
    CHOIX: CHOIX,
    DIFFICULTES: DIFFICULTES,
    voiceOverCoupe: voiceOverCoupe,
    // Règle plusieurs réglages d'un coup (ex. difficulté), en une seule écriture.
    changerReglages: function (obj) {
      const r = reglages();
      Object.keys(obj || {}).forEach(function (cle) {
        if (Object.prototype.hasOwnProperty.call(DEFAUTS, cle)) r[cle] = valider(cle, obj[cle]);
      });
      ecrire(CLE_REGLAGES, JSON.stringify(r));
      return r;
    },
    CURSEUR_MIN: CURSEUR_MIN,
    CURSEUR_MAX: CURSEUR_MAX,
    plage: plage,
    reglages: reglages,
    changerReglage: changerReglage,
    reinitialiserReglages: reinitialiserReglages,
    lireSauvegarde: function () {
      const v = lire(CLE_SAUVEGARDE);
      return typeof v === "string" ? v : "";
    },
    ecrireSauvegarde: function (json) {
      return ecrire(CLE_SAUVEGARDE, typeof json === "string" ? json : JSON.stringify(json));
    },
    effacerSauvegarde: function () { effacer(CLE_SAUVEGARDE); },
    // Dernier départ choisi : { ligne, trajet, station, heure, meteo } (objet, ou {} si aucun).
    lireDernierDepart: function () {
      try {
        const o = JSON.parse(lire(CLE_DEPART) || "{}");
        return o && typeof o === "object" && !Array.isArray(o) ? o : {};
      } catch (e) { return {}; }
    },
    ecrireDernierDepart: function (o) { return ecrire(CLE_DEPART, JSON.stringify(o || {})); },
    premierLancementFait: function () { return lire(CLE_PREMIER) === "oui"; },
    marquerPremierLancement: function () { ecrire(CLE_PREMIER, "oui"); },
    // Drapeaux valables pour la session (onglet) seulement.
    drapeauSession: function (cle) {
      try { return lire(cle, window.sessionStorage) === "oui"; } catch (e) { return memoire[cle] === "oui"; }
    },
    leverDrapeauSession: function (cle) {
      try { ecrire(cle, "oui", window.sessionStorage); } catch (e) { memoire[cle] = "oui"; }
    }
  };
})();
