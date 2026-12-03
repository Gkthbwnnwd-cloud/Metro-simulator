// Son : déverrouillage de l'audio sur iOS et petit bip de test.
// iOS n'autorise le son et la voix qu'après un geste de l'utilisateur :
// deverrouiller() doit être appelé DANS le gestionnaire d'un toucher.
(function () {
  "use strict";

  let contexte = null;
  let voixDeverrouillee = false;
  let dernierVolume = 1; // volume du dernier bip (pour les tests)

  // ----- Chaîne de sortie commune (jeu Godot compris) -----
  // Tous les contextes audio de la page (le nôtre et celui du moteur Godot, créé plus tard)
  // sont suivis : chaque toucher les relance (iOS les suspend), et tout ce qui va vers les
  // haut-parleurs passe par un LIMITEUR (pas de saturation quand moteurs, roulement, freins,
  // portes, annonces et radio jouent ensemble). Chaque changement de volume est lissé
  // (12 ms) : plus de clics quand le jeu monte ou baisse un son à chaque image.
  const contextes = [];
  const LISSAGE_S = 0.012;
  const diag = { contextes: 0, limiteur: false, crete: 0, saut: 0, mesures: 0, ecretages: 0,
    sources_max: 0, sources: 0, lisses: 0 };
  const AC0 = window.AudioContext || window.webkitAudioContext;

  function chaineSortie(ctx) {
    if (ctx.__sortie) return ctx.__sortie;
    let entree = null;
    try {
      // Limiteur : seuil -3 dB, rapport 20:1, attaque 2 ms (le moteur web n'a pas d'effets de bus).
      const lim = ctx.createDynamicsCompressor();
      lim.threshold.value = -3; lim.knee.value = 2; lim.ratio.value = 20;
      lim.attack.value = 0.002; lim.release.value = 0.15;
      const gainFinal = ctx.createGain();
      gainFinal.gain.value = 0.95; // marge sous 0 dBFS après le limiteur
      lim.__brancher(gainFinal);
      // Plafond doux : le limiteur laisse passer un dépassement pendant son attaque (2 ms) ;
      // cette courbe est linéaire jusqu'à 0,8 puis s'arrondit vers 0,98 sans jamais l'atteindre.
      const plafond = ctx.createWaveShaper();
      const N = 4097; const courbe = new Float32Array(N);
      for (let i = 0; i < N; i++) {
        const x = (i / (N - 1)) * 2 - 1; const a = Math.abs(x);
        const y = a <= 0.8 ? a : 0.8 + 0.18 * Math.tanh((a - 0.8) / 0.18);
        courbe[i] = x < 0 ? -y : y;
      }
      plafond.curve = courbe;
      gainFinal.__brancher(plafond);
      plafond.__brancher(ctx.destination);
      // Mesure (test automatique du son) : crête et plus grand saut entre deux échantillons.
      const an = ctx.createAnalyser();
      an.fftSize = 2048;
      plafond.__brancher(an);
      ctx.__analyseur = an;
      entree = lim;
      diag.limiteur = true;
    } catch (e) { entree = null; }
    ctx.__sortie = entree;
    return entree;
  }

  if (window.AudioNode && AudioNode.prototype.connect && !AudioNode.prototype.__brancher) {
    const connecter = AudioNode.prototype.connect;
    AudioNode.prototype.__brancher = connecter;
    AudioNode.prototype.connect = function (dest) {
      if (dest && dest === (this.context && this.context.destination)) {
        const s = chaineSortie(this.context);
        if (s && s !== this) {
          arguments[0] = s;
          return connecter.apply(this, arguments);
        }
      }
      return connecter.apply(this, arguments);
    };
  }

  // Volume lissé : la valeur visée est atteinte en ~3 × 12 ms, sans marche d'escalier.
  function lisser(param, ctx) {
    if (!param || param.__lisse || window.MetroSonSansLissage) return;
    const desc = Object.getOwnPropertyDescriptor(AudioParam.prototype, "value");
    if (!desc || !desc.set) return;
    param.__lisse = true;
    diag.lisses += 1;
    Object.defineProperty(param, "value", {
      configurable: true,
      get: function () { return desc.get.call(param); },
      set: function (v) {
        try {
          if (ctx.state !== "running") { desc.set.call(param, v); return; }
          param.cancelScheduledValues(ctx.currentTime);
          param.setTargetAtTime(v, ctx.currentTime, LISSAGE_S);
        } catch (e) { desc.set.call(param, v); }
      }
    });
  }

  function suivreSources(ctx) {
    const creer = ctx.createBufferSource;
    if (!creer) return;
    ctx.createBufferSource = function () {
      const src = creer.apply(ctx, arguments);
      diag.sources += 1;
      diag.sources_max = Math.max(diag.sources_max, diag.sources);
      src.addEventListener("ended", function () { diag.sources = Math.max(0, diag.sources - 1); });
      return src;
    };
    const creerGain = ctx.createGain;
    ctx.createGain = function () {
      const g = creerGain.apply(ctx, arguments);
      lisser(g.gain, ctx);
      return g;
    };
  }

  if (AC0 && !AC0.__suivi) {
    const ACP = function (options) {
      const ctx = options === undefined ? new AC0() : new AC0(options);
      contextes.push(ctx);
      diag.contextes = contextes.length;
      suivreSources(ctx);
      return ctx;
    };
    ACP.prototype = AC0.prototype;
    ACP.__suivi = true;
    window.AudioContext = ACP;
    if (window.webkitAudioContext) window.webkitAudioContext = ACP;
  }
  if (window.GainNode && !window.GainNode.__suivi) {
    const GN = window.GainNode;
    const GNP = function (ctx, options) { const g = new GN(ctx, options); lisser(g.gain, ctx); return g; };
    GNP.prototype = GN.prototype;
    GNP.__suivi = true;
    window.GainNode = GNP;
  }

  // Relance de TOUS les contextes (le jeu compris) : à appeler dans un geste.
  function relancerTout() {
    contextes.forEach(function (c) {
      if (c.state !== "running" && c.state !== "closed") {
        try { const p = c.resume(); if (p && p.catch) p.catch(function () {}); } catch (e) { /* rien */ }
      }
    });
  }

  // Son bloqué ? (un contexte suspendu après un geste) ; "ok", "bloque" ou "absent".
  function etatGlobal() {
    if (!contextes.length) return "absent";
    return contextes.every(function (c) { return c.state === "running"; }) ? "ok" : "bloque";
  }

  // Mesure de la sortie pendant `duree` ms : crête (0..1), plus grand saut entre deux
  // échantillons (clic), nombre de blocs écrêtés. Pour le test automatique du son.
  function mesurer(duree) {
    return new Promise(function (fini) {
      const ctxs = contextes.filter(function (c) { return c.__analyseur; });
      const buf = new Float32Array(2048);
      const t0 = Date.now();
      (function boucle() {
        ctxs.forEach(function (c) {
          c.__analyseur.getFloatTimeDomainData(buf);
          let crete = 0; let saut = 0;
          for (let i = 0; i < buf.length; i++) {
            const a = Math.abs(buf[i]);
            if (a > crete) crete = a;
            if (i > 0) saut = Math.max(saut, Math.abs(buf[i] - buf[i - 1]));
          }
          diag.crete = Math.max(diag.crete, crete);
          diag.saut = Math.max(diag.saut, saut);
          if (crete >= 0.999) diag.ecretages += 1;
          diag.mesures += 1;
        });
        if (Date.now() - t0 < duree) setTimeout(boucle, 20); else fini(Object.assign({}, diag));
      })();
    });
  }

  function regleSessionAudio() {
    // iOS 17 et plus : « playback » joue le son même si le bouton silencieux est activé.
    try {
      if (navigator.audioSession && navigator.audioSession.type !== "playback") {
        navigator.audioSession.type = "playback";
      }
    } catch (e) { /* non disponible */ }
  }

  function obtenirContexte() {
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return null;
    if (!contexte) {
      try { contexte = new AC(); } catch (e) { contexte = null; }
    }
    if (contexte && contexte.state !== "running") {
      try {
        const p = contexte.resume();
        if (p && p.catch) p.catch(function () { /* reste suspendu */ });
      } catch (e) { /* rien */ }
    }
    return contexte;
  }

  // Bip court (environ 0,15 s), pas trop fort. volume : 1 = normal (de 0 à 1,5).
  function bip(frequence, volume) {
    const v = volume === undefined ? 1 : Math.min(1.5, Math.max(0, Number(volume) || 0));
    dernierVolume = v;
    if (v <= 0) return true; // volume à zéro : rien à jouer
    const ctx = obtenirContexte();
    if (!ctx) return false;
    try {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      const t0 = ctx.currentTime;
      osc.type = "sine";
      osc.frequency.value = frequence || 880;
      gain.gain.setValueAtTime(0.0001, t0);
      gain.gain.exponentialRampToValueAtTime(0.35 * v, t0 + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.18);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(t0);
      osc.stop(t0 + 0.2);
      return true;
    } catch (e) { return false; }
  }

  // À appeler dans un gestionnaire de geste (toucher, clic).
  function deverrouiller() {
    regleSessionAudio();
    obtenirContexte();
    relancerTout();
    if (!voixDeverrouillee && window.speechSynthesis && typeof SpeechSynthesisUtterance !== "undefined") {
      // Un énoncé quasi muet suffit à débloquer la voix pour toute la session.
      try {
        const u = new SpeechSynthesisUtterance(" ");
        u.volume = 0;
        u.lang = "fr-FR";
        window.speechSynthesis.speak(u);
        voixDeverrouillee = true;
      } catch (e) { /* rien */ }
    }
  }

  // Essai de surcharge (test automatique) : 6 sons forts en même temps (somme ≈ 4,8 fois
  // le maximum) et un volume coupé / remis brutalement toutes les 40 ms, à travers la même
  // chaîne que le jeu. Renvoie la crête (doit rester < 1) et le plus grand saut (clic).
  function essaiSurcharge() {
    const ctx = obtenirContexte();
    if (!ctx) return Promise.resolve(null);
    const t0 = ctx.currentTime + 0.05;
    const g = ctx.createGain();
    g.connect(ctx.destination);
    const oscs = [110, 220, 330, 440, 550, 660].map(function (f) {
      const o = ctx.createOscillator(); const a = ctx.createGain();
      o.frequency.value = f; a.gain.value = 0.8; o.connect(a); a.connect(g); o.start(t0); o.stop(t0 + 0.9);
      return o;
    });
    let n = 0;
    const minuterie = setInterval(function () { g.gain.value = (n++ % 2) ? 1 : 0; }, 40);
    const an = ctx.__analyseur;
    const buf = new Float32Array(2048);
    let crete = 0; let saut = 0;
    return new Promise(function (fini) {
      const debut = Date.now();
      (function boucle() {
        an.getFloatTimeDomainData(buf);
        for (let i = 0; i < buf.length; i++) {
          crete = Math.max(crete, Math.abs(buf[i]));
          if (i) saut = Math.max(saut, Math.abs(buf[i] - buf[i - 1]));
        }
        if (Date.now() - debut < 900) { setTimeout(boucle, 15); return; }
        clearInterval(minuterie); g.disconnect();
        fini({ crete: crete, saut: saut, oscillateurs: oscs.length });
      })();
    });
  }

  // Chaque geste, même pendant la conduite (le toucher va alors au jeu), relance le son.
  ["touchend", "pointerup", "keydown"].forEach(function (type) {
    document.addEventListener(type, function () {
      geste = true; regleSessionAudio(); relancerTout(); setTimeout(verifierAlerte, 600);
    },
      { capture: true, passive: true });
  });
  let geste = false; // avant le premier toucher, le son est forcément bloqué : pas d'alerte

  // Alerte « son bloqué » : un bandeau rouge, lu par VoiceOver, tant qu'un contexte audio
  // reste suspendu ; il disparaît dès que le son repart.
  let alerte = null;
  function verifierAlerte() {
    const bloque = geste && etatGlobal() === "bloque";
    if (bloque && !alerte) {
      alerte = document.createElement("div");
      alerte.id = "alerte-son";
      alerte.setAttribute("role", "alert");
      alerte.className = "alerte-son";
      alerte.textContent = "Son bloqué par l'iPhone. Touchez l'écran pour l'activer. " +
        "Vérifiez aussi le volume et le bouton silencieux.";
      document.body.appendChild(alerte);
    } else if (!bloque && alerte) {
      alerte.remove();
      alerte = null;
    }
    return bloque;
  }
  setInterval(function () { if (contextes.length) verifierAlerte(); }, 1500);

  window.MetroSon = {
    verifierAlerte: verifierAlerte,
    deverrouiller: deverrouiller,
    bip: bip,
    dernierVolume: function () { return dernierVolume; },
    // "running", "suspended", "closed", "interrupted" ou "absent"
    etat: function () { return contexte ? contexte.state : "absent"; },
    etatGlobal: etatGlobal,
    relancerTout: relancerTout,
    mesurer: mesurer,
    essaiSurcharge: essaiSurcharge,
    diagnostic: function () { return Object.assign({}, diag); },
    marquerVoixDeverrouillee: function () { voixDeverrouillee = true; }
  };
})();
