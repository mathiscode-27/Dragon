extends Spatial

# VRAIE HERBE : des milliers de touffes d'herbe (3 brins chacune) qui se balancent au vent, plient sous tes pas,
# et se posent toutes seules sur le sol (peu importe le relief). Elles apparaissent autour de la caméra et
# s'effacent en douceur au loin : aucun lag si tu gardes les réglages par défaut.
#
# Installation : ajoute un nœud "Spatial" dans beurk.tscn, nomme-le "Herbe" et attache ce script. C'est tout.
#   (ou AutoLoad : Projet > Paramètres du projet > AutoLoad > Herbe.gd)
# Le sol doit avoir une collision (StaticBody / terrain avec CollisionShape), comme pour que le joueur marche dessus.
#
# Réglages utiles :
#   densite       : touffes par m² (2 = beau, 1 = PC faible, 3 = très dense)
#   rayon         : distance jusqu'où l'herbe est visible (m)
#   masque_sol    : calques physiques du sol (par défaut tous)
#   niveau_eau    : pas d'herbe sous cette hauteur (plage / mer) — mets la hauteur de ta mer + 0.3
#   groupe_sans_herbe : mets un nœud (chemin, maison...) dans ce groupe pour qu'il n'ait pas d'herbe dessus

export var actif = true
export var densite = 2.0
export var rayon = 55.0
export var taille_zone = 14.0              # taille d'un carré d'herbe (m)
export var hauteur_brin = 0.75             # hauteur moyenne (m)
export var largeur_brin = 0.07
export var variation_taille = 0.45
export var pente_max_deg = 38.0            # pas d'herbe sur les pentes plus raides
export var niveau_eau = 0.35
export(int, LAYERS_3D_PHYSICS) var masque_sol = 0xFFFFF
export var groupe_sans_herbe = "sans_herbe"
export var couleur_base = Color(0.07, 0.20, 0.04)
export var couleur_pointe = Color(0.52, 0.72, 0.18)
export var couleur_seche = Color(0.55, 0.50, 0.20)     # quelques touffes plus sèches
export var vent_force = 0.22
export var vent_vitesse = 1.6
export var plier_sous_les_pas = true
export var cible_nom = "player"            # groupe du joueur (il écrase l'herbe autour de lui)
export var zones_par_image = 1             # combien de carrés sont créés par image (1 = très doux)

# --- textures Grass001 (cherchées dans le projet ; on essaie ces noms dans l'ordre) ---
export var textures_couleur = PoolStringArray(["res://Grass001_1K-JPG_Color.jpg", "res://grass001_albedo_bump.png"])
export var textures_normale = PoolStringArray(["res://Grass001_1K-JPG_NormalGL.jpg", "res://grass001_normal_roughness.png"])
# --- sol : le terrain est repeint avec Grass001 en relief (normal map, deux échelles pour éviter les motifs répétés, falaises
#     raides en roche). Met tes meshes de terrain dans le groupe "sol_herbe" (Nœud > onglet Groupes), ou donne leur chemin ici.
export var habiller_le_sol = true
export(Array, NodePath) var chemins_sol = []
export var metres_par_motif = 3.0          # taille (m) d'une répétition de la texture sur le sol
export var relief_sol = 1.1                # force de la normal map (0 = lisse)
export var couleur_roche = Color(0.34, 0.31, 0.27)
export var pente_roche_deg = 38.0          # au-delà, le sol devient de la roche

const SHADER = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_opaque;
uniform vec4 base : hint_color = vec4(0.07, 0.2, 0.04, 1.0);
uniform vec4 pointe : hint_color = vec4(0.52, 0.72, 0.18, 1.0);
uniform vec4 seche : hint_color = vec4(0.55, 0.5, 0.2, 1.0);
uniform float vent_force = 0.22;
uniform float vent_vitesse = 1.6;
uniform float fondu_debut = 35.0;
uniform float fondu_fin = 55.0;
uniform vec3 joueur = vec3(0.0, -9999.0, 0.0);
uniform float plie = 1.0;
uniform sampler2D tex : hint_albedo;
uniform float tex_echelle = 0.11;
varying vec3 v_monde;
varying float v_haut;
varying float v_seche;

