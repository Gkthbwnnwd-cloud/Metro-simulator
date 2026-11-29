// Vitrage des verrières (stations aériennes de la ligne 6) : verre clair légèrement teinté,
// petits-bois métalliques (UV en mètres : carreaux de 0,6 × 0,9 m), reflets du ciel et du
// soleil, voile de saleté. Transparent, deux faces, éclairage calculé ici (unshaded).
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;

#include "res://world/environment/air_libre.gdshaderinc"

const vec2 CARREAU = vec2(0.6, 0.9);
const float BOIS = 0.035; // demi-largeur d'un petit-bois (m)

varying vec3 v_monde;
varying vec3 v_normale;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normale = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_normale);
	vec3 vers_oeil = INV_VIEW_MATRIX[3].xyz - v_monde;
	float dist = length(vers_oeil);
	vec3 vue = vers_oeil / max(dist, 1e-4);
	if (dot(n, vue) < 0.0) {
		n = -n;
	}
	vec2 q = UV / CARREAU;
	vec2 f = abs(fract(q) - 0.5) * CARREAU; // distance au milieu du carreau (m)
	vec2 bord = CARREAU * 0.5 - f;
	float w = max(fwidth(UV.x), fwidth(UV.y));
	float pb = 1.0 - smoothstep(BOIS - w, BOIS + w, min(bord.x, bord.y));
	pb *= 1.0 - smoothstep(0.02, 0.08, w); // au loin : le motif s'efface
	vec3 lum = air_lumiere(n, 1.0);
	vec3 metal = COLOR.rgb * lum;
	vec3 verre = vec3(0.7, 0.8, 0.82) * (ciel_couleur * 0.5 + sol_couleur) + air_reflets(n, vue, 0.9);
	vec3 c = mix(verre, metal, pb);
	c = air_brume(air_epaule(c), dist);
	ALBEDO = c;
	float fres = 0.04 + 0.96 * pow(1.0 - abs(dot(n, vue)), 5.0);
	ALPHA = clamp(mix(0.22 + 0.5 * fres + 0.15 * mouille, 0.95, pb), 0.0, 1.0);
}
