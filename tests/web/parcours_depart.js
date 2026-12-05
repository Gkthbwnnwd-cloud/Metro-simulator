// Parcours du menu de départ de la ligne 6 (web/src/menus_depart.js), utilisé par test_menus.js :
// ligne, sens, station, heure, météo, résumé, incidents (mode de jeu), Commencer, Retour sur
// chaque écran, mémorisation.
"use strict";

async function boutonsEcran(page) {
  return page.$$eval("#ecran button", function (l) {
    return l.map(function (b) { return (b.querySelector(".mot") || b).textContent.trim(); });
  });
}

async function toucherExact(T, mot) {
  const b = T.page.locator("#ecran button:visible").filter({ has: T.page.locator(".mot", { hasText: new RegExp("^" + mot + "$") }) }).first();
  await b.scrollIntoViewIfNeeded();
  await b.tap();
  await T.page.waitForTimeout(80);
}

// Ouvre Conduire → Ligne 6 et vérifie l'écran du choix de la ligne.
async function versSens(T, premiereFois) {
  const { page, verifier, orientation } = T;
  await T.toucher("Conduire");
  await T.attendreEcran("choix_ligne");
  const b = await boutonsEcran(page);
  verifier(b[1] === "Ligne 6 : Nation ⇄ Denfert-Rochereau" && b[2] === "Ligne 1 : prototype",
    orientation + " : Ligne 6 en premier, puis Ligne 1 (vu : " + b.join(", ") + ")");
  if (premiereFois) {
    verifier(b.indexOf("Même départ que la dernière fois") < 0, orientation + " : pas de « Même départ » au premier lancement");
    await T.auditer({ verifierFocus: true });
  }
  await T.toucherId("bouton-ligne-6");
  await T.attendreEcran("depart_sens");
}

