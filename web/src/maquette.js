// Mode maquette : faux jeu pour tester les menus sans Godot.
// Actif si « Engine » n'existe pas ou si l'adresse contient ?maquette=1.
// Le faux MetroGame journalise les commandes (window.MetroMaquette.journal)
// et répond comme le vrai jeu : « pret », « demande_pause », « trajet_termine ».
(function () {
  "use strict";

  const journal = [];
  let enPartie = false;
  let trajet = null;
  let cran = 0;

  // Fausse télémétrie (mêmes champs que le jeu, voir docs/contrats/pont_web.md).
  function telemetrie() {
    versPage({ type: "telemetrie", r: 100, vitesse_kmh: cran > 0 ? 10 * cran : 0, distance_repere: 350,
      portes: 0, arret: cran <= 0, erreur: "", zone: "tunnel", cran: cran,
      cran_libelle: cran > 0 ? "Traction " + cran : (cran < 0 ? "Freinage " + (-cran) : "Neutre"),
      cran_min: -4, cran_max: 4, limite_kmh: 60, station: "Bérault", urgence: false, en_pause: false });
  }

  // Commandes de la couche VoiceOver ({"type":"conduite"}).
  function conduite(cmd) {
    if (cmd.action === "cran") cran = Math.max(-4, Math.min(4, Number(cmd.valeur) || 0));
    if (cmd.action === "pause") { versPage({ type: "demande_pause" }); return; }
    telemetrie();
  }

  function versPage(obj) {
    setTimeout(function () { window.MetroShell.fromGame(JSON.stringify(obj)); }, 0);
  }

  function dessiner() {
    const c = document.getElementById("canvas");
    if (!c || !c.getContext) return;
    const l = c.clientWidth || window.innerWidth;
    const h = c.clientHeight || window.innerHeight;
    c.width = l;
    c.height = h;
    const g = c.getContext("2d");
    g.fillStyle = "#000";
    g.fillRect(0, 0, l, h);
    if (!enPartie) return;
    const taille = Math.max(22, Math.round(Math.min(l, h) / 12));
    g.lineWidth = 4;
    g.strokeStyle = "#FFD200";
    g.strokeRect(8, 8, l / 2 - 16, h - 16);
    g.strokeStyle = "#FFFFFF";
    g.strokeRect(l / 2 + 8, 8, l / 2 - 16, h - 16);
    g.textAlign = "center";
    g.fillStyle = "#FFD200";
    g.font = "700 " + taille + "px 'Atkinson Hyperlegible', sans-serif";
    g.fillText("Pause", l / 4, h / 2);
    g.fillStyle = "#FFFFFF";
    g.fillText("Finir le trajet", 3 * l / 4, h / 2);
    g.font = "400 " + Math.round(taille * 0.7) + "px 'Atkinson Hyperlegible', sans-serif";
    g.fillText("Faux jeu (maquette)", l / 2, taille + 16);
    g.fillText(trajet || "", l / 2, h - 24);
  }

  function terminer() {
    if (!enPartie) return;
    enPartie = false;
    dessiner();
    versPage({ type: "trajet_termine", resume: {
      trajet: trajet,
      note_globale: "Bien",
      arrets: [
        { station: "Bérault", note: "Très bien", ecart_m: 0.4 },
        { station: "Saint-Mandé", note: "Bien", ecart_m: 1.2 }
      ],
      erreurs: ["Portes ouvertes trop tôt à Bérault"],
      duree_s: 184
    } });
  }

  function commande(json) {
    let cmd = null;
    try { cmd = JSON.parse(json); } catch (e) { cmd = { type: "INVALIDE", brut: String(json) }; }
    journal.push(cmd);
    try { console.log("[maquette] commande reçue :", json); } catch (e) { /* rien */ }
    switch (cmd.type) {
      case "demarrer":
        trajet = cmd.trajet; enPartie = true;
        window.MetroShell.writeSave(JSON.stringify({ trajet: trajet, position_m: 0 }));
        versPage({ type: "etat", en_partie: true });
        cran = 0;
        telemetrie();
        break;
      case "conduite":
        conduite(cmd);
        break;
      case "reprendre_sauvegarde":
        try { trajet = JSON.parse(window.MetroShell.loadSave()).trajet; } catch (e) { trajet = null; }
        enPartie = true;
        versPage({ type: "etat", en_partie: true });
        break;
      case "recommencer":
        enPartie = true;
        break;
      case "quitter_vers_menu":
        enPartie = false;
        versPage({ type: "etat", en_partie: false });
        break;
      default:
        break;
    }
    dessiner();
  }

  // Simule le chargement puis envoie « pret ».
  function demarrer(progression, fini) {
    window.MetroGame = { command: commande };
    const c = document.getElementById("canvas");
    if (c) {
      c.addEventListener("click", function (ev) {
        if (!enPartie) return;
        const rect = c.getBoundingClientRect();
        if (ev.clientX - rect.left < rect.width / 2) versPage({ type: "demande_pause" });
        else terminer();
      });
    }
    window.addEventListener("resize", dessiner);
    let pas = 0;
    const minuteur = setInterval(function () {
      pas += 1;
      progression(pas * 25, 100);
      if (pas >= 4) {
        clearInterval(minuteur);
        fini();
        versPage({ type: "pret" });
      }
    }, 120);
  }

  window.MetroMaquette = {
    journal: journal,
    demarrer: demarrer,
    pause: function () { versPage({ type: "demande_pause" }); },
    terminer: terminer,
    enPartie: function () { return enPartie; }
  };
})();
