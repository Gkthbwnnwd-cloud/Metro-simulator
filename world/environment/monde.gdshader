// Shader commun du monde (rendu Compatibilité / WebGL 2). Contrat : docs/contrats/rendu.md.
// « unshaded » : Godot ne calcule aucune lumière ; tout l'éclairage est fait ici
// (aucune Light3D, coût fixe et prévisible sur iPhone) :
//   couleur = albédo × (ambiance de zone + phares + lampes de tunnel) + reflets + émission,
//   puis brouillard de poussière maison (faible sur les surfaces très lumineuses).
// Attributs : COLOR.rgb = teinte (× texture) ou couleur d'émission ; COLOR.a = matériau
// (0 uni, 1/8 maçonnerie, 2/8 carrelage, 3/8 béton, 4/8 acier, 5/8 bois, 6/8 dalles,
// 7/8 piste, 1 émissif ; valeurs impaires de 1/16 : matériaux ajoutés, 1/16 = carreaux
// alignés procéduraux) ; UV en mètres ; UV2.x = ambiance (0 tunnel, 1 station) ;
// UV2.y = force d'émission.
// Textures : canal A = brillance (0 mat → 1 brillant). Normales : R = -dh/du,
// G = -dh/dv (v vers le bas de l'image), voir tools/textures/tex_commun.py.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Uniformes globaux (déclarés dans project.godot, section [shader_globals]).
global uniform vec3 metro_phare_g;
global uniform vec3 metro_phare_d;
global uniform vec3 metro_phare_dir;
global uniform float metro_phare_puissance;
global uniform float metro_luminosite;

// Textures (réglées par EclairageMonde.materiau()).
uniform sampler2D tex_maconnerie : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_maconnerie_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_carrelage : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_carrelage_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_beton : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_acier : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_bois : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_dalles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_piste : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// Lampes de tunnel : 8 positions les plus proches (EclairageMonde.regler_lampes).
uniform vec3 lampes[8];
uniform float lampes_puissance = 1.4;
// Réglages de qualité (QualiteGraphique via EclairageMonde.appliquer_qualite).
uniform float brouillard_densite = 0.012; // par mètre
uniform float distance_visible = 300.0;   // fondu au noir avant la fin de la zone chargée
uniform float relief = 1.0;               // 0 : cartes de normales ignorées (économie)
// Adaptation de l'œil (EclairageMonde.adapter_exposition) : un peu plus ouvert dans le noir du
// tunnel, ramené à 1 en station et à l'air libre, avec un temps de réponse d'une à deux secondes.
uniform float exposition = 1.0;
// Lumière d'appoint « à pied » (EclairageMonde.regler_appoint, game/branchement_pieton.gd) :
// éclairement doux et sans direction autour de l'œil, qui s'éteint au-delà de appoint_portee m.
// 0 en cabine (rien ne change) ; à pied, le flanc des rames, le bas des quais et la voie
// proches restent lisibles de jour comme de nuit, sans éclaircir le fond du tunnel.
uniform float appoint = 0.0;
uniform float appoint_portee = 30.0;

// Air libre (agent Environnement 3D, ligne 6) : soleil, ciel, brume, nuit, pluie, neige.
// UV2.x > 1 : 1 → 2 part de la lumière du jour (2 = plein air), 2 → 3 sous un abri éclairé ;
// UV2.y < 0 sur un matériau émissif : lampe allumée seulement la nuit.
#include "res://world/environment/air_libre.gdshaderinc"

// Mètres couverts par une répétition de chaque texture (voir tools/textures/).
const float M_MACONNERIE = 1.8;
const float M_CARRELAGE = 1.2;
const float M_BETON = 2.0;
const float M_ACIER = 1.0;
const float M_BOIS = 1.0;
const float M_DALLES = 1.2;
const float M_PISTE = 1.0;

const vec3 COUL_STATION = vec3(1.0, 0.98, 0.94);  // blanc neutre des rampes de station
const vec3 COUL_PHARE = vec3(1.0, 0.96, 0.88);    // phares halogènes légèrement chauds
const vec3 COUL_LAMPE = vec3(1.0, 0.70, 0.40);    // petites lampes de tunnel, chaudes
const vec3 COUL_POUSSIERE = vec3(0.0055, 0.0053, 0.005);
const float AMB_TUNNEL = 0.015;
// Éclairement des stations : réglé pour que le carrelage blanc d'un piédroit sorte gris clair
// (≈ 0,45 linéaire, comme sur les photos) et non blanc pur. Vérifié par
// tests/unit/test_eclairage_exposition.gd (mêmes formules, mêmes constantes).
const float LUM_STATION = 0.62;
const float HEMI_BAS = 0.8;  // piédroits et voûte (éclairés par les luminaires suspendus)
const float HEMI_HAUT = 1.0; // face tournée vers le haut (sol)
const float K_REFLET_STATION = 0.35;
const float EPAULE = 0.62;   // début de l'épaule douce (au-delà, la couleur se tasse)
const float K_PHARE = 0.7; // éclairement = puissance (≈ 5) × K_PHARE dans le faisceau

