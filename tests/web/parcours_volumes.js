// Parcours des volumes par couche sonore (section « Voix et son ») et de « Écouter un exemple ».
// Utilisé par parcours_reglages.js, sur l'écran reglages_voix déjà ouvert.
"use strict";

const ETIQ = require("./etiquettes");

const VOLUMES = [["volume_moteurs", "Moteurs"], ["volume_roulement", "Roulement"], ["volume_ambiance", "Ambiance"],
  ["volume_voix", "Voix"], ["volume_reperes", "Repères sonores"], ["volume_joints", "Joints de rail"],
  ["volume_courbes", "Courbes"], ["volume_vent", "Vent du tunnel"], ["volume_freins", "Freins"],
  ["volume_rames_croisees", "Rames croisées"]];

// Ordre de lecture attendu (VoiceOver) de l'écran « Voix et son ».
const ORDRE_VOIX = [
  'button "Retour"',
  'heading "Réglages de la voix et du son" [level=1]',
  'heading "Voix pendant la conduite" [level=2]',
  'button "Voix du jeu" [pressed]',
  'button "VoiceOver"',
  'button "Aucune"',
  'heading "Lecture des menus" [level=2]',
  'button "Lire chaque écran" [pressed]',
  'button "Lire le bouton touché"',
  'button "Ne pas lire"',
  'heading "Vitesse de la voix" [level=2]',
  'button "Moins"',
  'button "Plus"',
  'heading "Sous-titres de la voix" [level=2]',
  'button "Oui"',
  'button "Non" [pressed]'
].concat([].concat.apply([], VOLUMES.map(function (v) {
  return ['heading "' + v[1] + '" [level=2]', 'button "Moins"', 'button "Plus"'];
}))).concat(['button "Écouter un exemple"']);

async function toucher(T, id, n) {
  for (let i = 0; i < (n || 1); i++) await T.toucherId(id);
  return T.derniere("reglages");
}

async function volumes(T) {
  const { page, verifier, orientation } = T;
  // Ordre de lecture (relevé au premier passage, réglages par défaut).
  const vu = ETIQ.releve.ecrans.reglages_voix || [];
  verifier(JSON.stringify(vu) === JSON.stringify(ORDRE_VOIX),
    orientation + " : VoiceOver : ordre de « Voix et son »\n    attendu : " + ORDRE_VOIX.join(" | ") + "\n    vu : " + vu.join(" | "));
  // Valeurs affichées en pourcentage, 100 % au départ.
  for (const [cle] of VOLUMES) {
    verifier((await page.textContent("#v-" + cle)) === "100 %", orientation + " : " + cle + " affiché 100 %");
  }
  // Moins : 75 %, envoyé au jeu et dit à voix haute.
  let r = await toucher(T, "moins-volume_moteurs");
  verifier(r && r.reglages.volume_moteurs === 0.75, orientation + " : Moins envoie volume_moteurs = 0.75");
  verifier(/Moteurs : 75 pour cent\./.test(await T.voixDites()), orientation + " : « Moteurs : 75 pour cent » dit");
  verifier(/Moteurs : 75 pour cent/.test(await page.textContent("#annonce")), orientation + " : volume écrit dans la zone aria-live");
  verifier((await page.textContent("#v-volume_moteurs")) === "75 %", orientation + " : 75 % affiché");
  // Jusqu'à 0, puis le minimum est annoncé.
  r = await toucher(T, "moins-volume_moteurs", 4);
  verifier(r && r.reglages.volume_moteurs === 0, orientation + " : volume_moteurs descend jusqu'à 0");
  verifier(/Moteurs : 0 pour cent, c'est le minimum/.test(await T.voixDites()), orientation + " : minimum annoncé");
  // Jusqu'à 150 %, puis le maximum est annoncé.
  r = await toucher(T, "plus-volume_reperes", 3);
  verifier(r && r.reglages.volume_reperes === 1.5, orientation + " : volume_reperes monte à 1.5");
  await T.toucherId("plus-volume_reperes");
  verifier(/Repères sonores : 150 pour cent, c'est le maximum/.test(await T.voixDites()), orientation + " : maximum annoncé");
  r = await toucher(T, "plus-volume_roulement");
  verifier(r && r.reglages.volume_roulement === 1.25, orientation + " : volume_roulement = 1.25 envoyé");
  r = await toucher(T, "moins-volume_ambiance");
  verifier(r && r.reglages.volume_ambiance === 0.75, orientation + " : volume_ambiance = 0.75 envoyé");
  // Nouvelles couches (convenues avec l'agent SON) : chacune son curseur, envoyé au jeu et dit.
  for (const [cle, titre] of VOLUMES.slice(5)) {
    r = await toucher(T, "moins-" + cle);
    verifier(r && r.reglages[cle] === 0.75, orientation + " : " + cle + " = 0.75 envoyé");
    verifier(new RegExp(titre + " : 75 pour cent").test(await T.voixDites()), orientation + " : « " + titre + " : 75 pour cent » dit");
  }
  // volume_voix règle aussi la voix de la page (au plus 1).
  r = await toucher(T, "moins-volume_voix", 2);
  verifier(r && r.reglages.volume_voix === 0.5, orientation + " : volume_voix = 0.5 envoyé");
  const v1 = await page.evaluate(function () {
    const c = window.MetroVoix.parler("test du volume", { interrompre: false });
    return { calcule: window.MetroVoix.volume(), enonce: c.enonce ? c.enonce.volume : null };
  });
  verifier(v1.calcule === 0.5 && (v1.enonce === null || Math.abs(v1.enonce - 0.5) < 1e-6),
    orientation + " : voix de la page à 0.5 (" + JSON.stringify(v1) + ")");
  r = await toucher(T, "plus-volume_voix", 4);
  verifier(r && r.reglages.volume_voix === 1.5, orientation + " : volume_voix = 1.5 envoyé");
  verifier((await page.evaluate(function () { return window.MetroVoix.volume(); })) === 1,
    orientation + " : au-delà de 100 %, la voix de la page reste à 1");
  // Écouter un exemple : bip de test aux repères choisis et phrase d'exemple, sans le jeu.
  const nb = (await T.journal()).length;
  await T.toucherId("bouton-exemple");
  verifier((await page.evaluate(function () { return window.MetroSon.dernierVolume(); })) === 1.5,
    orientation + " : l'exemple joue le bip au volume des repères");
  verifier(/Exemple de son et de voix/.test(await T.voixDites()), orientation + " : l'exemple dit une phrase");
  verifier((await T.journal()).length === nb, orientation + " : l'exemple n'envoie rien au jeu");
}

module.exports = { volumes, VOLUMES };
