extends "res://Krokmou.gd"
# Tempête, le Cauchemar monstrueux d'Astrid : mêmes commandes, même vol et mêmes tirs que Krokmou.
# Le modèle .dae n'a aucune animation : elles sont fabriquées au démarrage par nadder_anim.gd.

export var texture_peau = "res://DeadlyNadderTitanStormfly.png"
export var texture_normale = "res://Nadder_normal.png"
export var tir_orange = true            # boule de feu orange (sinon bleue comme Krokmou)

var NA = null

func preparer_selle():
	if skeleton != null and anim != null:
		NA = load("res://nadder_anim.gd").new(skeleton)
		NA.chemin_sk = str(anim.get_node(anim.root_node).get_path_to(skeleton))
		construire_animations()
		habiller()
		# os des bouts d'ailes (collision avec la mer, écume)
		for cote in ["L", "R"]:
			for nom in ["WingTip_", "WingFinger_", "WingFan_"]:
				var i = skeleton.find_bone(nom + cote + "_J")
				if i >= 0:
					os_bout_aile.append([i, cote])
	.preparer_selle()

func construire_animations():
	var liste = [
		["Idle", "pose_idle", 4.0, true, []],
		["Flap", "pose_flap", 1.2, true, []],
		["Glide", "pose_glide", 3.0, true, []],
		["Boost", "pose_boost", 0.6, true, []],
		["Dive", "pose_dive", 0.5, true, []],
		["Takeoff", "pose_takeoff", 1.6, false, []],
		["Landing", "pose_landing", 2.0, false, []],
		["Catch", "pose_catch", 1.0, false, []],
		["Roar", "pose_roar", 2.0, false, []],
		["Fireball", "pose_fire", 1.3, false, []],
		["Walk", "pose_walk", 1.0, true, []],
		["Bank_Left", "pose_bank", 1.5, false, [1.0]],
		["Bank_Right", "pose_bank", 1.5, false, [-1.0]]]
	for e in liste:
		var a = NA.fabrique(funcref(NA, e[1]), e[2], e[3], 24, e[4])
		if anim.has_animation(e[0]):
			anim.remove_animation(e[0])
		anim.add_animation(e[0], a)

func habiller():
	var tex = load(texture_peau) if ResourceLoader.exists(texture_peau) else null
	var nor = load(texture_normale) if ResourceLoader.exists(texture_normale) else null
	for mi in liste_meshes(self):
		if mi.mesh == null:
			continue
		var m = SpatialMaterial.new()
		m.albedo_texture = tex
		m.uv1_offset = Vector3(0, -1, 0)           # les UV du fichier sont décalées d'un tour en V
		m.roughness = 0.72
		m.params_cull_mode = SpatialMaterial.CULL_DISABLED      # membranes des ailes visibles des deux côtés
		if nor != null:
			m.normal_enabled = true
			m.normal_texture = nor
			m.normal_scale = 0.8
		mi.material_override = m

func creer_marche():
	if anim != null and anim.has_animation("Walk"):
		anim.get_animation("Walk").loop = true
		a_marche = "Walk"

# pas de crête dorsale, de plaques ni de selle ajoutées : ce n'est pas un Night Fury
func creer_dos():
	pass

func creer_plaques():
	pass

func creer_selle_visible():
	pass

func appliquer_peau(_nom):
	pass

func points_dos():
	return []

# repli des ailes pendant la chute libre (touche C)
func maj_ailes(delta):
	if skeleton == null or NA == null:
		return
	var cible_pli = 1.0 if (etat == Etat.CHUTE and pli_ailes_deg > 0.0) else 0.0
	pli_ailes = move_toward(pli_ailes, cible_pli, delta / (0.6 if cible_pli > 0.5 else 0.5))
	if pli_ailes == 0.0 and not plie_actif:
		return
	plie_actif = pli_ailes > 0.0
	var k = doux(pli_ailes)
	for s in [1.0, -1.0]:
		var c = "L" if s > 0 else "R"
		var R = {}
		NA.aile(R, s, 0.0, 55.0 * k, -110.0 * k, 95.0 * k, 25.0 * k, 32.0 * k)
		for n in ["Arm_", "Elbow_", "Wrist_", "WingFinger_", "WingFan_"]:
			var nom = n + c + "_J"
			skeleton.set_bone_custom_pose(NA.idx[nom], NA.pose_os(nom, R[nom]))

var plie_actif = false

func mat_fb():
	var code = SHADER_FB
	if tir_orange:
		code = code.replace("vec3(0.55, 1.15, 1.9)", "vec3(1.9, 1.25, 0.5)")
		code = code.replace("vec3(0.04, 0.38, 1.5)", "vec3(1.5, 0.42, 0.04)")
		code = code.replace("vec3(0.02, 0.12, 0.8)", "vec3(0.8, 0.14, 0.02)")
	var sh = Shader.new()
	sh.code = code
	var m = ShaderMaterial.new()
	m.shader = sh
	return m

func fx_couleurs():
	if tir_orange:
		return PoolColorArray([Color(1.0, 0.95, 0.75, 0.9), Color(1.0, 0.55, 0.15, 0.8), Color(0.8, 0.2, 0.05, 0.0)])
	return .fx_couleurs()

func fx_lumiere():
	return Color(1.0, 0.55, 0.2) if tir_orange else .fx_lumiere()