varying vec3 v_monde;
varying vec3 v_normale;

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normale = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Un phare : x = diffus, y = spéculaire (Blinn), z = éclairement brut du faisceau.
// Cône : plein jusqu'à ≈ 11°, bord à ≈ 25° ; léger débord autour ; portée 70-115 m.
vec3 phare(vec3 source, vec3 p, vec3 nrm, vec3 vue) {
	vec3 l = source - p;
	float d = max(length(l), 0.05);
	l /= d;
	float c = dot(-l, metro_phare_dir);
	float faisceau = smoothstep(0.906, 0.982, c) + 0.05 * smoothstep(0.5, 0.906, c);
	float att = (1.0 / (1.0 + d * d * 0.0025)) * (1.0 - smoothstep(70.0, 115.0, d));
	float e = faisceau * att;
	float diffus = clamp((dot(nrm, l) + 0.25) * 0.8, 0.0, 1.0);
	float spec = pow(max(dot(nrm, normalize(l + vue)), 0.0), 48.0);
	return vec3(diffus * e, spec * e, e);
}

// Somme des flaques de lumière des 8 lampes (portée ≈ 4 m, boucle de taille fixe).
float lampes_tunnel(vec3 p, vec3 nrm) {
	float somme = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 l = lampes[i] - p;
		float d2 = dot(l, l);
		float w = clamp(1.0 - d2 * 0.0625, 0.0, 1.0);
		float ndl = 0.45 + 0.55 * max(dot(nrm, l) * inversesqrt(max(d2, 1e-4)), 0.0);
		somme += w * w * ndl / (1.0 + 0.8 * d2);
	}
	return somme;
}