void vertex() {
	vec4 wp4 = WORLD_MATRIX * vec4(VERTEX, 1.0);
	v_monde = wp4.xyz;
	vec3 racine = (WORLD_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = UV.y;
	v_haut = h;
	v_seche = COLOR.a;
	float t = TIME * vent_vitesse;
	// rafales : grandes ondes qui traversent le terrain + petit frémissement propre à chaque touffe
	float rafale = sin(racine.x * 0.18 + racine.z * 0.11 + t) * 0.6 + sin(racine.x * 0.47 - racine.z * 0.33 + t * 1.7) * 0.4;
	float fremis = sin(t * 3.1 + racine.x * 5.0 + racine.z * 3.0) * 0.12;
	vec2 vent = vec2(0.85, 0.5) * (rafale + 0.5) * vent_force + vec2(fremis * vent_force);
	float courbe = h * h;
	vec3 dep = vec3(vent.x, 0.0, vent.y) * courbe * 1.4;
	// le joueur écrase l'herbe autour de lui
	vec3 d = racine - joueur;
	d.y = 0.0;
	float dist = length(d);
	float p = (1.0 - smoothstep(0.0, 1.6, dist)) * plie;
	vec3 loin = d / max(dist, 0.001);
	dep += loin * p * courbe * 1.2;
	dep.y -= p * courbe * 0.5;
	// disparition progressive au loin : la touffe rétrécit jusqu'à disparaître
	float dc = length(racine - CAMERA_MATRIX[3].xyz);
	float fondu = 1.0 - smoothstep(fondu_debut, fondu_fin, dc);
	// le monde est en repère local de l'instance : on passe par la matrice inverse
	vec3 dep_local = (inverse(mat3(WORLD_MATRIX)) * dep);
	VERTEX = VERTEX * fondu + dep_local;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.45));      // brins arrondis : on garde une partie de la normale pour le volume
}

