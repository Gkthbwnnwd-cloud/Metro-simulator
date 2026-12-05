// Parcours des réglages (sections, nouveaux réglages, taille des menus, migration).
// Utilisé par parcours.js.
"use strict";

const V = require("./parcours_volumes");

const SECTIONS = ["conduite", "affichage", "voix", "image", "accessibilite"];

// Taille calculée (px) du texte d'un bouton et du titre de l'écran affiché.
async function tailles(page) {
  return page.evaluate(function () {
    const b = document.querySelector("#ecran .btn .mot");
    const h = document.querySelector("#ecran h1");
    return { bouton: parseFloat(getComputedStyle(b).fontSize), titre: parseFloat(getComputedStyle(h).fontSize) };
  });
}

async function ouvrirSection(T, id) {
  await T.toucherId("section-" + id);
  await T.attendreEcran("reglages_" + id);
}

async function choisir(T, cle, mot) {
  await T.page.locator("[data-cle=" + cle + "] button", { hasText: mot }).first().tap();
  await T.page.waitForTimeout(80);
  return T.derniere("reglages");
}

async function reglages(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Réglages");
  await T.attendreEcran("reglages");
  await T.auditer({ verifierFocus: true });
  verifier(/Cinq sections/.test(await T.voixDites()), orientation + " : l'écran Réglages est lu à voix haute");
  // Chaque section : un écran avec Retour, focus sur le titre, lu à voix haute.
  for (const id of SECTIONS) {
    await ouvrirSection(T, id);
    await T.auditer({ verifierFocus: true });
    verifier(/Chaque réglage a ses boutons/.test(await T.voixDites()), orientation + " : section " + id + " annoncée");
    await T.toucherId("bouton-retour");
    await T.attendreEcran("reglages");
  }
  // Conduite : style de la manette.
  await ouvrirSection(T, "conduite");
  let m = await choisir(T, "manette_style", "Grande manette");
  verifier(m && m.reglages.manette_style === "grande", orientation + " : manette_style = grande envoyé");
  verifier(/Manette : Grande manette/.test(await T.voixDites()), orientation + " : manette annoncée");
  m = await choisir(T, "manette_style", "Comme le simulateur");
  verifier(m && m.reglages.manette_style === "simulateur", orientation + " : manette_style = simulateur envoyé");
  // Difficulté : regroupe notation et danger_voie sans les casser.
  verifier((await page.locator("[data-cle=main]").count()) === 0, orientation + " : plus de réglage Main (manette toujours à gauche)");
  m = await choisir(T, "difficulte", "Réaliste");
  verifier(m && m.reglages.difficulte === "realiste" && m.reglages.notation === "stricte" && m.reglages.danger_voie === "realiste",
    orientation + " : Réaliste = notation stricte + danger réaliste");
  verifier(/Difficulté : Réaliste/.test(await T.voixDites()), orientation + " : difficulté annoncée");
  m = await choisir(T, "difficulte", "Facile");
  verifier(m && m.reglages.difficulte === "facile" && m.reglages.notation === "indulgente" && m.reglages.danger_voie === "facile",
    orientation + " : Facile = notation indulgente + danger facile");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("reglages");
  // Voix et son.
  await ouvrirSection(T, "voix");
  await T.toucherId("plus-debit_voix");
  let r = await T.derniere("reglages");
  verifier(r && r.reglages.debit_voix === 1.25, orientation + " : Plus monte la vitesse de la voix à 1,25");
  verifier(/Vitesse de la voix : 125 pour cent/.test(await T.voixDites()), orientation + " : le changement est dit à voix haute");
  r = await choisir(T, "sous_titres", "Oui");
  verifier(r && r.reglages.sous_titres === true, orientation + " : sous_titres = Oui envoyé");
  verifier(/Sous-titres de la voix : Oui/.test(await T.voixDites()), orientation + " : sous-titres annoncés");
  await V.volumes(T);
  await T.toucherId("bouton-retour");
  // Image.
  await ouvrirSection(T, "image");
  for (let i = 0; i < 6; i++) await T.toucherId("moins-luminosite_tunnel");
  r = await T.derniere("reglages");
  verifier(r && r.reglages.luminosite_tunnel === 0.5, orientation + " : la lumière ne descend pas sous 0,5");
  r = await choisir(T, "qualite_graphique", "Belle");
  verifier(r && r.reglages.qualite_graphique === "beau", orientation + " : qualite_graphique = beau envoyé");
  await T.toucherId("bouton-retour");
  // Affichage.
  await ouvrirSection(T, "affichage");
  r = await choisir(T, "contour_trains", "Oui");
  verifier(r && r.reglages.contour_trains === true, orientation + " : bascule contour_trains = Oui");
  r = await choisir(T, "taille_interface", "Moyenne");
  verifier(r && r.reglages.taille_interface === "moyenne", orientation + " : taille_interface = moyenne envoyé");
  r = await choisir(T, "transparence_panneaux", "Forte");
  verifier(r && r.reglages.transparence_panneaux === "forte", orientation + " : transparence_panneaux = forte envoyé");
  verifier(/Transparence des panneaux : Forte/.test(await T.voixDites()), orientation + " : transparence annoncée");
  await tailleMenus(T);
  await T.toucherId("bouton-retour");
  await T.attendreEcran("reglages");
  // Réinitialisation (avec confirmation).
  await T.toucher("Réinitialiser les réglages");
  await T.attendreEcran("confirmation");
  await T.auditer();
  await T.toucherId("bouton-non");
  await T.attendreEcran("reglages");
  await T.toucher("Réinitialiser les réglages");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("reglages");
  r = await T.derniere("reglages");
  verifier(r && r.reglages.debit_voix === 1 && r.reglages.contour_trains === false && r.reglages.mode_commande === "complet" &&
    r.reglages.taille_menus === "normale" && r.reglages.sous_titres === false && r.reglages.qualite_graphique === "auto" &&
    V.VOLUMES.every(function (v) { return r.reglages[v[0]] === 1; }),
    orientation + " : la réinitialisation remet les valeurs par défaut");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

// « Taille du texte des menus » : effet immédiat sur la taille calculée, sur tous les écrans.
async function tailleMenus(T) {
  const { page, verifier, orientation } = T;
  const vu = {};
  for (const [mot, val] of [["Petite", "petite"], ["Normale", "normale"], ["Grande", "grande"], ["Très grande", "tres_grande"]]) {
    const r = await choisir(T, "taille_menus", mot);
    verifier(r && r.reglages.taille_menus === val, orientation + " : taille_menus = " + val + " envoyé");
    vu[val] = await tailles(page);
    if (val === "petite") await T.auditer({ sansAxe: true, texte: 15 });
    if (val === "tres_grande") await T.auditer({ sansAxe: true });
  }
  verifier(vu.petite.bouton < vu.normale.bouton && vu.normale.bouton < vu.grande.bouton &&
    vu.grande.bouton < vu.tres_grande.bouton,
    orientation + " : taille_menus agrandit le texte (" + JSON.stringify(vu) + ")");
  // Ancienne taille « grand » : 1,5 × la racine (24 px ici) ; la normale doit être nettement plus petite.
  verifier(vu.normale.bouton <= 20 && vu.normale.bouton >= 17, orientation + " : taille normale ≈ 19 px (" + vu.normale.bouton + ")");
  verifier(/Taille du texte des menus : Très grande/.test(await page.textContent("#annonce")),
    orientation + " : le changement est écrit dans la zone aria-live");
  // L'effet vaut pour les autres écrans.
  await T.toucherId("bouton-retour");
  await T.attendreEcran("reglages");
  const ailleurs = await tailles(page);
  verifier(Math.abs(ailleurs.bouton - vu.tres_grande.bouton) < 0.5, orientation + " : très grande s'applique aussi à l'écran Réglages");
  await ouvrirSection(T, "affichage");
  await choisir(T, "taille_menus", "Normale");
}

// Anciens réglages enregistrés sur l'iPhone (12 clés) : ils doivent continuer à marcher.
async function migration(T) {
  const { page, verifier, orientation } = T;
  const cas = [
    { ancien: { taille_texte: "tres_grand", lecture_menus: "non", debit_voix: 1.5, main: "gauche" }, menus: "grande" },
    { ancien: { taille_texte: "grand", contour_trains: true, taille_interface: "enorme" }, menus: "normale" },
    // Réglages de l'étape précédente (17 clés, sans volumes).
    { ancien: { taille_menus: "petite", taille_interface: "petite", transparence_panneaux: "legere", sous_titres: false,
      qualite_graphique: "auto" }, menus: "petite" },
    // Volumes abîmés ou hors plage : corrigés.
    { ancien: { volume_moteurs: "fort", volume_voix: 9, volume_reperes: -1, volume_ambiance: null, volume_roulement: 0.5 },
      menus: "normale", volumes: { volume_moteurs: 1, volume_voix: 1.5, volume_reperes: 0, volume_ambiance: 1, volume_roulement: 0.5 } }
  ];
  for (const c of cas) {
    const base = { main: "droite", mode_commande: "complet", luminosite_tunnel: 1.0, puissance_phares: 1.0,
      contour_trains: false, formes_signaux: true, debit_voix: 1.0, taille_texte: "grand", notation: "indulgente",
      lecture_menus: "annonce", economie_batterie: false, secousses_camera: true };
    const ancien = Object.assign({}, base, c.ancien);
    await page.evaluate(function (j) { localStorage.setItem("metro_reglages", j); }, JSON.stringify(ancien));
    await page.reload();
    await T.attendreEcran("accueil");
    const res = await page.evaluate(function () {
      return { r: JSON.parse(window.MetroShell.getSettings()), attr: document.documentElement.getAttribute("data-taille-menus") };
    });
    const r = res.r;
    verifier(Object.keys(r).length === 34, orientation + " : migration : 34 clés (" + Object.keys(r).length + ")");
    verifier(r.sensibilite_vue === 1, orientation + " : migration : sensibilite_vue = 1 par défaut (" + r.sensibilite_vue + ")");
    V.VOLUMES.forEach(function (v) {
      const attendu = c.volumes && v[0] in c.volumes ? c.volumes[v[0]] : 1;
      verifier(r[v[0]] === attendu, orientation + " : migration : " + v[0] + " = " + attendu + " (" + r[v[0]] + ")");
    });
    Object.keys(base).forEach(function (k) {
      if (k === "taille_interface") return;
      verifier(r[k] === ancien[k], orientation + " : migration : " + k + " conservé (" + r[k] + ")");
    });
    verifier(r.taille_menus === c.menus && res.attr === c.menus, orientation + " : migration : taille_menus = " + c.menus);
    verifier(r.taille_interface === "petite" && r.transparence_panneaux === "legere" && r.sous_titres === false &&
      r.qualite_graphique === "auto" && r.voiceover_conduite === false && r.baisser_sons_voix === true &&
      r.manette_style === "simulateur" && r.source_voix === "jeu" && r.danger_voie === "facile" &&
      r.difficulte === "facile",
      orientation + " : migration : nouvelles clés par défaut");
  }
  await page.evaluate(function () {
    localStorage.setItem("metro_reglages", JSON.stringify({ notation: "stricte", voiceover_conduite: true, source_voix: "aucune" }));
  });
  await page.reload();
  await T.attendreEcran("accueil");
  const m = await page.evaluate(function () {
    return { r: JSON.parse(window.MetroShell.getSettings()), brut: localStorage.getItem("metro_reglages") };
  });
  verifier(m.r.difficulte === "realiste" && m.r.notation === "stricte" && m.r.voiceover_conduite === true &&
    m.r.source_voix === "aucune" && m.brut.indexOf("difficulte") < 0,
    orientation + " : migration : notation stricte → difficulté Réaliste, valeurs du joueur gardées, rien réécrit");
  await page.evaluate(function () { localStorage.removeItem("metro_reglages"); });
}

module.exports = { reglages, migration };
