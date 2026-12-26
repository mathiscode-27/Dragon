extends Node

# CIEL + SOLEIL + NUAGES + BROUILLARD
# Installation : ajoute un nœud "Node" dans beurk.tscn, nomme-le "Ciel" et attache ce script (ou AutoLoad). C'est tout.
#   - Si ta scène a déjà un WorldEnvironment / une DirectionalLight, ils sont réutilisés (sinon ils sont créés).
#   - Le brouillard cache l'horizon : le terrain lointain se fond dans la brume au lieu de s'arrêter net.
#
# Réglages utiles :
#   brouillard_debut / brouillard_fin : distances (m) où la brume commence / où tout est noyé (petit = horizon plus proche)
#   couverture : 0 = ciel dégagé, 1 = très nuageux          heure : 0-24 (12 = soleil haut)

export var heure = 15.0                          # position du soleil (7 = lever, 12 = midi, 18 = coucher)
export var orientation_soleil_deg = 40.0         # d'où vient le soleil (cap)
export var couverture = 0.52
export var vitesse_nuages = 0.012
export var brouillard_actif = true
export var brouillard_debut = 70.0
export var brouillard_fin = 520.0
export var densite_brouillard_hauteur = 0.0      # > 0 : brume plus épaisse dans les creux (0 = désactivé)
export var couleur_zenith = Color(0.16, 0.38, 0.78)
export var couleur_horizon = Color(0.70, 0.82, 0.93)
export var couleur_soleil = Color(1.0, 0.93, 0.78)
export var ombres_soleil = true
export var distance_ombres = 120.0               # plus petit = plus rapide sur un vieux PC
export var energie_soleil = 1.15
export var lumiere_ambiante = 0.55
export var exposition = 1.0

const SHADER_CIEL = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 soleil = vec3(0.4, 0.6, 0.5);
uniform vec4 zenith : hint_color = vec4(0.16, 0.38, 0.78, 1.0);
uniform vec4 horizon : hint_color = vec4(0.7, 0.82, 0.93, 1.0);
uniform vec4 col_soleil : hint_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float couverture = 0.5;
uniform float decalage = 0.0;
uniform float exposition = 1.0;
varying vec3 dir_monde;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * n2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s;
}
float nuage(vec2 p, float cov) {
	float f = fbm(p);
	return smoothstep(1.0 - cov - 0.06, 1.0 - cov + 0.30, f);
}

