// Écrans : construction des menus HTML, changement d'écran, lecture à voix haute.
// Chaque écran a un titre <h1> (le focus y est placé à l'ouverture) et un bouton
// Retour (sauf l'accueil). Les boutons sont de vrais <button> (VoiceOver).
(function () {
  "use strict";

  const S = window.MetroStockage;
  const V = window.MetroVoix;
  let courant = null;       // définition de l'écran affiché
  let arme = null;          // mode « toucher pour lire » : bouton déjà lu une fois

  function el(balise, attributs, enfants) {
    const n = document.createElement(balise);
    Object.keys(attributs || {}).forEach(function (k) {
      const v = attributs[k];
      if (v === null || v === undefined || v === false) return;
      if (k === "texte") n.textContent = v;
      else if (k === "html") n.innerHTML = v;
      else if (k === "classe") n.className = v;
      else n.setAttribute(k, v === true ? "" : v);
    });
    (enfants || []).forEach(function (e) { if (e) n.appendChild(e); });
    return n;
  }

  // Gros bouton : icône + mot (+ description facultative).
  // o = { icone, mot, desc, action, classe, presse, id }
  function bouton(o) {
    const b = el("button", { type: "button", classe: "btn" + (o.classe ? " " + o.classe : ""), id: o.id });
    if (typeof o.presse === "boolean") b.setAttribute("aria-pressed", o.presse ? "true" : "false");
    b.innerHTML = window.MetroIcones.icone(o.icone);
    const corps = el("span", { classe: "corps" }, [el("span", { classe: "mot", texte: o.mot })]);
    if (o.desc) corps.appendChild(el("span", { classe: "desc", texte: o.desc }));
    b.appendChild(corps);
    if (o.presse === true) b.appendChild(el("span", { classe: "coche", "aria-hidden": "true", texte: "✓" }));
    b.addEventListener("click", function (ev) { if (o.action) o.action(ev, b); });
    return b;
  }

  function para(texte, classe) { return el("p", { classe: classe, texte: texte }); }

  function liste(items, ordonnee) {
    return el(ordonnee ? "ol" : "ul", { classe: "liste" }, items.map(function (t) { return el("li", { texte: t }); }));
  }

  function grille(boutons, classe) { return el("div", { classe: "choix" + (classe ? " " + classe : "") }, boutons); }

  // Groupe de choix exclusifs (boutons à état « choisi »).
  // options = [{ valeur, mot, icone, desc }]
  function groupeChoix(titre, options, actuelle, quandChoix, idTitre) {
    const idH = idTitre || ("g-" + Math.random().toString(36).slice(2, 8));
    const boutons = options.map(function (op, i) {
      return bouton({
        icone: op.icone, mot: op.mot, desc: op.desc, presse: op.valeur === actuelle,
        action: function () { marquerChoisi(boutons, i); quandChoix(op.valeur, op); }
      });
    });
    return el("section", { classe: "groupe", "aria-labelledby": idH }, [
      el("h2", { id: idH, texte: titre }), grille(boutons, options.length <= 3 ? "deux" : "quatre")
    ]);
  }

  // Met à jour sur place l'état « choisi » d'un groupe (sans redessiner l'écran).
  function marquerChoisi(boutons, index) {
    boutons.forEach(function (b, i) {
      b.setAttribute("aria-pressed", i === index ? "true" : "false");
      const c = b.querySelector(".coche");
      if (i === index && !c) b.appendChild(el("span", { classe: "coche", "aria-hidden": "true", texte: "✓" }));
      if (i !== index && c) c.remove();
    });
  }

  // Texte lu d'un bouton (sans l'icône).
  function texteBouton(b) {
    // innerText garde les retours à la ligne entre le mot et sa description : on les lit « . ».
    const brut = b.getAttribute("aria-label") || b.innerText || b.textContent || "";
    const t = brut.replace("✓", "").trim().split(/\s*\n+\s*/).filter(Boolean).join(". ");
    return b.getAttribute("aria-pressed") === "true" ? t + ", choisi" : t;
  }

  // Message dans la zone aria-live + voix (si demandé).
  function annoncer(texte, parlerAussi) {
    const zone = document.getElementById("annonce");
    if (zone) {
      zone.textContent = "";
      setTimeout(function () { zone.textContent = texte; }, 30);
    }
    if (parlerAussi !== false) V.parler(texte, { interrompre: true });
  }

  function texteAuto(def, racine) {
    const mode = S.reglages().lecture_menus;
    if (mode === "toucher_pour_lire" && !def.lire) {
      return def.titre + ". Touchez un bouton pour l'entendre, touchez-le encore pour le choisir.";
    }
    if (def.texteLu) return def.texteLu;
    const boutons = Array.prototype.slice.call(racine.querySelectorAll("button"));
    const intro = Array.prototype.slice.call(racine.querySelectorAll(".lu")).map(function (p) {
      return p.textContent.trim();
    }).join(" ");
    const titre = /[.?!]$/.test(def.titre) ? def.titre + " " : def.titre + ". ";
    return titre + (intro ? intro + " " : "") +
      "Choix : " + boutons.map(texteBouton).join(" ; ") + ".";
  }

  function bandeauOrientation() {
    const b = document.getElementById("bandeau-orientation");
    if (!b) return;
    let portrait = false;
    try { portrait = window.matchMedia("(orientation: portrait)").matches; } catch (e) { portrait = false; }
    if (portrait && !S.drapeauSession("metro_orientation_vue")) {
      S.leverDrapeauSession("metro_orientation_vue");
      b.hidden = false;
    } else if (!portrait) {
      b.hidden = true;
    }
  }

  // Affiche un écran.
  // def = { id, titre, retour (fonction ou null), contenu: [noeuds], lire: bool, texteLu }
  function afficher(def) {
    const conteneur = document.getElementById("ecran");
    if (!conteneur) return;
    courant = def;
    arme = null;
    conteneur.innerHTML = "";
    conteneur.setAttribute("data-ecran", def.id);
    const h1 = el("h1", { id: "titre-ecran", tabindex: "-1", texte: def.titre });
    const entete = el("div", { classe: "entete" });
    if (def.retour) {
      entete.appendChild(bouton({ icone: "retour", mot: def.motRetour || "Retour", classe: "retour",
        id: "bouton-retour", action: function () { def.retour(); } }));
    }
    entete.appendChild(h1);
    conteneur.appendChild(entete);
    (def.contenu || []).forEach(function (n) { if (n) conteneur.appendChild(n); });
    document.title = def.titre + " – Métro";
    bandeauOrientation();
    const ui = document.getElementById("ui");
    if (ui) ui.scrollTop = 0;
    try { h1.focus({ preventScroll: true }); } catch (e) { h1.focus(); }
    if (def.muet) return;
    const mode = S.reglages().lecture_menus;
    if (def.lire || mode !== "non") {
      V.parler(texteAuto(def, conteneur), { interrompre: true });
    } else {
      V.couper();
    }
  }

  // Mode « toucher pour lire » : 1er toucher = lecture, 2e toucher sur le même bouton = action.
  function filtreToucherPourLire(ev) {
    window.MetroSon.deverrouiller(); // chaque toucher est un geste : on en profite
    const b = ev.target && ev.target.closest ? ev.target.closest("button") : null;
    if (!b || S.reglages().lecture_menus !== "toucher_pour_lire") return;
    if (b.hasAttribute("data-sans-lecture")) return;
    if (arme === b) { arme = null; return; }
    ev.preventDefault();
    ev.stopImmediatePropagation();
    arme = b;
    V.parler(texteBouton(b) + ". Touchez encore pour choisir.", { interrompre: true });
  }

  function appliquerApparence() {
    const r = S.reglages();
    // « Taille du texte des menus » (taille_menus) : s'applique tout de suite à tous les écrans.
    // L'ancien réglage taille_texte n'agit plus sur les menus.
    document.documentElement.setAttribute("data-taille-menus", r.taille_menus);
  }

  function installer() {
    const ui = document.getElementById("ui");
    if (ui) ui.addEventListener("click", filtreToucherPourLire, true);
    const ok = document.getElementById("orientation-ok");
    if (ok) ok.addEventListener("click", function () {
      document.getElementById("bandeau-orientation").hidden = true;
      const h1 = document.getElementById("titre-ecran");
      if (h1) h1.focus();
    });
    try {
      window.matchMedia("(orientation: portrait)").addEventListener("change", bandeauOrientation);
    } catch (e) { /* ancien Safari : sans importance */ }
    appliquerApparence();
  }

  window.MetroEcrans = {
    el: el, bouton: bouton, para: para, liste: liste, grille: grille, groupeChoix: groupeChoix,
    afficher: afficher, annoncer: annoncer, installer: installer, appliquerApparence: appliquerApparence,
    courant: function () { return courant; },
    rafraichir: function () { if (courant && courant.refaire) courant.refaire(); }
  };
})();
