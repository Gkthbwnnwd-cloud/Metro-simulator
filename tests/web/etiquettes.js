// Non-régression VoiceOver : relève les étiquettes accessibles (nom calculé par
// le navigateur, comme VoiceOver) des titres et des boutons de chaque écran,
// dans l'ordre de lecture, puis les compare à tests/web/reference_etiquettes.json.
// Enregistrer la référence : ENREGISTRER_REFERENCE=1 node tests/web/test_menus.js
"use strict";

const fs = require("fs");
const path = require("path");

const FICHIER = path.join(__dirname, "reference_etiquettes.json");
const releve = { ecrans: {}, groupes: {} };

// Garde seulement les titres et les boutons de l'arbre d'accessibilité (format YAML de Playwright).
function lignesUtiles(yaml) {
  return yaml.split("\n").map(function (l) {
    let t = l.trim().replace(/:$/, "");
    // Lignes citées par YAML (texte avec « : ») : - 'button "a : b"'
    const m = t.match(/^- '(.*)'$/);
    if (m) t = "- " + m[1].replace(/''/g, "'");
    return t;
  })
    .filter(function (l) { return /^- (button|heading) /.test(l); })
    .map(function (l) { return l.replace(/^- /, ""); });
}

// Appelé à chaque audit : on garde le premier passage sur chaque écran.
async function relever(page, ecran) {
  if (releve.ecrans[ecran]) return;
  releve.ecrans[ecran] = lignesUtiles(await page.locator("#ecran").ariaSnapshot());
  // Réglages : chaque réglage (titre + boutons), quel que soit l'écran où il est rangé.
  const sections = page.locator("#ecran section.reglage");
  const n = await sections.count();
  for (let i = 0; i < n; i++) {
    const s = sections.nth(i);
    const cle = String(await s.getAttribute("aria-labelledby")).replace(/^r-/, "");
    if (!releve.groupes[cle]) releve.groupes[cle] = lignesUtiles(await s.ariaSnapshot());
  }
}

function enregistrer() {
  fs.writeFileSync(FICHIER, JSON.stringify(releve, null, 2) + "\n", "utf8");
  console.log("Référence des étiquettes écrite : " + FICHIER);
}

// Écrans dont le contenu a changé exprès (comparés réglage par réglage, voir groupes).
const ECRANS_MODIFIES = ["reglages"];
// Anciens réglages gardés pour compatibilité mais plus affichés (main : manette toujours à gauche ;
// notation : regroupée dans « Difficulté », 04/12/2026).
const GROUPES_RETIRES = ["taille_texte", "main", "notation"];
// Boutons de l'écran Réglages qui doivent rester, dans cet ordre.
const BOUTONS_REGLAGES_GARDES = ['button "Retour"', 'button "Tester le son"', 'button "Réinitialiser les réglages"'];

function comparer(verifier) {
  const ref = JSON.parse(fs.readFileSync(FICHIER, "utf8"));
  Object.keys(ref.ecrans).forEach(function (ecran) {
    const vu = releve.ecrans[ecran];
    verifier(!!vu, "VoiceOver : écran « " + ecran + " » non revu");
    if (!vu) return;
    if (ECRANS_MODIFIES.indexOf(ecran) >= 0) {
      const gardes = vu.filter(function (l) { return BOUTONS_REGLAGES_GARDES.indexOf(l) >= 0; });
      verifier(JSON.stringify(gardes) === JSON.stringify(BOUTONS_REGLAGES_GARDES),
        "VoiceOver : Réglages garde Retour, Tester le son, Réinitialiser (vu : " + gardes.join(", ") + ")");
      return;
    }
    verifier(JSON.stringify(vu) === JSON.stringify(ref.ecrans[ecran]),
      "VoiceOver : étiquettes ou ordre changés sur « " + ecran + " »\n    avant : " +
      ref.ecrans[ecran].join(" | ") + "\n    après : " + vu.join(" | "));
  });
  Object.keys(ref.groupes).forEach(function (cle) {
    if (GROUPES_RETIRES.indexOf(cle) >= 0) {
      verifier(!releve.groupes[cle], "VoiceOver : l'ancien réglage « " + cle + " » n'est plus affiché");
      return;
    }
    const vu = releve.groupes[cle] || [];
    verifier(JSON.stringify(vu) === JSON.stringify(ref.groupes[cle]),
      "VoiceOver : réglage « " + cle + " » changé\n    avant : " + ref.groupes[cle].join(" | ") +
      "\n    après : " + vu.join(" | "));
  });
}

module.exports = { relever, enregistrer, comparer, releve, existe: function () { return fs.existsSync(FICHIER); } };
