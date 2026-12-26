extends KinematicBody

# Krokmou : décollage, vol réaliste, vol stationnaire, rattrapage, boules de feu chargées
# Compatible avec Player.gd : groupe "dragon" + start / release / rescue / retour_depart
# Manette PS4 : voir texte_aide()

enum Etat { SOL, DECOLLAGE, VOL, ATTERRISSAGE_APPROCHE, ATTERRISSAGE, PLONGEON, CAPTURE, REMONTEE, ATTENTE, CHUTE }
var etat = Etat.SOL

# --- vol ---
export var vitesse_vol = 50.0
export var vitesse_boost = 100.0
export var vitesse_plongeon_max = 120.0
export var vitesse_atterrissage = 40.0
export var atterrissage_auto = true             # se pose tout seul au contact d'un sol plat (en plus du bouton L/Rond)
export var atterro_vitesse_max = 55.0           # au-dessus de cette vitesse il rebondit au lieu de se poser
export var atterro_descente_max = 22.0          # vitesse verticale max pour se poser
export var atterro_angle_max_deg = 40.0         # piqué max (sinon : choc, pas atterrissage)
export var atterro_pente_max_deg = 25.0         # pente maxi du sol pour se poser
export var vitesse_montee = 40.0
export var vitesse_tangage = 1.5
export var vitesse_virage = 1.9          # vitesse de virage à pleine inclinaison (rad/s) : plus grand = virage plus sec
export var gravite = 25.0
export var facteur_pente = 35.0          # ralentit en montant, accélère en piquant
export var vitesse_mini = 28.0           # en dessous, le nez tombe (décrochage)
export var retour_a_plat = 0.35          # remise à plat douce sans commande (0 = désactivé)
export var fov_base = 70.0
export var fov_boost = 84.0
export var inverser_tangage = false
export var lissage_commandes = 3.0       # plus grand = répond plus vite
export var roulis_max = 1.0              # inclinaison max dans les virages (rad)
export var reponse_roulis = 3.0
export var inverser_roulis = false       # mets true si Krokmou penche du mauvais côté
export var vitesse_marche = 3.5          # marche au sol (m/s)
export var vitesse_course = 7.0          # au sol avec Maj / L1 / L2
export var virage_sol = 1.8              # vitesse de rotation au sol (rad/s)
export var amplitude_pas_deg = 38.0      # amplitude des pattes dans l'animation de marche
export var inclinaison_stationnaire = 12.0   # nez légèrement relevé en vol sur place (degrés)

# --- modele et selle ---
export var orientation_modele_deg = 180.0
export var nom_os_selle = "spine_front"
export var siege_point = Vector3(0, 0.33, -0.12)
export var decalage_pilote = Vector3(0, -0.55, 0)
export var duree_glissade = 0.5

# --- animations de Harold ---
export var anim_assis = "sit"
export var anim_chute = "glide"

# --- rattrapage ---
export var distance_capture = 3.6
export var duree_capture = 1.4
export var duree_remontee = 2.0
export var angle_remontee_deg = 30.0
export var altitude_mini_auto = 30.0
export var vitesse_rattrapage_mini = 62.0   # rattrapage de Harold : vitesse de départ immédiate
export var vitesse_rattrapage_max = 170.0
# chute libre (R1 / touche C) : ailes repliées, vrille, vitesse qui augmente de plus en plus vite
export var vitesse_chute_max = 150.0
export var accel_chute_depart = 30.0
export var accel_chute_max = 120.0
export var temps_accel_chute = 2.2        # durée pour atteindre l'accélération maximale
export var vrille_chute = 0.0             # spirale : tour de cap autour de la verticale (rad/s) ; 0 = pas de spirale. Le dos reste toujours visible.
export var inclinaison_chute = 0.55       # inclinaison (rad) quand on va à gauche / droite
export var pli_ailes_deg = 55.0           # repli en éventail des ailes pendant la chute libre (balayage du bras en °, 0 = pas de repli)
export var derive_chute = 22.0            # déplacement latéral gauche/droite pendant la chute (m/s)
export var virage_chute = 1.4             # virage gauche/droite pendant la chute (rad/s)
export var angle_chute_deg = 62.0         # nez vers le bas
export var ouverture_auto = true         # true = déplie les ailes tout seul avant le sol. false = si tu ne réappuies pas sur C / R1, Krokmou s'écrase
export var hauteur_respawn = 120.0        # après un crash : retour en l'air à cette hauteur (m) au-dessus de l'endroit du crash
export var niveau_eau = 0.0               # tomber sous ce niveau (mer) compte aussi comme un crash
export var epaules_vivantes = true        # épaules souples : elles suivent les virages, respirent et se serrent pendant la chute
export var puissance_battement = 22.0     # Espace / croix en vol : battement puissant (gain de vitesse et d'altitude)
export var hp_dragon_max = 400.0          # points de vie de Krokmou en combat
export var duree_esquive = 0.38           # esquive (X / R3) : dash sur le côté, invincible pendant ce temps
export var distance_esquive = 10.0
export var delai_esquive = 1.2
export var regen_dragon = 3.0             # PV regagnés par seconde après 6 s sans dégâts
export var frein_air = 0.55               # Ctrl / L3 en vol : freinage aérodynamique (0 à 1)
export var altitude_mini_attente = 10.0   # en vol sur place, reste au moins à cette hauteur du sol

# --- camera ---
export var sensibilite_souris = 0.003
export var sensibilite_manette = 2.6
export var distance_camera = 2.6
export var distance_rattrapage = 4.0
export var distance_camera_min = 1.2
export var distance_camera_max = 20.0
export var hauteur_camera = 0.9
export var suivi_position = 16.0         # la caméra colle à la selle
export var couplage_cap = 0.85           # part de la rotation du dragon suivie directement par la caméra
export var suivi_cap = 2.5               # recentrage derrière le dragon quand on ne bouge pas la caméra
export var delai_recentrage = 0.6
export var roulis_camera = 0.25          # la caméra penche un peu avec le dragon

# --- boules de feu ---
export var cooldown_boule = 0.4
# --- boule de feu : modèle 3D animé (fireball.glb à la racine du projet). S'il est absent, l'ancienne boule de plasma bleue est utilisée.
export var modele_boule = "res://fireball.glb"
export var echelle_boule_fb = 0.55          # taille du modèle pour un tir normal (les super / méga tirs sont plus gros)
export var vitesse_boule = 75.0
export var degats_boule = 25.0
export var charge_super_min = 3.0        # maintenir 3 s à 5 s = super tir
export var charge_mega_min = 5.0         # maintenir 5 s à 10 s = MÉGA tir (les écailles du dos deviennent bleues, éclairs)
export var charge_max = 10.0             # à 10 s le méga tir part tout seul
export var degats_mega = 500.0
export var rayon_mega = 16.0
export var taille_mega = 6.0
export var vitesse_mega = 110.0
export var distance_teleport = 50.0      # méga tir + boost maintenu au moment du tir = téléportation vers l'avant
export var degats_super = 150.0
export var rayon_super = 7.0
export var taille_super = 3.0
export var vitesse_super = 95.0

var velocite = Vector3.ZERO
var vitesse_courante = 0.0
var joueur = null
var ancien_joueur = null
var cible = null
var attente = 1.0
var t_etat = 0.0
var verrou = 0.0
var t_siege = 1.0
var depart_siege = Transform()
var virage_lisse = 0.0
var tangage_lisse = 0.0
var roulis = 0.0
var tangage_vit = 0.0
var depart_transform = Transform()
var t_croisiere = 0.0
var bank_actif = 0
var bank_sortie = false
var base_echelle = Vector3.ONE
var pli_ailes = 0.0            # 0 = ailes ouvertes, 1 = ailes repliées (chute libre)
var os_ailes = []
var ecailles_base = {}
var peau_mats = []
var peaux_integrees = {}
var peau_index = 0
export var selle_visible = true
export var peau = ""        # vide = peau intégrée au .glb ; sinon nom d'un PNG de res://peaux_krokmou/ (touche P pour changer en jeu)
const PEAUX = ["defaut", "defenseurs", "course_1", "course_2", "course_hero", "pull_noel", "neon", "coeurs", "or", "os", "tribal_bleu", "tribal_blanc", "violet", "lueur_bleue"]

# ---- compatibilité avec le squelette du Night Fury (Hips_J, Spine_J, Wing01_L_J...) : les anciens noms d'os restent acceptés ----
const ALIAS_OS = {"spine_front": "Spine_J", "spine_rear": "Hips_J", "neck_1": "Neck_J", "neck_2": "Neck_J", "head": "Head_J", "jaw": "Jaw_J", "root": "Root_J", "tail_1": "Tail_01_J", "tail_2": "Tail_02_J", "tail_3": "Tail_03_J", "tail_4": "Tail_04_J"}

var _mesh_nf = -1
# vrai si le modèle chargé porte le mesh Night Fury (peaux intégrées, crête par carte d'émission), quel que soit le squelette
func mesh_nf():
	if _mesh_nf == -1:
		_mesh_nf = 0
		for mi in liste_meshes(self):
			if mi.name.to_lower().find("nightfury") != -1:
				_mesh_nf = 1
	return _mesh_nf == 1

func a_selle_dans_modele():
	for mi in liste_meshes(self):
		if mi.name.to_lower().find("saddle") != -1:
			return true
	return false

func nouveau_rig():
	return skeleton != null and skeleton.find_bone("Wing01_L_J") != -1

func chercher_os(nom):
	var i = skeleton.find_bone(nom)
	if i == -1 and ALIAS_OS.has(nom):
		i = skeleton.find_bone(ALIAS_OS[nom])
	return i
var t_ressource = 0.0
# --- vol fluide : toutes les poses d'ailes sont mélangées en continu (AnimationTree) au lieu de passer d'une animation à l'autre
export var vol_fluide = true
var arbre = null
var arbre_actif = false
var pds = {"flap": 0.0, "boost": 0.0, "dive": 0.0, "bl": 0.0, "br": 0.0, "pli": 0.0}
var vit_flap = 1.0          # redressement après la chute libre

var modele
var skeleton = null
var anim = null
var anim_tete = null
var os_selle = -1
var offset_selle = Transform()

var cam_pivot
var spring_arm
var cam
var yaw_cam = 0.0
var pitch_cam = -0.15
var roulis_cam = 0.0
var cap_prec = 0.0
var inactif_cam = 0.0
var secousse = 0.0
var aide
var invite
export var distance_invite = 6.0
export var id_dragon = "krokmou"   # doit correspondre à l'id dans Jeu.gd

var a_idle = ""
var a_flap = ""
var a_glide = ""
var a_dive = ""
var a_boost = ""
var a_takeoff = ""
var a_landing = ""
var a_catch = ""
var a_bank_g = ""
var a_bank_d = ""
var a_roar = ""
var a_loop = ""
var a_roll_g = ""
var a_roll_d = ""
var a_fire = ""
var a_marche = ""
var vitesse_sol = 0.0

