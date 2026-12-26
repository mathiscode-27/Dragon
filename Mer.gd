extends Spatial

# MER réaliste : vagues, reflets du ciel, couleur selon la profondeur, écume sur les rives et les crêtes.
# Utilisation :
#   1. Ajoute un nœud "Spatial" dans ta scène, nomme-le "Mer", attache ce script.
#   2. Aucune image nécessaire : les textures de vagues et d'écume sont générées par le script
#      (si tu mets mer_normal.png / mer_ecume.png à la racine du projet, elles sont utilisées à la place).
#   3. La hauteur de la mer est "niveau" (0 par défaut = water_level du Player). La mer suit la caméra toute seule.
#   Peut aussi être ajouté en AutoLoad (Projet > Paramètres du projet > AutoLoad) : alors il n'y a rien à placer.
# Pour de beaux reflets : un WorldEnvironment avec un ciel (ProceduralSky) + une lumière directionnelle (soleil).

export(String, FILE, "*.png,*.jpg") var texture_normale = "res://mer_normal.png"   # facultatif
export(String, FILE, "*.png,*.jpg") var texture_ecume = "res://mer_ecume.png"

export var niveau = 0.0                     # hauteur de la mer (m)
export var taille = 1200.0                  # largeur de la mer détaillée autour de la caméra (m)
export var subdivisions = 200               # finesse du maillage (200 = bon compromis ; 120 sur PC faible)
export var horizon_actif = true             # grand plan d'eau plat jusqu'à l'horizon
export(int, 0, 1) var qualite = 1           # 0 = léger (sans profondeur ni écume des rives), 1 = complet

export var hauteur_vagues = 0.5             # 0 = mer calme, 2 = grosse houle
export var vitesse = 1.0
export var couleur_claire = Color(0.0, 0.40, 0.52)      # eau peu profonde
export var couleur_profonde = Color(0.0, 0.035, 0.11)    # eau profonde
export var couleur_ciel_reflet = Color(0.55, 0.72, 0.95) # teinte du reflet du ciel
export(float, 0, 2) var reflet_ciel = 0.22
export var profondeur_visible = 5.0         # distance (m) au bout de laquelle l'eau devient sombre
export(float, 0, 2) var force_ecume = 1.0
export(float, 0, 2) var force_details = 0.55 # intensité des petites vaguelettes
export var suivre_camera = true

# 4 ondes (direction x, direction z, raideur, longueur d'onde en m)
const ONDES = [Plane(1.0, 0.2, 0.16, 95.0), Plane(0.6, 0.9, 0.14, 57.0), Plane(-0.4, 0.8, 0.12, 34.0), Plane(0.9, -0.5, 0.09, 22.0)]

