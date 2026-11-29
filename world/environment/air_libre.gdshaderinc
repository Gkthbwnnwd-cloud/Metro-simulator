// Éclairage de l'air libre (agent Environnement 3D, ligne 6) : soleil, ciel, brume, nuit,
// pluie, neige. Inclus par monde.gdshader (UV2.x > 1), et par les shaders de l'extérieur
// (façades, eau, verre). Paramètres réglés sur chaque matériau par MeteoMonde
// (world/environment/meteo.gd) : ce sont des uniformes de matériau, pas des globaux.

uniform vec3 soleil_dir = vec3(0.32, 0.72, 0.62);    // vers le soleil (repère du monde)
uniform vec3 soleil_couleur = vec3(1.0, 0.95, 0.86); // éclairement direct (déjà × intensité)
uniform vec3 ciel_couleur = vec3(0.42, 0.52, 0.66);  // lumière diffuse du ciel (zénith)
uniform vec3 sol_couleur = vec3(0.2, 0.19, 0.17);    // lumière renvoyée par le sol / la ville
uniform vec3 brume_couleur = vec3(0.68, 0.74, 0.82); // couleur de l'horizon
uniform float brume_densite = 0.0016;                // par mètre
uniform float nuit = 0.0;      // 0 jour → 1 nuit (lampes « de nuit » allumées)
uniform float mouille = 0.0;   // 0 sec → 1 surfaces mouillées (reflets)
uniform float neige_sol = 0.0; // 0 → 1 neige posée sur les faces tournées vers le haut

// Éclairement d'une surface de normale n à l'air libre (soleil sans ombres + hémisphère).
vec3 air_lumiere(vec3 n, float ombre) {
	float ndl = max(dot(n, soleil_dir), 0.0);
	float hemi = 0.5 + 0.5 * n.y;
	return soleil_couleur * ndl * ombre + mix(sol_couleur, ciel_couleur, hemi);
}

// Reflets : tache du soleil (Blinn) et ciel (Fresnel), renforcés quand c'est mouillé.
vec3 air_reflets(vec3 n, vec3 vue, float brillance) {
	vec3 h = normalize(soleil_dir + vue);
	float b = clamp(brillance + mouille * 0.7, 0.0, 1.0);
	float spec = pow(max(dot(n, h), 0.0), mix(24.0, 96.0, b)) * b;
	float fres = 0.04 + 0.96 * pow(1.0 - max(dot(n, vue), 0.0), 5.0);
	vec3 r = reflect(-vue, n);
	vec3 ciel_r = mix(brume_couleur, ciel_couleur * 1.4, clamp(r.y * 2.0, 0.0, 1.0));
	return soleil_couleur * spec + ciel_r * fres * (0.08 * brillance + mouille * 0.45 * max(n.y, 0.0));
}

// Neige sur les faces horizontales.
vec3 air_neige(vec3 albedo, vec3 n) {
	return mix(albedo, vec3(0.9, 0.92, 0.95), neige_sol * smoothstep(0.55, 0.9, n.y));
}

// Brume de distance vers la couleur de l'horizon.
vec3 air_brume(vec3 c, float dist) {
	return mix(brume_couleur, c, exp(-brume_densite * dist));
}

// Allumage des lampes « de nuit » (UV2.y < 0) : 0 en plein jour, 1 la nuit.
float air_allumage() {
	return smoothstep(0.25, 0.75, nuit);
}

// Épaule douce (pas de blanc brûlé sous le soleil), comme dans le tunnel.
vec3 air_epaule(vec3 c) {
	vec3 exces = max(c - vec3(0.85), vec3(0.0));
	return min(c, vec3(0.85) + exces / (vec3(1.0) + exces * 2.0));
}