async function depart(T) {
  const { page, verifier, orientation } = T;
  await versSens(T, true);
  verifier(/Dans quel sens/.test(await T.voixDites()), orientation + " : l'écran du sens est lu à voix haute");
  await T.auditer({ verifierFocus: true });
  await T.toucherId("bouton-retour");
  await T.attendreEcran("choix_ligne");
  await T.toucherId("bouton-ligne-6");
  await T.attendreEcran("depart_sens");

  await toucherExact(T, "Vers Denfert-Rochereau");
  await T.attendreEcran("depart_station");
  let b = await boutonsEcran(page);
  verifier(JSON.stringify(b.slice(1)) === JSON.stringify(["Nation", "Picpus", "Bel-Air", "Daumesnil", "Dugommier",
    "Bercy", "Quai de la Gare", "Chevaleret", "Nationale", "Place d'Italie", "Corvisart", "Glacière", "Saint-Jacques"]), orientation + " : stations vers Denfert-Rochereau dans l'ordre (" + b.join(", ") + ")");
  await T.auditer({ verifierFocus: true });
  await toucherExact(T, "Bercy");
  await T.attendreEcran("depart_heure");
  b = await boutonsEcran(page);
  verifier(JSON.stringify(b.slice(1)) === JSON.stringify(["Maintenant", "6 h", "8 h", "12 h", "18 h", "22 h", "1 h"]),
    orientation + " : heures proposées (" + b.join(", ") + ")");
  await T.auditer({ verifierFocus: true });
  await toucherExact(T, "8 h");
  await T.attendreEcran("depart_meteo");
  b = await boutonsEcran(page);
  verifier(JSON.stringify(b.slice(1)) === JSON.stringify(["Selon la saison", "Soleil", "Nuageux", "Pluie", "Neige"]),
    orientation + " : météos proposées (" + b.join(", ") + ")");
  await T.auditer({ verifierFocus: true });
  await toucherExact(T, "Pluie");
  await T.attendreEcran("depart_resume");
  const phrase = "Départ de Bercy vers Denfert-Rochereau, 8 h, pluie";
  verifier((await page.textContent("#ecran")).indexOf(phrase) >= 0, orientation + " : le résumé dit « " + phrase + " »");
  verifier((await T.voixDites()).indexOf(phrase) >= 0, orientation + " : le résumé est lu à voix haute");
  await T.auditer({ verifierFocus: true });
  // Mode de jeu « Incidents » (perturbations) : liste, choix, retour au résumé.
  verifier(/Incidents : Service normal/.test(await page.textContent("#bouton-incidents")), orientation + " : service normal par défaut");
  await T.toucherId("bouton-incidents");
  await T.attendreEcran("depart_incidents");
  b = await boutonsEcran(page);
  verifier(JSON.stringify(b.slice(1)) === JSON.stringify(["Service normal", "Incidents fréquents", "Ligne coupée : terminus partiel",
    "Signal en panne", "Rame en panne devant vous", "Malaise d'un voyageur", "Signal d'alarme", "Colis suspect", "Coupure de courant"]),
    orientation + " : incidents proposés (" + b.join(", ") + ")");
  verifier(/Denfert-Rochereau, le demi-tour est impossible/.test(await page.textContent("#ecran")),
    orientation + " : le menu dit franchement où le demi-tour est possible");
  await T.auditer({ verifierFocus: true });
  await toucherExact(T, "Ligne coupée : terminus partiel");
  await T.attendreEcran("depart_resume");
  verifier((await page.textContent("#ecran")).indexOf(phrase + ", incident : ligne coupée : terminus partiel") >= 0,
    orientation + " : le résumé dit l'incident choisi");
  // Retour sur chaque écran : météo, heure, station, sens, ligne.
  for (const id of ["depart_meteo", "depart_heure", "depart_station", "depart_sens", "choix_ligne", "principal"]) {
    await T.toucherId("bouton-retour");
    await T.attendreEcran(id);
  }

  // Le dernier choix est mémorisé : « Même départ que la dernière fois » mène au résumé.
  await T.toucher("Conduire");
  await T.attendreEcran("choix_ligne");
  verifier((await page.textContent("#bouton-meme-depart")).indexOf(phrase) >= 0, orientation + " : le dernier départ est proposé");
  await T.auditer();
  await T.toucherId("bouton-meme-depart");
  await T.attendreEcran("depart_resume");
  await T.toucherId("bouton-commencer-trajet");
  const d = await T.derniere("demarrer");
  verifier(d && d.trajet === "nation_denfert_rochereau" && d.station_depart === "bercy" && d.heure_s === 28800 &&
    d.meteo === "pluie" && d.perturbation === "interruption" && d.reglages && d.reglages.main, orientation + " : demarrer envoie trajet, station, heure et météo (" +
    JSON.stringify(d && { t: d.trajet, s: d.station_depart, h: d.heure_s, m: d.meteo }) + ")");
  verifier(await T.enPartie(), orientation + " : Commencer lance la partie");
  // Rejouer depuis le bilan garde la même station, la même heure et la même météo.
  await page.evaluate(function () { window.MetroMaquette.terminer(); });
  await T.attendreEcran("bilan");
  const n = (await T.journal()).length;
  await T.toucher("Rejouer");
  const r = await T.derniere("demarrer");
  verifier((await T.journal()).length > n && r.station_depart === "bercy" && r.heure_s === 28800 && r.meteo === "pluie",
    orientation + " : Rejouer garde le même départ");
  await page.evaluate(function () { window.MetroMaquette.terminer(); });
  await T.attendreEcran("bilan");
  await T.toucher("Menu principal");
  await T.attendreEcran("principal");

  // Autre sens, heure « Maintenant », météo « Selon la saison ».
  await versSens(T, false);
  const sens = await page.locator("#ecran button", { hasText: "Vers Denfert-Rochereau" }).textContent();
  verifier(/Votre dernier choix/.test(sens), orientation + " : le sens choisi la dernière fois est indiqué");
  await toucherExact(T, "Vers Nation");
  await T.attendreEcran("depart_station");
  b = await boutonsEcran(page);
  verifier(b[1] === "Denfert-Rochereau" && b[b.length - 1] === "Picpus" && b.indexOf("Nation") < 0,
    orientation + " : stations vers Nation dans l'ordre (" + b.join(", ") + ")");
  verifier(/Votre dernier choix/.test(await page.locator("#ecran button", { hasText: "Bercy" }).textContent()),
    orientation + " : la station choisie la dernière fois est indiquée");
  await toucherExact(T, "Place d'Italie");
  await toucherExact(T, "Maintenant");
  await toucherExact(T, "Selon la saison");
  await T.attendreEcran("depart_resume");
  verifier(/Départ de Place d'Italie vers Nation, maintenant, météo selon la saison/.test(await page.textContent("#ecran")),
    orientation + " : résumé avec maintenant et la saison");
  await T.toucherId("bouton-commencer-trajet");
  const d2 = await T.derniere("demarrer");
  verifier(d2 && d2.trajet === "denfert_rochereau_nation" && d2.station_depart === "place_d_italie" &&
    Number.isInteger(d2.heure_s) && ["soleil", "nuageux", "pluie", "neige"].indexOf(d2.meteo) >= 0,
    orientation + " : Maintenant et Selon la saison donnent une heure et une météo réelles");
  await page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.toucher("Menu principal");
  await T.attendreEcran("confirmation");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("principal");
  await depot(T);
}