const SHADER = """
shader_type spatial;
render_mode depth_draw_always, specular_schlick_ggx;

uniform sampler2D normale : hint_normal;
uniform sampler2D ecume_tex;
uniform vec4 claire : hint_color = vec4(0.10, 0.52, 0.55, 1.0);
uniform vec4 profonde : hint_color = vec4(0.01, 0.08, 0.16, 1.0);
uniform vec4 ciel : hint_color = vec4(0.55, 0.72, 0.95, 1.0);
uniform float reflet_ciel = 0.8;
uniform float hauteur = 1.0;
uniform float vitesse = 1.0;
uniform float profondeur_visible = 5.0;
uniform float force_ecume = 1.0;
uniform float force_details = 0.8;
uniform float fondu_debut = 350.0;
uniform float fondu_fin = 570.0;
uniform vec4 o0 = vec4(1.0, 0.2, 0.16, 95.0);
uniform vec4 o1 = vec4(0.6, 0.9, 0.14, 57.0);
uniform vec4 o2 = vec4(-0.4, 0.8, 0.12, 34.0);
uniform vec4 o3 = vec4(0.9, -0.5, 0.09, 22.0);

varying vec3 w_pos;
varying vec3 w_norm;
varying float w_crete;

void onde(vec4 o, vec2 p, float t, inout vec3 dep, inout vec2 pente, inout float haut_max) {
	vec2 d = normalize(o.xy);
	float k = 6.2831853 / o.w;
	float c = sqrt(9.8 / k);
	float f = k * (dot(d, p) - c * t);
	float a = o.z / k;
	dep.x += d.x * a * cos(f);
	dep.z += d.y * a * cos(f);
	dep.y += a * sin(f) * hauteur;
	pente += d * (o.z * cos(f)) * hauteur;
	haut_max += a * hauteur;
}

void vertex() {
	vec3 wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * vitesse;
	vec3 dep = vec3(0.0);
	vec2 pente = vec2(0.0);
	float hm = 0.0;
	onde(o0, wp.xz, t, dep, pente, hm);
	onde(o1, wp.xz, t, dep, pente, hm);
	onde(o2, wp.xz, t, dep, pente, hm);
	onde(o3, wp.xz, t, dep, pente, hm);
	// les vagues s'aplatissent vers le bord du maillage pour se raccorder au plan d'eau de l'horizon
	float dc = length(wp.xz - CAMERA_MATRIX[3].xz);
	float att = 1.0 - smoothstep(fondu_debut, fondu_fin, dc);
	dep *= att;
	pente *= att;
	VERTEX += dep;
	w_pos = wp + dep;
	w_norm = normalize(vec3(-pente.x, 1.0, -pente.y));
	w_crete = clamp(dep.y / max(hm * att, 0.001) * 0.5 + 0.5, 0.0, 1.0);
}

void fragment() {
	float t = TIME * vitesse;
	float dist = length(VERTEX);
	vec2 uv1 = w_pos.xz * 0.045 + vec2(t * 0.015, t * 0.010);
	vec2 uv2 = w_pos.xz * 0.12 + vec2(-t * 0.020, t * 0.016);
	vec3 a = texture(normale, uv1).xyz * 2.0 - 1.0;
	vec3 b = texture(normale, uv2).xyz * 2.0 - 1.0;
	float fondu = 1.0 - smoothstep(120.0, 700.0, dist) * 0.85;
	vec2 det = (a.xy + b.xy * 0.7) * force_details * fondu;
	vec3 nw = normalize(vec3(w_norm.x + det.x, w_norm.y, w_norm.z + det.y));
	NORMAL = normalize((INV_CAMERA_MATRIX * vec4(nw, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);

	float f = 1.0;
	float rive = 0.0;
	//PROFONDEUR//

	vec3 col = mix(claire.rgb, profonde.rgb, f);
	col += claire.rgb * w_crete * w_crete * 0.10;       // transparence des crêtes éclairées par le soleil

	float e1 = texture(ecume_tex, w_pos.xz * 0.09 + vec2(t * 0.020, -t * 0.015)).r;
	float e2 = texture(ecume_tex, w_pos.xz * 0.23 - vec2(t * 0.030, t * 0.010)).r;
	float bruit = e1 * e2;
	float e_rive = rive * smoothstep(0.08, 0.55, bruit + rive * 0.5);
	float e_crete = smoothstep(0.90, 1.0, w_crete) * smoothstep(0.55, 0.85, bruit) * 0.7;
	float ecume = clamp((e_rive + e_crete) * force_ecume, 0.0, 1.0);

	ALBEDO = mix(col, vec3(0.95, 0.97, 1.0), ecume);
	ROUGHNESS = mix(0.10, 0.85, ecume);
	SPECULAR = 0.45;
	METALLIC = 0.0;
	EMISSION = fres * ciel.rgb * reflet_ciel * (1.0 - ecume) + col * 0.05;
	ALPHA = max(clamp(0.12 + f * 0.88, 0.0, 1.0), ecume);
	//ALPHA_FIXE//
}
"""

const BLOC_PROFONDEUR = """
	float d = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
	vec4 vw = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vw.xyz /= vw.w;
	float prof = max(-vw.z + VERTEX.z, 0.0);
	f = 1.0 - exp(-prof / profondeur_visible);
	rive = 1.0 - smoothstep(0.0, 2.2, prof);
"""

var eau
var horizon
var materiel
var materiel_horizon

func _ready():
	add_to_group("mer")
	var code = SHADER
	if qualite >= 1:
		code = code.replace("//PROFONDEUR//", BLOC_PROFONDEUR)
	else:
		code = code.replace("//PROFONDEUR//", "f = 0.6;")
		code = code.replace("//ALPHA_FIXE//", "ALPHA = max(0.93, ecume);")
	materiel = _faire_materiel(code, hauteur_vagues)
	var m = PlaneMesh.new()
	m.size = Vector2(taille, taille)
	m.subdivide_width = subdivisions
	m.subdivide_depth = subdivisions
	eau = MeshInstance.new()
	eau.mesh = m
	eau.material_override = materiel
	eau.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	eau.extra_cull_margin = 10.0
	add_child(eau)
	eau.set_as_toplevel(true)

	if horizon_actif:
		materiel_horizon = _faire_materiel(code, 0.0)
		var h = PlaneMesh.new()
		h.size = Vector2(taille * 30.0, taille * 30.0)
		h.subdivide_width = 3
		h.subdivide_depth = 3
		horizon = MeshInstance.new()
		horizon.mesh = h
		horizon.material_override = materiel_horizon
		horizon.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		horizon.extra_cull_margin = 1000.0
		add_child(horizon)
		horizon.set_as_toplevel(true)
	_suivre()

