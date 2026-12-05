// « VoiceOver simulé » : relève, dans la page, tout ce qu'un lecteur d'écran annoncerait de lui-même
// (sans geste du joueur) : texte écrit dans une zone aria-live (ou role status / alert) visible,
// focus déplacé sur un élément visible, changement du titre de la page.
// Un élément caché (aria-hidden, inert, hidden, display:none, visibility:hidden) n'est pas lu.
// Utilisation : await L.installer(page) ; ... ; const a = await L.annonces(page) ; await L.vider(page).
"use strict";

function dansLaPage() {
  if (window.__lecteur) return;
  const L = { annonces: [] };
  window.__lecteur = L;
  function cache(el) {
    for (let n = el; n && n.nodeType === 1; n = n.parentElement) {
      if (n.getAttribute("aria-hidden") === "true" || n.hasAttribute("inert") || n.hidden) return true;
      const s = getComputedStyle(n);
      if (s.display === "none" || s.visibility === "hidden") return true;
    }
    return false;
  }
  function zoneLive(n) {
    for (let e = n && n.nodeType === 1 ? n : n && n.parentElement; e; e = e.parentElement) {
      const live = e.getAttribute("aria-live");
      const role = e.getAttribute("role");
      if (live === "off") return null;
      if (live === "polite" || live === "assertive" || role === "status" || role === "alert") return e;
    }
    return null;
  }
  new MutationObserver(function (liste) {
    const vues = new Set();
    liste.forEach(function (m) {
      const z = zoneLive(m.target);
      if (!z || vues.has(z)) return;
      vues.add(z);
      const t = (z.textContent || "").trim();
      if (t && !cache(z)) L.annonces.push({ type: "live", texte: t, zone: z.id || z.className });
    });
  }).observe(document.body, { subtree: true, childList: true, characterData: true });
  document.addEventListener("focusin", function (ev) {
    const e = ev.target;
    if (!e || cache(e)) return;
    const nom = (e.getAttribute && e.getAttribute("aria-label")) || (e.textContent || "").trim();
    L.annonces.push({ type: "focus", texte: nom, zone: e.id || e.tagName });
  }, true);
  let titre = document.title;
  new MutationObserver(function () {
    if (document.title !== titre) { titre = document.title; L.annonces.push({ type: "titre", texte: titre }); }
  }).observe(document.head, { subtree: true, childList: true, characterData: true });
}

async function installer(page) { await page.evaluate(dansLaPage); }
async function annonces(page) {
  await page.waitForTimeout(80); // les zones sont remplies après 30 ms
  return page.evaluate(function () { return window.__lecteur.annonces.slice(); });
}
async function vider(page) { await page.evaluate(function () { window.__lecteur.annonces.length = 0; }); }

module.exports = { installer, annonces, vider };
