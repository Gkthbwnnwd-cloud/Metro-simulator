// Shader commun du monde (rendu Compatibilité / WebGL 2).
// Éclairage simulé, sans Light3D :
//   couleur = base × (ambiance de zone × luminosité + phares) + émission
// Attributs (voir world/geometrie/maillage.gd) :
//   COLOR.rgb = couleur de base et d'émission ; COLOR.a = motif (0 uni, 0,5 maçonnerie, 1 carrelage)
//   UV = coordonnées du motif en mètres ; UV2.x = ambiance de zone ; UV2.y = émission.
// Uniformes globaux créés par EclairageMonde.preparer_globaux().
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

global uniform vec3 metro_phare_g;
global uniform vec3 metro_phare_d;
global uniform vec3 metro_phare_dir;
global uniform float metro_phare_puissance;
global uniform float metro_luminosite;

varying vec3 v_monde;
varying vec3 v_normale;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normale = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	p = mod(p, 997.0);
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Lumière d'un phare reçue au point p de normale n (cône + débord, atténuation).
float phare(vec3 source, vec3 p, vec3 n) {
	vec3 l = source - p;
	float d = max(length(l), 0.001);
	l /= d;
	float cone = smoothstep(0.6, 0.93, dot(-l, metro_phare_dir));
	float att = 1.0 / (1.0 + 0.012 * d * d);
	return max(dot(n, l), 0.0) * (cone + 0.1) * att;
}

void fragment() {
	vec3 n = normalize(v_normale);
	vec3 base = COLOR.rgb;
	float motif = COLOR.a;

	// Repère tangent par dérivées (calculé hors des branches).
	vec3 dp1 = dFdx(v_monde);
	vec3 dp2 = dFdy(v_monde);
	vec2 du1 = dFdx(UV);
	vec2 du2 = dFdy(UV);
	vec3 dp2perp = cross(dp2, n);
	vec3 dp1perp = cross(n, dp1);
	vec3 tg = dp2perp * du1.x + dp1perp * du2.x;
	vec3 bt = dp2perp * du1.y + dp1perp * du2.y;
	float inv = inversesqrt(max(max(dot(tg, tg), dot(bt, bt)), 1e-8));
	tg *= inv;
	bt *= inv;
	vec2 duv = fwidth(UV);

	vec2 relief = vec2(0.0);
	float brillance = 0.0;
	if (motif > 0.75) {
		// Carrelage blanc biseauté 15 × 7,5 cm, joints fins, légère saleté.
		vec2 taille = vec2(0.15, 0.075);
		vec2 t = UV / taille;
		vec2 w = duv / taille;
		float fondu = 1.0 - smoothstep(0.12, 0.45, max(w.x, w.y));
		vec2 f = fract(t);
		vec2 id = floor(t);
		vec2 e = min(f, 1.0 - f) * taille;
		float joint = 1.0 - smoothstep(0.0012, 0.0028, min(e.x, e.y));
		vec2 biseau = (vec2(1.0) - smoothstep(vec2(0.0), vec2(0.014), e)) * sign(f - 0.5);
		relief = biseau * 0.9 * fondu;
		vec3 carreau = base * (1.0 + (hash(id) - 0.5) * 0.05);
		carreau = mix(carreau, vec3(0.55, 0.53, 0.5), joint);
		base = mix(base * 0.93, carreau, fondu);
		brillance = 0.35 * fondu * (1.0 - joint);
		float sale = 0.5 + 0.5 * sin(UV.x * 0.37 + sin(UV.y * 1.7)) * sin(UV.x * 0.11 + UV.y * 0.6);
		base *= 1.0 - 0.06 * sale;
	} else if (motif > 0.25) {
		// Maçonnerie : moellons en quinconce 45 × 22 cm, joints sombres, salissures.
		vec2 taille = vec2(0.45, 0.22);
		vec2 t = UV / taille;
		t.x += step(1.0, mod(floor(t.y), 2.0)) * 0.5;
		vec2 w = duv / taille;
		float fondu = 1.0 - smoothstep(0.12, 0.45, max(w.x, w.y));
		vec2 f = fract(t);
		vec2 id = floor(t);
		vec2 e = min(f, 1.0 - f) * taille;
		float joint = 1.0 - smoothstep(0.006, 0.014, min(e.x, e.y));
		base *= 1.0 + (hash(id) - 0.5) * 0.18 * fondu;
		base = mix(base, base * 0.55, joint * fondu);
		vec2 bord = (vec2(1.0) - smoothstep(vec2(0.0), vec2(0.02), e)) * sign(f - 0.5);
		relief = bord * 0.5 * fondu;
		float sale = 0.5 + 0.5 * sin(UV.x * 0.23 + sin(UV.y * 1.3)) * sin(UV.x * 0.07 + UV.y * 0.9);
		base *= 1.0 - 0.12 * sale - 0.15 * (1.0 - smoothstep(0.0, 1.5, UV.y));
	}
	vec3 np = normalize(n + tg * relief.x + bt * relief.y);

	// Ambiance de zone : jamais nulle sur une surface éclairée (tunnel jamais noir).
	float amb = UV2.x * metro_luminosite;
	if (UV2.x > 0.0) {
		amb = max(amb, 0.06);
	}
	float ombrage = clamp(1.0 + 0.8 * (np.y - n.y), 0.4, 1.6);
	vec3 vue = normalize(INV_VIEW_MATRIX[3].xyz - v_monde);
	float spec = pow(max(dot(reflect(-vue, np), vec3(0.0, 1.0, 0.0)), 0.0), 24.0) * brillance;
	float ph = (phare(metro_phare_g, v_monde, np) + phare(metro_phare_d, v_monde, np)) * metro_phare_puissance;
	vec3 lumiere = vec3(amb * ombrage) + vec3(1.0, 0.95, 0.85) * ph;
	vec3 c = base * lumiere + vec3(spec * (amb + ph * 0.5)) + COLOR.rgb * UV2.y;
	ALBEDO = c;
}
