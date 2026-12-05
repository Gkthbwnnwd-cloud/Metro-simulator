// Pont page web <-> jeu Godot : window.MetroShell (docs/contrats/pont_web.md),
// envoi des commandes au jeu, démarrage du moteur, page cachée / visible.
(function () {
  "use strict";

  const S = window.MetroStockage;
  const V = window.MetroVoix;

  const etat = {
    pret: false,          // le jeu a envoyé « pret »
    file: [],             // commandes en attente tant que le jeu n'est pas prêt
    enPartie: false,      // l'interface HTML est cachée, le canvas reçoit les touchers
    jeuEnPartie: false,   // dernier « etat » reçu du jeu
    dernierTrajet: null,
    dernierOptions: null, // station_depart, heure_s, meteo du dernier départ
    maquette: false,
    charge: false
  };

  function versJeu(texte) {
    try { window.MetroGame.command(texte); return true; } catch (e) { return false; }
  }

  // Envoie une commande au jeu (objet -> chaîne JSON). Mise en file si le jeu n'est pas prêt.
  function envoyer(obj) {
    const texte = JSON.stringify(obj);
    if (etat.pret && window.MetroGame && typeof window.MetroGame.command === "function") {
      if (versJeu(texte)) return;
    }
    if (obj.type === "reglages") {
      etat.file = etat.file.filter(function (t) { return JSON.parse(t).type !== "reglages"; });
    }
    etat.file.push(texte);
  }

  function viderFile() {
    if (!window.MetroGame || typeof window.MetroGame.command !== "function") return;
    const liste = etat.file;
    etat.file = [];
    liste.forEach(versJeu);
  }

  // « Désactiver VoiceOver pendant la conduite » (réglage par défaut, S.voiceOverCoupe) : la page
  // ne donne plus rien à lire à VoiceOver pendant la partie (menus cachés et inertes, canvas
  // caché, zone d'annonce vidée, aucun focus automatique, titre inchangé). Seule la voix du jeu parle.
  function silenceVoiceOver(oui) {
    const ui = document.getElementById("ui");
    if (ui) {
      if (oui) { ui.setAttribute("aria-hidden", "true"); ui.setAttribute("inert", ""); }
      else { ui.removeAttribute("aria-hidden"); ui.removeAttribute("inert"); }
    }
    const zone = document.getElementById("annonce");
    if (zone && oui) zone.textContent = "";
    const zc = document.getElementById("annonce-conduite");
    if (zc) zc.textContent = "";
    document.body.classList.toggle("vo-silence", !!oui);
  }

  function entrerEnPartie() {
    etat.enPartie = true;
    document.body.classList.add("en-partie");
    // Réglage « VoiceOver pendant la conduite » : couche HTML par-dessus le canvas (conduite_vo.js).
    // Le canvas reste alors caché à VoiceOver ; sinon il reçoit les touchers comme avant.
    if (window.MetroConduiteVO && window.MetroConduiteVO.montrer()) return;
    const c = document.getElementById("canvas");
    if (S.voiceOverCoupe(S.reglages())) {
      // Canvas toujours caché à VoiceOver et pas de focus automatique (rien ne serait lu).
      silenceVoiceOver(true);
      if (c) c.setAttribute("aria-hidden", "true");
      return;
    }
    if (c) {
      c.removeAttribute("aria-hidden");
      try { c.focus(); } catch (e) { /* rien */ }
    }
  }

  function sortirDePartie() {
    etat.enPartie = false;
    if (window.MetroConduiteVO) window.MetroConduiteVO.cacher();
    silenceVoiceOver(false);
    document.body.classList.remove("en-partie");
    const c = document.getElementById("canvas");
    if (c) c.setAttribute("aria-hidden", "true");
  }

  // Commandes de haut niveau utilisées par les menus.
  const Pont = {
    etat: etat,
    envoyer: envoyer,
    envoyerReglages: function () { envoyer({ type: "reglages", reglages: S.reglages() }); },
    // options (facultatif) : { station_depart, heure_s, meteo } (menu de départ de la ligne 6).
    demarrer: function (trajet, options) {
      etat.dernierTrajet = trajet;
      etat.dernierOptions = options || null;
      V.couper();
      envoyer(Object.assign({ type: "demarrer", trajet: trajet }, options || {}, { reglages: S.reglages() }));
      entrerEnPartie();
    },
    reprendreSauvegarde: function () {
      V.couper();
      envoyer({ type: "reprendre_sauvegarde", reglages: S.reglages() });
      entrerEnPartie();
    },
    continuer: function () { V.couper(); envoyer({ type: "continuer" }); entrerEnPartie(); },
    recommencer: function () { V.couper(); envoyer({ type: "recommencer" }); entrerEnPartie(); },
    quitterVersMenu: function () { envoyer({ type: "quitter_vers_menu" }); sortirDePartie(); },
    entrerEnPartie: entrerEnPartie,
    sortirDePartie: sortirDePartie,
    silenceVoiceOver: silenceVoiceOver
  };

  // Zone lue par VoiceOver pendant la partie (source_voix = "voiceover"), hors de #ui.
  function zoneConduite() {
    let z = document.getElementById("annonce-conduite");
    if (!z) {
      z = document.createElement("div");
      z.id = "annonce-conduite";
      z.className = "vh";
      z.setAttribute("role", "status");
      z.setAttribute("aria-live", "polite");
      document.body.appendChild(z);
    }
    return z;
  }

  function lireJson(x) {
    if (typeof x !== "string") return x || {};
    try { return JSON.parse(x); } catch (e) { return {}; }
  }

  // Interface appelée par le jeu (core/web_bridge.gd).
  window.MetroShell = {
    speak: function (json) {
      const m = lireJson(json);
      const id = m.id;
      const r = S.reglages();
      // Une seule voix : VoiceOver ne lit jamais les messages quand il est désactivé pendant la conduite.
      const source = S.voiceOverCoupe(r) && r.source_voix === "voiceover" ? "jeu" : (r.source_voix || "jeu");
      if (source !== "jeu") {
        // Une seule voix : VoiceOver lit le message (zone aria-live), ou rien (« Aucune ») ;
        // la fin est signalée au jeu après une durée de lecture estimée (file d'attente).
        if (source === "voiceover") {
          // Pendant la partie, #ui est caché (visibility: hidden) : sa zone #annonce n'y serait
          // pas lue. Les messages vont alors dans une zone à part, hors de #ui.
          const zone = etat.enPartie ? zoneConduite() : document.getElementById("annonce");
          if (zone) { zone.textContent = ""; setTimeout(function () { zone.textContent = m.texte; }, 30); }
        }
        const duree = Math.min(12000, 600 + String(m.texte || "").length * 65 / (m.debit || 1));
        setTimeout(function () { if (id !== undefined && id !== null) envoyer({ type: "fin_parole", id: id }); }, duree);
        return;
      }
      V.parler(m.texte, {
        debit: m.debit,
        interrompre: m.interrompre !== false,
        fin: function () { if (id !== undefined && id !== null) envoyer({ type: "fin_parole", id: id }); }
      });
    },
    cancelSpeech: function () { V.couper(); },
    fromGame: function (json) {
      const m = lireJson(json);
      const M = window.MetroMenus;
      switch (m.type) {
        case "pret":
          etat.pret = true;
          viderFile();
          if (!etat.charge) chargementFini();
          break;
        case "demande_pause":
          sortirDePartie();
          M.pause();
          break;
        case "trajet_termine":
          sortirDePartie();
          M.bilan(m.resume || {});
          break;
        case "etat":
          etat.jeuEnPartie = !!m.en_partie;
          break;
        case "telemetrie": // état de conduite : essais automatiques et couche VoiceOver
          window.MetroTelemetrie = m;
          if (window.MetroConduiteVO) window.MetroConduiteVO.telemetrie(m);
          break;
        default:
          break;
      }
    },
    loadSave: function () { return S.lireSauvegarde(); },
    writeSave: function (json) { S.ecrireSauvegarde(json); },
    clearSave: function () { S.effacerSauvegarde(); },
    getSettings: function () { return JSON.stringify(S.reglages()); }
  };

  // ----- Chargement -----
  function progression(cur, tot) {
    const pct = tot > 0 ? Math.min(100, Math.floor(cur * 100 / tot)) : 0;
    const vu = document.getElementById("pourcentage");
    if (vu) vu.textContent = tot > 0 ? pct + " %" : "…";
    const zone = document.getElementById("annonce");
    const palier = Math.floor(pct / 25) * 25;
    if (zone && tot > 0 && palier !== progression.palier) {
      progression.palier = palier;
      zone.textContent = "Chargement : " + palier + " pour cent";
    }
  }

  function chargementFini() {
    if (etat.charge) return;
    etat.charge = true;
    progression(1, 1);
    window.MetroMenus.accueil();
  }

  function echec(err) {
    const E = window.MetroEcrans;
    E.afficher({
      id: "erreur", titre: "Le jeu n'a pas pu démarrer", muet: true,
      retour: function () { location.reload(); }, motRetour: "Recharger",
      contenu: [E.para("Fermez le jeu, puis ouvrez-le encore. Il faut une connexion à Internet la première fois."),
        E.para("Détail : " + String((err && err.message) || err || "inconnu"), "petit")]
    });
  }

  function lireConfig() {
    try { return GODOT_CONFIG; } catch (e) { return null; } // eslint-disable-line no-undef
  }

  function demarrerMoteur() {
    const config = lireConfig();
    etat.maquette = /[?&]maquette=1\b/.test(location.search) ||
      typeof window.Engine === "undefined" || !config;
    document.documentElement.classList.toggle("maquette", etat.maquette);
    if (etat.maquette) {
      window.MetroMaquette.demarrer(progression, chargementFini);
      return;
    }
    try {
      const engine = new Engine(config); // eslint-disable-line no-undef
      engine.startGame({ onProgress: (cur, tot) => progression(cur, tot) })
        .then(function () { viderFile(); setTimeout(chargementFini, 1500); })
        .catch(echec);
    } catch (e) { echec(e); }
  }

  // ----- Page cachée / visible (veille, appel, changement d'appli) -----
  document.addEventListener("visibilitychange", function () {
    const visible = !document.hidden;
    envoyer({ type: "visibilite", visible: visible });
    if (!visible) {
      V.couper();
      if (etat.enPartie) { sortirDePartie(); window.MetroMenus.pause(true); }
    } else {
      const c = window.MetroEcrans.courant();
      if (c && c.id === "pause") window.MetroMenus.pause();
    }
  });

  window.MetroPont = Pont;

  function lancer() {
    window.MetroEcrans.installer();
    window.MetroMenus.chargement();
    demarrerMoteur();
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", lancer);
  else lancer();
})();