// Carreaux plats carrés de M_ALIGNE m alignés en grille (pas de quinconce), joints gris
// clair, légère variation de teinte par carreau, petit chanfrein (relief). Les joints
// s'estompent quand ils deviennent plus fins qu'un pixel (pas de moiré au loin).
const float M_ALIGNE = 0.1;
vec4 carreaux_alignes(vec2 uv, vec2 gx, vec2 gy, inout vec3 tn) {
	vec2 q = uv / M_ALIGNE;
	vec2 f = fract(q);
	vec2 bord = min(f, 1.0 - f);
	float e = min(bord.x, bord.y);
	float px = max(length(gx), length(gy)) / M_ALIGNE;
	float net = 1.0 - smoothstep(0.08, 0.35, px);
	float joint = (1.0 - smoothstep(0.025, 0.045 + px, e)) * net;
	vec2 cellule = floor(q);
	float h = fract(sin(dot(cellule, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 teinte = vec3(1.0) * (0.95 + 0.08 * h);
	vec3 c = mix(teinte, vec3(0.72, 0.7, 0.66), joint);
	vec2 pente = vec2(f.x < 0.5 ? -1.0 : 1.0, f.y < 0.5 ? 1.0 : -1.0);
	vec2 chanfrein = (1.0 - smoothstep(0.03, 0.09, bord)) * pente * 0.35 * net;
	tn.xy = chanfrein;
	return vec4(c, mix(0.55, 0.1, joint));
}

void fragment() {
	vec3 n = normalize(v_normale);
	vec3 oeil = INV_VIEW_MATRIX[3].xyz;
	vec3 vers_oeil = oeil - v_monde;
	float dist = length(vers_oeil);
	vec3 vue = vers_oeil / max(dist, 1e-4);
	// Faces vues de dos (rien n'est éliminé, cull_disabled) : la normale est retournée vers
	// l'œil, sinon la face est éclairée comme si elle tournait le dos à la lumière (traverses
	// sombres d'un côté et claires de l'autre, bandes noires).
	if (dot(n, vue) < 0.0) {
		n = -n;
	}
	// Matériau : multiples de 1/8 (id 0 à 8) ; valeurs impaires de 1/16 = matériaux ajoutés.
	int id16 = int(COLOR.a * 16.0 + 0.5);
	int id = id16 / 2;
	if (id16 == 1) {
		id = 9; // CARRELAGE_ALIGNE (procédural, sans texture)
	}

	// Dérivées hors des branches (textureGrad : mipmaps corrects partout).
	vec2 gx = dFdx(UV);
	vec2 gy = dFdy(UV);
	vec3 px = dFdx(v_monde);
	vec3 py = dFdy(v_monde);
	// Repère tangent par dérivées (cotangent frame) : tg suit +u, bt suit +v.
	vec3 py_perp = cross(py, n);
	vec3 px_perp = cross(n, px);
	vec3 tg = py_perp * gx.x + px_perp * gy.x;
	vec3 bt = py_perp * gx.y + px_perp * gy.y;
	tg *= inversesqrt(max(dot(tg, tg), 1e-12));
	bt *= inversesqrt(max(dot(bt, bt), 1e-12));
	// Le relief s'efface avec la distance (pas de scintillement au loin).
	float f_relief = relief * (1.0 - smoothstep(10.0, 40.0, dist));

	vec4 tex = vec4(1.0, 1.0, 1.0, 0.2);
	vec3 tn = vec3(0.0, 0.0, 1.0);
	if (id == 1) {
		vec2 uv = UV / M_MACONNERIE;
		tex = textureGrad(tex_maconnerie, uv, gx / M_MACONNERIE, gy / M_MACONNERIE);
		if (f_relief > 0.0) {
			tn.xy = textureGrad(tex_maconnerie_n, uv, gx / M_MACONNERIE, gy / M_MACONNERIE).xy * 2.0 - 1.0;
		}
		// Suie plus épaisse sous la voûte (surfaces tournées vers le bas).
		tex.rgb *= 1.0 - 0.45 * (1.0 - smoothstep(-0.9, -0.15, n.y));
	} else if (id == 2) {
		vec2 uv = UV / M_CARRELAGE;
		tex = textureGrad(tex_carrelage, uv, gx / M_CARRELAGE, gy / M_CARRELAGE);
		if (f_relief > 0.0) {
			tn.xy = textureGrad(tex_carrelage_n, uv, gx / M_CARRELAGE, gy / M_CARRELAGE).xy * 2.0 - 1.0;
		}
	} else if (id == 3) {
		tex = textureGrad(tex_beton, UV / M_BETON, gx / M_BETON, gy / M_BETON);
	} else if (id == 4) {
		tex = textureGrad(tex_acier, UV / M_ACIER, gx / M_ACIER, gy / M_ACIER);
	} else if (id == 5) {
		tex = textureGrad(tex_bois, UV / M_BOIS, gx / M_BOIS, gy / M_BOIS);
	} else if (id == 6) {
		tex = textureGrad(tex_dalles, UV / M_DALLES, gx / M_DALLES, gy / M_DALLES);
	} else if (id == 7) {
		tex = textureGrad(tex_piste, UV / M_PISTE, gx / M_PISTE, gy / M_PISTE);
	} else if (id == 9) {
		tex = carreaux_alignes(UV, gx, gy, tn);
	}
	tn.xy *= f_relief;
	tn.z = sqrt(max(1.0 - dot(tn.xy, tn.xy), 0.0));
	vec3 np = normalize(tg * tn.x + bt * tn.y + n * tn.z);
	vec3 albedo = COLOR.rgb * tex.rgb;
	float brillance = tex.a;
	float zone = clamp(UV2.x, 0.0, 1.0);

	// Ambiance : tunnel presque noir (jamais nul), station éclairée par le haut.
	float hemi = mix(HEMI_BAS, HEMI_HAUT, max(np.y, 0.0));
	float ambiance = (AMB_TUNNEL * metro_luminosite + LUM_STATION * zone) * hemi;
	float app = appoint * (1.0 - smoothstep(appoint_portee * 0.4, appoint_portee, dist)) * (0.75 + 0.25 * max(np.y, 0.0));
	ambiance += app;
	// Phares de la rame.
	vec3 pg = phare(metro_phare_g, v_monde, np, vue);
	vec3 pd = phare(metro_phare_d, v_monde, np, vue);
	vec3 ph = (pg + pd) * metro_phare_puissance * K_PHARE;
	// En station souterraine, les phares comptent peu devant les rampes (pas de piédroit brûlé).
	ph *= 1.0 - 0.75 * zone;
	// Lampes de tunnel (inutiles en pleine station).
	float lampe = 0.0;
	if (zone < 0.95) {
		lampe = lampes_tunnel(v_monde, np) * lampes_puissance;
	}
	vec3 lumiere = COUL_STATION * ambiance + COUL_PHARE * ph.x + COUL_LAMPE * lampe;
	vec3 c = albedo * lumiere;

	// Reflets : émail et sol poli en station (Fresnel + rampes au plafond),
	// pierre mouillée et acier dans les phares.
	vec3 r = reflect(-vue, np);
	float fresnel = 0.04 + 0.96 * pow(1.0 - max(dot(np, vue), 0.0), 5.0);
	float reflet_station = zone * brillance * (0.45 * fresnel + 0.3 * pow(max(r.y, 0.0), 16.0));
	c += COUL_STATION * reflet_station * LUM_STATION * K_REFLET_STATION;
	c += COUL_PHARE * ph.y * brillance * 0.6;
	if (id == 4 || id == 7) {
		// Champignon du rail poli : il renvoie le faisceau loin devant (rails visibles).
		c += COUL_PHARE * ph.z * brillance * 0.08;
	}

	// Épaule douce : les surfaces éclairées (carrelage blanc sous les rampes et les phares)
	// ne « brûlent » plus en blanc pur ; l'émission, ajoutée ensuite, reste vive.
	vec3 exces = max(c - vec3(EPAULE), vec3(0.0));
	c = min(c, vec3(EPAULE) + exces / (vec3(1.0) + exces * 2.5));

	// Émission : lampes, feux, bandes lumineuses.
	vec3 emission = COLOR.rgb * max(UV2.y, 0.0);
	if (id == 8) {
		c = emission;
	} else {
		c += emission;
	}

	// Brouillard de poussière : les surfaces très lumineuses (station au loin, feux)
	// le traversent presque sans perte → point de lumière blanche au bout du tunnel.
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float traverse = mix(1.0, 0.12, smoothstep(0.04, 0.5, lum));
	if (id == 8) {
		traverse = 0.1;
	}
	float transmis = exp(-brouillard_densite * dist * traverse);
	// Poussière éclairée dans le faisceau (très léger) et voile clair en station.
	float dans_faisceau = smoothstep(0.88, 0.99, dot(-vue, metro_phare_dir));
	vec3 voile = COUL_POUSSIERE * (1.0 + metro_luminosite) + COUL_STATION * 0.03 * zone
		+ COUL_PHARE * dans_faisceau * metro_phare_puissance * 0.0012;
	c = mix(voile, c, transmis);
	// Fondu au noir avant la limite des morceaux chargés (pas d'apparition brutale).
	// Les surfaces très lumineuses (station au loin, feux) restent visibles jusqu'au bout :
	// c'est le point de lumière blanche qui annonce la station.
	float fondu = 1.0 - smoothstep(distance_visible * 0.8, distance_visible, dist);
	c *= mix(fondu, 1.0, smoothstep(0.25, 0.6, lum));
	// Air libre (UV2.x > 1) : lumière du jour à la place de l'ambiance de zone, brume claire
	// au lieu de la poussière noire, lampes de nuit (UV2.y < 0).
	if (UV2.x > 1.0005) {
		float ext = clamp(UV2.x - 1.0, 0.0, 1.0);
		float abri = clamp(UV2.x - 2.0, 0.0, 1.0);
		vec3 alb = mix(air_neige(albedo, np), albedo, abri);
		vec3 l_air = air_lumiere(np, 1.0 - 0.5 * abri) * ext;
		vec3 l_base = COUL_STATION * (AMB_TUNNEL * metro_luminosite + app) + COUL_PHARE * ph.x;
		vec3 l_abri = COUL_STATION * abri * LUM_STATION * (0.2 + 0.6 * nuit);
		vec3 ce = alb * (l_air + l_base + l_abri);
		ce += air_reflets(np, vue, brillance) * ext * (1.0 - 0.7 * abri) + COUL_PHARE * ph.y * brillance * 0.6;
		ce = air_epaule(ce);
		vec3 em = COLOR.rgb * (max(UV2.y, 0.0) + max(-UV2.y, 0.0) * air_allumage());
		if (id == 8) {
			ce = UV2.y < 0.0 ? alb * l_air * 0.8 + em : em;
		} else {
			ce += em;
		}
		vec3 brume_c = brume_couleur * ext;
		ce = mix(brume_c, ce, exp(-brume_densite * dist * ext));
		ce = mix(ce, brume_c, smoothstep(distance_visible * 0.85, distance_visible * 1.05, dist) * ext);
		c = ce;
	}
	c *= exposition;
	// Tramage d'un demi-niveau sRGB : pas de bandes dans les dégradés sombres.
	float bruit_ecran = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	c += (bruit_ecran - 0.5) * 0.0075 * sqrt(max(c, vec3(0.0)));
	ALBEDO = max(c, vec3(0.0));
}
