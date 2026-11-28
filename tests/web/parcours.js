// Parcours de tous les écrans des menus (utilisé par test_menus.js).
"use strict";

async function premierLancement(T) {
  const { page, verifier, orientation } = T;
  await T.attendreEcran("accueil");
  if (orientation === "portrait") {
    verifier(await page.isVisible("#bandeau-orientation"), "portrait : le message « tournez votre iPhone » est affiché");
  } else {
    verifier(!(await page.isVisible("#bandeau-orientation")), "paysage : pas de message d'orientation");
  }
  await T.auditer({ sansRetour: true, verifierFocus: true });
  if (orientation === "portrait") {
    await T.toucherId("orientation-ok");
    verifier(!(await page.isVisible("#bandeau-orientation")), "portrait : OK cache le message d'orientation");
  }
  // Réglage Main dès l'accueil.
  await T.toucher("Gaucher");
  await page.waitForTimeout(700); // la commande part quand le faux jeu est prêt
  let r = await T.derniere("reglages");
  verifier(r && r.reglages.main === "gauche", orientation + " : Gaucher envoie reglages.main = gauche");
  await T.toucher("Droitier");
  r = await T.derniere("reglages");
  verifier(r && r.reglages.main === "droite", orientation + " : Droitier envoie reglages.main = droite");

  await T.toucherId("bouton-commencer");
  await T.attendreEcran("test_son");
  verifier(/Entendez-vous cette voix/.test(await T.voixDites()), orientation + " : Commencer fait parler la voix");
  await T.auditer({ verifierFocus: true });
  await T.toucher("Non, rien");
  await T.attendreEcran("rien_entendu");
  const texte = await page.textContent("#ecran");
  verifier(/volume/.test(texte) && /silencieux/.test(texte) && /Bluetooth/.test(texte),
    orientation + " : l'écran « Je n'entends rien » parle du volume, du bouton silencieux et du Bluetooth");
  await T.auditer();
  await T.toucher("Réessayer");
  await T.attendreEcran("test_son");
  await T.toucher("Oui, j'entends");
  await T.attendreEcran("question_voiceover");
  await T.auditer();
  await T.toucher("Oui");
  await T.attendreEcran("aide_voiceover");
  verifier(/désactive VoiceOver/.test(await T.voixDites()), orientation + " : l'aide VoiceOver est lue à voix haute");
  await T.auditer();
  await T.toucher("C'est fait");
  await T.attendreEcran("question_lecture");
  await T.auditer();
  await T.toucher("Oui, lire chaque écran");
  await T.attendreEcran("principal");
  verifier((await page.locator("#bouton-reprendre").count()) === 0, orientation + " : pas de « Reprendre » sans sauvegarde");
  await T.auditer({ verifierFocus: true });
}

async function menusSimples(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Comment jouer");
  await T.attendreEcran("comment_jouer");
  await T.auditer();
  await T.toucherId("bouton-retour");
  await T.toucher("Mode de commande");
  await T.attendreEcran("mode_commande");
  await T.auditer();
  await T.toucher("Simple");
  const r = await T.derniere("reglages");
  verifier(r && r.reglages.mode_commande === "simple", orientation + " : Simple envoie mode_commande = simple");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
  verifier(/Mode de commande : simple/.test(await page.textContent("#ecran")), orientation + " : le menu affiche le mode simple");
}

