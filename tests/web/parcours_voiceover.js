// Parcours « Accessibilité » : réglage « Désactiver VoiceOver pendant la conduite » (clé
// voiceover_conduite, sens inchangé : Oui = voiceover_conduite faux), baisser_sons_voix, page
// Crédits, couche VoiceOver pendant la conduite (rôles ARIA, valeurs, commandes envoyées au faux
// jeu) et « VoiceOver simulé » (lecteur_simule.js) : aucune lecture automatique pendant la
// conduite quand VoiceOver est désactivé, et jamais un message dit deux fois.
// Utilisé par parcours.js, en partant du menu principal.
"use strict";

const A = require("./outils_audit");
const L = require("./lecteur_simule");

// Messages du jeu (voix de la dame, radio, sécurité), comme Voix → MetroShell.speak.
const MESSAGES = [
  { id: 901, texte: "Prochaine station : Bérault." },
  { id: 902, texte: "PCC : bien reçu, je manœuvre l'aiguille A1." },
  { id: 903, texte: "Freinage d'urgence." }
];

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

// Réglages → Accessibilité : VoiceOver pendant la conduite actif (couche) ou désactivé.
async function reglerVoiceOver(T, actif) {
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  await T.toucherId("section-accessibilite");
  await T.attendreEcran("reglages_accessibilite");
  const r = await choisir(T, "voiceover_conduite", actif ? "Non" : "Oui");
  T.verifier(r && r.reglages.voiceover_conduite === actif, T.orientation + " : voiceover_conduite = " + actif + " envoyé");
  await T.toucherId("bouton-retour");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

async function reglerSourceVoix(T, mot, valeur) {
  await T.toucher("Réglages");
  await T.toucherId("section-voix");
  await T.attendreEcran("reglages_voix");
  const r = await choisir(T, "source_voix", mot);
  T.verifier(r && r.reglages.source_voix === valeur, T.orientation + " : source_voix = " + valeur);
  await T.toucherId("bouton-retour");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

async function lancerTrajet(T) {
  await T.toucher("Conduire");
  await T.toucherId("bouton-ligne-1");
  await T.toucher("Château de Vincennes vers Saint-Mandé");
  await T.page.waitForTimeout(150);
}

async function quitterTrajet(T) {
  await T.page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.toucher("Menu principal");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("principal");
}

// Le faux jeu « parle » (speak) et envoie une alerte de sécurité par la télémétrie.
async function jeuParle(page) {
  await page.evaluate(function (msgs) {
    window.MetroVoix.journal.length = 0;
    msgs.forEach(function (m) { window.MetroShell.speak(JSON.stringify(Object.assign({ debit: 1, interrompre: false }, m))); });
    window.MetroShell.fromGame(JSON.stringify({ type: "telemetrie", vitesse_kmh: 0, cran: 0, erreur: "survitesse", urgence: true }));
  }, MESSAGES);
  await page.waitForTimeout(200);
  return page.evaluate(function () { return window.MetroVoix.journal.slice(); });
}

function compter(liste, texte) { return liste.filter(function (t) { return t.indexOf(texte) >= 0; }).length; }

async function reglagesEtCredits(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  const ordre = await page.locator("#ecran button").allTextContents();
  verifier(/Crédits/.test(ordre[ordre.length - 1]), orientation + " : Crédits est le dernier bouton des Réglages");
  await T.toucherId("section-accessibilite");
  await T.attendreEcran("reglages_accessibilite");
  await T.auditer({ verifierFocus: true });
  const titre = await page.textContent("#r-voiceover_conduite");
  verifier(/Désactiver VoiceOver pendant la conduite/.test(titre), orientation + " : réglage « Désactiver VoiceOver pendant la conduite » (" + titre + ")");
  const pressesDefaut = await page.locator("[data-cle] button[aria-pressed=true]").allTextContents();
  verifier(pressesDefaut.map(function (t) { return t.replace("✓", "").trim(); }).join(",") === "Oui,Oui",
    orientation + " : par défaut Désactiver VoiceOver = Oui, baisser le son = Oui (" + pressesDefaut.join(",") + ")");
  let r = await choisir(T, "baisser_sons_voix", "Non");
  verifier(r && r.reglages.baisser_sons_voix === false, orientation + " : baisser_sons_voix = Non envoyé");
  verifier(/Baisser le son du jeu quand une voix parle : Non/.test(await T.voixDites()), orientation + " : changement annoncé");
  r = await choisir(T, "baisser_sons_voix", "Oui");
  verifier(r && r.reglages.baisser_sons_voix === true, orientation + " : baisser_sons_voix = Oui envoyé");
  // Réactivable : Non → couche VoiceOver ; Oui → plus rien, et les messages reviennent à la voix du jeu.
  r = await choisir(T, "voiceover_conduite", "Non");
  verifier(r && r.reglages.voiceover_conduite === true, orientation + " : Désactiver = Non → voiceover_conduite vrai");
  r = await choisir(T, "voiceover_conduite", "Oui");
  verifier(r && r.reglages.voiceover_conduite === false && r.reglages.source_voix === "jeu",
    orientation + " : Désactiver = Oui → voiceover_conduite faux, voix du jeu");
  verifier(/Désactiver VoiceOver pendant la conduite : Oui/.test(await T.voixDites()), orientation + " : choix annoncé");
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

// VoiceOver désactivé (par défaut) : VoiceOver simulé n'entend RIEN pendant la conduite ;
// chaque message du jeu est dit une seule fois, par la voix du jeu.
async function voiceOverDesactive(T) {
  const { page, verifier, orientation } = T;
  await lancerTrajet(T);
  const vu = await page.evaluate(function () {
    const e = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
    return { dessous: e && e.id, ui: document.getElementById("ui").getAttribute("aria-hidden"),
      inerte: document.getElementById("ui").hasAttribute("inert"),
      canvas: document.getElementById("canvas").getAttribute("aria-hidden"),
      couche: !document.getElementById("conduite-vo") || document.getElementById("conduite-vo").hidden,
      titre: document.title };
  });
  verifier(vu.dessous === "canvas" && vu.couche, orientation + " : VoiceOver désactivé : pas de couche, le canvas reçoit les touchers");
  verifier(vu.ui === "true" && vu.inerte && vu.canvas === "true", orientation + " : menus et canvas cachés à VoiceOver pendant la conduite");
  await L.vider(page);
  const dits = await jeuParle(page);
  const a = await L.annonces(page);
  verifier(a.length === 0, orientation + " : VoiceOver simulé n'annonce rien pendant la conduite (" + JSON.stringify(a) + ")");
  MESSAGES.forEach(function (m) {
    verifier(compter(dits, m.texte) === 1, orientation + " : « " + m.texte + " » dit une seule fois par la voix du jeu");
  });
  verifier((await page.evaluate(function () { return document.title; })) === vu.titre, orientation + " : titre inchangé");
  await quitterTrajet(T);
  verifier((await page.evaluate(function () { return document.getElementById("ui").getAttribute("aria-hidden"); })) === null,
    orientation + " : après la conduite, les menus sont de nouveau lus");
  await page.evaluate(function () { window.MetroShell.clearSave(); });
}

async function coucheVoiceOver(T) {
  const { page, verifier, orientation } = T;
  await reglerVoiceOver(T, true);
  await lancerTrajet(T);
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
  ["Portes", "Urgence", "Aide", "Répéter", "État du train", "Klaxon", "Phares", "Caméra", "Radio : appeler le PCC, ou répondre Bien reçu",
    "Aiguille : demander au PCC", "Aiguille : confirmer", "Sortir de la cabine", "Pause"]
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
    ["bien_recu", "vo-bien_recu"], ["demander_aiguille", "vo-demander_aiguille"],
    ["confirmer_aiguille", "vo-confirmer_aiguille"], ["sortir", "vo-sortir"]]) {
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
  // VoiceOver simulé, voix du jeu : chaque message une seule fois (la voix du jeu), jamais aussi par VoiceOver.
  await L.vider(page);
  const dits = await jeuParle(page);
  const a = await L.annonces(page);
  MESSAGES.forEach(function (m) {
    verifier(compter(dits, m.texte) === 1, orientation + " : couche VoiceOver : « " + m.texte + " » dit une fois par le jeu");
    verifier(!a.some(function (x) { return x.texte.indexOf(m.texte) >= 0; }), orientation + " : … et pas relu par VoiceOver");
  });
  verifier(!a.some(function (x) { return /excès de vitesse|Freinage d'urgence/.test(x.texte); }),
    orientation + " : l'alerte n'est pas annoncée deux fois (voix du jeu seulement) : " + JSON.stringify(a));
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
  await quitterTrajet(T);
  // Messages confiés à VoiceOver (source_voix = voiceover) : lus UNE fois par VoiceOver, le jeu se tait.
  await reglerSourceVoix(T, "VoiceOver", "voiceover");
  await lancerTrajet(T);
  await L.vider(page);
  const dits2 = await jeuParle(page);
  await page.waitForTimeout(100);
  const a2 = await L.annonces(page);
  MESSAGES.forEach(function (m) {
    verifier(compter(dits2, m.texte) === 0, orientation + " : source VoiceOver : la voix du jeu se tait (" + m.texte + ")");
  });
  verifier(a2.some(function (x) { return x.texte.indexOf("Freinage d'urgence.") >= 0; }),
    orientation + " : source VoiceOver : le message est lu par VoiceOver (" + JSON.stringify(a2) + ")");
  verifier(/Attention : excès de vitesse/.test(await page.textContent("#vo-alerte")), orientation + " : erreur annoncée par VoiceOver");
  await quitterTrajet(T);
  await reglerSourceVoix(T, "Voix du jeu", "jeu");
  await page.evaluate(function () { window.MetroShell.clearSave(); });
}

async function voiceover(T) {
  await L.installer(T.page);
  await reglagesEtCredits(T);
  await voiceOverDesactive(T);
  await coucheVoiceOver(T);
  await reglerVoiceOver(T, false);
}

module.exports = { voiceover };