// Mode « Garage et dépôt » (agent AIGUILLES) : manœuvres, heure, météo, résumé, Commencer.
async function depot(T) {
  const { page, verifier, orientation } = T;
  await T.toucher("Conduire");
  await T.attendreEcran("choix_ligne");
  await T.toucherId("bouton-depot");
  await T.attendreEcran("depot_choix");
  let b = await boutonsEcran(page);
  verifier(JSON.stringify(b.slice(1)) === JSON.stringify(["Rentrer à l'atelier d'Italie", "Demi-tour à Place d'Italie"]),
    orientation + " : manœuvres proposées (" + b.join(", ") + ")");
  verifier(/procédure de secours/.test(await page.textContent("#ecran")) && /pas dessiné/.test(await page.textContent("#ecran")),
    orientation + " : le mode dépôt dit franchement ses simplifications");
  await T.auditer({ verifierFocus: true });
  await toucherExact(T, "Rentrer à l'atelier d'Italie");
  await T.attendreEcran("depot_heure");
  await toucherExact(T, "22 h");
  await T.attendreEcran("depot_meteo");
  await toucherExact(T, "Neige");
  await T.attendreEcran("depot_resume");
  verifier(/Manœuvre : Rentrer à l'atelier d'Italie, 22 h/.test(await page.textContent("#ecran")), orientation + " : résumé de la manœuvre");
  await T.auditer({ verifierFocus: true });
  for (const id of ["depot_meteo", "depot_heure", "depot_choix", "choix_ligne"]) {
    await T.toucherId("bouton-retour");
    await T.attendreEcran(id);
  }
  await T.toucherId("bouton-depot");
  await toucherExact(T, "Rentrer à l'atelier d'Italie");
  await toucherExact(T, "22 h");
  await toucherExact(T, "Neige");
  await T.attendreEcran("depot_resume");
  await T.toucherId("bouton-commencer-depot");
  const d = await T.derniere("demarrer");
  verifier(d && d.trajet === "manoeuvre_atelier_italie" && d.station_depart === "place_d_italie" && d.heure_s === 79200 &&
    d.meteo === "neige" && d.perturbation === "normal", orientation + " : demarrer envoie la manœuvre (" + JSON.stringify(d) + ")");
  verifier(await T.enPartie(), orientation + " : Commencer lance la manœuvre");
  await page.evaluate(function () { window.MetroMaquette.pause(); });
  await T.attendreEcran("pause");
  await T.toucher("Menu principal");
  await T.attendreEcran("confirmation");
  await T.toucherId("bouton-oui");
  await T.attendreEcran("principal");
  // Le dernier départ de ligne mémorisé n'est pas remplacé par la manœuvre.
  await T.toucher("Conduire");
  await T.attendreEcran("choix_ligne");
  verifier(/Place d'Italie vers Nation/.test(await page.textContent("#bouton-meme-depart")), orientation + " : « Même départ » inchangé");
  await T.toucherId("bouton-retour");
  await T.attendreEcran("principal");
}

module.exports = { depart };