func _faire_materiel(code, h):
	var sh = Shader.new()
	sh.code = code
	var mat = ShaderMaterial.new()
	mat.shader = sh
	var nt = _charger(texture_normale)
	var et = _charger(texture_ecume)
	if nt == null:
		nt = _tex_normale_proc()
	if et == null:
		et = _tex_ecume_proc()
	if nt != null:
		mat.set_shader_param("normale", nt)
	if et != null:
		mat.set_shader_param("ecume_tex", et)
	mat.set_shader_param("claire", couleur_claire)
	mat.set_shader_param("profonde", couleur_profonde)
	mat.set_shader_param("ciel", couleur_ciel_reflet)
	mat.set_shader_param("reflet_ciel", reflet_ciel)
	mat.set_shader_param("hauteur", h)
	mat.set_shader_param("vitesse", vitesse)
	mat.set_shader_param("profondeur_visible", profondeur_visible)
	mat.set_shader_param("force_ecume", force_ecume)
	mat.set_shader_param("force_details", force_details)
	mat.set_shader_param("fondu_debut", taille * 0.29)
	mat.set_shader_param("fondu_fin", taille * 0.47)
	mat.set_shader_param("o0", ONDES[0])
	mat.set_shader_param("o1", ONDES[1])
	mat.set_shader_param("o2", ONDES[2])
	mat.set_shader_param("o3", ONDES[3])
	return mat

# Recrée la texture avec répétition + filtre + mipmaps : plus besoin de régler l'import à la main.
func _charger(chemin):
	if chemin != "" and ResourceLoader.exists(chemin):
		var tex = load(chemin)
		var img = tex.get_data()
		if img == null:
			return tex
		if img.is_compressed():
			img.decompress()
		var it = ImageTexture.new()
		it.create_from_image(img, Texture.FLAG_REPEAT | Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
		return it
	return null

func _process(_delta):
	_suivre()

# la mer suit la caméra (en restant calée sur la grille du maillage pour éviter que les sommets « glissent »)
func _suivre():
	if eau == null:
		return
	var centre = global_transform.origin
	if suivre_camera:
		var cam = get_viewport().get_camera()
		if cam != null:
			centre = cam.global_transform.origin
	var pas = taille / float(subdivisions)
	var x = round(centre.x / pas) * pas
	var z = round(centre.z / pas) * pas
	var y = niveau
	eau.global_transform = Transform(Basis(), Vector3(x, y, z))
	if horizon != null:
		horizon.global_transform = Transform(Basis(), Vector3(centre.x, y - 0.4, centre.z))

# hauteur de la mer à une position (utile pour un bateau qui flotte, des éclaboussures, etc.)
func hauteur_eau(x, z):
	var t = OS.get_ticks_msec() / 1000.0 * vitesse
	var y = 0.0
	for o in ONDES:
		var d = Vector2(o.x, o.y).normalized()
		var k = TAU / o.d
		var c = sqrt(9.8 / k)
		var f = k * (d.x * x + d.y * z - c * t)
		y += (o.z / k) * sin(f) * hauteur_vagues
	return niveau + y

# ---- textures générées par code (aucun fichier à fournir) ----
static func _bruit(graine, periode, oct):
	var n = OpenSimplexNoise.new()
	n.seed = graine
	n.octaves = oct
	n.period = periode
	n.persistence = 0.55
	return n

func _tex_normale_proc():
	var n = _bruit(11, 38.0, 4)
	var img = n.get_seamless_image(256)
	img.convert(Image.FORMAT_RGBA8)
	img.bumpmap_to_normalmap(7.0)
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_REPEAT | Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
	return t

func _tex_ecume_proc():
	var n = _bruit(5, 22.0, 4)
	var img = n.get_seamless_image(256)
	img.convert(Image.FORMAT_RGBA8)
	img.lock()
	for y in range(256):
		for x in range(256):
			var v = img.get_pixel(x, y).r
			v = clamp((v - 0.5) * 2.6 + 0.5, 0.0, 1.0)      # contraste : des plaques d'écume nettes
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_REPEAT | Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
	return t