# tir
var recharge = 0.0
var tir_phase = 0          # 0 rien, 1 charge, 2 libération
var charge_t = 0.0
var t_lib = 0.0
var tir_parti = false
var tir_super = false
var tir_mega = false
var mat_ecailles
var ecailles_mats = []
var dos_actif = false
var eclairs
var dos_lumiere
var dos_particules
var t_eclair = 0.0
var bolts = []
var plaques = []        # {pivot, halo, mat, u}
export var eclairs_actifs = false     # arcs électriques entre les crêtes (désactivés : seules les crêtes et les écailles brillent)
export var plaques_dorsales = false   # plaques dorsales qui sortent et brillent pendant la charge du méga tir
var presse_prec = false
var hp_dragon = 400.0
var esquive_t = 0.0
var esquive_cd = 0.0
var esquive_dir = Vector3.ZERO
var t_sans_degats = 0.0
var cible_verrou = null
var msg_label = null
var msg_t = 0.0
var t_battement = 0.0
var affaissement = 0.0
var barre_charge
var texte_charge
var orbe
var orbe_mesh
var orbe_halo
var orbe_lumiere
var orbe_mat
var orbe_halo_mat
var orbe_particules
const FB_CENTRE = Vector3(-0.015, 0.66, 0.05)      # centre du noyau dans le fichier fireball.glb
const SHADER_FB = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform vec3 centre = vec3(0.0);
uniform float unite = 0.55;
uniform float alpha = 1.0;
uniform float intens = 1.0;
varying vec3 wp;
void vertex() {
	wp = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// noyau blanc-bleu, langues bleu électrique, bouts bleu profond ; scintillement léger
	float d = distance(wp, centre) / max(unite, 0.001);
	vec3 chaud = vec3(0.55, 1.15, 1.9);
	vec3 orange = vec3(0.04, 0.38, 1.5);
	vec3 rouge = vec3(0.02, 0.12, 0.8);
	vec3 c = mix(chaud, orange, smoothstep(0.08, 0.55, d));
	c = mix(c, rouge, smoothstep(0.65, 1.9, d));
	float vif = 0.88 + 0.12 * sin(TIME * 22.0 + d * 6.0);
	ALBEDO = c * intens * vif;
	ALPHA = alpha;
}
"""
var fb_scene = null
var orbe_fb = null
var orbe_fb_mat = null
var orbe_fb_ap = null

func fx_couleurs():
	return PoolColorArray([Color(0.85, 0.97, 1.0, 0.9), Color(0.3, 0.65, 1.0, 0.8), Color(0.1, 0.3, 1.0, 0.0)])

func fx_lumiere():
	return Color(0.3, 0.6, 1.0)

func mat_fb():
	var sh = Shader.new()
	sh.code = SHADER_FB
	var m = ShaderMaterial.new()
	m.shader = sh
	return m

# Instancie la boule de feu animée. Renvoie un pivot centré sur le noyau (on peut le grossir sans décaler la boule).
# flammes_derriere = true : les langues de feu partent vers +Z (derrière un projectile qui avance vers -Z) ; sinon elles montent.
func monter_fb(scene, echelle, mat, flammes_derriere):
	var pivot = Spatial.new()
	var racine = Spatial.new()
	var b = Basis(Vector3.RIGHT, PI / 2.0) if flammes_derriere else Basis()
	b = b.scaled(Vector3.ONE * echelle)
	racine.transform = Transform(b, -b.xform(FB_CENTRE))
	pivot.add_child(racine)
	var inst = scene.instance()
	racine.add_child(inst)
	var pile = [inst]
	var ap = null
	while not pile.empty():
		var n = pile.pop_back()
		for c in n.get_children():
			pile.append(c)
		if n is MeshInstance:
			n.material_override = mat
			n.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		elif n is AnimationPlayer:
			ap = n
	if ap != null and ap.get_animation_list().size() > 0:
		var nom = ap.get_animation_list()[0]
		ap.get_animation(nom).loop = true
		ap.play(nom)
		ap.seek(randf() * 1.2, true)
		pivot.set_meta("ap", ap)
	return pivot

func orbe_actif(oui):
	orbe.visible = oui
	if orbe_fb_ap != null:
		orbe_fb_ap.playback_active = oui

const SHADER_PLASMA = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec4 coeur : hint_color = vec4(0.85, 0.97, 1.0, 1.0);
uniform vec4 bord : hint_color = vec4(0.1, 0.5, 1.0, 1.0);
uniform float intens = 0.045;
uniform float pulsation = 25.0;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
}
float h3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	// plasma : noyau blanc, turbulences bleues qui filent vers l'arrière, bord électrique
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float n = n3(lp * 9.0 + vec3(0.0, 0.0, TIME * 7.0)) * 0.65 + n3(lp * 20.0 - vec3(TIME * 3.0, 0.0, TIME * 5.0)) * 0.35;
	float p = 0.85 + 0.15 * sin(TIME * pulsation);
	float noyau = 1.0 - f;
	vec3 c = mix(bord.rgb, coeur.rgb, noyau * noyau);
	ALBEDO = c * (1.0 + 1.6 * f + 1.4 * n) * p * intens;
	ALPHA = clamp((0.5 + 0.5 * f + 0.25 * n) * intens, 0.0, 1.0);
}
"""
const SHADER_QUEUE = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 couleur : hint_color = vec4(0.25, 0.65, 1.0, 1.0);
uniform float h = 3.0;
uniform float intens = 0.045;
varying float t;
void vertex() {
	t = clamp(0.5 - VERTEX.y / h, 0.0, 1.0);
}
void fragment() {
	ALBEDO = couleur.rgb * 2.2 * t * intens;
	ALPHA = t * t * 0.85 * intens;
}
"""
const SHADER_ECAILLES = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform float intens = 0.045;
uniform vec4 couleur : hint_color = vec4(0.05, 0.35, 1.0, 1.0);
uniform sampler2D crete_h;
varying vec3 lp;
varying vec3 ln;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}
float hasard(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	// seule la crête dorsale s'illumine (pointes et écailles de l'épine du dos), pas le reste du corps
	float hy = texture(crete_h, vec2(clamp((lp.z + 4.2) / 5.6, 0.0, 1.0), 0.5)).r;
	float haut = 1.0 - smoothstep(0.012, 0.075, hy - lp.y);
	float axe = 1.0 - smoothstep(0.05, 0.13, abs(lp.x));
	float zone = haut * axe;
	vec2 q = vec2(lp.z * 40.0, (lp.x + lp.y * 0.6) * 40.0);
	q.x += floor(q.y) * 0.5;
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	float d = length(f);
	float contour = smoothstep(0.2, 0.5, d);
	float coeur = 1.0 - smoothstep(0.0, 0.38, d);
	// la lumière se propage de la queue vers la tête
	float p = clamp((lp.z + 3.9) / 4.9, 0.0, 1.0);
	float vis = 1.0 - smoothstep(intens * 1.25 - 0.25, intens * 1.25, p);
	float onde = 0.8 + 0.2 * sin(TIME * 10.0 - lp.z * 6.0);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float etincelle = step(0.92, hasard(cell + floor(TIME * 13.0)));
	float e = (0.75 + contour * 0.5 + coeur * 0.25 + fres * 0.5 + etincelle * 1.1) * zone * vis * onde;
	vec3 teinte = mix(couleur.rgb, vec3(0.65, 0.93, 1.0), clamp(etincelle * 0.8 + fres * 0.12, 0.0, 1.0));
	ALBEDO = teinte * 1.6;
	ALPHA = clamp(e, 0.0, 1.0);
}
"""
const SHADER_PLAQUE = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float intens = 0.045;
uniform float hauteur = 0.4;
varying float h;
varying vec3 lp;
void vertex() {
	h = clamp(VERTEX.y / hauteur, 0.0, 1.0);
	lp = VERTEX;
}
void fragment() {
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	// au repos : écaille noire de dragon avec un léger reflet bleu foncé
	vec3 noir = vec3(0.022, 0.026, 0.036) + vec3(0.03, 0.06, 0.13) * fres;
	// en puissance maximale : bleu électrique intense, très lumineux à la pointe, veines d'énergie
	float veines = 0.75 + 0.25 * sin(lp.y * 38.0 - TIME * 14.0 + lp.z * 20.0);
	vec3 base = vec3(0.02, 0.22, 1.0);
	vec3 pointe = vec3(0.55, 0.95, 1.0);
	vec3 c = mix(base, pointe, pow(h, 1.3)) * veines;
	c += vec3(0.3, 0.7, 1.0) * fres * 0.9;
	c += vec3(0.6, 0.9, 1.0) * smoothstep(0.85, 1.0, h) * 0.8;
	float flick = 0.95 + 0.05 * sin(TIME * 22.0 + h * 7.0);
	ALBEDO = mix(noir, c * (0.9 + 0.8 * intens) * flick, smoothstep(0.02, 0.35, intens));
}
"""
const IDLE_PLAQUE = 0.3     # les crêtes dorsales sont toujours là (noires) ; elles grandissent et s'allument en puissance max
const POS_PAUSE_TIR = 0.95
const POS_TIR = 1.0
const POS_FIN_TIR = 1.45
const VITESSE_ANIM_TIR = 1.6

# effets de vent
var vent
var vent_boost

func _ready():
	add_to_group("dragon")
	modele = $Modele
	base_echelle = modele.scale
	modele.rotation_degrees.y = orientation_modele_deg
	depart_transform = global_transform
	skeleton = trouver(self, "Skeleton")
	anim = trouver(self, "AnimationPlayer")
	preparer_selle()
	preparer_animations()
	creer_calque_tete()
	creer_marche()
	creer_dos()
	creer_plaques()
	creer_selle_visible()
	appliquer_peau(peau)
	creer_camera()
	creer_interface()
	creer_orbe()
	creer_vent()
	cap_prec = rotation.y
	jouer(a_idle, 1.0, 0.0)

# ---------------- preparation ----------------

func trouver(n, type_nom):
	if n.is_class(type_nom):
		return n
	for c in n.get_children():
		var r = trouver(c, type_nom)
		if r != null:
			return r
	return null

func rest_global(i):
	var t = skeleton.get_bone_rest(i)
	var p = skeleton.get_bone_parent(i)
	while p != -1:
		t = skeleton.get_bone_rest(p) * t
		p = skeleton.get_bone_parent(p)
	return t

func preparer_selle():
	if skeleton == null:
		print("Krokmou : aucun Skeleton trouve")
		return
	os_selle = chercher_os(nom_os_selle)
	if os_selle == -1:
		print("Krokmou : os introuvable : ", nom_os_selle)
		return
	offset_selle = rest_global(os_selle).affine_inverse() * Transform(Basis(), siege_point)

func chercher(mot):
	if anim == null:
		return ""
	for n in anim.get_animation_list():
		if n.to_lower().find(mot) != -1:
			return n
	return ""

func preparer_animations():
	if anim == null:
		print("Krokmou : aucun AnimationPlayer trouve")
		return
	print("Animations de Krokmou : ", anim.get_animation_list())
	a_idle = chercher("idle")
	a_flap = chercher("flap")
	a_glide = chercher("glide")
	a_dive = chercher("dive")
	a_boost = chercher("boost")
	a_takeoff = chercher("takeoff")
	a_landing = chercher("landing")
	a_catch = chercher("catch")
	a_bank_g = chercher("bank_left")
	a_bank_d = chercher("bank_right")
	a_roar = chercher("roar")
	a_loop = chercher("vertical")
	a_roll_g = chercher("roll_left")
	a_roll_d = chercher("roll_right")
	a_fire = chercher("fireball")
	for n in [a_idle, a_flap, a_glide, a_dive, a_boost]:
		if n != "":
			anim.get_animation(n).loop = true
	for n in [a_takeoff, a_landing, a_catch, a_bank_g, a_bank_d, a_roar, a_loop, a_roll_g, a_roll_d, a_fire]:
		if n != "":
			anim.get_animation(n).loop = false
	creer_arbre()

# ---------------- vol fluide (AnimationTree) ----------------
func creer_arbre():
	if not vol_fluide or anim == null:
		return
	for n in [a_glide, a_flap, a_boost, a_dive, a_bank_g, a_bank_d]:
		if n == "":
			return
	var bt = AnimationNodeBlendTree.new()
	var x = 0
	for paire in [["glide", a_glide], ["flap", a_flap], ["boost", a_boost], ["dive", a_dive], ["bankl", a_bank_g], ["bankr", a_bank_d], ["pose", a_boost]]:
		var na = AnimationNodeAnimation.new()
		na.animation = paire[1]
		bt.add_node(paire[0], na, Vector2(x, 0))
		x += 200
	# battement : vitesse réglable en continu
	bt.add_node("tsf", AnimationNodeTimeScale.new(), Vector2(0, 150))
	bt.connect_node("tsf", 0, "flap")
	# poses figées (virage gauche / droite, ailes plaquées pour la chute) : on se place sur l'image voulue puis on arrête le temps
	for nom in ["bankl", "bankr", "pose"]:
		bt.add_node("sk_" + nom, AnimationNodeTimeSeek.new(), Vector2(0, 300))
		bt.connect_node("sk_" + nom, 0, nom)
		bt.add_node("ts_" + nom, AnimationNodeTimeScale.new(), Vector2(0, 450))
		bt.connect_node("ts_" + nom, 0, "sk_" + nom)
	var chaine = [["b1", "glide", "tsf"], ["b2", "b1", "boost"], ["b3", "b2", "dive"], ["b4", "b3", "ts_bankl"], ["b5", "b4", "ts_bankr"], ["b6", "b5", "ts_pose"]]
	for c in chaine:
		var bl = AnimationNodeBlend2.new()
		bl.sync = true
		bt.add_node(c[0], bl, Vector2(0, 600))
		bt.connect_node(c[0], 0, c[1])
		bt.connect_node(c[0], 1, c[2])
	bt.connect_node("output", 0, "b6")
	arbre = AnimationTree.new()
	arbre.tree_root = bt
	add_child(arbre)
	arbre.anim_player = arbre.get_path_to(anim)
	arbre.active = false
	for nom in ["bankl", "bankr", "pose"]:
		arbre.set("parameters/ts_" + nom + "/scale", 0.0)

func activer_arbre(on):
	if arbre == null or arbre_actif == on:
		return
	arbre_actif = on
	if on:
		var c = anim.current_animation if anim.is_playing() else ""
		pds.flap = 1.0 if c == a_flap else 0.0
		pds.boost = 1.0 if c == a_boost else 0.0
		pds.dive = 1.0 if c == a_dive else 0.0
		pds.bl = 0.0
		pds.br = 0.0
		pds.pli = 0.0
		anim.stop(false)
		anim.playback_active = false
		arbre.active = true
		arbre.set("parameters/sk_bankl/seek_position", 1.3)
		arbre.set("parameters/sk_bankr/seek_position", 1.3)
		arbre.set("parameters/sk_pose/seek_position", 1.0)
		maj_arbre(0.0)
	else:
		arbre.active = false
		anim.playback_active = true
		var nom = a_glide
		if pds.boost > 0.5:
			nom = a_boost
		elif pds.dive > 0.5:
			nom = a_dive
		elif pds.flap > 0.5:
			nom = a_flap
		anim.playback_speed = 1.0
		anim.play(nom, 0.0)

func vers(v, cible, taux, delta):
	return lerp(v, cible, clamp(taux * delta, 0.0, 1.0))

func maj_arbre(delta):
	var pitch = pitch_actuel()
	var virage = virage_lisse
	var tangage = tangage_lisse
	var t_flap = 0.0
	var t_boost = 0.0
	var t_dive = 0.0
	var t_bl = 0.0
	var t_br = 0.0
	var t_pli = 0.0
	var v_flap = 1.0
	match etat:
		Etat.CHUTE:
			t_pli = 0.0        # base = ailes planées ; maj_ailes() les replie en éventail par-dessus
		Etat.ATTENTE:
			t_flap = 1.0
			v_flap = 1.25
		Etat.ATTERRISSAGE_APPROCHE:
			t_flap = 0.0
		_:
			var b = boost_demande()
			t_boost = 1.0 if b else 0.0
			t_dive = clamp((-pitch - 0.3) / 0.4, 0.0, 1.0) * (1.0 - t_boost)
			if tangage > 0.1 or vitesse_courante < vitesse_vol * 0.8:
				t_flap = 1.0
			elif pitch < deg2rad(-10.0) or tangage < -0.1:
				t_flap = 0.0
			else:
				t_flap = 1.0 if fmod(t_croisiere, 7.0) < 3.0 else 0.0     # quelques battements puis plané
			v_flap = 1.0 + max(tangage, 0.0) * 0.4
			var calme = 1.0 - 0.6 * max(t_boost, t_dive)
			t_bl = clamp(virage, 0.0, 1.0) * 0.9 * calme
			t_br = clamp(-virage, 0.0, 1.0) * 0.9 * calme
	pds.flap = vers(pds.flap, t_flap, 2.2, delta)
	pds.boost = vers(pds.boost, t_boost, 3.0, delta)
	pds.dive = vers(pds.dive, t_dive, 2.5, delta)
	pds.bl = vers(pds.bl, t_bl, 4.0, delta)
	pds.br = vers(pds.br, t_br, 4.0, delta)
	pds.pli = vers(pds.pli, t_pli, 5.0, delta)
	vit_flap = vers(vit_flap, v_flap, 3.0, delta)
	arbre.set("parameters/b1/blend_amount", pds.flap)
	arbre.set("parameters/b2/blend_amount", pds.boost)
	arbre.set("parameters/b3/blend_amount", pds.dive)
	arbre.set("parameters/b4/blend_amount", pds.bl)
	arbre.set("parameters/b5/blend_amount", pds.br)
	arbre.set("parameters/b6/blend_amount", pds.pli)
	arbre.set("parameters/tsf/scale", vit_flap)

# Animation de tir "calque" : seulement tête / cou / mâchoire.
# Elle se joue PAR-DESSUS le vol, donc les ailes continuent de battre pendant qu'il charge sa boule.
func creer_calque_tete():
	if anim == null or a_fire == "":
		return
	var src = anim.get_animation(a_fire)
	var copie = Animation.new()
	copie.length = src.length
	copie.loop = false
	var os_tete = ["jaw", "head", "neck_1", "neck_2", "Jaw_J", "Head_J", "Neck_J"]
	for i in range(src.get_track_count()):
		var chemin = str(src.track_get_path(i))
		if chemin.find(":") == -1:
			continue
		var nom_os = chemin.get_slice(":", 1)
		if not (nom_os in os_tete):
			continue
		var k = copie.add_track(src.track_get_type(i))
		copie.track_set_path(k, src.track_get_path(i))
		copie.track_set_interpolation_type(k, src.track_get_interpolation_type(i))
		for n in range(src.track_get_key_count(i)):
			copie.track_insert_key(k, src.track_get_key_time(i, n), src.track_get_key_value(i, n), src.track_get_key_transition(i, n))
	if copie.get_track_count() == 0:
		print("Krokmou : pas de pistes tête/cou dans l'animation de tir, animation complète utilisée")
		return
	anim_tete = AnimationPlayer.new()
	anim.get_parent().add_child(anim_tete)
	anim_tete.root_node = anim.root_node
	anim_tete.add_animation("tir", copie)

func creer_camera():
	cam_pivot = Spatial.new()
	add_child(cam_pivot)
	cam_pivot.set_as_toplevel(true)     # indépendant de l'inclinaison du dragon
	cam_pivot.rotation = Vector3(pitch_cam, yaw_cam, 0.0)
	spring_arm = SpringArm.new()
	spring_arm.spring_length = distance_camera
	spring_arm.margin = 0.4
	spring_arm.add_excluded_object(get_rid())
	cam_pivot.add_child(spring_arm)
	cam = Camera.new()
	cam.far = 2000
	spring_arm.add_child(cam)

func label_ombre(l):
	l.add_color_override("font_color", Color(1, 1, 1))
	l.add_color_override("font_color_shadow", Color(0, 0, 0))
	l.add_constant_override("shadow_offset_x", 1)
	l.add_constant_override("shadow_offset_y", 1)

func creer_interface():
	var ui = CanvasLayer.new()
	add_child(ui)
	aide = Label.new()
	# aide en bas à gauche, sur plusieurs lignes, fond sombre : ne gêne plus les quêtes ni les barres
	aide.anchor_top = 1.0
	aide.anchor_bottom = 1.0
	aide.margin_left = 14
	aide.margin_right = 470
	aide.margin_top = -40
	aide.margin_bottom = -14
	aide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	aide.autowrap = true
	aide.valign = Label.VALIGN_BOTTOM
	aide.add_constant_override("line_spacing", 5)
	label_ombre(aide)
	var fond_aide = StyleBoxFlat.new()
	fond_aide.bg_color = Color(0, 0, 0, 0.5)
	fond_aide.set_corner_radius_all(6)
	fond_aide.content_margin_left = 12
	fond_aide.content_margin_right = 12
	fond_aide.content_margin_top = 8
	fond_aide.content_margin_bottom = 8
	aide.add_stylebox_override("normal", fond_aide)
	aide.visible = false
	ui.add_child(aide)
	invite = Label.new()
	invite.text = "Appuie sur E pour monter sur Krokmou"
	invite.align = Label.ALIGN_CENTER
	invite.anchor_left = 0.5
	invite.anchor_right = 0.5
	invite.anchor_top = 0.8
	invite.anchor_bottom = 0.8
	invite.margin_left = -250
	invite.margin_right = 250
	invite.margin_top = 0
	invite.margin_bottom = 30
	label_ombre(invite)
	invite.visible = false
	ui.add_child(invite)
	msg_label = Label.new()
	msg_label.anchor_left = 0.5
	msg_label.anchor_right = 0.5
	msg_label.margin_left = -260
	msg_label.margin_right = 260
	msg_label.margin_top = 90
	msg_label.align = Label.ALIGN_CENTER
	msg_label.visible = false
	label_ombre(msg_label)
	ui.add_child(msg_label)

	texte_charge = Label.new()
	texte_charge.align = Label.ALIGN_CENTER
	texte_charge.anchor_left = 0.5
	texte_charge.anchor_right = 0.5
	texte_charge.anchor_top = 0.86
	texte_charge.anchor_bottom = 0.86
	texte_charge.margin_left = -200
	texte_charge.margin_right = 200
	texte_charge.margin_bottom = 24
	label_ombre(texte_charge)
	texte_charge.visible = false
	ui.add_child(texte_charge)
	var fond = StyleBoxFlat.new()
	fond.bg_color = Color(0, 0, 0, 0.55)
	fond.border_color = Color(0.5, 0.8, 1.0)
	fond.set_border_width_all(2)
	var fg = StyleBoxFlat.new()
	fg.bg_color = Color(0.25, 0.65, 1.0)
	barre_charge = ProgressBar.new()
	barre_charge.anchor_left = 0.5
	barre_charge.anchor_right = 0.5
	barre_charge.anchor_top = 0.9
	barre_charge.anchor_bottom = 0.9
	barre_charge.margin_left = -150
	barre_charge.margin_right = 150
	barre_charge.margin_bottom = 16
	barre_charge.max_value = charge_max
	barre_charge.percent_visible = false
	barre_charge.add_stylebox_override("bg", fond)
	barre_charge.add_stylebox_override("fg", fg)
	barre_charge.visible = false
	ui.add_child(barre_charge)

func plasma_mat(coeur, bord, intens):
	var sh = Shader.new()
	sh.code = SHADER_PLASMA
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_param("coeur", coeur)
	m.set_shader_param("bord", bord)
	m.set_shader_param("intens", intens)
	return m

func creer_orbe():
	if modele_boule != "" and ResourceLoader.exists(modele_boule):
		fb_scene = load(modele_boule)
	orbe = Spatial.new()
	add_child(orbe)
	orbe.set_as_toplevel(true)
	orbe_actif(false)
	orbe_mat = plasma_mat(Color(0.85, 0.97, 1.0), Color(0.1, 0.5, 1.0), 1.0)
	var sph = SphereMesh.new()
	sph.radius = 0.25
	sph.height = 0.5
	sph.radial_segments = 20
	sph.rings = 10
	orbe_mesh = MeshInstance.new()
	orbe_mesh.mesh = sph
	orbe_mesh.material_override = orbe_mat
	orbe.add_child(orbe_mesh)
	orbe_halo_mat = plasma_mat(Color(0.4, 0.7, 1.0), Color(0.1, 0.4, 1.0), 0.45)
	var hs = SphereMesh.new()
	hs.radius = 0.5
	hs.height = 1.0
	hs.radial_segments = 20
	hs.rings = 10
	orbe_halo = MeshInstance.new()
	orbe_halo.mesh = hs
	orbe_halo.material_override = orbe_halo_mat
	orbe.add_child(orbe_halo)
	orbe_lumiere = OmniLight.new()
	orbe_lumiere.light_color = Color(0.3, 0.6, 1.0)
	orbe_lumiere.light_energy = 2.0
	orbe_lumiere.omni_range = 8.0
	orbe.add_child(orbe_lumiere)
	# énergie aspirée vers la boule pendant la charge
	orbe_particules = particules_plasma(40, 0.45, 0.06, false)
	orbe_particules.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
	orbe_particules.emission_sphere_radius = 1.6
	orbe_particules.initial_velocity = 0.0
	orbe_particules.radial_accel = -22.0
	orbe_particules.local_coords = true
	orbe.add_child(orbe_particules)
	if fb_scene != null:
		orbe_mesh.visible = false
		orbe_halo.visible = false
		orbe_lumiere.light_color = fx_lumiere()
		orbe_fb_mat = mat_fb()
		orbe_fb = monter_fb(fb_scene, echelle_boule_fb, orbe_fb_mat, false)
		orbe.add_child(orbe_fb)
		if orbe_fb.has_meta("ap"):
			orbe_fb_ap = orbe_fb.get_meta("ap")

# particules lumineuses additives (étincelles de plasma)
func particules_plasma(quantite, duree, rayon, une_fois):
	var pm = SpatialMaterial.new()
	pm.flags_unshaded = true
	pm.flags_transparent = true
	pm.vertex_color_use_as_albedo = true
	pm.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
	var sm = SphereMesh.new()
	sm.radius = rayon
	sm.height = rayon * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = pm
	var g = Gradient.new()
	g.colors = fx_couleurs()
	g.offsets = PoolRealArray([0.0, 0.4, 1.0])
	var c = Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	var p = CPUParticles.new()
	p.mesh = sm
	p.amount = quantite
	p.lifetime = duree
	p.one_shot = une_fois
	p.explosiveness = 1.0 if une_fois else 0.0
	p.local_coords = false
	p.direction = Vector3.ZERO
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.color_ramp = g
	p.scale_amount_curve = c
	p.emitting = false
	return p

# éclair à la bouche au moment du tir
func flash_bouche(pos, grand):
	var n = Spatial.new()
	get_tree().current_scene.add_child(n)
	n.global_transform.origin = pos
	var s = SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	var mat = plasma_mat(Color(1, 1, 1), Color(0.2, 0.6, 1.0), 1.0)
	var mi = MeshInstance.new()
	mi.mesh = s
	mi.material_override = mat
	n.add_child(mi)
	var l = OmniLight.new()
	l.light_color = Color(0.4, 0.7, 1.0)
	l.light_energy = 6.0 if grand else 3.5
	l.omni_range = 14.0
	n.add_child(l)
	var tw = Tween.new()
	n.add_child(tw)
	var fin = 3.0 if grand else 1.4
	var _t1 = tw.interpolate_property(n, "scale", Vector3.ONE * 0.3, Vector3.ONE * fin, 0.18, Tween.TRANS_QUAD, Tween.EASE_OUT)
	var _t2 = tw.interpolate_property(mat, "shader_param/intens", 1.0, 0.0, 0.2)
	var _t3 = tw.interpolate_property(l, "light_energy", l.light_energy, 0.0, 0.2)
	var _t4 = tw.connect("tween_all_completed", n, "queue_free")
	var _t5 = tw.start()


# ---------------- effets de vent ----------------

func nouveau_vent(quantite, duree, longueur, etendue, alpha, vitesse, decalage):
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.flags_transparent = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, alpha)
	var cube = CubeMesh.new()
	cube.size = Vector3(0.02, longueur, 0.02)      # trait long dans l'axe Y, aligné sur le déplacement
	cube.material = m
	var g = Gradient.new()
	g.colors = PoolColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	g.offsets = PoolRealArray([0.0, 0.3, 1.0])
	var p = CPUParticles.new()
	p.mesh = cube
	p.amount = quantite
	p.lifetime = duree
	p.local_coords = false
	p.flag_align_y = true
	p.emission_shape = CPUParticles.EMISSION_SHAPE_BOX
	p.emission_box_extents = etendue
	p.direction = Vector3(0, 0, 1)                 # vers l'arrière du dragon : les traits défilent le long du corps
	p.spread = 0.0
	p.gravity = Vector3.ZERO
	p.initial_velocity = vitesse
	p.color_ramp = g
	p.emitting = false
	add_child(p)
	p.translation = decalage
	return p

func creer_vent():
	# vent léger autour du dragon en vol rapide
	vent = nouveau_vent(36, 0.7, 3.0, Vector3(6, 3, 6), 0.3, 12.0, Vector3(0, 0.5, -8))
	# petits traits blancs serrés pendant le boost
	vent_boost = nouveau_vent(90, 0.35, 4.0, Vector3(4.5, 3.0, 12), 0.6, 40.0, Vector3(0, 0.5, -8))

func en_vol():
	return etat != Etat.SOL and etat != Etat.ATTERRISSAGE

func maj_vent(_delta):
	var vol_actif = en_vol() and etat != Etat.ATTENTE and etat != Etat.DECOLLAGE
	var v = vitesse_courante
	if vent != null:
		vent.emitting = vol_actif and v > 42.0
		var mat = vent.mesh.material
		mat.albedo_color.a = clamp(0.15 + (v - 40.0) / 120.0, 0.1, 0.4)
	if vent_boost != null:
		vent_boost.emitting = vol_actif and joueur != null and boost_demande() and v > vitesse_vol * 1.15

# ---------------- interface avec Player.gd ----------------

func jouer_joueur(j, nom, secours):
	var ap = j.get("anim")
	if ap == null:
		print("Harold : aucun AnimationPlayer trouve")
		return
	if not ap.has_animation(nom):
		print("Harold : animation introuvable : ", nom, "   (disponibles : ", ap.get_animation_list(), ")")
		nom = secours
	if nom != "" and ap.has_animation(nom):
		ap.get_animation(nom).loop = true
		ap.play(nom, 0.2)

func start(j):
	joueur = j
	ancien_joueur = j
	t_siege = 0.0
	depart_siege = j.global_transform
	j.model.rotation.y = 0.0
	jouer_joueur(j, anim_assis, "idle")
	if etat == Etat.ATTENTE:
		changer_etat(Etat.VOL)
	# la caméra démarre derrière le dragon, sur la selle
	yaw_cam = rotation.y
	cap_prec = rotation.y
	pitch_cam = -0.15
	inactif_cam = 10.0
	cam_pivot.rotation = Vector3(pitch_cam, yaw_cam, 0.0)
	cam_pivot.global_transform.origin = siege_transform().origin + Vector3(0, hauteur_camera, 0)
	cam.current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

# Harold saute : Krokmou reste en vol sur place, juste au-dessus, et attend qu'on l'appelle (R / triangle).
func release():
	var j = joueur
	joueur = null
	verrou = 0.0
	annuler_tir()
	if j != null:
		jouer_joueur(j, anim_chute, "jump")
	if etat == Etat.VOL or etat == Etat.DECOLLAGE or etat == Etat.REMONTEE or etat == Etat.CAPTURE or etat == Etat.ATTERRISSAGE_APPROCHE or etat == Etat.CHUTE:
		changer_etat(Etat.ATTENTE)

func rescue(j):
	if joueur != null or etat == Etat.PLONGEON or etat == Etat.CAPTURE or etat == Etat.REMONTEE:
		return
	cible = j
	add_collision_exception_with(j)
	if etat == Etat.SOL or etat == Etat.ATTERRISSAGE:
		changer_etat(Etat.DECOLLAGE)     # décolle d'abord, puis fonce vers Harold
	elif etat != Etat.DECOLLAGE:
		vitesse_courante = max(vitesse_courante, vitesse_rattrapage_mini)   # il part tout de suite, sans temps d'accélération
		changer_etat(Etat.PLONGEON)

# Quand Harold meurt : Krokmou retourne à son point de départ.
func retour_depart():
	annuler_tir()
	if joueur != null:
		return
	cible = null
	velocite = Vector3.ZERO
	vitesse_courante = 0.0
	virage_lisse = 0.0
	tangage_lisse = 0.0
	tangage_vit = 0.0
	roulis = 0.0
	bank_actif = 0
	bank_sortie = false
	global_transform = depart_transform
	changer_etat(Etat.SOL)
	jouer(a_idle, 1.0, 0.0)

# ---------------- outils ----------------

func changer_etat(e):
	if etat == Etat.CHUTE and e != Etat.CHUTE:
		roulis = wrapf(roulis, -PI, PI)
	etat = e
	t_etat = 0.0
	verrou = 0.0

func touche(k1, k2):
	return Input.is_key_pressed(k1) or Input.is_key_pressed(k2)

func manette_connectee():
	return Input.get_connected_joypads().size() > 0

func joy(axe):
	var v = Input.get_joy_axis(0, axe)
	if abs(v) < 0.2:
		return 0.0
	return sign(v) * (abs(v) - 0.2) / 0.8

func bouton(b):
	return Input.is_joy_button_pressed(0, b)

func duree_anim(nom, defaut):
	if anim != null and nom != "" and anim.has_animation(nom):
		return anim.get_animation(nom).length
	return defaut

func jouer(nom, vitesse, fondu):
	if anim == null or nom == "" or not anim.has_animation(nom) or arbre_actif:
		return
	anim.playback_speed = vitesse
	if anim.current_animation != nom or not anim.is_playing():
		anim.play(nom, fondu)

func jouer_auto(nom, vitesse):
	if verrou > 0.0:
		return
	jouer(nom, vitesse, 0.25)

func pitch_actuel():
	return asin(clamp(-global_transform.basis.z.y, -1.0, 1.0))

func viser_pitch(cible_rad, vit, delta):
	var p = pitch_actuel()
	rotate_object_local(Vector3.RIGHT, clamp(cible_rad - p, -1.0, 1.0) * vit * delta)
	transform = transform.orthonormalized()

func niveler(delta):
	var fwd = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return
	fwd = fwd.normalized()
	var cible_basis = Transform(Basis(), Vector3.ZERO).looking_at(fwd, Vector3.UP).basis
	var q = Quat(global_transform.basis.orthonormalized()).slerp(Quat(cible_basis), clamp(3.0 * delta, 0.0, 1.0))
	global_transform = Transform(Basis(q), global_transform.origin)

# ---------------- mer solide, ailes qui plongent, écume ----------------
# Le corps ne traverse jamais la mer : il « bute » sur l'eau, Krokmou se redresse tout seul et file droit quelques secondes
# (comme dans le jeu Wii). Les ailes, elles, peuvent plonger dans l'eau sans rien arrêter : elles tracent une ligne d'écume.
export var mer_solide = true
export var marge_corps_mer = 0.55          # distance (m) sous l'origine du dragon jusqu'au ventre
export var duree_redressement_mer = 2.6    # secondes de vol droit après un choc avec l'eau
export var angle_redressement_mer = 5.0    # il remonte légèrement (°)
export var ecume_ailes = true
var mer_node = null
var t_mer = 0.0
var os_bout_aile = []
var ecume_pool = []
var ecume_i = 0
var ecume_t = {"L": 0.0, "R": 0.0, "C": 0.0}
var ecume_tex = null

func hauteur_mer(x, z):
	if mer_node == null or not is_instance_valid(mer_node):
		mer_node = null
		for n in get_tree().get_nodes_in_group("mer"):
			if n.has_method("hauteur_eau"):
				mer_node = n
				break
	if mer_node == null:
		return null
	return mer_node.hauteur_eau(x, z)

func points_ailes():
	var res = []
	if skeleton == null:
		return res
	if os_bout_aile.empty():
		for cote in ["L", "R"]:
			for nom in ["finger1_b.", "finger3_b.", "finger5_b.", "finger1_a.", "finger3_a."]:
				var i = skeleton.find_bone(nom + cote)
				if i >= 0:
					os_bout_aile.append([i, cote])
			var j = skeleton.find_bone("Wing01_" + cote + "_J")
			if j >= 0:
				os_bout_aile.append([j, cote])
		if os_bout_aile.empty():
			os_bout_aile.append([-1, "L"])
	for o in os_bout_aile:
		if o[0] >= 0:
			res.append([skeleton.global_transform * skeleton.get_bone_global_pose(o[0]).origin, o[1]])
		else:
			var gt = global_transform
			res.append([gt.origin - gt.basis.x * 2.6, "L"])
			res.append([gt.origin + gt.basis.x * 2.6, "R"])
	return res

# renvoie true si le corps a heurté l'eau (la position est alors corrigée)
func maj_mer(delta):
	if not mer_solide:
		return false
	var h0 = hauteur_mer(global_transform.origin.x, global_transform.origin.z)
	if h0 == null:
		return false
	var choc = false
	var o = global_transform.origin
	var ventre = o - global_transform.basis.y * marge_corps_mer
	var h = hauteur_mer(ventre.x, ventre.z)
	if ventre.y < h:
		o.y += h - ventre.y
		global_transform.origin = o
		velocite.y = max(velocite.y, 0.0)
		choc = true
		if t_mer <= 0.0:
			secousse = max(secousse, 0.9)
		t_mer = duree_redressement_mer
		pousser_ecume(Vector3(ventre.x, h, ventre.z), "C", 1.6, delta)
	if ecume_ailes:
		for pa in points_ailes():
			var q = pa[0]
			var hq = hauteur_mer(q.x, q.z)
			if q.y < hq + 0.12:
				pousser_ecume(Vector3(q.x, hq, q.z), pa[1], 1.0, delta)
	return choc

# redressement automatique : on ne pique plus, on remonte doucement et on file tout droit
func redresser_mer(delta):
	if t_mer <= 0.0:
		return
	t_mer -= delta
	viser_pitch(deg2rad(angle_redressement_mer), 4.0, delta)
	roulis = lerp(roulis, 0.0, clamp(3.0 * delta, 0.0, 1.0))

func tex_ecume():
	if ecume_tex != null:
		return ecume_tex
	var img = Image.new()
	img.create(32, 32, false, Image.FORMAT_RGBA8)
	img.lock()
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	for y in range(32):
		for x in range(32):
			var dx = (x - 15.5) / 16.0
			var dy = (y - 15.5) / 16.0
			var d = clamp(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var a = clamp(d * 1.8, 0.0, 1.0) * (0.65 + 0.35 * rng.randf())
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	ecume_tex = t
	return t

func pousser_ecume(pos, cote, grandeur, delta):
	ecume_t[cote] -= delta
	if ecume_t[cote] > 0.0:
		return
	ecume_t[cote] = 0.045
	var racine = get_tree().current_scene
	if racine == null:
		return
	if ecume_pool.empty():
		for k in range(90):
			var mi = MeshInstance.new()
			var qm = QuadMesh.new()
			qm.size = Vector2(1, 1)
			mi.mesh = qm
			var m = SpatialMaterial.new()
			m.flags_unshaded = true
			m.flags_transparent = true
			m.flags_do_not_receive_shadows = true
			m.params_cull_mode = SpatialMaterial.CULL_DISABLED
			m.albedo_texture = tex_ecume()
			m.albedo_color = Color(1, 1, 1, 0)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			racine.add_child(mi)
			ecume_pool.append({"mi": mi, "t": 99.0, "pos": Vector3.ZERO, "g": 1.0})
	var e = ecume_pool[ecume_i]
	ecume_i = (ecume_i + 1) % ecume_pool.size()
	e.t = 0.0
	e.pos = pos
	e.g = grandeur
	var f = -global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.01:
		f = Vector3(0, 0, -1)
	f = f.normalized()
	e.mi.transform = Transform(Basis(Vector3.UP, atan2(-f.x, -f.z)) * Basis(Vector3.RIGHT, -PI / 2.0), pos)
	e.mi.visible = true

func maj_ecume(delta):
	for e in ecume_pool:
		if e.t > 3.0:
			continue
		e.t += delta
		if e.t > 3.0:
			e.mi.visible = false
			continue
		var k = e.t / 3.0
		var h = hauteur_mer(e.pos.x, e.pos.z)
		if h == null:
			h = e.pos.y
		var b = e.mi.transform.basis.orthonormalized()
		var larg = (0.35 + 0.5 * k) * e.g
		var long_ = 1.7 * e.g
		e.mi.transform = Transform(b.scaled(Vector3(larg, long_, 1.0)), Vector3(e.pos.x, h + 0.06, e.pos.z))
		e.mi.material_override.albedo_color = Color(1, 1, 1, 0.85 * (1.0 - k) * (1.0 - k))

# Choc avec le sol ou un rocher en vol : il ne se pose JAMAIS tout seul (atterrir = L / Rond). Il rebondit un peu, se redresse et repart.
func atterrissage_possible():
	if not atterrissage_auto or etat == Etat.CHUTE or etat == Etat.PLONGEON or etat == Etat.CAPTURE:
		return false
	if t_etat < 1.2:
		return false                       # vient de décoller / de se redresser
	if vitesse_courante > atterro_vitesse_max or -velocite.y > atterro_descente_max:
		return false                       # trop vite : c'est un choc
	if pitch_actuel() < -deg2rad(atterro_angle_max_deg):
		return false                       # en piqué
	return get_floor_normal().y >= cos(deg2rad(atterro_pente_max_deg))   # rocher pentu / mur : non

func gerer_obstacles():
	if is_on_floor() and atterrissage_possible():
		vitesse_courante = min(vitesse_courante, vitesse_atterrissage)
		changer_etat(Etat.ATTERRISSAGE)
		return
	if is_on_floor():
		if t_mer <= 0.0:
			secousse = max(secousse, 0.8)
		t_mer = max(t_mer, 1.3)
		velocite.y = max(velocite.y, 0.0)
		vitesse_courante = max(vitesse_courante * 0.97, vitesse_mini)
		global_translate(Vector3(0, 0.06, 0))
	elif is_on_wall() or is_on_ceiling():
		if t_mer <= 0.0:
			secousse = max(secousse, 0.7)
		vitesse_courante = max(vitesse_courante * 0.93, vitesse_mini)

func avancer(vitesse_cible, delta, accel = 1.5):
	vitesse_courante = lerp(vitesse_courante, vitesse_cible, clamp(accel * delta, 0.0, 1.0))
	velocite = -global_transform.basis.z * vitesse_courante
	velocite.y -= affaissement
	affaissement = 0.0
	var _reste = move_and_slide(velocite, Vector3.UP)

func altitude_reelle():
	var a = altitude_sol()
	var o = global_transform.origin
	var h = hauteur_mer(o.x, o.z)
	if h != null:
		a = min(a, o.y - h)
	return a

func altitude_sol():
	var origine = global_transform.origin
	var res = get_world().direct_space_state.intersect_ray(origine, origine + Vector3.DOWN * 300.0, [self])
	if res.empty():
		return 300.0
	return origine.y - res.position.y

func siege_transform():
	var t = global_transform * Transform(Basis(), siege_point)
	if skeleton != null and os_selle != -1:
		t = skeleton.global_transform * skeleton.get_bone_global_pose(os_selle) * offset_selle
	t = t * Transform(Basis(), decalage_pilote)
	return t.orthonormalized()

func virage_clavier():
	var v = 0.0
	if touche(KEY_Q, KEY_LEFT):
		v += 1.0
	if touche(KEY_D, KEY_RIGHT):
		v -= 1.0
	v -= joy(0)          # joystick gauche : gauche = tourner à gauche
	return clamp(v, -1.0, 1.0)

func tangage_clavier():
	var t = 0.0
	if touche(KEY_Z, KEY_UP):
		t += 1.0
	if touche(KEY_S, KEY_DOWN):
		t -= 1.0
	t -= joy(1)          # joystick gauche : haut = monter
	t = clamp(t, -1.0, 1.0)
	if inverser_tangage:
		t = -t
	return t

func boost_demande():
	return Input.is_key_pressed(KEY_SHIFT) or bouton(4) or bouton(6) or Input.get_joy_axis(0, 6) > 0.5

# ---------------- entrees ----------------

func _input(event):
	if joueur == null:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw_cam -= event.relative.x * sensibilite_souris
		pitch_cam = clamp(pitch_cam - event.relative.y * sensibilite_souris, -1.2, 0.6)
		inactif_cam = 0.0
	if event is InputEventKey and event.pressed and event.scancode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == BUTTON_WHEEL_UP:
			distance_camera = clamp(distance_camera - 0.5, distance_camera_min, distance_camera_max)
		elif event.button_index == BUTTON_WHEEL_DOWN:
			distance_camera = clamp(distance_camera + 0.5, distance_camera_min, distance_camera_max)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			0:          # croix : décoller / battement puissant en vol
				if etat == Etat.SOL:
					changer_etat(Etat.DECOLLAGE)
				elif etat == Etat.VOL:
					t_battement = 0.8
			1:          # rond : atterrir en vol / rugir au sol
				if etat == Etat.VOL:
					changer_etat(Etat.ATTERRISSAGE_APPROCHE)
				else:
					acrobatie(a_roar, true)
			11:         # R3 : esquive
				esquiver()
			5:          # R1 : replier / déplier les ailes (chute libre)
				basculer_chute()
			12:         # croix directionnelle haut : looping
				acrobatie(a_loop, false)
			14:         # gauche : tonneau gauche
				acrobatie(a_roll_g, false)
			15:         # droite : tonneau droite
				acrobatie(a_roll_d, false)

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.scancode == KEY_P and mesh_nf():
		peau_index = (PEAUX.find(peau) + 1) % PEAUX.size()
		appliquer_peau(PEAUX[peau_index])
		message("Peau : " + PEAUX[peau_index], 2.0)
		return
	if joueur == null or not event.pressed or event.echo:
		return
	match event.scancode:
		KEY_SPACE:
			if etat == Etat.SOL:
				changer_etat(Etat.DECOLLAGE)
			elif etat == Etat.VOL:
				t_battement = 0.8
		KEY_L:
			if etat == Etat.VOL:
				changer_etat(Etat.ATTERRISSAGE_APPROCHE)
		KEY_C:
			basculer_chute()
		KEY_X:
			esquiver()
		KEY_G:
			acrobatie(a_roar, true)
		KEY_V:
			acrobatie(a_loop, false)
		KEY_B:
			acrobatie(a_roll_g, false)
		KEY_N:
			acrobatie(a_roll_d, false)

func acrobatie(nom, au_sol_ok):
	if nom == "" or anim == null or joueur == null:
		return
	if etat == Etat.VOL or (au_sol_ok and etat == Etat.SOL):
		bank_actif = 0
		bank_sortie = false
		activer_arbre(false)
		jouer(nom, 1.0, 0.3)
		verrou = duree_anim(nom, 1.0)
		if nom == a_roar:
			jouer_son("rugissement", 8.0)

# ---------------- boucle principale ----------------

func _process(delta):
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0 and msg_label != null:
			msg_label.visible = false
	if aide != null:
		aide.visible = joueur != null
		if joueur != null:
			var t_aide = texte_aide().replace("   |   ", "\n").replace("   ", "\n")
			if aide.text != t_aide:
				aide.text = t_aide
			aide.rect_size = Vector2(aide.rect_size.x, 0)      # la boîte se réduit à la taille du texte
	maj_invite()
	gerer_tir(delta)
	maj_vent(delta)
	secousse = max(secousse - delta * 2.5, 0.0)
	if joueur == null:
		return
	var cible_t = siege_transform()
	if t_siege < 1.0:
		t_siege = min(t_siege + delta / max(duree_glissade, 0.05), 1.0)
		var k = t_siege * t_siege * (3.0 - 2.0 * t_siege)
		joueur.global_transform = depart_siege.interpolate_with(cible_t, k)
	else:
		joueur.global_transform = cible_t
	maj_camera(delta, cible_t)

func maj_camera(delta, cible_t):
	var vol = en_vol()
	# manette : joystick droit
	var rx = joy(2)
	var ry = joy(3)
	if rx != 0.0 or ry != 0.0:
		yaw_cam -= rx * sensibilite_manette * delta
		pitch_cam = clamp(pitch_cam - ry * sensibilite_manette * delta, -1.2, 0.6)
		inactif_cam = 0.0
	inactif_cam += delta
	var cap = rotation.y
	var dcap = wrapf(cap - cap_prec, -PI, PI)
	cap_prec = cap
	if vol or (etat == Etat.SOL and abs(vitesse_sol) > 0.5):
		# la caméra accompagne directement les virages, puis se recale doucement derrière le dragon
		var chute_cam = etat == Etat.CHUTE
		yaw_cam += dcap * (1.0 if chute_cam else couplage_cap)
		if inactif_cam > (0.0 if chute_cam else delai_recentrage):
			var k = 1.0 - exp(-(10.0 if chute_cam else suivi_cap) * delta)
			yaw_cam = lerp_angle(yaw_cam, cap, k)
			pitch_cam = lerp(pitch_cam, clamp(-0.12 + pitch_actuel() * 0.6, -1.2, 0.6), k)
	var roulis_signe = -1.0 if inverser_roulis else 1.0
	roulis_cam = lerp(roulis_cam, roulis * roulis_signe * roulis_camera if (vol and etat != Etat.CHUTE) else 0.0, clamp(4.0 * delta, 0.0, 1.0))
	cam_pivot.rotation = Vector3(pitch_cam, yaw_cam, roulis_cam)
	var cible_pos = cible_t.origin + Vector3(0, hauteur_camera, 0)
	var pos = cam_pivot.global_transform.origin
	if etat == Etat.CHUTE:
		cam_pivot.global_transform.origin = cible_pos      # chute rapide : aucun retard, il reste bien dans le cadre
	else:
		cam_pivot.global_transform.origin = pos.linear_interpolate(cible_pos, 1.0 - exp(-suivi_position * delta))
	var dist = distance_camera
	if etat == Etat.CAPTURE or etat == Etat.REMONTEE or etat == Etat.PLONGEON:
		dist = distance_rattrapage
	elif etat == Etat.CHUTE:
		dist = distance_camera * 1.5
	spring_arm.spring_length = lerp(spring_arm.spring_length, dist, clamp(3.0 * delta, 0.0, 1.0))
	var t_boost = clamp((vitesse_courante - vitesse_vol) / max(vitesse_boost - vitesse_vol, 1.0), 0.0, 1.0)
	cam.fov = lerp(cam.fov, lerp(fov_base, fov_boost, t_boost), clamp(2.0 * delta, 0.0, 1.0))
	# vibration du vent à grande vitesse + recul des tirs
	var tremble = secousse + t_boost * 0.25
	if tremble > 0.01:
		cam.h_offset = rand_range(-1.0, 1.0) * tremble * 0.05
		cam.v_offset = rand_range(-1.0, 1.0) * tremble * 0.05
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

func texte_invite():
	var jeu = get_node_or_null("/root/Jeu")
	if jeu != null:
		var r = jeu.verifier_monter(id_dragon)
		if not r.ok:
			return r.texte
	if manette_connectee():
		return "Appuie sur E (carré sur manette) pour monter sur Krokmou"
	return "Appuie sur E pour monter sur Krokmou"

func maj_invite():
	if invite == null:
		return
	var montrer = false
	if joueur == null and etat != Etat.PLONGEON and etat != Etat.CAPTURE and etat != Etat.REMONTEE:
		for p in get_tree().get_nodes_in_group("player"):
			if p.get("mounted") == null and not p.get("dead"):
				if p.global_transform.origin.distance_to(global_transform.origin) < distance_invite:
					montrer = true
	if montrer:
		invite.text = texte_invite()
	invite.visible = montrer

func texte_aide():
	if tir_phase == 1:
		return "Maintiens pour charger : avant 3 s = tir normal   |   3 à 5 s = SUPER TIR   |   5 à 10 s = MÉGA TIR (+ boost = téléportation)"
	var pad = manette_connectee()
	if etat == Etat.SOL:
		if pad:
			return "Stick gauche : marcher   L1/L2 : courir   X : décoller   R2 : boule de feu (maintenir = charge)   Carré : descendre   Rond : rugir   R3 : esquive"
		return "ZQSD : marcher (Maj : courir)   Espace : décoller   F / clic maintenu : boule de feu   E : descendre   G : rugir   X : esquive"
	if etat == Etat.VOL:
		if pad:
			return "Stick gauche : piloter   L1/L2 : boost   R2 : boule de feu (maintenir = charge)   Rond : atterrir   Carré : sauter (puis Rond = rappeler)   Haut : looping   Gauche/Droite : tonneau   X : battement   L3 : frein   R3 : esquive   R1 : piqué"
		return "ZQSD : piloter   Maj : boost   F / clic maintenu : boule de feu (3-5 s = super tir)   L : atterrir   E : sauter (puis R pour me rappeler)   V : looping   B / N : tonneau   Espace : battement   Ctrl : frein   X : esquive   Tab : verrouiller   C : piqué"
	if etat == Etat.CHUTE:
		if pad:
			return "PIQUÉ   Stick gauche : gauche / droite   R1 : se redresser (automatique avant le sol ou la mer)   Carré : sauter"
		return "PIQUÉ   Q / D : gauche / droite   C : se redresser (automatique avant le sol ou la mer)   E : sauter"
	if etat == Etat.PLONGEON or etat == Etat.CAPTURE or etat == Etat.REMONTEE:
		return "Krokmou te rattrape..."
	return ""


# ---------------- sons ----------------
# Les sons sont dans res://sons/ (plasma_charge, plasma_tir, plasma_super, plasma_mega, plasma_impact, rugissement,
# c_pique, c_redressement). Remplace-les par les tiens (même nom, .wav) si tu veux d'autres bruitages.
var snd_cache = {}
var son_charge = null

func charger_son(nom):
	if snd_cache.has(nom):
		return snd_cache[nom]
	var flux = null
	var chemin = "res://sons/" + nom + ".wav"
	if ResourceLoader.exists(chemin):
		flux = load(chemin)
	else:
		var f = File.new()
		if f.open(chemin, File.READ) == OK:           # lecture directe si Godot ne l'a pas encore importé
			var oct = f.get_buffer(f.get_len())
			f.close()
			flux = AudioStreamSample.new()
			flux.format = AudioStreamSample.FORMAT_16_BITS
			flux.mix_rate = 32000
			flux.stereo = false
			flux.data = oct.subarray(44, oct.size() - 1)
	snd_cache[nom] = flux
	return flux

func jouer_son(nom, db = 4.0, hauteur = 1.0):
	var flux = charger_son(nom)
	if flux == null:
		return null
	var sp = AudioStreamPlayer3D.new()
	sp.stream = flux
	sp.unit_db = db
	sp.unit_size = 30.0
	sp.max_distance = 700.0
	sp.pitch_scale = hauteur
	sp.autoplay = true
	sp.connect("finished", sp, "queue_free")
	add_child(sp)
	return sp

func demarrer_son_charge():
	arreter_son_charge()
	var flux = charger_son("plasma_charge")
	if flux == null:
		return
	flux = flux.duplicate()
	flux.loop_mode = AudioStreamSample.LOOP_FORWARD
	flux.loop_begin = 0
	flux.loop_end = flux.data.size() / 2
	son_charge = AudioStreamPlayer3D.new()
	son_charge.stream = flux
	son_charge.unit_db = 0.0
	son_charge.unit_size = 30.0
	son_charge.pitch_scale = 0.8
	son_charge.autoplay = true
	add_child(son_charge)

func arreter_son_charge():
	if son_charge != null and is_instance_valid(son_charge):
		son_charge.queue_free()
	son_charge = null

# ---------------- boules de feu ----------------

func tir_presse():
	var souris = Input.is_mouse_button_pressed(BUTTON_LEFT) and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	return souris or Input.is_key_pressed(KEY_F) or Input.get_joy_axis(0, 7) > 0.5 or bouton(7)

func peut_tirer():
	return joueur != null and (etat == Etat.SOL or etat == Etat.VOL)

func commencer_charge():
	tir_phase = 1
	demarrer_son_charge()
	charge_t = 0.0
	tir_parti = false
	tir_super = false
	tir_mega = false
	if anim_tete != null:
		anim_tete.play("tir", 0.15)
		anim_tete.playback_speed = VITESSE_ANIM_TIR
	elif a_fire != "" and etat == Etat.SOL:
		jouer(a_fire, 1.0, 0.2)
		verrou = 1.5

func position_tir():
	if anim_tete != null and anim_tete.is_playing():
		return anim_tete.current_animation_position
	return POS_FIN_TIR + 1.0

func relacher():
	tir_phase = 2
	arreter_son_charge()
	t_lib = 0.0
	tir_super = charge_t >= charge_super_min
	tir_mega = charge_t >= charge_mega_min
	if anim_tete != null:
		anim_tete.playback_speed = VITESSE_ANIM_TIR
	barre_charge.visible = false
	texte_charge.visible = false

func annuler_tir():
	tir_phase = 0
	arreter_son_charge()
	charge_t = 0.0
	if anim_tete != null and anim_tete.is_playing():
		anim_tete.stop()
	if orbe != null:
		orbe_actif(false)
		orbe_particules.emitting = false
	if dos_lumiere != null:
		maj_dos(false, 0.0, 0.0)
	if barre_charge != null:
		barre_charge.visible = false
		texte_charge.visible = false

func gerer_tir(delta):
	var presse = tir_presse()
	if tir_phase == 0:
		if presse and not presse_prec and recharge <= 0.0 and peut_tirer():
			commencer_charge()
	elif tir_phase == 1:
		if not peut_tirer():
			annuler_tir()
		else:
			charge_t = min(charge_t + delta, charge_max)
			# on garde la gueule ouverte tant qu'on maintient
			if anim_tete != null and anim_tete.is_playing() and anim_tete.current_animation_position >= POS_PAUSE_TIR:
				anim_tete.seek(POS_PAUSE_TIR, true)
				anim_tete.playback_speed = 0.0
			maj_charge_visuel(delta)
			if not presse or charge_t >= charge_max:
				relacher()
	elif tir_phase == 2:
		t_lib += delta
		var p = position_tir()
		if not tir_parti and (p >= POS_TIR or p > POS_FIN_TIR or t_lib > 1.2):
			tir_parti = true
			lancer_boule(tir_super, tir_mega)
			if tir_mega:
				jouer_son("plasma_mega", 8.0)
				jouer_son("rugissement", 2.0, 1.15)
			elif tir_super:
				jouer_son("plasma_super", 6.0)
			else:
				jouer_son("plasma_tir", 4.0)
			maj_dos(false, 0.0, delta)
			recharge = cooldown_boule
			orbe_actif(false)
			orbe_particules.emitting = false
		if tir_parti and (p >= POS_FIN_TIR or t_lib > 1.6):
			if anim_tete != null and anim_tete.is_playing():
				anim_tete.stop()
			tir_phase = 0
		elif not tir_parti:
			maj_charge_visuel(delta)
	presse_prec = presse

func position_bouche():
	var avant = -global_transform.basis.z
	var pos = global_transform.origin + avant * 2.0 + Vector3(0, 0.5, 0)
	if skeleton != null:
		var i = chercher_os("head")
		if i != -1:
			pos = (skeleton.global_transform * skeleton.get_bone_global_pose(i)).origin
			pos += avant * 1.1 + Vector3(0, -0.1, 0)
	return pos

func maj_charge_visuel(delta):
	var k = clamp(charge_t / charge_super_min, 0.0, 1.0)
	var super_pret = charge_t >= charge_super_min
	var mega = charge_t >= charge_mega_min
	var k_mega = clamp((charge_t - charge_mega_min) / max(charge_max - charge_mega_min, 0.1), 0.0, 1.0) if mega else 0.0
	orbe_actif(true)
	orbe.global_transform = Transform(global_transform.basis.orthonormalized(), position_bouche())
	var taille = 0.25 + k * 0.9
	if mega:
		taille = 1.9 + k_mega * 1.3 + sin(OS.get_ticks_msec() * 0.04) * 0.12
	elif super_pret:
		taille = 1.3 + sin(OS.get_ticks_msec() * 0.03) * 0.08
	if orbe_fb != null:
		orbe.scale = Vector3.ONE * taille
		orbe_fb_mat.set_shader_param("centre", orbe.global_transform.origin)
		orbe_fb_mat.set_shader_param("unite", echelle_boule_fb * taille)
	else:
		orbe.scale = Vector3(1.0, 0.55, 1.35) * taille
	if son_charge != null:
		son_charge.pitch_scale = 0.8 + k * 0.9 + k_mega * 0.5
	orbe_lumiere.light_energy = 1.5 + k * 3.0 + k_mega * 7.0
	orbe_mat.set_shader_param("coeur", Color(0.6, 0.9, 1.0).linear_interpolate(Color(1, 1, 1), 1.0 if super_pret else k * 0.5))
	orbe_mat.set_shader_param("pulsation", 25.0 + k * 40.0 + k_mega * 40.0)
	orbe_particules.emitting = tir_phase == 1 and charge_t > 0.25
	var n_part = 40
	if mega:
		n_part = 120
	elif super_pret:
		n_part = 80
	if orbe_particules.amount != n_part:
		orbe_particules.amount = n_part
	barre_charge.visible = tir_phase == 1
	barre_charge.value = charge_t
	texte_charge.visible = tir_phase == 1
	if mega:
		texte_charge.text = "MÉGA TIR PRÊT !  (relâche)   Maintiens BOOST au tir = téléportation à " + str(int(distance_teleport)) + " m"
	elif super_pret:
		texte_charge.text = "SUPER TIR PRÊT !  (relâche)   ou continue jusqu'à 5 s pour le MÉGA TIR"
	else:
		texte_charge.text = "Charge..."
	if tir_phase == 1:
		secousse = max(secousse, 0.1 + k * 0.25 + k_mega * 0.4)
	maj_dos(mega, k_mega, delta)

func lancer_boule(est_super, mega = false):
	if joueur == null:
		return
	var jeu_q = get_node_or_null("/root/Jeu")
	if jeu_q != null and jeu_q.has_method("progres"):
		jeu_q.progres("super_tir" if est_super else "tir", 1)
		if mega:
			jeu_q.progres("mega_tir", 1)
	var avant = -global_transform.basis.z
	var pos = position_bouche()
	# on vise le point au centre de l'écran
	var origine = cam.global_transform.origin
	var dcam = -cam.global_transform.basis.z
	var arrivee = origine + dcam * 400.0
	var res = get_world().direct_space_state.intersect_ray(origine, arrivee, [self, joueur])
	if not res.empty():
		arrivee = res.position
	var dir = (arrivee - pos).normalized()
	if dir.dot(avant) < 0.3:
		dir = avant
	var b = Boule.new()
	b.direction = dir
	if mega:
		b.speed = vitesse_mega
		b.degats = degats_mega
		b.taille = taille_mega
		b.rayon_explosion = rayon_mega
	else:
		b.speed = vitesse_super if est_super else vitesse_boule
		b.degats = degats_super if est_super else degats_boule
		b.taille = taille_super if est_super else 1.0
		b.rayon_explosion = rayon_super if est_super else 0.0
	dir = viser_verrou(pos, dir, b.speed)
	b.direction = dir
	b.ignore = [self, joueur]
	b.shader_plasma = SHADER_PLASMA
	b.shader_queue = SHADER_QUEUE
	b.modele = fb_scene
	b.krok = self
	b.echelle_fb = echelle_boule_fb
	b.son_impact = charger_son("plasma_impact")
	get_tree().current_scene.add_child(b)
	var haut = Vector3.UP if abs(dir.y) < 0.98 else Vector3.RIGHT
	b.global_transform = Transform(Basis(), pos).looking_at(pos + dir, haut)
	flash_bouche(pos, est_super)
	secousse = 1.5 if mega else (1.0 if est_super else 0.4)
	if mega and boost_demande():
		teleporter()

# ---------------- physique ----------------

func _physics_process(delta):
	maj_ecume(delta)
	if attente > 0.0:
		attente -= delta
		return
	verrou = max(verrou - delta, 0.0)
	recharge = max(recharge - delta, 0.0)
	t_etat += delta

	# commandes lissées : virages et montées progressifs
	var l = clamp(lissage_commandes * delta, 0.0, 1.0)
	virage_lisse = lerp(virage_lisse, virage_clavier(), l)
	tangage_lisse = lerp(tangage_lisse, tangage_clavier(), l)
	# roulis : le dragon s'incline d'abord, puis tourne (le virage découle de l'inclinaison)
	var roulis_cible = 0.0
	if etat == Etat.VOL and joueur != null:
		roulis_cible = virage_lisse * roulis_max
	if etat != Etat.CHUTE:
		roulis = lerp(roulis, roulis_cible, clamp(reponse_roulis * delta, 0.0, 1.0))
	# le roulis est appliqué autour de l'axe avant du dragon (et pas de l'axe du modèle)
	var signe = -1.0 if inverser_roulis else 1.0
	var b = Basis(Vector3(0, 0, 1), roulis * signe) * Basis(Vector3.UP, deg2rad(orientation_modele_deg))
	modele.transform.basis = b.scaled(base_echelle)

	# vol fluide : l'arbre d'animation gère les ailes en vol ; les autres états (décollage, atterrissage, acrobaties...) gardent les animations classiques
	var veut_arbre = arbre != null and verrou <= 0.0 and (etat == Etat.VOL or etat == Etat.ATTENTE or etat == Etat.CHUTE or etat == Etat.ATTERRISSAGE_APPROCHE)
	activer_arbre(veut_arbre)
	if arbre_actif:
		maj_arbre(delta)

	match etat:
		Etat.SOL:
			sol(delta)
		Etat.DECOLLAGE:
			decollage(delta)
		Etat.VOL:
			vol(delta)
		Etat.ATTERRISSAGE_APPROCHE:
			approche_atterrissage(delta)
		Etat.ATTERRISSAGE:
			atterrissage(delta)
		Etat.PLONGEON:
			plongeon(delta)
		Etat.CAPTURE:
			capture(delta)
		Etat.REMONTEE:
			remontee(delta)
		Etat.ATTENTE:
			attente_en_vol(delta)
		Etat.CHUTE:
			chute(delta)
	maj_combat(delta)
	maj_ailes(delta)

# ---------------- méga tir : écailles du dos bleues + éclairs ----------------

func liste_meshes(n):
	var r = []
	if n is MeshInstance:
		r.append(n)
	for c in n.get_children():
		r += liste_meshes(c)
	return r

func creer_dos():
	var sh = Shader.new()
	sh.code = SHADER_ECAILLES
	mat_ecailles = ShaderMaterial.new()
	mat_ecailles.shader = sh
	mat_ecailles.set_shader_param("intens", 0.0)
	if not mesh_nf():
		mat_ecailles.set_shader_param("crete_h", creer_tex_crete())
	# le shader d'écailles s'ajoute par-dessus le matériau du corps (sans le remplacer)
	for mi in liste_meshes(self):
		var nom = mi.name.to_lower()
		if mi.mesh == null or nom.find("eye") != -1 or nom.find("teeth") != -1 or nom.find("gums") != -1 or nom.find("tongue") != -1 or nom.find("saddle") != -1 or nom.find("tailfin") != -1:
			continue
		if mesh_nf() and nom.find("nightfury") == -1:
			continue          # modèle mixte : le corps d'origine garde ses matériaux, seuls les pieds et la crête Night Fury sont traités
		for i in range(mi.mesh.get_surface_count()):
			var m = mi.get_active_material(i)
			if m is SpatialMaterial and m.resource_name.begins_with("Peau_"):
				# peau intégrée au .glb : on garde sa texture pour pouvoir la poser sur le corps
				peaux_integrees[m.resource_name.substr(5)] = m.albedo_texture
				continue
			if m is SpatialMaterial:
				var d = m.duplicate()
				if mesh_nf():
					peau_mats.append(d)
					if not m.emission_enabled:
						mi.set_surface_material(i, d)
						continue
				if mesh_nf():
					d.emission_operator = SpatialMaterial.EMISSION_OP_MULTIPLY   # la couleur est masquée par la carte d'émission : seule la crête brille
					d.emission = Color(0.0, 0.0, 0.0)          # au repos la crête garde la couleur de la texture ; elle ne s'illumine qu'en puissance
					d.emission_energy = 1.0
				mi.set_surface_material(i, d)
				ecailles_mats.append(d)
				ecailles_base[d] = [d.emission, d.emission_energy]
	eclairs = ImmediateGeometry.new()
	var em = SpatialMaterial.new()
	em.flags_unshaded = true
	em.flags_transparent = true
	em.vertex_color_use_as_albedo = true
	em.params_cull_mode = SpatialMaterial.CULL_DISABLED
	em.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
	eclairs.material_override = em
	eclairs.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(eclairs)
	dos_lumiere = OmniLight.new()
	dos_lumiere.light_color = Color(0.3, 0.6, 1.0)
	dos_lumiere.omni_range = 8.0
	dos_lumiere.light_energy = 0.0
	dos_lumiere.shadow_enabled = false
	add_child(dos_lumiere)
	dos_particules = particules_plasma(50, 0.6, 0.05, false)
	dos_particules.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
	dos_particules.emission_sphere_radius = 0.4
	dos_particules.direction = Vector3.UP
	dos_particules.spread = 70.0
	dos_particules.initial_velocity = 2.5
	add_child(dos_particules)

# Mesure la vraie crête du modèle : pour chaque tranche z du corps, la hauteur la plus haute près de l'axe.
func creer_tex_crete():
	var n = 280
	var h = []
	for i in range(n):
		h.append(-9.0)
	for mi in liste_meshes(self):
		if mi.mesh == null or mi.name.to_lower().find("body") == -1:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var arr = mi.mesh.surface_get_arrays(si)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			for v in arr[Mesh.ARRAY_VERTEX]:
				if abs(v.x) < 0.13:
					var bi = int(clamp((v.z + 4.2) / 5.6 * (n - 1), 0, n - 1))
					h[bi] = max(h[bi], v.y)
	# trous éventuels : on recopie la valeur voisine
	var dernier = 0.0
	for i in range(n):
		if h[i] < -8.0:
			h[i] = dernier
		dernier = h[i]
	var img = Image.new()
	img.create(n, 1, false, Image.FORMAT_RF)
	img.lock()
	for i in range(n):
		var m = h[i]
		for j in [i - 1, i + 1]:
			if j >= 0 and j < n:
				m = max(m, h[j])
		img.set_pixel(i, 0, Color(m, 0, 0, 1))
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, 0)           # sans filtre ni mipmaps : valeurs exactes
	return tex

# hauteur du dos (au centre) selon la position z dans le modèle : sert à poser les plaques sur le corps
const DOS_Z = [1.0, 0.85, 0.63, 0.2, 0.0, -0.2, -0.4, -0.62, -0.83, -1.05, -1.25, -1.45, -1.65, -1.87, -2.1, -2.3, -2.7, -3.1, -3.4, -3.8]
const DOS_Y = [0.08, 0.156, 0.127, 0.26, 0.29, 0.322, 0.332, 0.286, 0.219, 0.119, 0.055, 0.006, -0.027, -0.067, -0.098, -0.125, -0.16, -0.175, -0.185, -0.2]

func hauteur_dos(z):
	for i in range(DOS_Z.size() - 1):
		if z <= DOS_Z[i] and z >= DOS_Z[i + 1]:
			var f = (DOS_Z[i] - z) / (DOS_Z[i] - DOS_Z[i + 1])
			return lerp(DOS_Y[i], DOS_Y[i + 1], f)
	return DOS_Y[DOS_Y.size() - 1]

# Lame courbe et lisse, comme les plaques du film : large à la base, pointe fine recourbée vers l'arrière (queue = -z)
func creer_lame(h, largeur):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = 12
	var anneaux = []
	for i in range(n + 1):
		var t = float(i) / n
		var c = -h * 0.3 * pow(t, 1.8)
		var evase = 1.0 + 0.45 * pow(1.0 - t, 6.0)           # la base s'élargit et se fond dans la peau
		var w = largeur * 0.5 * pow(1.0 - t, 0.75) * evase + 0.012 * (1.0 - t)
		var e = (0.055 * (1.0 - pow(t, 1.25)) + 0.008) * evase
		var y = t * h - 0.05 * (1.0 - t)                      # pied enterré sous la surface
		anneaux.append([Vector3(0, y, c + w), Vector3(e, y, c), Vector3(0, y, c - w * 0.75), Vector3(-e, y, c)])
	for i in range(n):
		for j in range(4):
			var j2 = (j + 1) % 4
			var a = anneaux[i][j]
			var b = anneaux[i][j2]
			var c2 = anneaux[i + 1][j2]
			var d = anneaux[i + 1][j]
			for v in [a, b, c2, a, c2, d]:
				var cen = Vector3(0, v.y, -h * 0.3 * pow(clamp(v.y / h, 0.0, 1.0), 1.8))
				st.add_normal((v - cen).normalized() if (v - cen).length() > 0.0001 else Vector3.UP)
				st.add_vertex(v)
	return st.commit()

func creer_plaques():
	if skeleton == null or not plaques_dorsales:
		return
	var zs = [0.45, 0.1, -0.25, -0.62, -1.0, -1.42, -1.88, -2.4, -3.0]
	var hs = [0.30, 0.46, 0.58, 0.60, 0.55, 0.46, 0.36, 0.27, 0.19]
	var os_noms = []
	for i in range(skeleton.get_bone_count()):
		var nom = skeleton.get_bone_name(i)
		if nom == "neck_1" or nom == "spine_front" or nom == "spine_rear" or nom.begins_with("tail_"):
			os_noms.append(i)
	for n in range(zs.size()):
		var z = zs[n]
		var h = hs[n]
		# os le plus proche (dans la pose de repos)
		var best = os_noms[0]
		var dmin = 1e20
		for i in os_noms:
			var d = abs(rest_global(i).origin.z - z)
			if d < dmin:
				dmin = d
				best = i
		var ba = BoneAttachment.new()
		ba.bone_name = skeleton.get_bone_name(best)
		skeleton.add_child(ba)
		var pivot = Spatial.new()
		ba.add_child(pivot)
		var repos = Transform(Basis(), Vector3(0, hauteur_dos(z) - 0.02, z))
		pivot.transform = rest_global(best).affine_inverse() * repos
		var prisme = creer_lame(h, 0.26 + h * 0.5)
		var sh = Shader.new()
		sh.code = SHADER_PLAQUE
		var mat = ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_param("hauteur", h)
		var mi = MeshInstance.new()
		mi.mesh = prisme
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		# halo lumineux autour de la plaque
		var halo = MeshInstance.new()
		halo.mesh = prisme
		var hm = plasma_mat(Color(0.25, 0.55, 1.0), Color(0.1, 0.3, 1.0), 0.0)
		halo.material_override = hm
		halo.scale = Vector3(3.2, 1.12, 1.5)
		halo.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(halo)
		hm.set_shader_param("intens", 0.0)
		halo.visible = false
		pivot.scale = Vector3(1.0, IDLE_PLAQUE, 1.0)
		plaques.append({"pivot": pivot, "mat": mat, "halo_mat": hm, "halo": halo, "h": h, "u": float(n) / float(zs.size() - 1)})

func maj_plaques(k):
	# les crêtes grandissent et s'allument une à une, de la queue vers la tête (u = 1 : queue)
	for p in plaques:
		var g = clamp(k * 1.6 - p.u * 0.6, 0.0, 1.0)
		p.pivot.scale = Vector3(1.0, lerp(IDLE_PLAQUE, 1.0, g), 1.0)
		p.mat.set_shader_param("intens", g)
		p.halo.visible = g > 0.05
		p.halo_mat.set_shader_param("intens", 0.1 + 0.2 * g)

func cacher_plaques():
	for p in plaques:
		p.pivot.visible = true
		p.pivot.scale = Vector3(1.0, IDLE_PLAQUE, 1.0)
		p.mat.set_shader_param("intens", 0.0)
		p.halo.visible = false

func activer_ecailles(on):
	if mesh_nf():
		if not on:
			regler_crete(-1.0)
		return
	for m in ecailles_mats:
		m.next_pass = mat_ecailles if on else null

# Night Fury : la crête s'allume grâce à la carte d'émission du modèle (seules les zones lumineuses de la texture brillent)
func regler_crete(i):
	if not mesh_nf():
		mat_ecailles.set_shader_param("intens", max(i, 0.0))
		return
	var pulse = 0.88 + 0.12 * sin(t_vie * 14.0)
	for m in ecailles_mats:
		var b = ecailles_base[m]
		if i < 0.0:
			m.emission = b[0]
			m.emission_energy = b[1]
		else:
			m.emission = Color(0.1, 0.5, 1.0)
			m.emission_energy = (0.3 + i * 1.7) * pulse

# points le long du dos (queue -> cou), dans le repère du dragon
func points_dos():
	var pts = []
	if skeleton == null:
		return pts
	var inv = global_transform.affine_inverse()
	for nom in ["tail_4", "tail_3", "tail_2", "tail_1", "spine_rear", "spine_front", "neck_1", "neck_2"]:
		if nom == "neck_2" and nouveau_rig():
			continue
		var i = chercher_os(nom)
		if i != -1:
			var w = (skeleton.global_transform * skeleton.get_bone_global_pose(i)).origin
			pts.append(inv.xform(w) + Vector3(0, 0.2, 0))
	return pts

func point_sur(ligne, u):
	var n = ligne.size()
	var s = clamp(u, 0.0, 1.0) * (n - 1)
	var i = int(s)
	var f = s - i
	return ligne[i].linear_interpolate(ligne[min(i + 1, n - 1)], f)

func nouveaux_eclairs(_ligne, k):
	bolts = []
	var pointes = []
	var inv = global_transform.affine_inverse()
	for p in plaques:
		if p.pivot.visible:
			pointes.append(inv.xform(p.pivot.global_transform.xform(Vector3(0, p.h * 0.9, 0))))
	if pointes.size() < 2:
		return
	var nb = 1 + int(k * 2.0)
	for _n in range(nb):
		var i = randi() % (pointes.size() - 1)
		var a = pointes[i]
		var b = pointes[i + 1]
		var pts = [a]
		var seg = 5
		for s in range(1, seg):
			var f = float(s) / seg
			var q = a.linear_interpolate(b, f)
			q += Vector3(rand_range(-1, 1), rand_range(-0.2, 1.0), rand_range(-1, 1)) * 0.07 * (0.6 + k)
			pts.append(q)
		pts.append(b)
		bolts.append(pts)

func dessiner_eclairs():
	eclairs.clear()
	var cam_l = to_local(cam.global_transform.origin)
	for pts in bolts:
		eclairs.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		eclairs.set_color(Color(0.75, 0.92, 1.0, 1.0))
		var n = pts.size()
		for i in range(n):
			var d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
			var side = d.cross(cam_l - pts[i]).normalized() * 0.03
			eclairs.add_vertex(pts[i] - side)
			eclairs.add_vertex(pts[i] + side)
		eclairs.end()

func maj_dos(actif, k, delta):
	if actif != dos_actif:
		dos_actif = actif
		activer_ecailles(actif)
		dos_particules.emitting = actif
		if not actif:
			eclairs.clear()
			bolts = []
			dos_lumiere.light_energy = 0.0
			regler_crete(-1.0)
			cacher_plaques()
	if not actif:
		return
	regler_crete(min(k * 1.4 + 0.15, 1.0))
	maj_plaques(clamp(k * 1.3 + 0.1, 0.0, 1.0))
	var ligne = points_dos()
	if ligne.size() < 2:
		return
	var milieu = ligne[ligne.size() / 2]
	dos_lumiere.translation = milieu + Vector3(0, 0.5, 0)
	dos_lumiere.light_energy = (1.0 + k * 3.0) * (0.7 + 0.3 * randf())
	dos_particules.translation = milieu
	t_eclair -= delta
	if not eclairs_actifs:
		eclairs.clear()
		return
	if t_eclair <= 0.0:
		t_eclair = rand_range(0.04, 0.09)
		nouveaux_eclairs(ligne, k)
	dessiner_eclairs()

# téléportation vers l'avant (méga tir + boost)
func teleporter():
	if etat != Etat.VOL:
		return
	var dir = -global_transform.basis.z
	var o = global_transform.origin
	var dest = o + dir * distance_teleport
	var res = get_world().direct_space_state.intersect_ray(o, dest + dir * 4.0, [self, joueur])
	if not res.empty():
		dest = res.position - dir * 5.0
		if o.distance_to(dest) < 8.0:
			return
	flash_bouche(o, true)
	global_transform.origin = dest
	flash_bouche(dest, true)
	var deplacement = dest - o
	cam_pivot.global_transform.origin += deplacement * 0.75      # la caméra suit presque tout de suite
	secousse = 1.5

# ---------------- marche au sol ----------------

# Crée l'animation "Marche" à partir de la pose d'Idle : les pattes, la queue, la tête et le corps bougent en cycle.
# Pas de "Marche" dans le .glb, donc on la fabrique ici (allure en diagonale : patte avant G + arrière D, puis l'inverse).
func creer_marche():
	if anim == null or skeleton == null or a_idle == "":
		return
	if nouveau_rig():
		var w = chercher("walk")
		if w != "":
			anim.get_animation(w).loop = true
			a_marche = w
			return
	var src = anim.get_animation(a_idle)
	var marche = Animation.new()
	marche.length = 1.0
	marche.loop = true
	var pas = 12
	var amp = deg2rad(amplitude_pas_deg)
	for i in range(src.get_track_count()):
		if src.track_get_type(i) != Animation.TYPE_TRANSFORM or src.track_get_key_count(i) == 0:
			continue
		var chemin = str(src.track_get_path(i))
		if chemin.find(":") == -1:
			continue
		var nom_os = chemin.get_slice(":", 1)
		var idx = skeleton.find_bone(nom_os)
		if idx == -1:
			continue
		var base = src.track_get_key_value(i, 0)
		var inv = rest_global(idx).basis.orthonormalized().inverse()
		var axe_x = inv.xform(Vector3.RIGHT).normalized()     # axe latéral du dragon, exprimé dans l'os
		var axe_y = inv.xform(Vector3.UP).normalized()        # axe vertical
		var k = marche.add_track(Animation.TYPE_TRANSFORM)
		marche.track_set_path(k, src.track_get_path(i))
		for s in range(pas + 1):
			var p = float(s) / float(pas)
			var q = Quat(base["rotation"])
			var loc = base["location"]
			var phi = 0.0
			var ax = 0.0
			var ay = 0.0
			if nom_os == "leg_front_upper.R" or nom_os == "leg_hind_upper.L":
				phi = 0.5
			if nom_os.begins_with("leg_front_upper") or nom_os.begins_with("leg_hind_upper"):
				ax = amp * sin(TAU * (p + phi))                # patte en avant puis en arrière
			elif nom_os.begins_with("leg_front_lower") or nom_os.begins_with("leg_hind_lower"):
				if nom_os.ends_with(".R") == nom_os.begins_with("leg_front"):
					phi = 0.5
				ax = -amp * 0.9 * max(0.0, cos(TAU * (p + phi)))   # genou plié quand la patte passe en avant
			elif nom_os == "spine_front":
				ay = deg2rad(4.0) * sin(TAU * p)
			elif nom_os == "head":
				ax = deg2rad(3.0) * sin(TAU * p * 2.0)
				ay = -deg2rad(4.0) * sin(TAU * p)
			elif nom_os.begins_with("tail_"):
				var n = int(nom_os.substr(5, 1))
				ay = deg2rad(7.0) * sin(TAU * p - n * 0.7)
			elif nom_os == "root":
				loc = loc + Vector3(0, 0.025 * cos(TAU * p * 2.0), 0)
			# le signe est choisi pour qu'une valeur positive de "ax" porte la patte vers l'avant
			var rot = q * Quat(axe_x, -ax) * Quat(axe_y, ay)
			marche.track_insert_key(k, p, {"location": loc, "rotation": rot, "scale": base["scale"]})
	anim.add_animation("Marche", marche)
	a_marche = "Marche"

# ---------------- etats ----------------

func sol(delta):
	vitesse_courante = 0.0
	var marche = false
	var v_sol = 0.0
	if joueur != null:
		# Harold est sur le dos : on marche (Z/S avancer, Q/D tourner, Maj = courir)
		var av = tangage_lisse
		var tourne = virage_lisse
		var course = boost_demande()
		v_sol = av * (vitesse_course if course else vitesse_marche)
		if av < 0.0:
			v_sol *= 0.5
		rotate_y(tourne * virage_sol * delta)
		transform = transform.orthonormalized()
		marche = abs(av) > 0.1 or abs(tourne) > 0.15
		if marche and a_marche != "":
			var rythme = clamp(abs(v_sol) / vitesse_marche, 0.0, 2.2)
			if rythme < 0.6:
				rythme = 0.6                  # on tourne sur place : pas lents
			jouer_auto(a_marche, rythme)
		else:
			jouer_auto(a_idle, 1.0)
	else:
		jouer_auto(a_idle, 1.0)
	vitesse_sol = lerp(vitesse_sol, v_sol, clamp(6.0 * delta, 0.0, 1.0))
	var avant = -global_transform.basis.z
	velocite.x = avant.x * vitesse_sol
	velocite.z = avant.z * vitesse_sol
	velocite.y = max(velocite.y - gravite * delta, -40.0)
	if is_on_floor():
		velocite = move_and_slide_with_snap(velocite, Vector3.DOWN * 0.6, Vector3.UP, true, 4, deg2rad(50.0))
	else:
		velocite = move_and_slide(velocite, Vector3.UP, true, 4, deg2rad(50.0))

func decollage(_delta):
	jouer(a_takeoff, 1.0, 0.3)
	var duree = duree_anim(a_takeoff, 3.0)
	var attente_bond = 1.0
	if t_etat < attente_bond:
		var _r1 = move_and_slide(Vector3(0, -2, 0), Vector3.UP)
	else:
		var k = clamp((t_etat - attente_bond) / max(duree - attente_bond, 0.1), 0.0, 1.0)
		vitesse_courante = lerp(0.0, vitesse_vol, k)
		var vy = vitesse_montee * sin(k * PI)
		velocite = -global_transform.basis.z * vitesse_courante + Vector3.UP * vy
		var _r2 = move_and_slide(velocite, Vector3.UP)
	if t_etat >= duree:
		if cible != null:
			changer_etat(Etat.PLONGEON)
		elif joueur != null:
			changer_etat(Etat.VOL)
		else:
			changer_etat(Etat.ATTENTE)

func vol(delta):
	if joueur == null:
		changer_etat(Etat.ATTENTE)
		return
	t_croisiere += delta
	if t_ressource > 0.0:
		t_ressource -= delta
		viser_pitch(deg2rad(6.0), 3.5, delta)      # il se redresse vite après la chute libre
	var tangage = tangage_lisse
	var virage = virage_lisse
	var pitch = pitch_actuel()
	if t_mer > 0.0:
		tangage = max(tangage, 0.0)        # pas question de replonger tout de suite
		virage *= 0.4
	if (tangage > 0.0 and pitch > deg2rad(80.0)) or (tangage < 0.0 and pitch < deg2rad(-80.0)):
		tangage = 0.0
	# tangage avec inertie : le nez répond progressivement
	tangage_vit = lerp(tangage_vit, tangage * vitesse_tangage, clamp(3.0 * delta, 0.0, 1.0))
	rotate_object_local(Vector3.RIGHT, tangage_vit * delta)
	# décrochage : trop lent, le nez tombe
	if vitesse_courante < vitesse_mini and pitch > deg2rad(-60.0):
		rotate_object_local(Vector3.RIGHT, -(vitesse_mini - vitesse_courante) * 0.03 * delta)
	# remise à plat douce quand on ne pousse ni ne tire
	if abs(tangage) < 0.05 and retour_a_plat > 0.0:
		viser_pitch(0.0, retour_a_plat, delta)
	# le virage découle de l'inclinaison, un peu plus serré quand on est lent
	var serre = clamp(vitesse_vol / max(vitesse_courante, 10.0), 0.7, 1.5)
	rotate_y((roulis / max(roulis_max, 0.01)) * vitesse_virage * serre * delta)
	transform = transform.orthonormalized()
	var boost = boost_demande()
	var frein = Input.is_key_pressed(KEY_CONTROL) or bouton(10)
	if t_battement > 0.0:
		t_battement -= delta
		rotate_object_local(Vector3.RIGHT, 0.35 * delta)          # le battement relève un peu le nez
	anim_de_vol(virage, tangage, boost, pitch)
	if t_battement > 0.0:
		jouer(a_flap, 1.9, 0.1)
	# la vitesse dépend de la pente : on ralentit en montant, on accélère en piquant
	var pente = (-global_transform.basis.z).y
	var v_cible = vitesse_boost if boost else vitesse_vol
	# un virage serré coûte un peu de vitesse
	v_cible -= abs(virage) * 6.0
	v_cible = clamp(v_cible - pente * facteur_pente, vitesse_mini * 0.6, vitesse_plongeon_max)
	if t_battement > 0.0:
		v_cible += puissance_battement * clamp(t_battement / 0.8, 0.0, 1.0)
	if frein:
		v_cible = lerp(v_cible, vitesse_mini * 0.75, frein_air)
	# portance : sous la vitesse mini, il s'affaisse ; en plein battement il se maintient
	if vitesse_courante < vitesse_mini:
		affaissement = (vitesse_mini - vitesse_courante) * 0.45
	avancer(v_cible, delta, 3.0 if frein else 1.5)
	maj_mer(delta)
	redresser_mer(delta)
	gerer_obstacles()

# Animation de vol :
#  - virage appuyé  : ailes inclinées (Bank_Left / Bank_Right), maintenues pendant tout le virage
#  - piqué / boost  : ailes repliées
#  - croisière      : battements puis longs planés
#  - montée / lent  : battements plus rapides
func anim_de_vol(virage, tangage, boost, pitch):
	if anim == null or verrou > 0.0 or arbre_actif:
		return
	var v = abs(virage)
	var cote = 0
	if v > 0.45 or (bank_actif != 0 and v > 0.2 and sign(virage) == bank_actif):
		cote = 1 if virage > 0 else -1
	var nom_bank = a_bank_g if cote > 0 else a_bank_d
	if cote != 0 and nom_bank != "" and not boost and pitch > deg2rad(-35.0):
		bank_sortie = false
		if bank_actif != cote:
			bank_actif = cote
			anim.playback_speed = 1.6
			anim.play(nom_bank, 0.35)
		elif anim.current_animation == nom_bank and anim.current_animation_position >= 1.3:
			anim.playback_speed = 0.0       # on garde les ailes inclinées pendant le virage
		return
	if bank_actif != 0:
		bank_actif = 0
		bank_sortie = true
	if bank_sortie:
		var nb = a_bank_g if anim.current_animation == a_bank_g else a_bank_d
		if anim.current_animation == nb and nb != "" and anim.current_animation_position < anim.current_animation_length - 0.2:
			anim.playback_speed = 1.8      # les ailes reviennent à plat avant de rebattre
			return
		bank_sortie = false
	if boost:
		jouer(a_boost, 1.0, 0.25)
	elif pitch < deg2rad(-35.0):
		jouer(a_dive, 1.0, 0.25)
	elif tangage > 0.1 or vitesse_courante < vitesse_vol * 0.8:
		jouer(a_flap, 1.0 + max(tangage, 0.0) * 0.4, 0.3)
	elif pitch < deg2rad(-10.0) or tangage < -0.1:
		jouer(a_glide, 1.0, 0.3)
	else:
		# croisière : quelques battements, puis plané
		if fmod(t_croisiere, 7.0) < 3.0:
			jouer(a_flap, 1.0, 0.4)
		else:
			jouer(a_glide, 1.0, 0.5)

# ---------------- chute libre (R1) ----------------
# Les ailes se replient, Krokmou pique et tourne sur lui-même ; la vitesse augmente de plus en plus vite.
# Gauche / droite : on se déplace latéralement. Réappuyer sur R1 : les ailes se déplient et il se redresse.

func basculer_chute():
	if joueur == null:
		return
	if etat == Etat.VOL:
		annuler_tir()
		bank_actif = 0
		bank_sortie = false
		changer_etat(Etat.CHUTE)
		jouer_son("c_pique", 8.0)
		secousse = 0.4
	elif etat == Etat.CHUTE:
		deplier_ailes()

# Crash : si on n'a pas rouvert les ailes, Krokmou et Harold reviennent en l'air, au-dessus de l'endroit du crash.
func ecrasement():
	var p = global_transform.origin
	var fwd = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.2:
		fwd = global_transform.basis.y
		fwd.y = 0.0
	if fwd.length() < 0.2:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	var haut = max(p.y, niveau_eau) + hauteur_respawn
	global_transform = Transform(Basis(), Vector3(p.x, haut, p.z)).looking_at(Vector3(p.x, haut, p.z) + fwd, Vector3.UP)
	roulis = 0.0
	velocite = Vector3.ZERO
	vitesse_courante = vitesse_vol
	tangage_vit = 0.0
	changer_etat(Etat.VOL)
	t_ressource = 1.5
	secousse = 1.5
	yaw_cam = rotation.y
	cap_prec = rotation.y
	cam_pivot.global_transform.origin = global_transform.origin + Vector3(0, hauteur_camera, 0)
	jouer(a_flap, 1.4, 0.1)
	message("Crash ! Krokmou repart en l'air  (" + str(int(hauteur_respawn)) + " m)", 3.0)

# ---------------- combat ----------------

func est_invincible():
	return esquive_t > 0.0

# Appelé par les tirs et les charges ennemis (Boule de DragonEnnemi.gd, etc.).
func take_damage(n):
	if esquive_t > 0.0 or joueur == null:
		return
	hp_dragon -= n
	t_sans_degats = 0.0
	secousse = max(secousse, 0.9)
	if hp_dragon <= 0.0:
		hp_dragon = hp_dragon_max * 0.5
		message("Krokmou est K.O. !", 3.0)
		if etat == Etat.VOL:
			annuler_tir()
			changer_etat(Etat.CHUTE)          # il tombe : rouvre les ailes (C / R1) avant le sol !
		elif etat == Etat.SOL:
			secousse = 1.5

func esquiver():
	if esquive_cd > 0.0 or joueur == null or not (etat == Etat.SOL or etat == Etat.VOL):
		return
	var lat = global_transform.basis.x
	var gauche = virage_lisse > 0.2
	var droite = virage_lisse < -0.2
	if not gauche and not droite:
		gauche = randf() < 0.5
	esquive_dir = (-lat if gauche else lat).normalized()
	esquive_t = duree_esquive
	esquive_cd = delai_esquive
	secousse = 0.5
	var jeu_q = get_node_or_null("/root/Jeu")
	if jeu_q != null and jeu_q.has_method("progres"):
		jeu_q.progres("esquive", 1)
	if etat == Etat.VOL:
		acrobatie(a_roll_g if gauche else a_roll_d, false)

func maj_combat(delta):
	esquive_cd = max(esquive_cd - delta, 0.0)
	t_sans_degats += delta
	if t_sans_degats > 6.0 and hp_dragon < hp_dragon_max:
		hp_dragon = min(hp_dragon + regen_dragon * delta, hp_dragon_max)
	if esquive_t > 0.0:
		esquive_t -= delta
		var _c = move_and_collide(esquive_dir * (distance_esquive / max(duree_esquive, 0.05)) * delta)

# Aide à la visée : la boule part vers la cible verrouillée, en anticipant son déplacement.
func viser_verrou(pos, dir, vitesse_boule_):
	if cible_verrou == null or not is_instance_valid(cible_verrou):
		return dir
	var tp = cible_verrou.global_transform.origin + Vector3(0, 2.0, 0)
	var v = cible_verrou.get("velocite")
	var d1 = pos.distance_to(tp)
	if v is Vector3:
		tp += v * (d1 / max(vitesse_boule_, 1.0)) * 0.9
	var d2 = (tp - pos).normalized()
	if d2.dot(-global_transform.basis.z) > (0.1 if etat == Etat.VOL else 0.4):
		return d2
	return dir

func message(txt, duree):
	if msg_label == null:
		return
	msg_label.text = txt
	msg_label.visible = true
	msg_t = duree

func deplier_ailes():
	jouer_son("c_redressement", 6.0)
	changer_etat(Etat.VOL)
	t_ressource = 1.3
	secousse = 0.7
	jouer(a_flap, 1.8, 0.15)

func chute(delta):
	if joueur == null:
		changer_etat(Etat.ATTENTE)
		return
	jouer(a_glide, 1.0, 0.25)      # base : ailes planées ; maj_ailes() les replie en éventail par-dessus
	var k = clamp(t_etat / max(temps_accel_chute, 0.1), 0.0, 1.0)
	var acc = lerp(accel_chute_depart, accel_chute_max, k * k)
	vitesse_courante = min(vitesse_courante + acc * delta, vitesse_chute_max)
	viser_pitch(-deg2rad(angle_chute_deg) + tangage_lisse * deg2rad(15.0), 3.0, delta)
	# spirale : le cap tourne, la caméra suit, donc on voit toujours son dos (pas de retournement)
	var vit_rel = clamp(vitesse_courante / vitesse_chute_max, 0.0, 1.0)
	rotate_y((vrille_chute * (0.6 + 0.6 * vit_rel) + virage_lisse * virage_chute) * delta)
	transform = transform.orthonormalized()
	# il s'incline seulement du côté où l'on va, sans jamais se retourner
	var inclinaison = virage_lisse * inclinaison_chute + sin(t_etat * 1.7) * 0.05
	roulis = lerp(roulis, inclinaison, clamp(5.0 * delta, 0.0, 1.0))
	var lateral = -global_transform.basis.x * virage_lisse * derive_chute
	velocite = -global_transform.basis.z * vitesse_courante + lateral
	var _r = move_and_slide(velocite, Vector3.UP)
	if mer_solide and hauteur_mer(global_transform.origin.x, global_transform.origin.z) != null:
		if maj_mer(delta):
			deplier_ailes()          # le choc avec l'eau le remet en vol, droit devant
			t_mer = duree_redressement_mer
			return
	elif global_transform.origin.y < niveau_eau:
		ecrasement()
		return
	if is_on_floor():
		deplier_ailes()          # plus de crash : il se rattrape tout seul
		t_mer = duree_redressement_mer
		secousse = 1.0
		return
	if ouverture_auto and t_etat > 0.6 and altitude_reelle() < max(40.0, vitesse_courante * 0.6 + 12.0):
		deplier_ailes()

# ---- Repli des ailes en éventail ----
# Les os du bras, de l'avant-bras et de la main balaient vers l'arrière (axe vertical de chaque os), puis les 4 doigts se
# resserrent comme un éventail qu'on ferme. Les mouvements sont décalés dans le temps : le bras part d'abord, l'éventail se
# referme en dernier. Appliqué par-dessus l'animation avec set_bone_custom_pose.
const ECART_DOIGTS = [["finger2.", 20.28, 1], ["finger3.", 41.45, 2], ["finger4.", 59.16, 3], ["finger5.", 79.27, 4]]   # écart (°) au doigt 1 quand l'aile est ouverte

func doux(x):
	x = clamp(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

var ep_pos = {"L": Vector3.ZERO, "R": Vector3.ZERO}
var ep_vit = {"L": Vector3.ZERO, "R": Vector3.ZERO}
var t_vie = 0.0

# Épaules : ressorts amortis. Elles suivent les virages (l'épaule extérieure monte), respirent, tremblent un peu dans le
# vent et se serrent vers le corps pendant la chute. Le coude et la main suivent avec du retard (mouvement en cascade).
func maj_epaules(delta):
	t_vie += delta
	var vit = clamp(vitesse_courante / max(vitesse_boost, 1.0), 0.0, 1.0)
	var chute_k = pli_ailes
	for cote in ["L", "R"]:
		var sgn = 1.0 if cote == "L" else -1.0
		var ph = 0.0 if cote == "L" else 1.7
		var cible = Vector3.ZERO
		if epaules_vivantes and etat != Etat.SOL:
			cible.x = -virage_lisse * sgn * 0.16 + tangage_lisse * 0.10 + sin(t_vie * 1.4 + ph) * 0.045
			cible.x += sin(t_vie * 2.9 + ph * 2.0) * 0.03 * (0.3 + vit)
			cible.y = virage_lisse * 0.10 * sgn + sin(t_vie * 1.1 + ph + 1.0) * 0.035
			cible.z = sin(t_vie * 2.3 + ph) * 0.02 * (0.3 + vit)
			# chute : les épaules se creusent vers l'avant et se rapprochent du corps pour protéger Harold
			cible += Vector3(0.30, 0.20 * sgn, 0.0) * chute_k
			cible.x += sin(t_vie * 17.0 + ph) * 0.02 * chute_k * vit
		var k = 70.0
		var c = 11.0
		var v = ep_vit[cote]
		v += (k * (cible - ep_pos[cote]) - c * v) * delta
		ep_vit[cote] = v
		ep_pos[cote] += v * delta

func maj_ailes(delta):
	if skeleton == null:
		return
	var cible_pli = 1.0 if (etat == Etat.CHUTE and pli_ailes_deg > 0.0) else 0.0
	pli_ailes = move_toward(pli_ailes, cible_pli, delta / (0.6 if cible_pli > 0.5 else 0.5))
	maj_epaules(delta)
	if pli_ailes == 0.0 and etat == Etat.SOL and ep_pos["L"].length() < 0.002:
		for o in os_ailes:
			skeleton.set_bone_custom_pose(o[0], Transform())
		return
	if nouveau_rig():
		maj_ailes_nf()
		return
	if os_ailes.empty():
		for cote in ["L", "R"]:
			var sgn = 1.0 if cote == "L" else -1.0
			for nom in ["arm_upper.", "arm_fore.", "finger1_a.", "finger1_b."]:
				var i = skeleton.find_bone(nom + cote)
				if i >= 0:
					os_ailes.append([i, sgn, nom, 0.0, 0])
			for d in ECART_DOIGTS:
				var i = skeleton.find_bone(d[0] + cote)
				if i >= 0:
					os_ailes.append([i, sgn, d[0], d[1], d[2]])
	var ech = pli_ailes_deg / 55.0
	var t_bras = doux(pli_ailes * 1.0)
	var t_av = doux(pli_ailes * 1.25 - 0.1)
	var t_main = doux(pli_ailes * 1.3 - 0.2)
	var t_ev = doux(pli_ailes * 1.4 - 0.3)
	var frisson = sin(t_etat * 26.0) * 1.5 * t_ev        # léger tremblement des doigts dans le vent
	for o in os_ailes:
		var ang = 0.0
		match o[2]:
			"arm_upper.":
				ang = 55.0 * ech * t_bras
			"arm_fore.":
				ang = 35.0 * ech * t_av
			"finger1_a.":
				ang = 10.0 * ech * t_main + frisson
			"finger1_b.":
				ang = 5.0 * ech * t_main + frisson
			_:
				ang = -(o[3] - 2.5 * o[4]) * t_ev + 10.0 * ech * t_main + frisson * o[4] * 0.5
		var e = ep_pos["L"] if o[1] > 0.0 else ep_pos["R"]
		var part = 0.0
		match o[2]:
			"arm_upper.":
				part = 1.0
			"arm_fore.":
				part = 0.55
			"finger1_a.":
				part = 0.3
			"finger1_b.":
				part = 0.2
			_:
				part = 0.12
		var bs = Basis(Vector3(0, 0, 1), deg2rad(ang) * o[1])
		if part > 0.0:
			bs = bs * Basis(Vector3(1, 0, 0), e.x * part) * Basis(Vector3(0, 1, 0), e.y * part * o[1]) * Basis(Vector3(0, 0, 1), e.z * part)
		skeleton.set_bone_custom_pose(o[0], Transform(bs, Vector3.ZERO))

# ---- Night Fury : repli des ailes ----
# Angles (rx, ry, rz) en degrés, dans les axes du dragon (côté gauche, miroir pour la droite) : ry = balayage vers l'arrière, rz = vers le haut.
const NF_OUVERT = [Vector3(0, -4, 8), Vector3(0, 0, 4), Vector3(0, 0, -3), Vector3(0, 0, -5), Vector3(0, 0, -6), Vector3(0, 0, -2)]
const NF_REPLI = [Vector3(0, 58, -4), Vector3(0, -118, 0), Vector3(0, 160, 0), Vector3(0, -5, -12), Vector3(0, 55, -10), Vector3(0, -65, 0)]
const NF_NOMS = ["Wing01", "Wing02", "Wing03", "Wing04", "Wing05", "WingFan"]
const NF_PART = [1.0, 0.55, 0.3, 0.12, 0.12, 0.12]

func nf_rot(p, s):
	return Basis(Vector3(0, 0, 1), deg2rad(p.z * s)) * Basis(Vector3(0, 1, 0), deg2rad(p.y * s)) * Basis(Vector3(1, 0, 0), deg2rad(p.x))

func maj_ailes_nf():
	if os_ailes.empty():
		for cote in ["L", "R"]:
			var sgn = 1.0 if cote == "L" else -1.0
			for n in range(NF_NOMS.size()):
				var i = skeleton.find_bone(NF_NOMS[n] + "_" + cote + "_J")
				if i >= 0:
					os_ailes.append([i, sgn, n, rest_global(i).basis.orthonormalized()])
	var ech = pli_ailes_deg / 55.0
	for o in os_ailes:
		var s = o[1]
		var n = o[2]
		var t = doux(pli_ailes * (1.0 + 0.12 * n) - 0.08 * n) * ech
		var e = ep_pos["L"] if s > 0.0 else ep_pos["R"]
		var par = NF_PART[n] * 57.2958
		var ouvert = NF_OUVERT[n]
		var plie = ouvert + (NF_REPLI[n] - ouvert) * t
		var dec = Vector3(e.z * par, e.y * s * par, e.x * par)       # épaule vivante : x = monter, y = balayer, z = vriller
		var rd = nf_rot(plie + dec, s) * nf_rot(ouvert, s).inverse()
		var rg = o[3]
		skeleton.set_bone_custom_pose(o[0], Transform(rg.inverse() * rd * rg, Vector3.ZERO))

# ---------------- peaux (textures alternatives du Night Fury) ----------------
func appliquer_peau(nom):
	if not mesh_nf() or nom == "":
		return
	var tex = null
	if peaux_integrees.has(nom):
		tex = peaux_integrees[nom]
	else:
		var chemin = "res://peaux_krokmou/" + nom + ".png"
		if not ResourceLoader.exists(chemin):
			print("Krokmou : peau introuvable : ", nom)
			return
		tex = load(chemin)
	peau = nom
	var normale = load("res://peaux_krokmou/_normale.png") if ResourceLoader.exists("res://peaux_krokmou/_normale.png") else null
	var emiss = load("res://peaux_krokmou/_emission.png") if ResourceLoader.exists("res://peaux_krokmou/_emission.png") else null
	for m in peau_mats:
		# les textures sont posées directement sur chaque matériau du dragon (indépendamment de l'import du .glb)
		m.albedo_color = Color(1, 1, 1)
		m.albedo_texture = tex
		if normale != null and not peaux_integrees.empty():
			pass
		elif normale != null:
			m.normal_enabled = true
			m.normal_texture = normale
			m.normal_scale = 0.8
		if emiss != null and ecailles_base.has(m):
			m.emission_enabled = true
			m.emission_texture = emiss

# ---------------- selle visible (cuir rouge, sangles autour du torse) ----------------
func creer_anneau(z, rx, ry, cy, larg, ep):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = 28
	for i in range(n):
		var a0 = TAU * float(i) / n
		var a1 = TAU * float(i + 1) / n
		var p = []
		for a in [a0, a1]:
			var dir = Vector3(cos(a), sin(a), 0.0)
			var ext = Vector3(dir.x * (rx + ep), cy + dir.y * (ry + ep), 0.0)
			var inte = Vector3(dir.x * rx, cy + dir.y * ry, 0.0)
			p.append([ext + Vector3(0, 0, z + larg * 0.5), ext + Vector3(0, 0, z - larg * 0.5), inte + Vector3(0, 0, z + larg * 0.5), inte + Vector3(0, 0, z - larg * 0.5), dir])
		var A = p[0]
		var B = p[1]
		# face extérieure
		for v in [[A[0], B[0], B[1]], [A[0], B[1], A[1]]]:
			for q in v:
				st.add_normal((Vector3(q.x / (rx + ep), (q.y - cy) / (ry + ep), 0.0)).normalized())
				st.add_vertex(q)
		# bords
		for v in [[A[0], A[2], B[2]], [A[0], B[2], B[0]], [A[1], B[3], A[3]], [A[1], B[1], B[3]]]:
			for q in v:
				st.add_normal(Vector3(0, 0, 1.0 if q.z > z else -1.0))
				st.add_vertex(q)
	return st.commit()

func boite(taille, pos, mat, parent, rot = Vector3.ZERO):
	var mi = MeshInstance.new()
	var cm = CubeMesh.new()
	cm.size = taille
	mi.mesh = cm
	mi.material_override = mat
	mi.translation = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)

func creer_selle_visible():
	if not selle_visible or skeleton == null or os_selle == -1 or not mesh_nf() or a_selle_dans_modele():
		return
	var ba = BoneAttachment.new()
	ba.bone_name = skeleton.get_bone_name(os_selle)
	skeleton.add_child(ba)
	var pivot = Spatial.new()
	ba.add_child(pivot)
	pivot.transform = offset_selle
	var cuir = SpatialMaterial.new()
	cuir.albedo_color = Color(0.5, 0.11, 0.08)
	cuir.roughness = 0.75
	var sangle = SpatialMaterial.new()
	sangle.albedo_color = Color(0.2, 0.09, 0.05)
	sangle.roughness = 0.85
	var metal = SpatialMaterial.new()
	metal.albedo_color = Color(0.45, 0.45, 0.42)
	metal.metallic = 0.8
	metal.roughness = 0.4
	# assise, pommeau devant, dossier derrière
	boite(Vector3(0.50, 0.07, 0.62), Vector3(0, -0.015, 0.0), cuir, pivot)
	boite(Vector3(0.36, 0.13, 0.07), Vector3(0, 0.045, 0.30), cuir, pivot, Vector3(-12, 0, 0))
	boite(Vector3(0.44, 0.17, 0.07), Vector3(0, 0.07, -0.31), cuir, pivot, Vector3(10, 0, 0))
	# sangles autour du torse (sous la selle) + boucles
	for z in [0.14, -0.14]:
		var mi = MeshInstance.new()
		mi.mesh = creer_anneau(z, 0.30, 0.27, -0.21, 0.06, 0.02)
		mi.material_override = sangle
		pivot.add_child(mi)
		boite(Vector3(0.05, 0.05, 0.04), Vector3(0.31, -0.2, z), metal, pivot)
		boite(Vector3(0.05, 0.05, 0.04), Vector3(-0.31, -0.2, z), metal, pivot)

# Harold a sauté : on reste sur place, ailes qui brassent l'air, en attendant qu'on l'appelle.
func attente_en_vol(delta):
	if joueur != null:
		changer_etat(Etat.VOL)
		return
	jouer_auto(a_flap, 1.25)
	viser_pitch(deg2rad(inclinaison_stationnaire), 2.5, delta)
	# il se tourne doucement vers Harold
	if ancien_joueur != null and is_instance_valid(ancien_joueur):
		var vers = ancien_joueur.global_transform.origin - global_transform.origin
		vers.y = 0.0
		if vers.length() > 3.0:
			var cap_voulu = atan2(-vers.x, -vers.z)
			rotation.y = lerp_angle(rotation.y, cap_voulu, clamp(1.2 * delta, 0.0, 1.0))
	vitesse_courante = lerp(vitesse_courante, 0.0, clamp(1.8 * delta, 0.0, 1.0))
	var vy = sin(t_etat * 2.0) * 0.5            # léger balancement
	if altitude_sol() < altitude_mini_attente:
		vy = 3.0                                # trop bas : il remonte
	velocite = -global_transform.basis.z * vitesse_courante + Vector3(0, vy, 0)
	var _r = move_and_slide(velocite, Vector3.UP)
	gerer_obstacles()

func approche_atterrissage(delta):
	jouer_auto(a_glide, 1.0)
	viser_pitch(deg2rad(-8.0), 1.5, delta)
	rotate_y(virage_lisse * vitesse_virage * delta)
	avancer(vitesse_atterrissage, delta)
	if is_on_floor():
		changer_etat(Etat.ATTERRISSAGE)

func atterrissage(delta):
	vitesse_courante = min(vitesse_courante, 25.0)
	jouer(a_landing, 1.0, 0.3)
	niveler(delta)
	vitesse_courante = lerp(vitesse_courante, 0.0, clamp(1.5 * delta, 0.0, 1.0))
	velocite = -global_transform.basis.z * vitesse_courante + Vector3(0, -3.0, 0)
	var _reste = move_and_slide(velocite, Vector3.UP)
	if t_etat >= duree_anim(a_landing, 3.0):
		velocite = Vector3.ZERO
		changer_etat(Etat.SOL)

# Rattrapage : il fonce directement sur Harold (départ immédiat, virage vif, vitesse adaptée à la chute).
func plongeon(delta):
	if cible == null or not is_instance_valid(cible):
		changer_etat(Etat.ATTENTE)
		return
	var pos = global_transform.origin
	var pos_j = cible.global_transform.origin + Vector3(0, 0.9, 0)
	var dist = pos.distance_to(pos_j)
	var au_sol = cible.is_on_floor()
	if au_sol:
		# Harold est à terre : Krokmou arrive en vol battu, plane bas, puis cabre et ouvre les pattes pour le cueillir
		if dist > 40.0:
			jouer(a_flap, 1.5, 0.3)
		elif dist > 14.0:
			jouer(a_glide, 1.0, 0.3)
		else:
			jouer(a_catch, 1.0, 0.2)
	else:
		jouer(a_catch if dist < 12.0 else a_dive, 1.0, 0.2)   # il ouvre les pattes juste avant d'attraper
	var vit = clamp(dist * 1.7 + abs(cible.velocity.y) * 0.9, vitesse_rattrapage_mini, vitesse_rattrapage_max)
	if au_sol:
		vit = clamp(dist * 1.1, 24.0, 70.0)       # il ralentit en approchant (on ne fonce pas dans Harold)
	var temps = dist / max(vit, 1.0)
	var visee = pos_j + cible.velocity * temps
	var dir = (visee - pos).normalized()
	var haut = Vector3.UP if abs(dir.y) < 0.99 else Vector3.RIGHT
	var cible_basis = Transform(Basis(), Vector3.ZERO).looking_at(dir, haut).basis
	var q = Quat(global_transform.basis.orthonormalized()).slerp(Quat(cible_basis), clamp(9.0 * delta, 0.0, 1.0))
	global_transform = Transform(Basis(q), pos)
	var alignement = clamp((-global_transform.basis.z).dot(dir), 0.0, 1.0)
	avancer(vit * max(alignement, 0.6), delta, 7.0)
	if siege_transform().origin.distance_to(pos_j) < distance_capture:
		capturer()

func capturer():
	var j = cible
	cible = null
	changer_etat(Etat.CAPTURE)
	if j != null:
		j.mount(self)

func capture(delta):
	jouer(a_catch, 1.0, 0.2)
	viser_pitch(deg2rad(12.0), 2.0, delta)
	rotate_y(virage_lisse * vitesse_virage * delta)
	avancer(vitesse_vol * 0.9, delta)
	if t_etat >= duree_capture:
		changer_etat(Etat.REMONTEE)

func remontee(delta):
	if a_boost != "":
		jouer(a_boost, 1.0, 0.3)
	else:
		jouer(a_flap, 1.6, 0.3)
	viser_pitch(deg2rad(angle_remontee_deg), 2.0, delta)
	rotate_y(virage_lisse * vitesse_virage * delta)
	avancer(vitesse_boost * 0.8, delta)
	gerer_obstacles()
	if t_etat >= duree_remontee:
		changer_etat(Etat.VOL)

# ---------------- petit feu laissé au sol par un tir ----------------
# Flammes bleues + lumière qui vacille ; au bout de `duree` secondes elles s'éteignent en vapeur.

class Feu extends Spatial:
	var taille = 1.0
	var duree = 5.0
	var t = 0.0
	var flammes
	var vapeur
	var lumiere
	var energie = 1.6
	var orange = false

	func _courbe(a, b):
		var c = Curve.new()
		c.add_point(Vector2(0, a))
		c.add_point(Vector2(1, b))
		return c

	func _ready():
		add_to_group("feu_plasma")
		# flammes
		var pm = SpatialMaterial.new()
		pm.flags_unshaded = true
		pm.flags_transparent = true
		pm.vertex_color_use_as_albedo = true
		pm.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
		var sm = SphereMesh.new()
		sm.radius = 0.16 * taille
		sm.height = 0.5 * taille
		sm.radial_segments = 6
		sm.rings = 3
		sm.material = pm
		var g = Gradient.new()
		g.colors = PoolColorArray([Color(1.0, 0.7, 0.2, 0.9), Color(1.0, 0.38, 0.06, 0.7), Color(0.6, 0.05, 0.0, 0.0)]) if orange else PoolColorArray([Color(0.9, 1.0, 1.0, 1.0), Color(0.25, 0.6, 1.0, 0.85), Color(0.1, 0.25, 1.0, 0.0)])
		g.offsets = PoolRealArray([0.0, 0.4, 1.0])
		flammes = CPUParticles.new()
		flammes.mesh = sm
		flammes.amount = int(26 * taille)
		flammes.lifetime = 0.8
		flammes.local_coords = false
		flammes.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
		flammes.emission_sphere_radius = 0.45 * taille
		flammes.direction = Vector3.UP
		flammes.spread = 18.0
		flammes.gravity = Vector3(0, 1.5, 0)
		flammes.initial_velocity = 0.9
		flammes.initial_velocity_random = 0.5
		flammes.color_ramp = g
		flammes.scale_amount_curve = _courbe(1.0, 0.1)
		add_child(flammes)
		flammes.emitting = true
		# vapeur quand le feu s'éteint
		var vm = SpatialMaterial.new()
		vm.flags_unshaded = true
		vm.flags_transparent = true
		vm.vertex_color_use_as_albedo = true
		var vs = SphereMesh.new()
		vs.radius = 0.3 * taille
		vs.height = 0.6 * taille
		vs.radial_segments = 8
		vs.rings = 4
		vs.material = vm
		var vg = Gradient.new()
		vg.colors = PoolColorArray([Color(0.8, 0.9, 1.0, 0.0), Color(0.8, 0.9, 1.0, 0.22), Color(0.8, 0.9, 1.0, 0.0)])
		vg.offsets = PoolRealArray([0.0, 0.3, 1.0])
		vapeur = CPUParticles.new()
		vapeur.mesh = vs
		vapeur.amount = 10
		vapeur.lifetime = 1.4
		vapeur.local_coords = false
		vapeur.direction = Vector3.UP
		vapeur.spread = 25.0
		vapeur.gravity = Vector3(0, 0.6, 0)
		vapeur.initial_velocity = 0.8
		vapeur.color_ramp = vg
		vapeur.scale_amount_curve = _courbe(0.5, 1.8)
		add_child(vapeur)
		vapeur.emitting = false
		lumiere = OmniLight.new()
		lumiere.light_color = Color(1.0, 0.5, 0.15) if orange else Color(0.3, 0.6, 1.0)
		lumiere.light_energy = energie
		lumiere.omni_range = 5.0 * taille
		lumiere.translation = Vector3(0, 0.5, 0)
		lumiere.shadow_enabled = false
		add_child(lumiere)

	func _process(delta):
		t += delta
		var reste = duree - t
		var k = clamp(reste / 1.0, 0.0, 1.0)          # s'éteint pendant la dernière seconde
		lumiere.light_energy = energie * k * (0.75 + 0.5 * randf())
		if reste < 1.0 and flammes.emitting:
			flammes.emitting = false
			vapeur.emitting = true
		if reste < 0.0 and vapeur.emitting:
			vapeur.emitting = false
		if t > duree + 1.6:
			queue_free()

# ---------------- boule de plasma bleue (classe interne) ----------------
# noyau blanc brillant, halo bleu, longue queue de comète, étincelles ; à l'impact : éclat + gerbe d'étincelles.

class Boule extends Area:
	var direction = Vector3.FORWARD
	var speed = 70.0
	var degats = 25.0
	var taille = 1.0
	var rayon_explosion = 0.0
	var ignore = []
	var shader_plasma = ""
	var shader_queue = ""
	var vie = 4.0
	var fini = false
	var impact_a_traiter = false
	var corps_touche = null
	var t_fin = 0.0
	var visuel
	var queue
	var lumiere
	var particules
	var etincelles
	var mat_coeur
	var mat_halo
	var mat_queue
	var son_impact = null
	var modele = null
	var krok = null
	var echelle_fb = 0.55
	var fb_pivot = null
	var mat_fb = null
	var forme = Vector3(1.0, 0.5, 1.6)       # aplatie et allongée dans le sens du tir (la boule regarde vers -Z)

	func _mat(code, coeur, bord, intens):
		var sh = Shader.new()
		sh.code = code
		var m = ShaderMaterial.new()
		m.shader = sh
		m.set_shader_param("coeur", coeur)
		m.set_shader_param("bord", bord)
		m.set_shader_param("intens", intens)
		return m

	func _particules(quantite, duree, rayon, une_fois, vitesse):
		var pm = SpatialMaterial.new()
		pm.flags_unshaded = true
		pm.flags_transparent = true
		pm.vertex_color_use_as_albedo = true
		pm.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
		var sm = SphereMesh.new()
		sm.radius = rayon
		sm.height = rayon * 2.0
		sm.radial_segments = 6
		sm.rings = 3
		sm.material = pm
		var g = Gradient.new()
		g.colors = krok.fx_couleurs() if krok != null else PoolColorArray([Color(1, 1, 1, 1), Color(0.3, 0.7, 1.0, 0.8), Color(0.1, 0.3, 1.0, 0.0)])
		g.offsets = PoolRealArray([0.0, 0.4, 1.0])
		var c = Curve.new()
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(1, 0))
		var p = CPUParticles.new()
		p.mesh = sm
		p.amount = quantite
		p.lifetime = duree
		p.one_shot = une_fois
		p.explosiveness = 1.0 if une_fois else 0.0
		p.local_coords = false
		p.direction = Vector3.ZERO
		p.spread = 180.0
		p.gravity = Vector3.ZERO
		p.initial_velocity = vitesse
		p.initial_velocity_random = 0.6
		p.color_ramp = g
		p.scale_amount_curve = c
		p.emitting = false
		return p

	func _ready():
		collision_layer = 0
		collision_mask = 0xFFFFF
		var cs = CollisionShape.new()
		var sh = SphereShape.new()
		sh.radius = 0.4 * taille
		cs.shape = sh
		add_child(cs)

		# noyau
		var sph = SphereMesh.new()
		sph.radius = 0.3
		sph.height = 0.6
		sph.radial_segments = 20
		sph.rings = 10
		mat_coeur = _mat(shader_plasma, Color(0.9, 0.98, 1.0), Color(0.15, 0.55, 1.0), 1.0)
		visuel = MeshInstance.new()
		visuel.mesh = sph
		visuel.material_override = mat_coeur
		visuel.scale = forme * taille
		add_child(visuel)

		# halo
		var hm = SphereMesh.new()
		hm.radius = 0.62
		hm.height = 1.24
		hm.radial_segments = 20
		hm.rings = 10
		mat_halo = _mat(shader_plasma, Color(0.4, 0.7, 1.0), Color(0.1, 0.4, 1.0), 0.45)
		var halo = MeshInstance.new()
		halo.mesh = hm
		halo.material_override = mat_halo
		visuel.add_child(halo)

		# queue de comète : cône derrière la boule (la boule regarde vers -Z, la queue part vers +Z)
		var longueur = 3.4
		var cone = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.3
		cone.height = longueur
		cone.radial_segments = 14
		cone.rings = 1
		var sq = Shader.new()
		sq.code = shader_queue
		mat_queue = ShaderMaterial.new()
		mat_queue.shader = sq
		mat_queue.set_shader_param("h", longueur)
		queue = MeshInstance.new()
		queue.mesh = cone
		queue.material_override = mat_queue
		queue.rotation_degrees = Vector3(90, 0, 0)
		queue.translation = Vector3(0, 0, longueur * 0.5 * taille)
		queue.scale = Vector3(taille, taille, taille * 0.5)      # queue aplatie comme la boule
		add_child(queue)

		lumiere = OmniLight.new()
		lumiere.light_color = Color(0.3, 0.6, 1.0)
		lumiere.light_energy = 2.5 + (taille - 1.0) * 1.5
		lumiere.omni_range = 10.0 * taille
		add_child(lumiere)

		# étincelles laissées dans le sillage
		var pr = 0.5 if modele != null else 1.0       # étincelles plus fines avec la boule de feu
		particules = _particules(30 if taille <= 1.0 else 70, 0.45 if taille <= 1.0 else 0.7, 0.1 * taille * pr, false, 1.5 * taille)
		add_child(particules)
		particules.emitting = true

		# gerbe d'étincelles à l'impact
		etincelles = _particules(40 if taille <= 1.0 else 120, 0.6, 0.12 * taille * pr, true, 9.0 * taille)
		add_child(etincelles)

		if modele != null and krok != null:
			# boule de feu animée à la place du plasma bleu : flammes qui filent derrière
			visuel.visible = false
			queue.visible = false
			lumiere.light_color = krok.fx_lumiere()
			mat_fb = krok.mat_fb()
			fb_pivot = krok.monter_fb(modele, echelle_fb, mat_fb, true)
			fb_pivot.scale = Vector3(1.0, 0.85, 1.5) * taille
			add_child(fb_pivot)

		var _connexion = connect("body_entered", self, "_touche")

	func _physics_process(delta):
		if fini:
			if impact_a_traiter:
				impact_a_traiter = false
				_degats_impact()
			return
		global_translate(direction * speed * delta)
		vie -= delta
		if vie <= 0.0:
			queue_free()

	func _process(delta):
		if fb_pivot != null:
			mat_fb.set_shader_param("centre", global_transform.origin)
		if not fini:
			if fb_pivot != null:
				fb_pivot.scale = Vector3(1.0, 0.85, 1.5) * taille * (1.0 + 0.05 * sin(OS.get_ticks_msec() * 0.03))
				mat_fb.set_shader_param("unite", echelle_fb * taille)
				return
			visuel.scale = forme * taille * (1.0 + 0.06 * sin(OS.get_ticks_msec() * 0.04))
			return
		t_fin += delta
		var k = clamp(t_fin / 0.35, 0.0, 1.0)
		var fin = max(taille * 4.5, rayon_explosion / 0.3)
		visuel.scale = (forme * taille).linear_interpolate(Vector3.ONE * fin, 1.0 - pow(1.0 - k, 3.0))
		if fb_pivot != null:
			# la boule de feu gonfle et s'éteint
			var e = 1.0 - pow(1.0 - k, 3.0)
			fb_pivot.scale = Vector3(1.0, 0.85, 1.5).linear_interpolate(Vector3.ONE, e) * lerp(taille, fin * 0.8, e)
			mat_fb.set_shader_param("unite", echelle_fb * lerp(taille, fin * 0.8, e))
			mat_fb.set_shader_param("alpha", 1.0 - k)
		mat_coeur.set_shader_param("intens", 1.0 - k)
		mat_halo.set_shader_param("intens", 0.45 * (1.0 - k))
		lumiere.light_energy = max(5.0 * taille * (1.0 - k), 0.0)
		if t_fin > 0.8:
			queue_free()

	func _touche(corps):
		if fini or corps in ignore:
			return
		if corps.is_in_group("player") or corps.is_in_group("dragon"):
			return
		corps_touche = corps
		fini = true
		if son_impact != null:
			var sp = AudioStreamPlayer3D.new()
			sp.stream = son_impact
			sp.unit_db = 6.0 + (taille - 1.0) * 3.0
			sp.unit_size = 30.0
			sp.max_distance = 600.0
			sp.pitch_scale = 1.0 / max(sqrt(taille), 0.8)
			sp.autoplay = true
			sp.connect("finished", sp, "queue_free")
			get_tree().current_scene.add_child(sp)
			sp.global_transform.origin = global_transform.origin
		impact_a_traiter = true
		particules.emitting = false
		queue.visible = false
		etincelles.emitting = true
		call_deferred("_laisser_feu")

	# petit feu qui reste au point d'impact (posé sur le sol s'il y en a un juste en dessous)
	func _laisser_feu():
		var pos = global_transform.origin
		var espace = get_world().direct_space_state
		var excl = ignore + [self]
		# point d'impact exact : on suit la trajectoire de la boule
		var res = espace.intersect_ray(pos - direction * 3.0, pos + direction * 1.0, excl)
		if not res.empty():
			pos = res.position + res.normal * 0.08
			if res.normal.y < 0.7:
				# mur ou objet : le feu retombe au sol juste en dessous
				var bas = espace.intersect_ray(pos, pos + Vector3(0, -2.5, 0), excl)
				if not bas.empty():
					pos = bas.position + Vector3(0, 0.05, 0)
		var anciens = get_tree().get_nodes_in_group("feu_plasma")
		if anciens.size() >= 12:
			anciens[0].queue_free()
		var f = Feu.new()
		f.taille = min(max(taille, 1.0) if rayon_explosion <= 0.0 else max(taille, 1.0) * 1.6, 4.0)
		get_tree().current_scene.add_child(f)
		f.global_transform.origin = pos

	# super tir : explosion qui touche tout autour ; tir normal : seulement la cible touchée
	func _degats_impact():
		if rayon_explosion <= 0.0:
			if corps_touche != null and is_instance_valid(corps_touche) and corps_touche.has_method("take_damage"):
				corps_touche.take_damage(degats)
			return
		var q = PhysicsShapeQueryParameters.new()
		var sh = SphereShape.new()
		sh.radius = rayon_explosion
		q.set_shape(sh)
		q.transform = Transform(Basis(), global_transform.origin)
		q.collision_mask = 0xFFFFF
		q.collide_with_bodies = true
		q.collide_with_areas = false
		var touches = get_world().direct_space_state.intersect_shape(q, 32)
		var deja = []
		for r in touches:
			var c = r.collider
			if c == null or c in deja or c in ignore:
				continue
			deja.append(c)
			if c.is_in_group("player") or c.is_in_group("dragon"):
				continue
			if c.has_method("take_damage"):
				c.take_damage(degats)
