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
      // Mesure (test automatique du son) : crête et plus grand saut entre deux échantillons.
      const an = ctx.createAnalyser();
      an.fftSize = 2048;
      ctx.__analyseur = an;
      ctx.__plafond = plafond;
      brancherSortie(ctx);
      entree = lim;
      diag.limiteur = true;
    } catch (e) { entree = null; }
    ctx.__sortie = entree;
    return entree;
  }

  // ----- Sortie de secours (iOS 26, applis de l'écran d'accueil) -----
  // Au lieu d'aller directement aux haut-parleurs, le son passe par un lecteur audio HTML
  // (<audio>), qui suit un autre chemin dans iOS. Choix gardé dans le téléphone.
  const CLE_SECOURS = "metro_sortie_secours";
  let secours = false;
  try { secours = window.localStorage.getItem(CLE_SECOURS) === "1"; } catch (e) { secours = false; }

  function brancherSortie(ctx) {
    const plafond = ctx.__plafond;
    if (!plafond) return;
    try { plafond.disconnect(); } catch (e) { /* rien */ }
    plafond.__brancher(ctx.__analyseur);
    if (secours && ctx.createMediaStreamDestination) {
      try {
        if (!ctx.__flux) {
          ctx.__flux = ctx.createMediaStreamDestination();
          const el = document.createElement("audio");
          el.setAttribute("playsinline", "");
          el.setAttribute("x-webkit-airplay", "deny");
          el.className = "sortie-secours";
          el.srcObject = ctx.__flux.stream;
          ctx.__lecteur = el;
          (document.body || document.documentElement).appendChild(el);
        }
        plafond.__brancher(ctx.__flux);
        jouerElement(ctx.__lecteur);
        return;
      } catch (e) { /* secours impossible : sortie normale */ }
    }
    if (ctx.__lecteur) { try { ctx.__lecteur.pause(); } catch (e) { /* rien */ } }
    plafond.__brancher(ctx.destination);
  }

  function jouerElement(el) {
    if (!el) return;
    try { const p = el.play(); if (p && p.catch) p.catch(function () { /* attendra un geste */ }); } catch (e) { /* rien */ }
  }

  function changerSecours(actif) {
    secours = !!actif;
    try { window.localStorage.setItem(CLE_SECOURS, secours ? "1" : "0"); } catch (e) { /* rien */ }
    contextes.forEach(brancherSortie);
  }

  // ----- Lecteur silencieux -----
  // Un court silence joué en boucle par un lecteur HTML met l'iPhone en mode « lecture » :
  // le son du jeu passe alors même avec le bouton silencieux activé (anciens iOS ; les
  // récents utilisent navigator.audioSession, réglé plus bas).
  let silence = null;
  function wavSilence() {
    const n = 4000; const b = new Uint8Array(44 + n); const v = new DataView(b.buffer);
    const ecr = function (o, s) { for (let i = 0; i < s.length; i++) b[o + i] = s.charCodeAt(i); };
    ecr(0, "RIFF"); v.setUint32(4, 36 + n, true); ecr(8, "WAVE"); ecr(12, "fmt ");
    v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
    v.setUint32(24, 8000, true); v.setUint32(28, 8000, true); v.setUint16(32, 1, true);
    v.setUint16(34, 8, true); ecr(36, "data"); v.setUint32(40, n, true);
    for (let i = 0; i < n; i++) b[44 + i] = 128;
    let s = ""; for (let i = 0; i < b.length; i++) s += String.fromCharCode(b[i]);
    return "data:audio/wav;base64," + btoa(s);
  }
  function lecteurSilencieux() {
    if (document.hidden) return;
    try {
      if (!silence) {
        silence = document.createElement("audio");
        silence.setAttribute("playsinline", "");
        silence.setAttribute("x-webkit-airplay", "deny");
        silence.loop = true;
        silence.preload = "auto";
        silence.src = wavSilence();
      }
      if (silence.paused) jouerElement(silence);
    } catch (e) { silence = null; }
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
      if (secours && c.__lecteur && c.__lecteur.paused) jouerElement(c.__lecteur);
    });
    // Notre propre contexte (bips) resté coincé après un retour au premier plan : on le
    // remplace (le contexte du moteur, lui, ne peut pas être remplacé : il est relancé).
    if (contexte && aRecreer && contexte.state !== "running") {
      const vieux = contexte;
      contexte = null;
      try { vieux.close(); } catch (e) { /* rien */ }
      const i = contextes.indexOf(vieux);
      if (i >= 0) contextes.splice(i, 1);
      obtenirContexte();
    }
    aRecreer = false;
  }
  let aRecreer = false;

  // Retour au premier plan (autre appli, écran verrouillé) : iOS laisse souvent le son
  // « interrompu ». On relance tout de suite, et encore au prochain toucher.
  function auPremierPlan() {
    if (document.hidden) {
      if (silence) { try { silence.pause(); } catch (e) { /* rien */ } }
      return;
    }
    aRecreer = true;
    regleSessionAudio();
    relancerTout();
    aRecreer = true; // sans geste, la relance peut échouer : on réessaie au prochain toucher
  }
  document.addEventListener("visibilitychange", auPremierPlan);
  window.addEventListener("pageshow", auPremierPlan);
  window.addEventListener("focus", auPremierPlan);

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

  // Analyse de la sortie du jeu pendant `duree` ms (test automatique du son seulement) :
  // enregistrement continu après le limiteur, puis niveaux moyens (dB) sous 300 Hz, entre
  // 300 Hz et 5 kHz (ce qu'un haut-parleur d'iPhone rend vraiment) et au-dessus, et nombre
  // de chocs par seconde dans la bande 300 Hz - 5 kHz (montée de plus de 6 dB en 20 ms :
  // les joints de rail, les aiguilles).
  function biquad(x, type, f0, sr) {
    const w = 2 * Math.PI * f0 / sr; const al = Math.sin(w) / (2 * Math.SQRT1_2); const c = Math.cos(w);
    const b = type === "haut" ? [(1 + c) / 2, -(1 + c), (1 + c) / 2] : [(1 - c) / 2, 1 - c, (1 - c) / 2];
    const a0 = 1 + al; const a1 = -2 * c; const a2 = 1 - al;
    const y = new Float32Array(x.length); let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
    for (let i = 0; i < x.length; i++) {
      const v = (b[0] * x[i] + b[1] * x1 + b[2] * x2 - a1 * y1 - a2 * y2) / a0;
      x2 = x1; x1 = x[i]; y2 = y1; y1 = v; y[i] = v;
    }
    return y;
  }
  function analyserBandes(duree) {
    return new Promise(function (fini) {
      const c = contextes.filter(function (k) { return k.__plafond && k !== contexte; })[0];
      if (!c || !c.createScriptProcessor) { fini(null); return; }
      const sp = c.createScriptProcessor(4096, 1, 1);
      const morceaux = [];
      sp.onaudioprocess = function (e) { morceaux.push(new Float32Array(e.inputBuffer.getChannelData(0))); };
      c.__plafond.__brancher(sp);
      sp.__brancher(c.destination); // sortie muette (tampon de sortie laissé à zéro)
      setTimeout(function () {
        try { c.__plafond.disconnect(sp); sp.disconnect(); } catch (e) { /* rien */ }
        let n = 0; morceaux.forEach(function (m) { n += m.length; });
        const x = new Float32Array(n); let o = 0;
        morceaux.forEach(function (m) { x.set(m, o); o += m.length; });
        const sr = c.sampleRate;
        const grave = biquad(x, "bas", 300, sr);
        const utile = biquad(biquad(x, "haut", 300, sr), "bas", 5000, sr);
        const aigu = biquad(x, "haut", 5000, sr);
        const db = function (y) { let e = 0; for (let i = 0; i < y.length; i++) e += y[i] * y[i]; return 10 * Math.log10(e / Math.max(1, y.length) + 1e-20); };
        const tr = Math.round(sr * 0.005); const env = [];
        for (let i = 0; i + tr <= utile.length; i += tr) {
          let e = 0; for (let k = i; k < i + tr; k++) e += utile[k] * utile[k];
          env.push(10 * Math.log10(e / tr + 1e-12));
        }
        let chocs = 0; let dernier = -99;
        for (let i = 4; i < env.length; i++) {
          const mini = Math.min(env[i - 4], env[i - 3], env[i - 2], env[i - 1]);
          if (env[i] - mini > 6 && i - dernier > 6) { chocs += 1; dernier = i; }
        }
        const secondes = n / sr;
        if (window.MetroSonGarder) window.MetroSonDernier = { sr: sr, x: Array.from(x) }; // tests
        fini({ grave: db(grave), utile: db(utile), aigu: db(aigu),
          chocs_par_s: secondes > 0 ? chocs / secondes : 0, secondes: secondes });
      }, duree);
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
    lecteurSilencieux();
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

  // ----- Test du son (bouton « Tester le son ») -----
  // Joue un bip (page) et demande au moteur du jeu de jouer son propre son, en mesurant ce
  // qui sort de chaque contexte. Renvoie l'état et la cause probable si rien ne s'entend.
  function infosAppareil() {
    const ua = navigator.userAgent || "";
    const ios = /iPhone|iPad|iPod/.test(ua) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
    const m = /Version\/(\d+)\.(\d+)/.exec(ua) || /OS (\d+)_(\d+)/.exec(ua);
    const version = m ? Number(m[1]) + Number(m[2]) / 100 : 0;
    const ecranAccueil = !!(window.navigator.standalone ||
      (window.matchMedia && window.matchMedia("(display-mode: standalone)").matches));
    return { ios: ios, version: version, ecranAccueil: ecranAccueil };
  }

  function niveau(ctx) {
    if (!ctx || !ctx.__analyseur) return 0;
    const buf = new Float32Array(2048);
    ctx.__analyseur.getFloatTimeDomainData(buf);
    let m = 0;
    for (let i = 0; i < buf.length; i++) m = Math.max(m, Math.abs(buf[i]));
    return m;
  }

  // Deux notes tenues (0,8 s en tout) : plus facile à entendre qu'un bip, et assez long
  // pour être mesuré même quand la page est chargée.
  function carillon() {
    const ctx = obtenirContexte();
    if (!ctx) return false;
    try {
      const g = ctx.createGain();
      g.connect(ctx.destination);
      [[660, 0], [880, 0.4]].forEach(function (n) {
        const o = ctx.createOscillator(); const a = ctx.createGain();
        const t0 = ctx.currentTime + 0.02 + n[1];
        o.type = "triangle"; o.frequency.value = n[0];
        a.gain.setValueAtTime(0.0001, t0);
        a.gain.exponentialRampToValueAtTime(0.45, t0 + 0.02);
        a.gain.setValueAtTime(0.45, t0 + 0.3);
        a.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.38);
        o.connect(a); a.connect(g); o.start(t0); o.stop(t0 + 0.4);
      });
      return true;
    } catch (e) { return false; }
  }

  // À appeler dans un geste. Résout { etat, page, jeu, appareil, secours }.
  function tester() {
    deverrouiller();
    carillon();
    try {
      if (window.MetroPont && window.MetroPont.envoyer) window.MetroPont.envoyer({ type: "test_son" });
    } catch (e) { /* jeu pas encore prêt */ }
    return new Promise(function (fini) {
      let page = 0; let jeu = 0; let n = 0;
      (function boucle() {
        contextes.forEach(function (c) {
          const v = niveau(c);
          if (c === contexte) page = Math.max(page, v); else jeu = Math.max(jeu, v);
        });
        if (++n < 60) { setTimeout(boucle, 25); return; }
        fini({ etat: etatGlobal(), page: page, jeu: jeu, moteur: contextes.length > 1,
          appareil: infosAppareil(), secours: secours, webAudio: !!AC0 });
      })();
    });
  }

  // Cause probable quand le joueur n'entend rien : { titre (très gros), conseils[] }.
  function causeProbable(r) {
    const a = r.appareil || infosAppareil();
    const bugIos26 = a.ios && a.ecranAccueil && a.version >= 26 && a.version < 26.02;
    if (!r.webAudio) {
      return { titre: "Ce navigateur ne sait pas jouer le son du jeu.",
        conseils: ["Ouvrez le jeu dans Safari, à jour."] };
    }
    if (r.etat === "bloque") {
      return { titre: "L'iPhone bloque le son du jeu.",
        conseils: ["Touchez « Réessayer » : un toucher suffit souvent à le débloquer.",
          a.ecranAccueil ? "Sinon, ouvrez le jeu dans Safari plutôt que depuis l'icône de l'écran d'accueil."
            : "Sinon, fermez complètement Safari, puis rouvrez le jeu.",
          "Si ça ne marche toujours pas, redémarrez l'iPhone."] };
    }
    if (r.page < 0.01 && r.jeu < 0.01) {
      return { titre: "Le jeu ne produit aucun son : c'est une erreur du jeu.",
        conseils: ["Touchez « Réessayer ».", "Si rien ne change, signalez-le : ce n'est pas un réglage de l'iPhone."] };
    }
    if (r.moteur && r.jeu < 0.01 && r.page >= 0.01) {
      return { titre: "Le bip marche, mais le moteur du jeu reste muet.",
        conseils: ["Touchez « Réessayer » après l'arrivée sur le menu.", "Si rien ne change, signalez-le : c'est une erreur du jeu."] };
    }
    const conseils = [
      "Le jeu envoie bien le son : le problème est dans l'iPhone.",
      "Montez le volume avec le bouton du haut, sur le côté gauche.",
      "Écouteurs Bluetooth : le son part peut-être dedans. Coupez le Bluetooth.",
      "Bouton silencieux : poussez-le pour ne plus voir d'orange."];
    if (a.ecranAccueil) {
      conseils.unshift("Ouvrez le jeu dans Safari plutôt que depuis l'icône : " +
        "iOS 26 a un bug connu qui coupe le son des applis de l'écran d'accueil.");
    }
    if (!r.secours) conseils.push("Essayez aussi la « sortie de secours » ci-dessous.");
    return { titre: bugIos26 ? "Bug connu d'iOS 26 : le son des applis de l'écran d'accueil est coupé."
      : (a.ecranAccueil ? "Le son est sans doute coupé par iOS dans l'appli de l'écran d'accueil."
        : "Le son sort du jeu, mais l'iPhone ne le fait pas entendre."), conseils: conseils };
  }

  // Chaque geste, même pendant la conduite (le toucher va alors au jeu), relance le son.
  ["touchend", "pointerup", "keydown"].forEach(function (type) {
    document.addEventListener(type, function () {
      geste = true; regleSessionAudio(); lecteurSilencieux(); relancerTout(); setTimeout(verifierAlerte, 600);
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
  regleSessionAudio(); // dès le chargement, avant que le moteur crée son contexte audio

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
    analyserBandes: analyserBandes,
    essaiSurcharge: essaiSurcharge,
    tester: tester,
    causeProbable: causeProbable,
    infosAppareil: infosAppareil,
    secours: function () { return secours; },
    changerSecours: changerSecours,
    diagnostic: function () { return Object.assign({}, diag); },
    marquerVoixDeverrouillee: function () { voixDeverrouillee = true; }
  };
})();
