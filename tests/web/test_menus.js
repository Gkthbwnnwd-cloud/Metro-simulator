// Test des menus HTML en mode maquette (sans Godot), sur « iPhone 13 » en paysage et en portrait.
// Lancement : node tests/web/test_menus.js   (après : python3 tools/web/assembler_shell.py)
// Captures : dossier CAPTURES (variable d'environnement) ou /tmp/captures_menus.
"use strict";

const path = require("path");
const fs = require("fs");
const { spawn } = require("child_process");
const { chromium, devices } = require("playwright");
const A = require("./outils_audit");
const parcours = require("./parcours");
const ETIQ = require("./etiquettes");

const RACINE = path.resolve(__dirname, "..", "..");
const CAPTURES = process.env.CAPTURES || "/tmp/captures_menus";
const PORT = 8000 + Math.floor(Math.random() * 900);
const AXE = fs.readFileSync(require.resolve("axe-core/axe.min.js"), "utf8");

const echecs = [];
let nbVerifs = 0;
function verifier(cond, message) {
  nbVerifs += 1;
  if (!cond) { echecs.push(message); console.log("  ÉCHEC : " + message); }
}

function demarrerServeur() {
  const srv = spawn("python3", ["-m", "http.server", String(PORT), "--bind", "127.0.0.1"],
    { cwd: path.join(RACINE, "web"), stdio: "ignore" });
  return new Promise(function (ok) { setTimeout(function () { ok(srv); }, 800); });
}

// Outil de test lié à une page : audit, capture, clic, journal des commandes.
function outils(page, orientation) {
  let n = 0;
  const T = {
    page, orientation, verifier,
    async ecran() { return page.getAttribute("#ecran", "data-ecran"); },
    async attendreEcran(id) {
      await page.waitForFunction(function (e) {
        return document.getElementById("ecran").getAttribute("data-ecran") === e;
      }, id, { timeout: 5000 }).catch(function () {});
      const vu = await T.ecran();
      verifier(vu === id, orientation + " : écran attendu « " + id + " », vu « " + vu + " »");
    },
    async auditer(options) {
      const o = Object.assign({}, A.LIMITES, options || {});
      const r = await page.evaluate(A.auditDansPage, o);
      r.problemes.forEach(function (p) { verifier(false, orientation + " / " + r.ecran + " : " + p); });
      nbVerifs += 1;
      if (orientation === "paysage") await ETIQ.relever(page, r.ecran);
      if (!o.sansAxe) await T.axe(r.ecran);
      await T.capturer(r.ecran);
      return r;
    },
    async axe(ecran) {
      await page.evaluate(AXE);
      const res = await page.evaluate(async function () {
        const r = await window.axe.run(document, {
          runOnly: { type: "tag", values: ["wcag2a", "wcag2aa", "wcag2aaa", "wcag21a", "wcag21aa", "wcag22aa", "best-practice"] }
        });
        return r.violations.map(function (v) { return { id: v.id, impact: v.impact, n: v.nodes.length, aide: v.help }; });
      });
      res.forEach(function (v) {
        const grave = v.impact === "serious" || v.impact === "critical";
        if (grave) verifier(false, orientation + " / " + ecran + " : axe " + v.id + " (" + v.impact + ") " + v.aide);
        else console.log("  (axe, mineur) " + ecran + " : " + v.id + " – " + v.aide);
      });
    },
    async capturer(nom) {
      n += 1;
      const base = path.join(CAPTURES, orientation + "_" + String(n).padStart(2, "0") + "_" + nom);
      await page.evaluate(function () { document.getElementById("ui").scrollTop = 0; });
      await page.screenshot({ path: base + ".png" });
      const long = await page.evaluate(function () {
        const u = document.getElementById("ui");
        return u.scrollHeight > u.clientHeight * 1.2;
      });
      if (long) {
        await page.evaluate(function () { const u = document.getElementById("ui"); u.scrollTop = u.scrollHeight; });
        await page.screenshot({ path: base + "_bas.png" });
        await page.evaluate(function () { document.getElementById("ui").scrollTop = 0; });
      }
    },
    // Touche un bouton de l'écran par son texte (toucher réel : tap).
    async toucher(texte) {
      const b = page.locator("#ui button:visible", { hasText: texte }).first();
      await b.scrollIntoViewIfNeeded();
      await b.tap();
      await page.waitForTimeout(80);
    },
    async toucherId(id) {
      const b = page.locator("#" + id);
      await b.scrollIntoViewIfNeeded();
      await b.tap();
      await page.waitForTimeout(80);
    },
    async journal() { return page.evaluate(function () { return window.MetroMaquette.journal.slice(); }); },
    async derniere(type) {
      const j = await T.journal();
      const l = j.filter(function (c) { return c.type === type; });
      return l[l.length - 1];
    },
    async enPartie() { return page.evaluate(function () { return document.body.classList.contains("en-partie"); }); },
    async voixDites() { return page.evaluate(function () { return window.MetroVoix.journal.join(" | "); }); }
  };
  return T;
}

async function testerOrientation(navigateur, orientation) {
  console.log("\n=== iPhone 13, " + orientation + " ===");
  const appareil = devices[orientation === "paysage" ? "iPhone 13 landscape" : "iPhone 13"];
  const contexte = await navigateur.newContext(Object.assign({}, appareil, { locale: "fr-FR" }));
  const page = await contexte.newPage();
  const erreursJs = [];
  page.on("pageerror", function (e) { erreursJs.push(e.message); });
  const T = outils(page, orientation);
  await page.goto("http://127.0.0.1:" + PORT + "/maquette.html?maquette=1");
  await T.attendreEcran("chargement");
  await T.auditer({ sansRetour: true, sansAxe: true });
  const journal = await parcours.toutParcourir(T);
  journal.forEach(function (c) {
    A.erreursCommande(c).forEach(function (e) { verifier(false, orientation + " : commande non conforme : " + e); });
  });
  verifier(journal.length > 10, orientation + " : le faux jeu a reçu des commandes (" + journal.length + ")");
  verifier(erreursJs.length === 0, orientation + " : erreurs JavaScript : " + erreursJs.join(" ; "));
  console.log("  commandes reçues par le faux jeu : " + journal.map(function (c) { return c.type; }).join(", "));
  await contexte.close();
}

(async function () {
  fs.mkdirSync(CAPTURES, { recursive: true });
  const srv = await demarrerServeur();
  const navigateur = await chromium.launch();
  try {
    await testerOrientation(navigateur, "paysage");
    await testerOrientation(navigateur, "portrait");
    if (process.env.ENREGISTRER_REFERENCE) ETIQ.enregistrer();
    else ETIQ.comparer(verifier);
  } catch (e) {
    echecs.push("exception : " + (e && e.stack || e));
    console.log(e);
  } finally {
    await navigateur.close();
    srv.kill();
  }
  console.log("\n" + nbVerifs + " vérifications, " + echecs.length + " échec(s). Captures : " + CAPTURES);
  process.exit(echecs.length ? 1 : 0);
})();
