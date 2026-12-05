// Outils d'audit des menus (exécutés dans la page par Playwright) :
// tailles et espacements des boutons, contraste, débordement, taille du texte,
// bouton Retour, et validation des commandes envoyées au jeu (contrat pont_web.md).
"use strict";

const CIBLE_MIN = 44;    // px CSS = pt sur iPhone (zone de toucher 44 × 44 pt)
const ESPACE_MIN = 8;
const CONTRASTE_MIN = 7; // AAA
const TEXTE_MIN = 17;    // taille « normale » des menus (texte iOS par défaut)

// Fonction exécutée DANS la page : renvoie la liste des problèmes de l'écran affiché.
function auditDansPage(limites) {
  const pb = [];
  const ui = document.getElementById("ui");
  function visible(e) {
    const s = getComputedStyle(e);
    if (s.display === "none" || s.visibility === "hidden") return false;
    const r = e.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && !e.closest("[hidden]") && !e.closest(".vh");
  }
  function nom(e) { return (e.id ? "#" + e.id : e.tagName.toLowerCase()) + " « " + (e.textContent || "").trim().slice(0, 40) + " »"; }
  // Rectangles dans le repère du contenu (indépendants du défilement).
  function rect(e) {
    const r = e.getBoundingClientRect();
    return { x: r.left, y: r.top + ui.scrollTop, l: r.width, h: r.height };
  }
  const boutons = Array.from(document.querySelectorAll("#ui button")).filter(visible);
  const rects = boutons.map(rect);
  rects.forEach(function (r, i) {
    if (r.l < limites.cible - 0.5 || r.h < limites.cible - 0.5) {
      pb.push("bouton trop petit (" + Math.round(r.l) + "×" + Math.round(r.h) + ") : " + nom(boutons[i]));
    }
  });
  for (let i = 0; i < rects.length; i++) {
    for (let j = i + 1; j < rects.length; j++) {
      const a = rects[i], b = rects[j];
      const dx = Math.max(0, Math.max(a.x, b.x) - Math.min(a.x + a.l, b.x + b.l));
      const dy = Math.max(0, Math.max(a.y, b.y) - Math.min(a.y + a.h, b.y + b.h));
      const d = (dx > 0 && dy > 0) ? Math.hypot(dx, dy) : Math.max(dx, dy);
      if (d < limites.espace - 0.5) {
        pb.push("boutons trop proches (" + d.toFixed(1) + " px) : " + nom(boutons[i]) + " / " + nom(boutons[j]));
      }
    }
  }
  // Contraste et taille du texte : éléments qui portent du texte directement.
  function rgba(c) {
    const m = c.match(/rgba?\(([^)]+)\)/);
    if (!m) return [0, 0, 0, 0];
    const p = m[1].split(/[ ,/]+/).filter(Boolean).map(Number);
    return [p[0], p[1], p[2], p.length > 3 ? p[3] : 1];
  }
  function lum(c) {
    const f = c.slice(0, 3).map(function (v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
    return 0.2126 * f[0] + 0.7152 * f[1] + 0.0722 * f[2];
  }
  function fond(e) {
    for (let n = e; n; n = n.parentElement) {
      const c = rgba(getComputedStyle(n).backgroundColor);
      if (c[3] > 0.99) return c;
    }
    return [0, 0, 0, 1];
  }
  const porteurs = Array.from(document.querySelectorAll("#ui *")).filter(function (e) {
    return visible(e) && Array.from(e.childNodes).some(function (n) { return n.nodeType === 3 && n.textContent.trim(); });
  });
  porteurs.forEach(function (e) {
    const s = getComputedStyle(e);
    const c = rgba(s.color);
    const l1 = lum(c), l2 = lum(fond(e));
    const ratio = (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
    if (ratio < limites.contraste) pb.push("contraste " + ratio.toFixed(2) + ":1 : " + nom(e));
    if (parseFloat(s.fontSize) < limites.texte - 0.1) pb.push("texte trop petit (" + s.fontSize + ") : " + nom(e));
  });
  // Mot coupé en deux (sauf texte très agrandi, où c'est permis pour ne pas déborder).
  if (!limites.motsCoupesPermis) {
    Array.from(document.querySelectorAll("#ui .mot, #ui .desc, #ui h1, #ui h2")).filter(visible).forEach(function (e) {
      Array.from(e.childNodes).filter(function (n) { return n.nodeType === 3; }).forEach(function (n) {
        // Un nom composé (Denfert-Rochereau) peut passer à la ligne après son trait d'union.
        const re = /[^\s-]+/g;
        let m;
        while ((m = re.exec(n.textContent))) {
          const r = document.createRange();
          r.setStart(n, m.index);
          r.setEnd(n, m.index + m[0].length);
          const lignes = new Set(Array.from(r.getClientRects()).map(function (x) { return Math.round(x.top); }));
          if (lignes.size > 1) pb.push("mot coupé « " + m[0] + " » : " + nom(e));
        }
      });
    });
  }
  // Débordement horizontal.
  const largeur = document.documentElement.clientWidth;
  if (document.documentElement.scrollWidth > largeur + 1) pb.push("la page déborde horizontalement");
  if (ui.scrollWidth > ui.clientWidth + 1) pb.push("les menus débordent horizontalement (" + ui.scrollWidth + " > " + ui.clientWidth + ")");
  Array.from(document.querySelectorAll("#ui *")).filter(visible).forEach(function (e) {
    const r = e.getBoundingClientRect();
    if (r.right > largeur + 1 || r.left < -1) pb.push("élément hors écran : " + nom(e));
  });
  // Contour des boutons.
  boutons.forEach(function (b) {
    if (parseFloat(getComputedStyle(b).borderTopWidth) < 4) pb.push("contour < 4 px : " + nom(b));
    if (!b.querySelector("svg.icone") || !b.querySelector(".mot")) pb.push("bouton sans icône + mot : " + nom(b));
  });
  const ecran = document.getElementById("ecran").getAttribute("data-ecran");
  const h1 = document.querySelector("#ecran h1");
  if (!h1) pb.push("pas de titre h1");
  if (!limites.sansRetour && !document.getElementById("bouton-retour")) pb.push("pas de bouton Retour");
  if (limites.verifierFocus && document.activeElement !== h1) pb.push("le focus n'est pas sur le titre");
  return { ecran: ecran, problemes: pb, nbBoutons: boutons.length };
}

const LIMITES = { cible: CIBLE_MIN, espace: ESPACE_MIN, contraste: CONTRASTE_MIN, texte: TEXTE_MIN };

// ----- Validation des commandes envoyées au jeu -----
const CLES_REGLAGES = {
  main: ["droite", "gauche"], mode_commande: ["complet", "simple"], taille_texte: ["grand", "tres_grand"],
  taille_interface: ["tres_petite", "petite", "moyenne", "grande"],
  transparence_panneaux: ["opaque", "legere", "moyenne", "forte"],
  qualite_graphique: ["auto", "economie", "normal", "beau"],
  taille_menus: ["petite", "normale", "grande", "tres_grande"], sous_titres: "bool",
  notation: ["indulgente", "stricte"], lecture_menus: ["non", "annonce", "toucher_pour_lire"],
  luminosite_tunnel: "curseur", puissance_phares: "curseur", debit_voix: "curseur",
  contour_trains: "bool", formes_signaux: "bool", economie_batterie: "bool", secousses_camera: "bool",
  volume_moteurs: "volume", volume_roulement: "volume", volume_ambiance: "volume", volume_voix: "volume",
  volume_reperes: "volume", voiceover_conduite: "bool", baisser_sons_voix: "bool",
  volume_joints: "volume", volume_courbes: "volume", volume_vent: "volume", volume_freins: "volume",
  volume_rames_croisees: "volume", difficulte: ["facile", "realiste"], danger_voie: ["facile", "realiste"],
  manette_style: ["simulateur", "grande"],
  source_voix: ["jeu", "voiceover", "aucune"], sensibilite_vue: "curseur"
};
const NB_CLES = Object.keys(CLES_REGLAGES).length; // 34
// Actions de la couche VoiceOver ({"type":"conduite"}, docs/contrats/pont_web.md).
const ACTIONS_CONDUITE = ["cran", "portes", "urgence", "aide", "repeter", "klaxon", "phares", "bien_recu", "camera", "pause",
  "demander_aiguille", "confirmer_aiguille", "sortir"];
const TRAJETS = ["vincennes_saint_mande", "saint_mande_vincennes", "nation_place_italie", "place_italie_nation",
  "nation_denfert_rochereau", "denfert_rochereau_nation", "manoeuvre_atelier_italie", "manoeuvre_demi_tour_italie"];
// Stations de départ possibles (data/trajets.json, sans le terminus d'arrivée) et météos permises.
const STATIONS_L6 = ["nation", "picpus", "bel_air", "daumesnil", "dugommier", "bercy", "quai_de_la_gare",
  "chevaleret", "nationale", "place_d_italie"];
const STATIONS_L6_DENFERT = STATIONS_L6.concat(["corvisart", "glaciere", "saint_jacques", "denfert_rochereau"]);
const DEPARTS = {
  nation_place_italie: STATIONS_L6.slice(0, -1),
  place_italie_nation: STATIONS_L6.slice().reverse().slice(0, -1),
  nation_denfert_rochereau: STATIONS_L6_DENFERT.slice(0, -1),
  denfert_rochereau_nation: STATIONS_L6_DENFERT.slice().reverse().slice(0, -1),
  manoeuvre_atelier_italie: ["place_d_italie"], // mode Garage et dépôt (agent AIGUILLES)
  manoeuvre_demi_tour_italie: ["nationale"]
};
const METEOS = ["soleil", "nuageux", "pluie", "neige"];

// Champs facultatifs de « demarrer » (menu de départ de la ligne 6).
function erreursDepart(c) {
  const e = [];
  if (!("station_depart" in c) && !("heure_s" in c) && !("meteo" in c)) return e; // ancien format
  if (!DEPARTS[c.trajet] || DEPARTS[c.trajet].indexOf(c.station_depart) < 0) e.push("station_depart invalide : " + c.station_depart);
  if (!Number.isInteger(c.heure_s) || c.heure_s < 0 || c.heure_s >= 86400) e.push("heure_s invalide : " + c.heure_s);
  if (METEOS.indexOf(c.meteo) < 0) e.push("meteo invalide : " + c.meteo);
  return e;
}

function erreursReglages(r) {
  const err = [];
  if (!r || typeof r !== "object") return ["reglages absent"];
  Object.keys(CLES_REGLAGES).forEach(function (k) {
    const t = CLES_REGLAGES[k];
    const v = r[k];
    if (Array.isArray(t)) { if (t.indexOf(v) < 0) err.push(k + " invalide : " + v); }
    else if (t === "bool") { if (typeof v !== "boolean") err.push(k + " non booléen"); }
    else if (t === "volume") {
      if (typeof v !== "number" || v < 0 || v > 1.5 || Math.round(v * 4) !== v * 4) err.push(k + " hors de 0..1.5 (pas 0.25) : " + v);
    }
    else if (typeof v !== "number" || v < 0.5 || v > 2.0) err.push(k + " hors de 0.5..2.0 : " + v);
  });
  Object.keys(r).forEach(function (k) { if (!(k in CLES_REGLAGES)) err.push("clé inconnue : " + k); });
  if (Object.keys(r).length !== NB_CLES) err.push(Object.keys(r).length + " clés au lieu de " + NB_CLES);
  return err;
}

function erreursCommande(c) {
  switch (c && c.type) {
    case "demarrer":
      return (TRAJETS.indexOf(c.trajet) < 0 ? ["trajet inconnu : " + c.trajet] : [])
        .concat(erreursDepart(c), erreursReglages(c.reglages));
    case "reprendre_sauvegarde":
    case "reglages":
      return erreursReglages(c.reglages);
    case "pause": case "continuer": case "recommencer": case "quitter_vers_menu": case "test_son":
      return [];
    case "fin_parole":
      return typeof c.id === "number" ? [] : ["fin_parole sans id numérique"];
    case "visibilite":
      return typeof c.visible === "boolean" ? [] : ["visibilite sans booléen"];
    case "conduite":
      if (ACTIONS_CONDUITE.indexOf(c.action) < 0) return ["action de conduite inconnue : " + c.action];
      if (c.action === "cran") {
        return Number.isInteger(c.valeur) && c.valeur >= -4 && c.valeur <= 4 ? [] : ["cran hors de -4..4 : " + c.valeur];
      }
      return "valeur" in c ? ["valeur inattendue pour " + c.action] : [];
    default:
      return ["type de commande inconnu : " + JSON.stringify(c)];
  }
}

module.exports = { auditDansPage, LIMITES, erreursCommande, erreursReglages, erreursDepart, CLES_REGLAGES, NB_CLES, TRAJETS,
  ACTIONS_CONDUITE };
