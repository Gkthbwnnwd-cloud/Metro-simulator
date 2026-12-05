// Couche « VoiceOver pendant la conduite » (réglage voiceover_conduite, docs/contrats/pont_web.md).
// Pendant la partie, si le réglage est sur Oui, de vrais éléments HTML (invisibles à l'œil, mais lus
// par VoiceOver) sont posés par-dessus le canvas : le manipulateur (curseur vertical, glisser vers
// le haut ou le bas avec VoiceOver pour changer de cran) et les boutons de conduite. Ils envoient au
// jeu des commandes {"type":"conduite", ...} et suivent l'état reçu par la télémétrie.
// Réglage sur Non : la couche n'existe pas à l'écran, le canvas reçoit les touchers comme avant.
(function () {
  "use strict";

  const S = window.MetroStockage;
  const E = window.MetroEcrans;
  const DELAI_SUIVI = 600; // ms : après un geste, la télémétrie ne remet pas tout de suite l'ancien cran

  // Boutons de la couche : [action envoyée au jeu, mot lu, icône].
  const BOUTONS = [
    ["portes", "Portes", "ok"], ["urgence", "Urgence", "non"], ["aide", "Aide", "aide"],
    ["repeter", "Répéter", "recommencer"], ["etat", "État du train", "lecture"], ["klaxon", "Klaxon", "son"],
    ["phares", "Phares", "phare"], ["camera", "Caméra", "camera"], ["bien_recu", "Radio : appeler le PCC, ou répondre Bien reçu", "telephone"],
    ["demander_aiguille", "Aiguille : demander au PCC", "sens"], ["confirmer_aiguille", "Aiguille : confirmer", "ok"],
    ["sortir", "Sortir de la cabine", "retour"], ["pause", "Pause", "pause"]
  ];
  // Codes d'erreur du jeu → phrase courte (les autres sont lus tels quels, sans « _ »).
  const ERREURS = { survitesse: "excès de vitesse", depassement_repere: "repère dépassé",
    station_brulee: "station dépassée", signal_ferme: "signal fermé franchi" };

  const etat = { couche: null, curseur: null, zoneEtat: null, zoneAlerte: null, active: false,
    dernierGeste: 0, erreur: "", urgence: false, min: -4, max: 4, telemetrie: null };

  function libelleCran(v) {
    if (v > 0) return "Traction " + v;
    if (v < 0) return "Freinage " + (-v);
    return "Neutre";
  }

  function envoyer(action, valeur) {
    const c = { type: "conduite", action: action };
    if (valeur !== undefined) c.valeur = valeur;
    window.MetroPont.envoyer(c);
  }

  // Écrit dans une zone aria-live (vidée puis remplie, pour que VoiceOver relise un texte identique).
  function dire(zone, texte) {
    zone.textContent = "";
    setTimeout(function () { zone.textContent = texte; }, 30);
  }

  function nombre(v) { return String(Math.round(Number(v) || 0)); }

  // Phrase d'état : vitesse, limite, prochaine station, distance, manipulateur.
  function phraseEtat() {
    const m = etat.telemetrie;
    if (!m) return "État du train pas encore connu.";
    const morceaux = ["Vitesse " + nombre(m.vitesse_kmh) + " kilomètres heure"];
    if (typeof m.limite_kmh === "number") morceaux.push("limite " + nombre(m.limite_kmh));
    if (m.station) {
      let s = "prochaine station : " + m.station;
      if (typeof m.distance_repere === "number" && m.distance_repere < 5000) {
        s += ", dans " + nombre(Math.max(0, m.distance_repere)) + " mètres";
      }
      morceaux.push(s);
    }
    morceaux.push("manipulateur : " + (m.cran_libelle || libelleCran(Number(etat.curseur.value))));
    if (m.urgence) morceaux.push("freinage d'urgence en cours");
    return morceaux.join(", ") + ".";
  }

  function regler(v, annoncer) {
    const c = etat.curseur;
    c.value = String(v);
    c.setAttribute("aria-valuetext", libelleCran(Number(c.value)));
    if (annoncer) dire(etat.zoneEtat, libelleCran(Number(c.value)));
  }

  function construire() {
    const couche = E.el("div", { id: "conduite-vo", classe: "vo-couche", role: "region",
      "aria-label": "Commandes de conduite", hidden: true });
    const titre = E.el("h2", { id: "vo-titre", tabindex: "-1", classe: "vo-ctl", texte: "Commandes de conduite" });
    const curseur = E.el("input", { type: "range", id: "vo-manip", classe: "vo-ctl vo-manip", min: "-4", max: "4",
      step: "1", value: "0", "aria-label": "Manipulateur", "aria-orientation": "vertical",
      "aria-valuetext": "Neutre" });
    curseur.addEventListener("input", function () {
      etat.dernierGeste = Date.now();
      const v = Number(curseur.value);
      curseur.setAttribute("aria-valuetext", libelleCran(v));
      envoyer("cran", v);
    });
    const grille = E.el("div", { classe: "vo-boutons" }, BOUTONS.map(function (b) {
      return E.bouton({ icone: b[2], mot: b[1], id: "vo-" + b[0], classe: "vo-ctl", action: function () {
        if (b[0] === "etat") dire(etat.zoneEtat, phraseEtat());
        else envoyer(b[0]);
      } });
    }));
    etat.zoneEtat = E.el("div", { id: "vo-zone-etat", classe: "vo-zone", role: "status", "aria-live": "polite" });
    etat.zoneAlerte = E.el("div", { id: "vo-alerte", classe: "vo-zone", "aria-live": "assertive" });
    couche.appendChild(titre);
    couche.appendChild(E.el("div", { classe: "vo-colonne" }, [curseur]));
    couche.appendChild(grille);
    couche.appendChild(etat.zoneEtat);
    couche.appendChild(etat.zoneAlerte);
    document.body.appendChild(couche);
    etat.couche = couche;
    etat.curseur = curseur;
  }

  // Appelé par shell.js quand la partie commence ou reprend. Renvoie vrai si la couche est affichée.
  function montrer() {
    if (!S.reglages().voiceover_conduite) { cacher(); return false; }
    if (!etat.couche) construire();
    etat.active = true;
    etat.couche.hidden = false;
    document.body.classList.add("vo-conduite");
    try { document.getElementById("vo-titre").focus({ preventScroll: true }); } catch (e) { /* rien */ }
    return true;
  }

  function cacher() {
    etat.active = false;
    if (etat.couche) etat.couche.hidden = true;
    document.body.classList.remove("vo-conduite");
  }

  // Télémétrie du jeu (type « telemetrie ») : suit le cran, annonce les messages importants.
  function telemetrie(m) {
    etat.telemetrie = m;
    if (!etat.active || !etat.couche) return;
    const c = etat.curseur;
    if (typeof m.cran_min === "number" && m.cran_min !== etat.min) { etat.min = m.cran_min; c.min = String(m.cran_min); }
    if (typeof m.cran_max === "number" && m.cran_max !== etat.max) { etat.max = m.cran_max; c.max = String(m.cran_max); }
    if (typeof m.cran === "number" && Date.now() - etat.dernierGeste > DELAI_SUIVI && Number(c.value) !== m.cran) {
      regler(m.cran, false);
    }
    // Une seule voix, aucun texte deux fois : les alertes ne passent par VoiceOver que si les
    // messages du jeu lui sont confiés (source_voix = "voiceover") ; sinon la voix du jeu les dit.
    const parVoiceOver = S.reglages().source_voix === "voiceover";
    const err = String(m.erreur || "");
    if (err && err !== etat.erreur && parVoiceOver) {
      dire(etat.zoneAlerte, "Attention : " + (ERREURS[err] || err.replace(/_/g, " ")) +
        ". Touchez Aide pour savoir quoi faire, puis Bien reçu.");
    }
    etat.erreur = err;
    if (m.urgence && !etat.urgence && !err && parVoiceOver) dire(etat.zoneAlerte, "Freinage d'urgence.");
    etat.urgence = !!m.urgence;
  }

  window.MetroConduiteVO = {
    montrer: montrer, cacher: cacher, telemetrie: telemetrie, phraseEtat: phraseEtat,
    libelleCran: libelleCran, BOUTONS: BOUTONS, active: function () { return etat.active; }
  };
})();
