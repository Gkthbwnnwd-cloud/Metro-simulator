// Façades et toits des immeubles (extrusions OSM, world/exterieur/batiments.gd), rendu
// Compatibilité, sans texture : fenêtres, rez-de-chaussée, balcons, joints de pierre, toits
// en zinc ou gravillons, tout est procédural et filtré (pas de moiré au loin). La nuit,
// une partie des fenêtres s'allume (graine du bâtiment UV2.y). Style : COLOR.a.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

#include "res://world/environment/air_libre.gdshaderinc"

varying vec3 v_monde;
varying vec3 v_normale;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normale = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Créneau filtré : 1 dans [a, b] (période 1), intégré sur la largeur w d'un pixel.
float creneau(float x, float a, float b, float w) {
	float f = fract(x);
	float r = smoothstep(a - w, a + w, f) - smoothstep(b - w, b + w, f);
	return mix(r, b - a, smoothstep(0.25, 0.6, w));
}

void fragment() {
	vec3 n = normalize(v_normale);
	vec3 vers_oeil = INV_VIEW_MATRIX[3].xyz - v_monde;
	float dist = length(vers_oeil);
	vec3 vue = vers_oeil / max(dist, 1e-4);
	if (dot(n, vue) < 0.0 && UV2.x < 0.5) {
		n = -n;
	}
	float style = COLOR.a;
	vec3 base = COLOR.rgb;
	vec3 alb;
	float brillance = 0.1;
	float allume = 0.0;
	if (UV2.x > 0.5) {
		// Toit : zinc gris-bleu (haussmannien), gravillons ailleurs ; brisis à lucarnes.
		bool haussmann = style < 0.15;
		alb = haussmann ? vec3(0.45, 0.5, 0.55) : vec3(0.42, 0.41, 0.39);
		if (COLOR.g > COLOR.r + 0.05) { alb = base; } // pelouse (Accor Arena)
		float bande = creneau(UV.x / 0.45, 0.0, 0.06, fwidth(UV.x) / 0.45);
		alb *= 1.0 - 0.15 * bande;
		brillance = haussmann ? 0.35 : 0.05;
		if (haussmann && n.y < 0.95) {
			float wl = fwidth(UV.x) / 2.6;
			float luc = creneau(UV.x / 2.6, 0.35, 0.65, wl) * creneau(UV.y / 3.0, 0.15, 0.7, fwidth(UV.y) / 3.0);
			alb = mix(alb, vec3(0.08, 0.09, 0.11), luc);
			allume = luc * step(0.7, hash2(floor(UV / vec2(2.6, 3.0)) + UV2.y * 91.0));
		}
	} else {
		// Mur : grille de fenêtres selon le style.
		vec2 pas = style < 0.15 ? vec2(2.7, 3.1) : (style < 0.5 ? vec2(3.0, 3.4) : (style < 0.8 ? vec2(3.2, 2.85) : vec2(1.5, 3.6)));
		float rdc = style < 0.8 ? 4.0 : 0.0;
		vec2 w = vec2(fwidth(UV.x), fwidth(UV.y)) / pas;
		vec2 q = vec2(UV.x, UV.y - rdc) / pas;
		vec2 fen = style < 0.15 ? vec2(0.3, 0.72) : (style < 0.5 ? vec2(0.28, 0.75) : (style < 0.8 ? vec2(0.15, 0.85) : vec2(0.04, 0.96)));
		vec2 fenv = style < 0.8 ? vec2(0.22, 0.82) : vec2(0.08, 0.95);
		float f = creneau(q.x, fen.x, fen.y, w.x) * creneau(q.y, fenv.x, fenv.y, w.y);
		vec2 cellule = floor(q);
		float h = hash2(cellule + UV2.y * 57.0);
		vec3 mur = base * (0.92 + 0.12 * hash2(floor(UV / 7.0) + UV2.y));
		if (style < 0.15) {
			float joint = creneau(UV.y / 0.5, 0.0, 0.04, fwidth(UV.y) / 0.5);
			mur *= 1.0 - 0.12 * joint;
			// Balcons filants en fer forgé au 2e et au 5e étage.
			float et = floor(q.y);
			float balcon = (et == 1.0 || et == 4.0) ? creneau(q.y, 0.18, 0.3, w.y) : 0.0;
			mur = mix(mur, vec3(0.06, 0.06, 0.07), balcon * 0.85);
		} else if (style > 0.5 && style < 0.8) {
			float balcon = creneau(q.y, 0.0, 0.1, w.y);
			mur = mix(mur, vec3(0.93, 0.93, 0.9), balcon * 0.7);
		}
		vec3 vitre = mix(vec3(0.1, 0.12, 0.14), ciel_couleur * 0.6 + brume_couleur * 0.2, 0.5 + 0.5 * h);
		if (UV.y < rdc && UV.y > 0.0) {
			// Rez-de-chaussée : vitrines sombres et piliers.
			float vit = creneau(UV.x / 5.0, 0.12, 0.88, fwidth(UV.x) / 5.0) * step(0.3, UV.y) * step(UV.y, 3.3);
			alb = mix(mur * 0.85, vec3(0.08, 0.08, 0.09), vit);
			allume = vit * step(0.4, hash2(floor(vec2(UV.x / 5.0, 0.0)) + UV2.y)) * 0.8;
			f = 0.0;
		} else {
			alb = mix(mur, vitre, f);
			allume = f * step(0.62, h);
		}
		brillance = mix(0.05, 0.85, f);
		if (style > 0.8) {
			alb = mix(base * 0.5, vitre * 1.2, 0.75);
			brillance = 0.9;
		}
	}
	alb = air_neige(alb, n);
	vec3 c = alb * air_lumiere(n, 1.0) + air_reflets(n, vue, brillance);
	c = air_epaule(c);
	c += vec3(1.0, 0.78, 0.48) * allume * air_allumage() * 0.9;
	ALBEDO = air_brume(c, dist);
}