void fragment() {
	// la texture Grass001 donne les grandes taches de teinte (vert vif, vert sombre, brins jaunes)
	vec3 t = texture(tex, v_monde.xz * tex_echelle).rgb;
	vec3 t2 = texture(tex, v_monde.zx * tex_echelle * 0.37 + vec2(0.3)).rgb;
	vec3 teinte = mix(t, t2, 0.5);
	vec3 pointe_t = mix(pointe.rgb, teinte * 2.2, 0.4);
	vec3 base_t = mix(base.rgb, teinte * 0.35, 0.5);
	vec3 c = mix(base_t, pointe_t, smoothstep(0.0, 1.0, v_haut));
	c = mix(c, seche.rgb * (0.4 + 0.6 * v_haut), v_seche * 0.8);
	c *= COLOR.rgb;
	// ombre propre au pied des brins (les brins se font de l'ombre entre eux) => volume
	c *= mix(0.30, 1.0, smoothstep(0.0, 0.55, v_haut));
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.06;
	// lumière qui traverse les brins (translucidité)
	TRANSMISSION = c * 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
"""

var materiel
var zones = {}                 # Vector2 (cellule) -> MultiMeshInstance
var file_attente = []
var mesh_touffe
var cible = null
var cam = null
var cellule_prec = Vector2(99999, 99999)
var rng = RandomNumberGenerator.new()

func _ready():
	rng.randomize()
	var sh = Shader.new()
	sh.code = SHADER
	materiel = ShaderMaterial.new()
	materiel.shader = sh
	materiel.set_shader_param("base", couleur_base)
	materiel.set_shader_param("pointe", couleur_pointe)
	materiel.set_shader_param("seche", couleur_seche)
	materiel.set_shader_param("vent_force", vent_force)
	materiel.set_shader_param("vent_vitesse", vent_vitesse)
	materiel.set_shader_param("fondu_debut", rayon * 0.62)
	materiel.set_shader_param("fondu_fin", rayon * 0.95)
	materiel.set_shader_param("plie", 1.0 if plier_sous_les_pas else 0.0)
	var tc = charger_tex(textures_couleur)
	if tc != null:
		materiel.set_shader_param("tex", tc)
	mesh_touffe = creer_touffe()
	set_as_toplevel(true)
	global_transform = Transform()
	if habiller_le_sol:
		call_deferred("habiller_sol", tc)

func charger_tex(liste):
	for chemin in liste:
		if ResourceLoader.exists(chemin):
			var r = load(chemin)
			if r is Texture:
				return r
		var f = File.new()
		if f.file_exists(chemin):                  # image non importée (test dans l'éditeur)
			var img = Image.new()
			if img.load(chemin) == OK:
				img.generate_mipmaps()
				var t = ImageTexture.new()
				t.create_from_image(img, Texture.FLAGS_DEFAULT)
				return t
	return null

const SHADER_SOL = """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D couleur : hint_albedo;
uniform sampler2D normale : hint_normal;
uniform float echelle = 0.33;
uniform float relief = 1.1;
uniform vec4 roche : hint_color = vec4(0.34, 0.31, 0.27, 1.0);
uniform float pente_min = 0.78;
uniform vec4 teinte_loin : hint_color = vec4(0.22, 0.38, 0.10, 1.0);
varying vec3 wn;
varying vec3 wp;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wn = normalize((WORLD_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv1 = wp.xz * echelle;
	vec2 uv2 = vec2(wp.z, -wp.x) * echelle * 0.23 + vec2(0.37, 0.11);   // 2e échelle, tournée : casse la répétition
	vec3 c1 = texture(couleur, uv1).rgb;
	vec3 c2 = texture(couleur, uv2).rgb;
	float m = n2(wp.xz * 0.045);
	vec3 col = mix(c1, c2, 0.35 + 0.3 * m);
	// grandes taches : herbe plus sèche / plus riche
	float taches = n2(wp.xz * 0.013 + 7.0) * 0.6 + n2(wp.xz * 0.09) * 0.4;
	col *= mix(vec3(0.75, 0.82, 0.55), vec3(1.15, 1.1, 0.95), taches) * 1.7;
	// relief : normal map projetée à plat sur le sol (deux échelles mélangées)
	vec3 nt1 = texture(normale, uv1).xyz * 2.0 - 1.0;
	vec3 nt2 = texture(normale, uv2).xyz * 2.0 - 1.0;
	vec3 nt = normalize(mix(nt1, nt2, 0.35 + 0.3 * m));
	vec3 nw = normalize(wn + vec3(nt.x, 0.0, -nt.y) * relief * 0.9);
	// falaises : sur les pentes raides, la roche apparait
	float pente = smoothstep(pente_min - 0.08, pente_min + 0.06, wn.y);
	float grain = n2(wp.xz * 0.7 + wp.y * 0.5) * 0.5 + n2(wp.xz * 2.3 + wp.y) * 0.5;
	vec3 r = roche.rgb * (0.65 + 0.7 * grain);
	// de loin, la texture se fond dans une teinte moyenne (pas de motif visible)
	float dist = length(VERTEX);
	col = mix(col, teinte_loin.rgb * (0.8 + 0.4 * taches), smoothstep(40.0, 160.0, dist) * 0.55);
	ALBEDO = mix(r, col, pente);
	ROUGHNESS = mix(0.95, 0.85, pente);
	SPECULAR = 0.12;
	NORMAL = normalize((INV_CAMERA_MATRIX * vec4(mix(wn, nw, pente), 0.0)).xyz);
}
"""
var materiel_sol = null

func habiller_sol(tc):
	if tc == null:
		return
	var sh = Shader.new()
	sh.code = SHADER_SOL
	materiel_sol = ShaderMaterial.new()
	materiel_sol.shader = sh
	materiel_sol.set_shader_param("couleur", tc)
	var tn = charger_tex(textures_normale)
	if tn != null:
		materiel_sol.set_shader_param("normale", tn)
	materiel_sol.set_shader_param("echelle", 1.0 / max(metres_par_motif, 0.1))
	materiel_sol.set_shader_param("relief", relief_sol)
	materiel_sol.set_shader_param("roche", couleur_roche)
	materiel_sol.set_shader_param("pente_min", cos(deg2rad(pente_roche_deg)))
	var cibles = get_tree().get_nodes_in_group("sol_herbe")
	for np in chemins_sol:
		var n = get_node_or_null(np)
		if n != null:
			cibles.append(n)
	for n in cibles:
		if n is MeshInstance:
			n.material_override = materiel_sol

# Une touffe = 3 brins courbes, de taille et d'orientation différentes. UV.y = hauteur (0 au pied, 1 à la pointe).
func creer_touffe():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brins = [
		[0.0, Vector2(0.0, 0.0), 1.0, 0.0],
		[2.1, Vector2(0.10, -0.06), 0.8, 0.12],
		[4.2, Vector2(-0.09, 0.07), 0.9, -0.1],
		[1.0, Vector2(0.05, 0.12), 0.65, 0.2]
	]
	var seg = 4
	for b in brins:
		var yaw = b[0]
		var dec = b[1]
		var ech = b[2]
		var pli = b[3]
		var droite = Vector3(cos(yaw), 0, sin(yaw))
		var avant = Vector3(-sin(yaw), 0, cos(yaw))
		var pts = []
		for i in range(seg + 1):
			var h = float(i) / seg
			var larg = largeur_brin * (1.0 - h * h * 0.95) * (1.0 + (1.0 - h) * 0.4)
			var courbe = (h * h) * (0.28 + pli)
			var c = Vector3(dec.x, h * hauteur_brin * ech, dec.y) + avant * courbe * hauteur_brin * ech
			pts.append([c - droite * larg, c + droite * larg, h])
		for i in range(seg):
			var a = pts[i]
			var bq = pts[i + 1]
			var n = Vector3.UP
			# deux triangles par segment
			for v in [[a[0], a[2], 0.0], [a[1], a[2], 1.0], [bq[0], bq[2], 0.0], [a[1], a[2], 1.0], [bq[1], bq[2], 1.0], [bq[0], bq[2], 0.0]]:
				st.add_normal(n)
				st.add_uv(Vector2(v[2], v[1]))
				st.add_vertex(v[0])
	return st.commit()

func _process(_delta):
	if not actif:
		return
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera()
		if cam == null:
			return
	if cible == null or not is_instance_valid(cible):
		var l = get_tree().get_nodes_in_group(cible_nom)
		cible = l[0] if l.size() > 0 else null
	var centre = cam.global_transform.origin
	if cible != null:
		materiel.set_shader_param("joueur", cible.global_transform.origin)
	var cel = Vector2(floor(centre.x / taille_zone), floor(centre.z / taille_zone))
	if cel != cellule_prec:
		cellule_prec = cel
		planifier(cel)
	var n = 0
	while file_attente.size() > 0 and n < zones_par_image:
		var c = file_attente.pop_front()
		if not zones.has(c):
			creer_zone(c, centre.y)
		n += 1

func planifier(cel):
	var r = int(ceil(rayon / taille_zone))
	var voulues = []
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var c = cel + Vector2(dx, dz)
			var centre_c = (c + Vector2(0.5, 0.5)) * taille_zone
			var pc = Vector2(cam.global_transform.origin.x, cam.global_transform.origin.z)
			if centre_c.distance_to(pc) <= rayon + taille_zone * 0.7:
				voulues.append(c)
	# les plus proches d'abord
	voulues.sort_custom(self, "_tri_dist")
	for c in voulues:
		if not zones.has(c) and not file_attente.has(c):
			file_attente.append(c)
	# on retire les zones trop loin
	for c in zones.keys():
		if not (c in voulues):
			zones[c].queue_free()
			zones.erase(c)

func _tri_dist(a, b):
	var p = Vector2(floor(cam.global_transform.origin.x / taille_zone) + 0.5, floor(cam.global_transform.origin.z / taille_zone) + 0.5)
	return a.distance_to(p - Vector2(0.5, 0.5)) < b.distance_to(p - Vector2(0.5, 0.5))

# hauteur du sol sur une grille de 9x9 (81 rayons) ; l'herbe est ensuite placée par interpolation
func creer_zone(c, y_ref):
	var espace = get_world().direct_space_state
	var x0 = c.x * taille_zone
	var z0 = c.y * taille_zone
	var n = 9
	var haut = []
	var ok = []
	var pas = taille_zone / float(n - 1)
	var cos_pente = cos(deg2rad(pente_max_deg))
	var exclus = []
	for i in range(n):
		for j in range(n):
			var x = x0 + i * pas
			var z = z0 + j * pas
			var res = espace.intersect_ray(Vector3(x, y_ref + 120.0, z), Vector3(x, y_ref - 260.0, z), exclus, masque_sol)
			var bon = false
			var yy = 0.0
			if not res.empty():
				yy = res.position.y
				var col = res.collider
				bon = res.normal.y >= cos_pente and yy > niveau_eau
				if col != null and (col.is_in_group("player") or col.is_in_group("dragon") or col.is_in_group("ennemis") or col.is_in_group(groupe_sans_herbe)):
					bon = false
			haut.append(yy)
			ok.append(bon)
	var nb = int(densite * taille_zone * taille_zone)
	var transforms = []
	var couleurs = []
	for k in range(nb):
		var fx = rng.randf() * (n - 1.001)
		var fz = rng.randf() * (n - 1.001)
		var i = int(fx)
		var j = int(fz)
		# les 4 coins de la cellule doivent être de l'herbe
		if not (ok[i * n + j] and ok[(i + 1) * n + j] and ok[i * n + j + 1] and ok[(i + 1) * n + j + 1]):
			continue
		var u = fx - i
		var v = fz - j
		var y = lerp(lerp(haut[i * n + j], haut[(i + 1) * n + j], u), lerp(haut[i * n + j + 1], haut[(i + 1) * n + j + 1], u), v)
		var s = hauteur_brin * 0.0 + 1.0 + (rng.randf() - 0.5) * 2.0 * variation_taille
		var b = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * (0.8 + rng.randf() * 0.5), s, s * (0.8 + rng.randf() * 0.5)))
		transforms.append(Transform(b, Vector3(x0 + fx * pas, y - 0.03, z0 + fz * pas)))
		var teinte = 0.8 + rng.randf() * 0.35
		couleurs.append(Color(teinte, teinte, teinte * (0.9 + rng.randf() * 0.2), 1.0 if rng.randf() > 0.12 else 1.0))
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.color_format = MultiMesh.COLOR_FLOAT
	mm.mesh = mesh_touffe
	mm.instance_count = transforms.size()
	for k in range(transforms.size()):
		mm.set_instance_transform(k, transforms[k])
		var col2 = couleurs[k]
		# alpha = part de « sec » : quelques touffes jaunies
		col2.a = 1.0 if rng.randf() < 0.1 else 0.0
		mm.set_instance_color(k, col2)
	var mi = MultiMeshInstance.new()
	mi.multimesh = mm
	mi.material_override = materiel
	mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	add_child(mi)
	zones[c] = mi
