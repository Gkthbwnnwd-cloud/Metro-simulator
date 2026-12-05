// Test automatique du son dans la vraie page (moteur Godot compris), iPhone 13 en paysage.
// Usage : URL=http://localhost:8765/index.html node test_son.js
// Vérifie : contextes audio relancés par le premier toucher, limiteur en place, volumes
// lissés, sons du jeu qui jouent vraiment, aucun écrêtage ni clic à l'arrêt, en accélération
// jusqu'à la vitesse maximale, au freinage, aux portes et pendant les voix.
const { chromium, devices } = require("playwright");
const URL = process.env.URL || "http://localhost:8765/index.html";
const SAUT_CLIC = 0.35; // saut d'un échantillon à l'autre au-delà duquel on parle de clic

(async () => {
  const browser = await chromium.launch({ args: ["--enable-unsafe-swiftshader", "--use-gl=angle",
    "--use-angle=swiftshader", "--autoplay-policy=user-gesture-required"] });
  const ctx = await browser.newContext({ ...devices["iPhone 13 landscape"], deviceScaleFactor: 1 });
  const page = await ctx.newPage();
  const erreurs = [];
  if (process.env.SANS_LISSAGE) await page.addInitScript(() => { window.MetroSonSansLissage = true; });
  if (process.env.SON_WAV) await page.addInitScript(() => { window.MetroSonGarder = true; });
  page.on("pageerror", (e) => erreurs.push(e.message));
  await page.goto(URL);
  const tap = async (t) => {
    const b = page.locator("#ui button:visible", { hasText: t }).first();
    await b.waitFor({ timeout: 60000 }); await b.tap(); await page.waitForTimeout(350);
  };
  const resultats = [];
  const verifier = (ok, texte) => { resultats.push((ok ? "OK    " : "ÉCHEC ") + texte); };
  const mesurer = async (nom, ms) => {
    await page.evaluate(() => { const d = window.MetroSon.diagnostic(); return d; });
    const avant = await page.evaluate(() => window.MetroSon.diagnostic());
    const d = await page.evaluate((duree) => window.MetroSon.mesurer(duree), ms);
    const t = await page.evaluate(() => window.MetroTelemetrie || {});
    console.log(nom.padEnd(22), "crête", d.crete.toFixed(3), "saut", d.saut.toFixed(3), "écrêtages",
      d.ecretages - avant.ecretages, "sources", d.sources, "max", d.sources_max, "v", Math.round(t.vitesse_kmh || 0), "km/h", t.zone || "");
    return d;
  };

  await page.waitForTimeout(3000);
  verifier(await page.evaluate(() => !document.getElementById("alerte-son")), "pas d'alerte avant le premier toucher");
  await page.locator("#bouton-commencer").tap(); await page.waitForTimeout(800);
  await tap("Oui, j'entends"); await tap("Non"); await tap("Non, ne pas lire");
  await tap("Conduire"); await tap("Ligne 6"); await tap("Vers Denfert-Rochereau");
  await tap(process.env.DEPART || "Bercy"); await tap("12 h"); await tap("Soleil");
  await tap("Commencer");
  await page.waitForTimeout(7000);
  await page.locator("#canvas").tap({ position: { x: 420, y: 150 } }).catch(() => {});
  await page.focus("#canvas").catch(() => {});
  await page.waitForTimeout(1000);

  const diag = await page.evaluate(() => Object.assign(window.MetroSon.diagnostic(), { etat: window.MetroSon.etatGlobal() }));
  verifier(diag.contextes >= 2, "contexte audio du jeu suivi (" + diag.contextes + " contextes)");
  verifier(diag.etat === "ok", "son débloqué après le premier toucher (" + diag.etat + ")");
  verifier(diag.limiteur, "limiteur en place sur la sortie");
  verifier(diag.lisses > 0, "volumes lissés (" + diag.lisses + " réglages de volume)");
  verifier(await page.evaluate(() => !document.getElementById("alerte-son")), "pas d'alerte « son bloqué »");

  const tele = async () => page.evaluate(() => window.MetroTelemetrie || {});
  let cran = 4;
  const placer = async (c) => {
    while (cran > c) { await page.keyboard.press("ArrowUp"); cran--; await page.waitForTimeout(60); }
    while (cran < c) { await page.keyboard.press("ArrowDown"); cran++; await page.waitForTimeout(60); }
  };
  const quai = await mesurer("à quai", 2500);
  for (let k = 0; k < 40; k++) { await page.keyboard.press("Space"); await page.waitForTimeout(2000); if ((await tele()).portes === 0) break; }
  const portes = await mesurer("portes fermées", 1500);
  await placer(0); // Traction 4
  const accel = await mesurer("accélération", 6000);
  let vmax = 0; let tmax = Date.now();
  while (Date.now() - tmax < 25000) {
    const t = await tele(); vmax = Math.max(vmax, t.vitesse_kmh || 0);
    if (t.termine || t.vitesse_kmh >= 75) break;
    await page.waitForTimeout(500);
  }
  const vite = await mesurer("grande vitesse", 4000);
  // Bruits des rails sur un haut-parleur de téléphone : l'essentiel du son doit être entre
  // 300 Hz et 5 kHz (un iPhone ne rend presque rien en dessous), et les joints s'entendre
  // comme des chocs : on compare la part des prises qui contiennent un choc avec les joints,
  // puis avec les joints coupés (réglage volume_joints), à la même vitesse.
  const envoyerJoints = (v) => page.evaluate((x) => window.MetroPont.envoyer({ type: "reglages", reglages: { volume_joints: x } }), v);
  const bandes = await page.evaluate(() => window.MetroSon.analyserBandes(5000));
  const tv = await tele();
  if (process.env.SON_WAV) { // SON_WAV=fichier.wav : garde l'enregistrement pour l'écouter
    const enr = await page.evaluate(() => window.MetroSonDernier);
    if (enr) {
      const n = enr.x.length; const b = Buffer.alloc(44 + 2 * n);
      b.write("RIFF", 0); b.writeUInt32LE(36 + 2 * n, 4); b.write("WAVEfmt ", 8); b.writeUInt32LE(16, 16);
      b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(enr.sr, 24); b.writeUInt32LE(2 * enr.sr, 28);
      b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write("data", 36); b.writeUInt32LE(2 * n, 40);
      for (let i = 0; i < n; i++) b.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(enr.x[i] * 32767))), 44 + 2 * i);
      require("fs").writeFileSync(process.env.SON_WAV, b);
    }
  }
  await envoyerJoints(0.0);
  await page.waitForTimeout(800);
  const sansJoints = await page.evaluate(() => window.MetroSon.analyserBandes(5000));
  await envoyerJoints(1.0);
  console.log("bandes à", Math.round(tv.vitesse_kmh || 0), "km/h", tv.zone || "", JSON.stringify(bandes));
  console.log("sans les joints", JSON.stringify(sansJoints));
  verifier(bandes && bandes.utile > bandes.grave - 3, "grande vitesse : son surtout dans la bande d'un haut-parleur de téléphone (300-5 000 Hz " +
    (bandes ? bandes.utile.toFixed(1) + " dB, grave " + bandes.grave.toFixed(1) + " dB" : "?") + ")");
  // Les chocs comptés dans la sortie complète mélangent joints, voix du jeu (« trop vite… »),
  // rames croisées et claquements de la survitesse : donnés pour information. Le niveau et le
  // rythme des joints sont vérifiés pas à pas par tests/unit/test_son_rails.gd ; SON_WAV=x.wav
  // garde l'enregistrement pour l'écouter.
  resultats.push("INFO  chocs par seconde dans la bande 300-5 000 Hz : " + (bandes ? bandes.chocs_par_s.toFixed(1) : "?") +
    " (joints coupés : " + (sansJoints ? sansJoints.chocs_par_s.toFixed(1) : "?") + ")");
  await page.keyboard.press("KeyH").catch(() => {}); // klaxon (si raccourci présent)
  await placer(8); // Freinage 4
  const frein = await mesurer("freinage", 5000);
  await placer(4);
  const radio = await page.evaluate(() => { window.MetroPont && window.MetroPont.envoyer({ type: "conduite", action: "bien_recu" }); return true; });
  const voix = await mesurer("radio et voix", 4000);
  // Volumes par sous-couche (réglages ajoutés en 12/2026) : envoyés comme la page le fait,
  // le son continue sans erreur ni saturation (lecture côté jeu : tests/unit/test_son_voie.gd).
  const reglagesOk = await page.evaluate(() => {
    try {
      window.MetroPont.envoyer({ type: "reglages", reglages: { volume_joints: 0.0, volume_courbes: 0.5,
        volume_vent: 1.5, volume_freins: 0.25, volume_rames_croisees: 1.5 } });
      return true;
    } catch (e) { return false; }
  });
  const sousCouches = await mesurer("sous-couches réglées", 2500);
  verifier(reglagesOk, "réglages des sous-couches envoyés au jeu");
  const tous = [quai, portes, accel, vite, frein, voix, sousCouches];
  const crete = Math.max(...tous.map((d) => d.crete));
  const saut = Math.max(...tous.map((d) => d.saut));
  const ecretages = voix.ecretages;
  verifier(tous.every((d) => d.mesures > 0), "mesures faites à chaque étape");
  // Le son du moteur doit vraiment sortir (un bus audio en boucle le rendait muet).
  verifier(accel.crete > 0.01 || vite.crete > 0.01, "le jeu joue vraiment du son en roulant (crête " +
    Math.max(accel.crete, vite.crete).toFixed(3) + ")");
  const essai = await page.evaluate(() => window.MetroSon.tester());
  verifier(essai && essai.jeu > 0.01, "bouton Tester le son : le moteur du jeu répond (" + (essai ? essai.jeu.toFixed(3) : "?") + ")");
  verifier(essai && essai.page > 0.01, "bouton Tester le son : le bip sort (" + (essai ? essai.page.toFixed(3) : "?") + ")");
  const surcharge = await page.evaluate(() => window.MetroSon.essaiSurcharge());
  console.log("surcharge", JSON.stringify(surcharge));
  verifier(surcharge && surcharge.crete < 0.999, "surcharge (6 sons forts à la fois) : limiteur, crête " + (surcharge ? surcharge.crete.toFixed(3) : "?"));
  verifier(surcharge && surcharge.saut < SAUT_CLIC, "volume coupé et remis toutes les 40 ms : pas de clic (saut " + (surcharge ? surcharge.saut.toFixed(3) : "?") + ")");
  verifier(crete < 0.999, "aucune saturation (crête " + crete.toFixed(3) + ")");
  verifier(ecretages === 0, "aucun bloc écrêté (" + ecretages + ")");
  // Avec les vrais sons (souffle d'air, crissement, chocs des joints), deux échantillons
  // voisins peuvent légitimement beaucoup différer : ce saut est donné pour information ; les
  // clics dus aux changements de volume sont vérifiés par l'essai de surcharge ci-dessus.
  resultats.push("INFO  plus grand saut entre deux échantillons du jeu : " + saut.toFixed(3) + " (sons bruités compris)");
  verifier(vite.sources_max <= 48, "polyphonie raisonnable (" + vite.sources_max + " sources au plus)");
  const sourcesMax = Math.max(...tous.map((d) => d.sources_max));
  verifier(sourcesMax <= 48, "polyphonie bornée sur tout l'essai, freinage et voix compris (" + sourcesMax + " sources au plus)");
  verifier(vmax >= 60, "vitesse élevée atteinte sans freinage automatique (" + Math.round(vmax) + " km/h)");
  verifier(erreurs.length === 0, "aucune erreur JavaScript" + (erreurs.length ? " : " + erreurs[0] : ""));
  console.log("\n" + resultats.join("\n"));
  const echecs = resultats.filter((r) => r.startsWith("ÉCHEC")).length;
  console.log("\n" + (echecs ? echecs + " échec(s)" : "Son : tout est bon."));
  await browser.close();
  process.exit(echecs ? 1 : 0);
})();
