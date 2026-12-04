// Parcours « Accessibilité » : réglages voiceover_conduite et baisser_sons_voix, page Crédits,
// couche VoiceOver pendant la conduite (rôles ARIA, valeurs, commandes envoyées au faux jeu).
// Utilisé par parcours.js, en partant du menu principal.
"use strict";

const A = require("./outils_audit");

async function choisir(T, cle, mot) {
  await T.page.locator("[data-cle=" + cle + "] button", { hasText: mot }).first().tap();
  await T.page.waitForTimeout(80);
  return T.derniere("reglages");
}

async function derniereConduite(T, action) {
  const j = await T.journal();
  const l = j.filter(function (c) { return c.type === "conduite" && c.action === action; });
  return l[l.length - 1];
}

// Réglages → Accessibilité : met voiceover_conduite sur oui (true) ou non (false).
async function reglerVoiceOver(T, oui) {
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  await T.toucherId("section-accessibilite");
  await T.attendreEcran("reglages_accessibilite");
  const r = await choisir(T, "voiceover_conduite", oui ? "Oui" : "Non");
  T.verifier(r && r.reglages.voiceover_conduite === oui, T.orientation + " : voiceover_conduite = " + oui + " envoyé");
  await T.toucherId("bouton-retour");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

async function reglagesEtCredits(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  const ordre = await page.locator("#ecran button").allTextContents();
  verifier(/Crédits/.test(ordre[ordre.length - 1]), orientation + " : Crédits est le dernier bouton des Réglages");
  await T.toucherId("section-accessibilite");
  await T.attendreEcran("reglages_accessibilite");
  await T.auditer({ verifierFocus: true });
  const pressesDefaut = await page.locator("[data-cle] button[aria-pressed=true]").allTextContents();
  verifier(pressesDefaut.map(function (t) { return t.replace("✓", "").trim(); }).join(",") === "Non,Oui",
    orientation + " : par défaut VoiceOver conduite = Non, baisser le son = Oui (" + pressesDefaut.join(",") + ")");
  let r = await choisir(T, "baisser_sons_voix", "Non");
  verifier(r && r.reglages.baisser_sons_voix === false, orientation + " : baisser_sons_voix = Non envoyé");
  verifier(/Baisser le son du jeu quand une voix parle : Non/.test(await T.voixDites()), orientation + " : changement annoncé");
  r = await choisir(T, "baisser_sons_voix", "Oui");
  verifier(r && r.reglages.baisser_sons_voix === true, orientation + " : baisser_sons_voix = Oui envoyé");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("reglages");
  await T.toucherId("bouton-credits");
  await T.attendreEcran("credits");
  await T.auditer({ verifierFocus: true });
  const texte = await page.textContent("#ecran");
  verifier(/Atkinson Hyperlegible/.test(texte) && /Freesound/.test(texte) && !/\*\*|`/.test(texte),
    orientation + " : les crédits sont lisibles (texte simple tiré de CREDITS.md)");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("reglages");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

async function coucheVoiceOver(T) {
  const { page, verifier, orientation } = T;
  await reglerVoiceOver(T, true);
  await T.toucher("Conduire");
  await T.toucherId("bouton-ligne-1");
  await T.toucher("Château de Vincennes vers Saint-Mandé");
  await page.waitForTimeout(150);
  const vu = await page.evaluate(function () {
    const c = document.getElementById("conduite-vo");
    const e = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
    return { visible: !!c && !c.hidden, canvasCache: document.getElementById("canvas").getAttribute("aria-hidden"),
      focus: document.activeElement && document.activeElement.id, dessus: !!(e && e.closest("#conduite-vo")),
      opacite: getComputedStyle(document.getElementById("vo-portes")).opacity };
  });
  verifier(vu.visible && vu.dessus, orientation + " : la couche VoiceOver est par-dessus le canvas");
  verifier(vu.canvasCache === "true", orientation + " : le canvas reste caché à VoiceOver");
  verifier(vu.focus === "vo-titre", orientation + " : le focus va sur « Commandes de conduite »");
  verifier(vu.opacite === "0", orientation + " : la couche est invisible à l'œil");
  const arbre = await page.locator("#conduite-vo").ariaSnapshot();
  verifier(/slider "Manipulateur"/.test(arbre), orientation + " : manipulateur = slider « Manipulateur »");
  ["Portes", "Urgence", "Aide", "Répéter", "État du train", "Klaxon", "Phares", "Caméra", "Radio : appeler le PCC, ou répondre Bien reçu", "Pause"]
    .forEach(function (m) { verifier(arbre.indexOf('button "' + m + '"') >= 0, orientation + " : bouton « " + m + " » lu"); });
  await T.axe("conduite_voiceover");
  // Manipulateur : flèche haut = traction (comme un balayage vers le haut avec VoiceOver).
  const manip = page.locator("#vo-manip");
  await manip.focus();
  await page.keyboard.press("ArrowUp");
  await page.keyboard.press("ArrowUp");
  let c = await derniereConduite(T, "cran");
  verifier(c && c.valeur === 2, orientation + " : deux crans vers le haut envoient cran 2 (" + JSON.stringify(c) + ")");
  verifier((await manip.getAttribute("aria-valuetext")) === "Traction 2", orientation + " : aria-valuetext « Traction 2 »");
  for (let i = 0; i < 4; i++) await page.keyboard.press("ArrowDown");
  c = await derniereConduite(T, "cran");
  verifier(c && c.valeur === -2, orientation + " : quatre crans vers le bas envoient cran -2");
  verifier((await manip.getAttribute("aria-valuetext")) === "Freinage 2", orientation + " : aria-valuetext « Freinage 2 »");
  await page.keyboard.press("ArrowUp"); await page.keyboard.press("ArrowUp");
  verifier((await manip.getAttribute("aria-valuetext")) === "Neutre", orientation + " : aria-valuetext « Neutre »");
  // La télémétrie du jeu remet le curseur sur le vrai cran.
  await page.waitForTimeout(700);
  await page.evaluate(function () {
    window.MetroShell.fromGame(JSON.stringify({ type: "telemetrie", vitesse_kmh: 30, cran: 1, cran_libelle: "Traction 1",
      cran_min: -4, cran_max: 4, limite_kmh: 60, station: "Bérault", distance_repere: 220, erreur: "" }));
  });
  verifier((await manip.getAttribute("aria-valuetext")) === "Traction 1", orientation + " : le curseur suit la télémétrie");
  for (const [action, id] of [["portes", "vo-portes"], ["urgence", "vo-urgence"], ["aide", "vo-aide"],
    ["repeter", "vo-repeter"], ["klaxon", "vo-klaxon"], ["phares", "vo-phares"], ["camera", "vo-camera"],
    ["bien_recu", "vo-bien_recu"]]) {
    await T.toucherId(id);
    verifier((await derniereConduite(T, action)) !== undefined, orientation + " : « " + id + " » envoie conduite/" + action);
  }
  await page.waitForTimeout(50); // le faux jeu a répondu à chaque bouton : on impose un état connu
  await page.evaluate(function () {
    window.MetroShell.fromGame(JSON.stringify({ type: "telemetrie", vitesse_kmh: 30, cran: 1, cran_libelle: "Traction 1",
      limite_kmh: 60, station: "Bérault", distance_repere: 220, erreur: "" }));
  });
  await T.toucherId("vo-etat");
  await page.waitForTimeout(80);
  const etat = await page.textContent("#vo-zone-etat");
  verifier(/Vitesse 30 kilomètres heure, limite 60, prochaine station : Bérault, dans 220 mètres/.test(etat),
    orientation + " : État du train lu dans la zone aria-live (" + etat + ")");
  await page.evaluate(function () {
    window.MetroShell.fromGame(JSON.stringify({ type: "telemetrie", vitesse_kmh: 0, cran: 0, erreur: "survitesse", urgence: true }));
  });
  await page.waitForTimeout(80);
  verifier(/Attention : excès de vitesse/.test(await page.textContent("#vo-alerte")), orientation + " : erreur annoncée (assertive)");
  verifier((await page.getAttribute("#vo-alerte", "aria-live")) === "assertive", orientation + " : zone d'alerte assertive");
  (await T.journal()).filter(function (x) { return x.type === "conduite"; }).forEach(function (x) {
    A.erreursCommande(x).forEach(function (e) { verifier(false, orientation + " : commande conduite non conforme : " + e); });
  });
  await T.toucherId("vo-pause");
  await T.attendreEcran("pause");
  verifier(await page.evaluate(function () { return document.getElementById("conduite-vo").hidden; }),
    orientation + " : la couche disparaît avec le menu Pause");
  await T.toucher("Continuer");
  verifier(await page.evaluate(function () { return !document.getElementById("conduite-vo").hidden; }),
    orientation + " : la couche revient après Continuer");
  await page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.toucher("Menu principal");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("principal");
}

// Réglage sur Non : rien ne change, le canvas reçoit les touchers.
async function coucheDesactivee(T) {
  const { page, verifier, orientation } = T;
  await reglerVoiceOver(T, false);
  await T.toucher("Conduire");
  await T.toucherId("bouton-ligne-1");
  await T.toucher("Château de Vincennes vers Saint-Mandé");
  const vu = await page.evaluate(function () {
    const c = document.getElementById("conduite-vo");
    const e = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
    return { cachee: !c || c.hidden, dessous: e && e.id };
  });
  verifier(vu.cachee && vu.dessous === "canvas", orientation + " : option Non : pas de couche, le canvas reçoit les touchers");
  await page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.toucher("Menu principal");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("principal");
  await page.evaluate(function () { window.MetroShell.clearSave(); });
}

async function voiceover(T) {
  await reglagesEtCredits(T);
  await coucheVoiceOver(T);
  await coucheDesactivee(T);
}

module.exports = { voiceover };