async function reglages(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  await T.auditer();
  await T.toucherId("plus-debit_voix");
  let r = await T.derniere("reglages");
  verifier(r && r.reglages.debit_voix === 1.25, orientation + " : Plus monte la vitesse de la voix à 1,25");
  verifier(/Vitesse de la voix : 125 pour cent/.test(await T.voixDites()), orientation + " : le changement est dit à voix haute");
  for (let i = 0; i < 6; i++) await T.toucherId("moins-luminosite_tunnel");
  r = await T.derniere("reglages");
  verifier(r && r.reglages.luminosite_tunnel === 0.5, orientation + " : la lumière ne descend pas sous 0,5");
  await page.locator("[data-cle=contour_trains] button", { hasText: "Oui" }).tap();
  r = await T.derniere("reglages");
  verifier(r && r.reglages.contour_trains === true, orientation + " : bascule contour_trains = Oui");
  await page.locator("[data-cle=taille_texte] button", { hasText: "Très grand" }).tap();
  await T.auditer({ sansAxe: true });
  await T.toucher("Réinitialiser les réglages");
  await T.attendreEcran("confirmation");
  await T.auditer();
  await T.toucherId("bouton-non");
  await T.attendreEcran("reglages");
  await T.toucher("Réinitialiser les réglages");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("reglages");
  r = await T.derniere("reglages");
  verifier(r && r.reglages.debit_voix === 1 && r.reglages.contour_trains === false && r.reglages.mode_commande === "complet",
    orientation + " : la réinitialisation remet les valeurs par défaut");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

async function partie(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Conduire");
  await T.attendreEcran("conduire");
  await T.auditer();
  await T.toucher("Château de Vincennes vers Saint-Mandé");
  const d = await T.derniere("demarrer");
  verifier(d && d.trajet === "vincennes_saint_mande", orientation + " : demarrer envoie le bon trajet");
  verifier(await T.enPartie(), orientation + " : l'interface est cachée pendant la partie");
  const sousLeDoigt = await page.evaluate(function () {
    const e = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
    return e && e.id;
  });
  verifier(sousLeDoigt === "canvas", orientation + " : le canvas reçoit les touchers (" + sousLeDoigt + ")");
  await T.capturer("partie_maquette");
  // Pause demandée par le jeu.
  await page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.auditer({ verifierFocus: true });
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("pause");
  await T.toucher("Recommencer le trajet");
  await T.attendreEcran("confirmation");
  await T.toucherId("bouton-oui");
  verifier((await T.derniere("recommencer")) !== undefined && await T.enPartie(), orientation + " : Recommencer relance la partie");
  await page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.toucher("Continuer");
  verifier((await T.derniere("continuer")) !== undefined && await T.enPartie(), orientation + " : Continuer reprend la partie");
  // Page cachée pendant la partie.
  await page.evaluate(function () {
    Object.defineProperty(document, "hidden", { value: true, configurable: true });
    document.dispatchEvent(new Event("visibilitychange"));
  });
  let v = await T.derniere("visibilite");
  verifier(v && v.visible === false, orientation + " : page cachée -> visibilite false");
  await T.attendreEcran("pause");
  await page.evaluate(function () {
    Object.defineProperty(document, "hidden", { value: false, configurable: true });
    document.dispatchEvent(new Event("visibilitychange"));
  });
  v = await T.derniere("visibilite");
  verifier(v && v.visible === true, orientation + " : page visible -> visibilite true");
  await T.toucher("Menu principal");
  await T.attendreEcran("confirmation");
  verifier(/sauvegardée/.test(await page.textContent("h1")), orientation + " : la confirmation dit que la partie reste sauvegardée");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("principal");
  verifier((await T.derniere("quitter_vers_menu")) !== undefined, orientation + " : quitter_vers_menu envoyé");
  verifier((await page.locator("#ecran .choix button").first().textContent()).indexOf("Reprendre") >= 0,
    orientation + " : « Reprendre » est en premier quand une sauvegarde existe");
  await T.auditer();
  await T.toucherId("bouton-reprendre");
  verifier((await T.derniere("reprendre_sauvegarde")) !== undefined, orientation + " : Reprendre envoie reprendre_sauvegarde");
  await page.evaluate(function () { window.MetroMaquette.terminer(); });
  await T.attendreEcran("bilan");
  verifier(/Bérault/.test(await page.textContent("#ecran")), orientation + " : le bilan affiche les arrêts");
  await T.auditer();
  await T.toucher("Rejouer");
  verifier(await T.enPartie(), orientation + " : Rejouer relance un trajet");
  await page.evaluate(function () { window.MetroMaquette.terminer(); });
  await T.attendreEcran("bilan");
  await T.toucher("Menu principal");
  await T.attendreEcran("principal");
}

async function pont(T) {
  const { page, verifier, orientation } = T;
  await page.evaluate(function () {
    window.MetroShell.speak(JSON.stringify({ id: 12, texte: "Bonjour", debit: 1.0, interrompre: true }));
  });
  await page.waitForFunction(function () {
    return window.MetroMaquette.journal.some(function (c) { return c.type === "fin_parole" && c.id === 12; });
  }, null, { timeout: 9000 }).catch(function () {});
  verifier((await T.journal()).some(function (c) { return c.type === "fin_parole" && c.id === 12; }),
    orientation + " : fin_parole id 12 envoyé après speak");
  const res = await page.evaluate(function () {
    const s = window.MetroShell;
    const r = JSON.parse(s.getSettings());
    s.writeSave('{"x":1}');
    const lu = s.loadSave();
    s.clearSave();
    return { nb: Object.keys(r).length, lu: lu, apres: s.loadSave() };
  });
  verifier(res.nb === 12 && res.lu === '{"x":1}' && res.apres === "", orientation + " : getSettings / writeSave / loadSave / clearSave");
}

async function toucherPourLire(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Réglages");
  await page.locator("[data-cle=lecture_menus] button", { hasText: "Lire le bouton touché" }).tap();
  await T.toucherId("bouton-retour"); // 1er toucher : lecture seulement
  verifier((await T.ecran()) === "reglages", orientation + " : toucher pour lire : le 1er toucher ne fait que lire");
  verifier(/Retour\. Touchez encore/.test(await T.voixDites()), orientation + " : le bouton touché est lu");
  await T.toucherId("bouton-retour"); // 2e toucher : action
  await T.attendreEcran("principal");
  await T.toucher("Réglages"); await T.toucher("Réglages");
  await page.locator("[data-cle=lecture_menus] button", { hasText: "Lire chaque écran" }).tap();
  await page.locator("[data-cle=lecture_menus] button", { hasText: "Lire chaque écran" }).tap();
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

async function texteAgrandi(T) {
  const { page, verifier, orientation } = T;
  // Simule le plus grand texte d'iOS (taille de texte accessibilité : environ 53 px).
  await page.evaluate(function () { document.documentElement.style.fontSize = "53px"; });
  for (const id of ["principal"]) {
    const deb = await page.evaluate(function () {
      const u = document.getElementById("ui");
      return u.scrollWidth - u.clientWidth;
    });
    verifier(deb <= 1, orientation + " : texte très agrandi, pas de débordement horizontal (" + id + ")");
  }
  await T.auditer({ sansAxe: true });
  await T.toucher("Réglages");
  await T.auditer({ sansAxe: true });
  await T.toucherId("bouton-retour");
  await page.evaluate(function () { document.documentElement.style.fontSize = ""; });
}

async function secondLancement(T) {
  const { page } = T;
  await page.reload();
  await T.attendreEcran("accueil");
  await T.toucherId("bouton-commencer");
  await T.attendreEcran("principal");
}

async function toutParcourir(T) {
  await premierLancement(T);
  await menusSimples(T);
  await reglages(T);
  await partie(T);
  await pont(T);
  await toucherPourLire(T);
  await texteAgrandi(T);
  const journal = await T.journal(); // avant le rechargement (qui vide le journal)
  await secondLancement(T);
  return journal;
}

module.exports = { toutParcourir };
