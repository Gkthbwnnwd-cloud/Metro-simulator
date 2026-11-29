// Gouttes de pluie sur le pare-brise (quad devant la caméra, transparent, rendu
// Compatibilité) : cellules de gouttes qui apparaissent puis glissent, reflet clair sur
// leur bord. `pluie` : 0 → 1 (0 = invisible) ; `temps_pluie` réglé par Precipitations.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled;

uniform float pluie = 0.0;
uniform float temps_pluie = 0.0;
uniform vec3 lumiere = vec3(0.6, 0.65, 0.7);

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float gouttes(vec2 uv, float echelle, float t) {
	vec2 q = uv * echelle;
	vec2 c = floor(q);
	float h = hash2(c);
	float vie = fract(t * (0.15 + 0.2 * h) + h);
	vec2 centre = vec2(0.3 + 0.4 * hash2(c + 3.1), 0.8 - 0.6 * smoothstep(0.6, 1.0, vie));
	float r = 0.12 + 0.12 * hash2(c + 7.7);
	float d = length((fract(q) - centre) * vec2(1.0, 0.8));
	float present = step(1.0 - pluie * 0.65, hash2(c + floor(t * 0.15 + h)));
	return smoothstep(r, r * 0.55, d) * present * (1.0 - smoothstep(0.85, 1.0, vie));
}

void fragment() {
	float g = max(gouttes(UV, 18.0, temps_pluie), gouttes(UV + 0.37, 31.0, temps_pluie * 1.3));
	ALBEDO = lumiere * (0.7 + 0.5 * g);
	ALPHA = g * 0.35 * pluie;
}
