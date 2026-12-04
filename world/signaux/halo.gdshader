// Halo des feux (signaux, heurtoirs) : petit quad additif toujours tourné vers la caméra.
// Rendu Compatibilité (WebGL 2). Chaque halo = 4 sommets confondus au centre du feu :
//   UV = coin du quad (0..1) ; UV2.x = demi-taille en mètres ; COLOR.rgb = couleur du feu.
// Profil net : un cœur lumineux court et une couronne qui s'éteint vite (pas de bavure).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float intensite = 1.0;

void vertex() {
	vec4 centre = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 coin = UV * 2.0 - 1.0;
	// Le halo grossit un peu moins vite que la distance ne le réduit (lisible de loin).
	float d = max(-centre.z, 0.1);
	// Taille minimale à l'écran (≈ 0,9° de rayon) : un feu rouge de rame arrêtée ou un
	// phare reste bien visible à 300 m, en tunnel comme à l'air libre.
	float taille = max(UV2.x * (1.0 + 0.012 * d), 0.016 * d);
	centre.xy += coin * taille;
	// Légèrement avancé vers la caméra pour ne pas être coupé par le boîtier du feu.
	centre.xyz += normalize(-centre.xyz) * 0.08;
	POSITION = PROJECTION_MATRIX * centre;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float coeur = 1.0 - smoothstep(0.0, 0.28, r);
	float couronne = pow(max(1.0 - r, 0.0), 3.0);
	float a = clamp(coeur * 0.9 + couronne * 0.55, 0.0, 1.0);
	ALBEDO = COLOR.rgb * intensite;
	ALPHA = a;
}