void vertex() {
	// plein écran, collé au fond : ne cache jamais le décor
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0, 1.0);
	vec3 vd = normalize(v.xyz / v.w);
	vec3 d = normalize((CAMERA_MATRIX * vec4(vd, 0.0)).xyz);
	float haut = clamp(d.y, -1.0, 1.0);
	vec3 s = normalize(soleil);
	float cs = max(dot(d, s), 0.0);

	// dégradé : horizon clair -> zénith profond
	float t = pow(clamp(haut, 0.0, 1.0), 0.45);
	vec3 ciel = mix(horizon.rgb, zenith.rgb, t);
	// lueur autour du soleil + disque
	ciel += col_soleil.rgb * (pow(cs, 8.0) * 0.18 + pow(cs, 90.0) * 0.55);
	ciel = mix(ciel, col_soleil.rgb * 6.0, smoothstep(0.9993, 0.9997, cs));

	// nuages : on projette le ciel sur un plan haut ; plus on regarde bas, plus ils se tassent vers l'horizon
	float a = clamp(haut, 0.0, 1.0);
	if (haut > 0.012) {
		vec2 p = d.xz / (haut + 0.12) * 1.15 + vec2(decalage, decalage * 0.45);
		float c1 = nuage(p, couverture);
		float c2 = nuage(p * 1.9 + vec2(5.0, 2.0), couverture * 0.8) * 0.6;
		float dens = clamp(c1 + c2 * (1.0 - c1), 0.0, 1.0);
		// éclairage : on regarde si le nuage est plus dense du côté du soleil (=> face sombre) ou non (=> face éclairée)
		vec2 vers_soleil = normalize(s.xz + vec2(0.0001)) * 0.07;
		float dens_s = nuage(p + vers_soleil, couverture);
		float ombre = clamp((dens_s - c1) * 2.2 + 0.25, 0.0, 1.0);
		vec3 clair = mix(vec3(1.0), col_soleil.rgb, 0.45) * 1.05;
		vec3 sombre = mix(horizon.rgb, zenith.rgb, 0.35) * 0.62 + vec3(0.12);
		vec3 col_n = mix(clair, sombre, ombre * 0.85);
		col_n += col_soleil.rgb * pow(cs, 14.0) * 0.35 * (1.0 - dens * 0.5);       // bord argenté près du soleil
		// les nuages lointains se fondent dans la brume de l'horizon
		float fondu = smoothstep(0.012, 0.22, haut);
		ciel = mix(ciel, mix(ciel, col_n, 1.0), dens * fondu * 0.96);
	}
	// sous l'horizon : la brume
	if (haut < 0.0) {
		ciel = mix(horizon.rgb, horizon.rgb * 0.82, clamp(-haut * 3.0, 0.0, 1.0));
	}
	ALBEDO = ciel * exposition;
}
"""

var env
var soleil = null
var quad = null
var mat_ciel = null
var decalage = 0.0
var t_maj = 0.0

func direction_soleil():
	var elev = deg2rad(clamp(sin((heure - 6.0) / 12.0 * PI), -0.2, 1.0) * 62.0 + 8.0)
	var cap = deg2rad(orientation_soleil_deg)
	return Vector3(cos(elev) * sin(cap), sin(elev), cos(elev) * cos(cap)).normalized()

func _ready():
	var racine = get_tree().current_scene if get_tree().current_scene != null else self
	# ---- environnement ----
	var we = trouver_type(get_tree().root, "WorldEnvironment")
	if we == null:
		we = WorldEnvironment.new()
		we.name = "EnvCiel"
		add_child(we)
	env = we.environment
	if env == null:
		env = Environment.new()
		we.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = couleur_horizon
	env.ambient_light_color = couleur_horizon.linear_interpolate(couleur_zenith, 0.55)
	env.ambient_light_energy = lumiere_ambiante
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = exposition
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	maj_brouillard()
	# ---- soleil ----
	soleil = trouver_type(get_tree().root, "DirectionalLight")
	if soleil == null:
		soleil = DirectionalLight.new()
		soleil.name = "Soleil"
		add_child(soleil)
	soleil.light_color = couleur_soleil
	soleil.light_energy = energie_soleil
	soleil.shadow_enabled = ombres_soleil
	soleil.directional_shadow_mode = DirectionalLight.SHADOW_PARALLEL_2_SPLITS
	soleil.directional_shadow_max_distance = distance_ombres
	soleil.shadow_bias = 0.06
	soleil.directional_shadow_normal_bias = 0.8
	# ---- ciel (grand écran collé au fond) ----
	var sh = Shader.new()
	sh.code = SHADER_CIEL
	mat_ciel = ShaderMaterial.new()
	mat_ciel.shader = sh
	mat_ciel.render_priority = -128
	quad = MeshInstance.new()
	var qm = QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	quad.material_override = mat_ciel
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	maj_ciel()

func trouver_type(n, type):
	if n.is_class(type):
		return n
	for c in n.get_children():
		var r = trouver_type(c, type)
		if r != null:
			return r
	return null

func maj_brouillard():
	env.fog_enabled = brouillard_actif
	env.fog_color = couleur_horizon
	env.fog_sun_color = couleur_soleil
	env.fog_sun_amount = 0.25
	env.fog_depth_enabled = true
	env.fog_depth_begin = brouillard_debut
	env.fog_depth_end = brouillard_fin
	env.fog_depth_curve = 1.6
	env.fog_transmit_enabled = false
	env.fog_height_enabled = densite_brouillard_hauteur > 0.0
	if densite_brouillard_hauteur > 0.0:
		env.fog_height_min = 0.0
		env.fog_height_max = 60.0
		env.fog_height_curve = 1.0

func maj_ciel():
	var s = direction_soleil()
	mat_ciel.set_shader_param("soleil", s)
	mat_ciel.set_shader_param("zenith", couleur_zenith)
	mat_ciel.set_shader_param("horizon", couleur_horizon)
	mat_ciel.set_shader_param("col_soleil", couleur_soleil)
	mat_ciel.set_shader_param("couverture", couverture)
	mat_ciel.set_shader_param("exposition", 1.0)
	if soleil != null:
		var from = Transform(Basis(), Vector3.ZERO)
		soleil.global_transform = Transform(Basis(), soleil.global_transform.origin).looking_at(soleil.global_transform.origin - s, Vector3.UP if abs(s.y) < 0.99 else Vector3.RIGHT)

func _process(delta):
	decalage += delta * vitesse_nuages
	if mat_ciel != null:
		mat_ciel.set_shader_param("decalage", decalage)
	t_maj += delta
	if t_maj > 1.0:
		t_maj = 0.0
		maj_ciel()
	# l'écran du ciel suit la caméra (pour ne jamais être coupé ni brumeux)
	var cam = get_viewport().get_camera()
	if cam != null and quad != null:
		quad.global_transform = Transform(Basis(), cam.global_transform.origin)
