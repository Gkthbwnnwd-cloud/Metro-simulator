// Eau de la Seine (rendu Compatibilité) : petites vagues (deux trains de bruit qui se
// croisent, animés), reflet du ciel selon Fresnel, scintillement du soleil, eau verte-grise
// opaque de la Seine, ronds de pluie quand il pleut, brume de distance.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

#include "res://world/environment/air_libre.gdshaderinc"

uniform float temps_eau = 0.0; // s, réglé par l'extérieur (pas de TIME : contrôle du coût)

varying vec3 v_monde;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

float vagues(vec2 p, float t) {
	return bruit(p * 0.35 + vec2(t * 0.11, t * 0.05)) * 0.6 + bruit(p * 0.9 - vec2(t * 0.07, -t * 0.13)) * 0.3
		+ bruit(p * 2.3 + vec2(-t * 0.2, t * 0.17)) * 0.1;
}

void fragment() {
	vec3 vers_oeil = INV_VIEW_MATRIX[3].xyz - v_monde;
	float dist = length(vers_oeil);
	vec3 vue = vers_oeil / max(dist, 1e-4);
	vec2 p = v_monde.xz;
	float e = 0.25;
	float h0 = vagues(p, temps_eau);
	float hx = vagues(p + vec2(e, 0.0), temps_eau);
	float hz = vagues(p + vec2(0.0, e), temps_eau);
	float force = 0.55 * (1.0 - smoothstep(60.0, 400.0, dist)) + 0.08;
	vec3 n = normalize(vec3((h0 - hx) / e * force, 1.0, (h0 - hz) / e * force));
	if (mouille > 0.5) {
		// Ronds de pluie : petites cellules qui pulsent.
		vec2 c = floor(p * 1.5);
		vec2 f = fract(p * 1.5) - 0.5;
		float ph = fract(temps_eau * 1.3 + hash2(c));
		float rond = sin(length(f) * 40.0 - ph * 12.0) * (1.0 - ph) * smoothstep(0.5, 0.1, length(f));
		n = normalize(n + vec3(f.x, 0.0, f.y) * rond * 0.25 * (1.0 - smoothstep(10.0, 40.0, dist)));
	}
	vec3 fond = vec3(0.12, 0.16, 0.14) * (ciel_couleur * 0.9 + soleil_couleur * max(soleil_dir.y, 0.0) * 0.4 + sol_couleur);
	vec3 r = reflect(-vue, n);
	float fres = 0.03 + 0.97 * pow(1.0 - max(dot(n, vue), 0.0), 5.0);
	vec3 ciel_r = mix(brume_couleur, ciel_couleur * 1.5, clamp(r.y * 1.8, 0.0, 1.0));
	vec3 c = mix(fond, ciel_r, clamp(fres * 1.2, 0.0, 0.85));
	float spec = pow(max(dot(r, soleil_dir), 0.0), 220.0);
	c += soleil_couleur * spec * 3.0;
	// Reflets des lampes de la ville la nuit (traînées chaudes).
	c += vec3(1.0, 0.7, 0.4) * air_allumage() * 0.06 * smoothstep(0.6, 1.0, bruit(p * vec2(0.6, 0.08)));
	ALBEDO = air_brume(c, dist);
}
