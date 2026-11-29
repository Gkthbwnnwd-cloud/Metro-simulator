// Ciel procédural (rendu Compatibilité) : dégradé zénith → horizon, halo et disque du
// soleil, nuages (bruit de valeur, 4 octaves) éclairés côté soleil, étoiles la nuit,
// brume de ville sous l'horizon. Paramètres réglés par MeteoMonde ; `ouverture` (0 → 1)
// éteint le ciel dans les tunnels (fond noir) et le rallume vers les têtes de tunnel.
// Aucun TIME : le ciel ne change que quand un paramètre change (pas de recalcul à chaque image).
shader_type sky;

uniform vec3 ciel_zenith = vec3(0.3, 0.46, 0.72);
uniform vec3 ciel_horizon = vec3(0.72, 0.79, 0.88);
uniform vec3 ciel_sol = vec3(0.5, 0.5, 0.5);
uniform vec3 soleil_dir = vec3(0.32, 0.72, 0.62);
uniform vec3 soleil_couleur = vec3(1.0, 0.95, 0.86);
uniform vec3 nuages_couleur = vec3(0.95, 0.95, 0.97);
uniform float nuages = 0.25;  // couverture 0 → 1
uniform float etoiles = 0.0;
uniform float ouverture = 1.0;
uniform vec2 decalage = vec2(0.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * bruit(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void sky() {
	if (ouverture <= 0.001) {
		COLOR = vec3(0.0);
	} else {
		vec3 d = normalize(EYEDIR);
		float h = d.y;
		vec3 c = mix(ciel_horizon, ciel_zenith, pow(clamp(h, 0.0, 1.0), 0.5));
		c = mix(c, ciel_sol, smoothstep(0.0, -0.12, h));
		float cs = max(dot(d, normalize(soleil_dir)), 0.0);
		float sous_horizon = smoothstep(-0.05, 0.02, soleil_dir.y);
		c += soleil_couleur * (pow(cs, 6.0) * 0.18 + pow(cs, 64.0) * 0.35) * sous_horizon;
		float couvert = 0.0;
		if (h > 0.0) {
			vec2 uv = d.xz / (h + 0.15) * 1.6 + decalage;
			float n = fbm(uv);
			couvert = smoothstep(0.62 - 0.5 * nuages, 0.9 - 0.35 * nuages, n) * smoothstep(0.0, 0.12, h);
			couvert *= clamp(nuages * 1.6 + 0.1, 0.0, 1.0);
			float epais = smoothstep(0.4, 0.95, n);
			vec3 nc = nuages_couleur * (0.75 + 0.35 * pow(cs, 3.0)) * (1.0 - 0.35 * epais * nuages);
			c = mix(c, nc, couvert * 0.95);
			vec3 g = floor(d * 260.0);
			float e = step(0.9965, hash(g.xz + g.y * 17.0));
			c += vec3(0.85, 0.88, 1.0) * e * etoiles * (1.0 - couvert) * smoothstep(0.05, 0.3, h);
		}
		float disque = smoothstep(0.99955, 0.9998, cs) * (1.0 - couvert) * sous_horizon;
		c += soleil_couleur * disque * 4.0;
		COLOR = c * ouverture;
	}
}
