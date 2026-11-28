// Son : déverrouillage de l'audio sur iOS et petit bip de test.
// iOS n'autorise le son et la voix qu'après un geste de l'utilisateur :
// deverrouiller() doit être appelé DANS le gestionnaire d'un toucher.
(function () {
  "use strict";

  let contexte = null;
  let voixDeverrouillee = false;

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

  // Bip court (environ 0,15 s), pas trop fort.
  function bip(frequence) {
    const ctx = obtenirContexte();
    if (!ctx) return false;
    try {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      const t0 = ctx.currentTime;
      osc.type = "sine";
      osc.frequency.value = frequence || 880;
      gain.gain.setValueAtTime(0.0001, t0);
      gain.gain.exponentialRampToValueAtTime(0.35, t0 + 0.02);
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

  window.MetroSon = {
    deverrouiller: deverrouiller,
    bip: bip,
    // "running", "suspended", "closed", "interrupted" ou "absent"
    etat: function () { return contexte ? contexte.state : "absent"; },
    marquerVoixDeverrouillee: function () { voixDeverrouillee = true; }
  };
})();
