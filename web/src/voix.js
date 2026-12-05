// Voix : synthèse vocale de l'iPhone (speechSynthesis), voix française.
// Une seule voix à la fois. Chaque message du jeu porte un « id » : à la fin
// (ou en cas d'échec, ou au bout d'un délai de secours si iOS n'envoie jamais
// « onend »), on appelle le rappel « fin » une seule fois.
(function () {
  "use strict";

  const synthese = ("speechSynthesis" in window) ? window.speechSynthesis : null;
  let voixChoisie = null;
  // Garde une référence aux énoncés en cours : sinon iOS peut les « oublier »
  // et ne jamais envoyer onend.
  const enCours = new Set();
  const journal = []; // textes dits (pour les tests et le bouton Répéter)

  // Note une voix : plus le score est haut, mieux c'est.
  function noter(v) {
    const lang = (v.lang || "").replace("_", "-").toLowerCase();
    if (lang.indexOf("fr") !== 0) return -1;
    let s = 1;
    if (lang === "fr-fr") s += 10;
    const nom = (v.name || "").toLowerCase();
    if (/premium/.test(nom)) s += 8;
    if (/enhanced|améliorée|amelioree|natural|neural/.test(nom)) s += 6;
    if (/compact|eloquence|grandma|grandpa|rocko|shelley|reed|sandy|flo|eddy/.test(nom)) s -= 4;
    if (v.localService) s += 1;
    if (v.default) s += 0.5;
    return s;
  }

  function choisirVoix() {
    if (!synthese) return;
    let liste = [];
    try { liste = synthese.getVoices() || []; } catch (e) { liste = []; }
    let meilleure = null;
    let score = -1;
    liste.forEach(function (v) {
      const n = noter(v);
      if (n > score) { score = n; meilleure = v; }
    });
    voixChoisie = meilleure;
  }

  if (synthese) {
    choisirVoix();
    try { synthese.addEventListener("voiceschanged", choisirVoix); } catch (e) {
      synthese.onvoiceschanged = choisirVoix;
    }
  }

  function debitParDefaut() {
    try { return window.MetroStockage.reglages().debit_voix; } catch (e) { return 1.0; }
  }

  // Volume de la voix de la page : réglage « volume_voix », au plus 1 (limite du navigateur).
  function volumeVoix() {
    let v = 1;
    try { v = Number(window.MetroStockage.reglages().volume_voix); } catch (e) { v = 1; }
    if (!isFinite(v)) v = 1;
    return Math.min(1, Math.max(0, v));
  }

  // Dit un texte.
  // options : { debit, interrompre (défaut true), fin: function(raison) }
  function parler(texte, options) {
    const opts = options || {};
    const fin = typeof opts.fin === "function" ? opts.fin : null;
    let termine = false;
    let secours = null;
    function terminer(raison) {
      if (termine) return;
      termine = true;
      if (secours) clearTimeout(secours);
      if (fin) { try { fin(raison); } catch (e) { /* rien */ } }
    }
    const t = String(texte || "").trim();
    if (t) journal.push(t);
    if (journal.length > 50) journal.shift();
    if (!synthese || !t || typeof SpeechSynthesisUtterance === "undefined") {
      setTimeout(function () { terminer(t ? "pas_de_voix" : "vide"); }, 0);
      return { terminer: terminer };
    }
    const debit = Math.min(2, Math.max(0.5, Number(opts.debit) || debitParDefaut()));
    const u = new SpeechSynthesisUtterance(t);
    u.lang = "fr-FR";
    if (!voixChoisie) choisirVoix();
    if (voixChoisie) u.voice = voixChoisie;
    u.rate = debit;
    u.pitch = 1;
    u.volume = volumeVoix();
    const controle = { terminer: terminer, enonce: u };
    u.onend = function () { enCours.delete(controle); terminer("fin"); };
    u.onerror = function (ev) { enCours.delete(controle); terminer("erreur:" + (ev && ev.error)); };
    // Délai de secours : bug connu d'iOS (onend jamais reçu).
    secours = setTimeout(function () { enCours.delete(controle); terminer("delai"); },
      4000 + Math.round(t.length * 95 / debit));
    const interrompre = opts.interrompre !== false;
    function lancer() {
      // Coupé pendant le petit délai (ex. le jeu démarre juste après la lecture d'un menu) :
      // ne pas parler quand même, sinon cette voix s'ajoute à celle du jeu.
      if (termine) return;
      try {
        if (synthese.paused) synthese.resume();
        synthese.speak(u);
      } catch (e) { enCours.delete(controle); terminer("erreur:exception"); }
    }
    if (interrompre && enCours.size > 0) {
      couper();
      enCours.add(controle);
      // Petit délai : sur iOS, speak() juste après cancel() est parfois ignoré.
      setTimeout(lancer, 60);
    } else {
      enCours.add(controle);
      lancer(); // immédiat : garde le « geste utilisateur » exigé par iOS
    }
    return controle;
  }

  // Coupe la voix en cours ; les messages coupés sont considérés comme finis.
  function couper() {
    const liste = Array.from(enCours);
    enCours.clear();
    try { if (synthese) synthese.cancel(); } catch (e) { /* rien */ }
    liste.forEach(function (c) { c.terminer("coupe"); });
  }

  window.MetroVoix = {
    disponible: function () { return !!synthese; },
    parler: parler,
    couper: couper,
    volume: volumeVoix,
    journal: journal,
    voix: function () { return voixChoisie ? (voixChoisie.name + " (" + voixChoisie.lang + ")") : ""; },
    dernier: function () { return journal.length ? journal[journal.length - 1] : ""; }
  };
})();
