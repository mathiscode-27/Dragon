extends KinematicBody

const Personnages = preload("res://Personnages.gd")

export var speed = 5.0
export var run_speed = 10.0
export var jump_force = 10.0
export var gravity = 25.0
export var fall_multiplier = 2.2      # gravité au début de la chute (1 = jeu flottant, 3+ = chute réelle)
export var fall_multiplier_max = 4.6  # gravité après fall_accel_time
export var fall_accel_time = 0.6      # durée pendant laquelle la chute accélère (s)
export var max_fall_speed = 60.0      # vitesse de chute maximale
export var mouse_sensitivity = 0.003
export var anim_escalier_marche = "res://walking_up_stairs.anim"   # animations exportées de Godot (.anim) ; un .glb/.fbx marche aussi
export var anim_escalier_course = "res://running_up_stairs.anim"
export var monter_marches = true         # le joueur enjambe automatiquement les marches
export var hauteur_marche = 0.9         # hauteur max d'une marche franchissable (m)
export var max_slope_deg = 40.0        # pente maximale praticable (°) : au-delà c'est un mur, impossible de monter, même en insistant
export var hauteur_chute_couche = 6.0  # le corps ne se couche à l'horizontale qu'après être tombé de cette hauteur (m) : pas pour un simple saut
export var max_hp = 100.0
export var water_level = 0.0
export var sea_damage = 20.0
export var zoom_min = 1.0
export var zoom_max = 12.0
export var zoom_step = 0.4
export var glide_speed = 14.0       # vitesse horizontale en planant
export var glide_fall = 14.0        # vitesse de chute en planant (Espace en l'air)
export var vitesse_chute_couche = 7.0  # au-delà de cette vitesse de chute, le corps se couche à l'horizontale
export var sensibilite_manette = 2.6
export var hip_height = 0.95        # hauteur des hanches (pivot du corps en plané)
export var glide_tilt = 1.5708      # 1.5708 = corps tout à fait à l'horizontal en chute (0 = debout)
export var zone_regen_depart = true      # crée une zone de régénération au point d'apparition (là où tu reviens quand tu meurs)
export var zone_regen_script = "res://RegenZone.gd"
export var zone_regen_rayon = 4.0
export var fall_safe_height = 4.0   # chute sans dégâts jusqu'à cette hauteur (m)
export var fall_damage_per_m = 2.0  # PV perdus par mètre de chute au-delà

var velocity = Vector3.ZERO
var cam_pivot
var spring_arm
var cam
var model
var anim
var mounted = null
var last_dragon = null

var hp = 100.0
var dead = false
var spawn_point = Vector3.ZERO
var hp_bar
var hp_label
var death_panel
var attente = 1.0

var gliding = false
var glide_grace = 0.0
var current_tilt = 0.0
var fall_time = 0.0
var peak_y = 0.0
var airborne = false
var escalier_timer = 0.0
var marche_grace = 0.0
var marche_y0 = 0.0
var dernier_sol_y = 0.0
var perso_def = {}            # fiche du personnage choisi (voir Personnages.gd), vide pour Harold

func _ready():
	add_to_group("player")
	spawn_point = global_transform.origin
	hp = max_hp

	var jeu0 = get_node_or_null("/root/Jeu")
	if jeu0 != null:
		var def = Personnages.fiche(str(jeu0.get("personnage")))
		if not def.empty():
			adopter_personnage(def)
			call_deferred("adopter_dragon")

	model = $Model
	anim = model.find_node("AnimationPlayer", true, false)
	charger_anim_escalier("stairs_walk", anim_escalier_marche)
	charger_anim_escalier("stairs_run", anim_escalier_course)

	cam_pivot = Spatial.new()
	cam_pivot.translation = Vector3(0, 1.3, 0)
	add_child(cam_pivot)

	spring_arm = SpringArm.new()
	spring_arm.spring_length = 2.5
	spring_arm.margin = 0.3
	spring_arm.add_excluded_object(get_rid())
	cam_pivot.add_child(spring_arm)

	cam = Camera.new()
	cam.far = 1000
	spring_arm.add_child(cam)
	cam.current = true

	build_ui()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

# ---------------- personnages choisis dans le menu (table : Personnages.gd) ----------------
# Le modèle d'Harold est retiré du noeud Model et remplacé par celui du personnage. Les animations ont les mêmes noms
# (idle, walk, run, jump, glide, sit, stairs_walk, stairs_run) : tout le reste du jeu fonctionne sans changement.
func adopter_personnage(def):
	var chemin = str(def.get("modele", ""))
	if chemin == "" or not ResourceLoader.exists(chemin):
		print("Player : modèle ", chemin, " introuvable, Harold est conservé")
		return
	var m = $Model
	var r = null
	if chemin.ends_with(".gd"):
		r = Spatial.new()
		r.set_script(load(chemin))
	else:
		r = load(chemin).instance()
	r.name = "Perso"
	for c in m.get_children():
		m.remove_child(c)
		c.queue_free()
	var e = float(def.get("echelle", 1.0))
	m.scale = Vector3(e, e, e)
	m.add_child(r)
	perso_def = def

# Le dragon de départ (Krokmou) est remplacé par le dragon du personnage, au même endroit
func adopter_dragon():
	var chemin = str(perso_def.get("dragon", ""))
	if chemin == "" or not ResourceLoader.exists(chemin):
		return
	var t = load(chemin).instance()
	var k = null
	for d in get_tree().get_nodes_in_group("dragon"):
		k = d
		break
	var place = global_transform.origin + Vector3(3, 0, 0)
	var parent = get_parent()
	if k != null:
		place = k.global_transform
		parent = k.get_parent()
		k.remove_from_group("dragon")
		k.queue_free()
	parent.add_child(t)
	if k != null:
		t.global_transform = place
	else:
		t.global_transform.origin = place
	t.id_dragon = "krokmou"                       # mêmes règles que le dragon de départ (gratuit, sans compétence)
	var dec = perso_def.get("decalage_pilote", null)
	if dec != null:
		t.decalage_pilote = dec
	last_dragon = t

# ---------------- interface ----------------
func build_ui():
	var ui = CanvasLayer.new()
	add_child(ui)

	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(0.55, 0.4, 0.4)
	bg.border_color = Color(0, 0, 0)
	bg.set_border_width_all(2)

	var fg = StyleBoxFlat.new()
	fg.bg_color = Color(0.9, 0.1, 0.1)

	hp_bar = ProgressBar.new()
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_bar.percent_visible = false
	hp_bar.rect_position = Vector2(20, 20)
	hp_bar.rect_min_size = Vector2(250, 26)
	hp_bar.add_stylebox_override("bg", bg)
	hp_bar.add_stylebox_override("fg", fg)
	ui.add_child(hp_bar)

	hp_label = Label.new()
	hp_label.rect_position = Vector2(20, 20)
	hp_label.rect_min_size = Vector2(250, 26)
	hp_label.align = Label.ALIGN_CENTER
	hp_label.valign = Label.VALIGN_CENTER
	hp_label.add_color_override("font_color", Color(0, 0, 0))
	ui.add_child(hp_label)

	death_panel = ColorRect.new()
	death_panel.color = Color(0, 0, 0, 0.7)
	ui.add_child(death_panel)
	death_panel.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	death_panel.visible = false

	var box = VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.margin_left = -120
	box.margin_right = 120
	box.margin_top = -50
	box.margin_bottom = 50
	death_panel.add_child(box)

	var title = Label.new()
	title.text = "Tu es mort"
	title.align = Label.ALIGN_CENTER
	box.add_child(title)

	var btn = Button.new()
	btn.text = "Revivre"
	btn.connect("pressed", self, "revive")
	box.add_child(btn)

	update_ui()

func update_ui():
	hp_bar.value = hp
	hp_label.text = str(int(hp)) + " / " + str(int(max_hp))

# ---------------- vie ----------------
func take_damage(amount):
	if dead or mounted:
		return
	hp = max(hp - amount, 0.0)
	update_ui()
	if hp <= 0.0:
		die()

var zone_creee = false

# Crée une RegenZone au point d'apparition, posée sur le sol (sauf s'il y en a déjà une dans la scène).
func creer_zone_depart():
	zone_creee = true
	if get_tree().get_nodes_in_group("regen_zone").size() > 0:
		return
	if not ResourceLoader.exists(zone_regen_script):
		print("Zone de régénération : script introuvable : ", zone_regen_script)
		return
	var pos = spawn_point
	var res = get_world().direct_space_state.intersect_ray(spawn_point + Vector3(0, 2, 0), spawn_point + Vector3(0, -30, 0), [self], 1)
	if res.empty():
		pos.y -= 0.9
	else:
		pos = res.position
	var z = Area.new()
	z.set_script(load(zone_regen_script))
	z.rayon = zone_regen_rayon
	z.name = "ZoneRegenDepart"
	get_parent().add_child(z)
	z.global_transform.origin = pos

func heal(amount):
	if dead:
		return
	hp = min(hp + amount, max_hp)
	update_ui()

func die():
	dead = true
	gliding = false
	velocity = Vector3.ZERO
	play_anim("idle")
	for d in get_tree().get_nodes_in_group("dragon"):
		if d.has_method("retour_depart"):
			d.retour_depart()          # Krokmou retourne à sa position de départ
	death_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func revive():
	dead = false
	gliding = false
	hp = max_hp
	update_ui()
	teleport_to_spawn()
	attente = 1.0
	death_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func teleport_to_spawn():
	global_transform.origin = spawn_point
	velocity = Vector3.ZERO
	reset_fall()

func fall_in_sea():
	print("Mer ! y = ", global_transform.origin.y, " water_level = ", water_level)
	gliding = false
	global_transform.origin = spawn_point + Vector3(0, 3, 0)
	velocity = Vector3.ZERO
	reset_fall()
	take_damage(sea_damage)

# ---------------- dégâts de chute ----------------
func reset_fall():
	airborne = false
	peak_y = global_transform.origin.y

func track_fall():
	if dead:
		return
	var y = global_transform.origin.y
	if is_on_floor():
		if airborne:
			var drop = peak_y - y
			if drop > fall_safe_height:
				take_damage((drop - fall_safe_height) * fall_damage_per_m)
		airborne = false
		peak_y = y
	else:
		if not airborne:
			airborne = true
			peak_y = y
		peak_y = max(peak_y, y)

# ---------------- entrees ----------------
func _input(event):
	if dead:
		return
	# manette PS4 : croix 0, rond 1, carré 2, triangle 3
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == 2:
			interagir()                # carré = E (monter / descendre)
		elif event.button_index == 1:
			rappeler()                 # rond = R (rappeler Krokmou)
		elif event.button_index == 0:
			demander_plane()           # croix en l'air = planer
	if mounted:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		cam_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.3)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == BUTTON_WHEEL_UP:
			spring_arm.spring_length = clamp(spring_arm.spring_length - zoom_step, zoom_min, zoom_max)
		elif event.button_index == BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = clamp(spring_arm.spring_length + zoom_step, zoom_min, zoom_max)
	if event is InputEventKey and event.pressed and event.scancode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if event is InputEventMouseButton and event.pressed:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _unhandled_key_input(event):
	if dead or not event.pressed or event.echo:
		return
	if event.scancode == KEY_E:
		interagir()
	elif event.scancode == KEY_R:
		rappeler()
	elif event.scancode == KEY_SPACE:
		demander_plane()

func interagir():
	if dead:
		return
	if mounted == null:
		# coffre, arbre à couper... (système Jeu.gd)
		var jeu = get_node_or_null("/root/Jeu")
		if jeu != null and jeu.has_method("interagir_proche") and jeu.interagir_proche(self):
			return
	if mounted:
		dismount()
	else:
		for d in get_tree().get_nodes_in_group("dragon"):
			if global_transform.origin.distance_to(d.global_transform.origin) < 6.0:
				if autorise_monter(d):
					mount(d)
				break

func rappeler():
	if mounted == null and last_dragon and not dead:
		last_dragon.rescue(self)       # marche au sol, en chute et en plané

func demander_plane():
	if mounted == null and not is_on_floor() and not gliding and velocity.y < 0.0:
		gliding = true
		glide_grace = 0.2

# ---------------- manette ----------------
func joy(axe):
	var v = Input.get_joy_axis(0, axe)
	if abs(v) < 0.2:
		return 0.0
	return sign(v) * (abs(v) - 0.2) / 0.8

# direction voulue : x = droite, y = avant (clavier ZQSD / flèches + stick gauche)
func entree_deplacement():
	var d = Vector2.ZERO
	if Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_UP):
		d.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.y -= 1.0
	if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1.0
	d.x += joy(0)
	d.y -= joy(1)
	if d.length() > 1.0:
		d = d.normalized()
	return d

func saut_presse():
	return Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, 0)

func course_pressee():
	return Input.is_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, 7) > 0.5 or Input.is_joy_button_pressed(0, 7)

# ---------------- mouvement ----------------
func _physics_process(delta):
	if zone_regen_depart and not zone_creee:
		creer_zone_depart()
	if dead:
		return

	if attente > 0.0:
		attente -= delta
		return

	# caméra au stick droit (manette)
	var rx = joy(2)
	var ry = joy(3)
	if rx != 0.0 or ry != 0.0:
		cam_pivot.rotate_y(-rx * sensibilite_manette * delta)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - ry * sensibilite_manette * delta, -1.2, 0.3)

	glide_grace = max(glide_grace - delta, 0.0)
	if gliding and glide_grace <= 0.0 and is_on_floor():
		gliding = false
	if gliding:
		fall_time = 0.0
		glide_move(delta)
		return
	# chute libre : le corps se couche à l'horizontale dès que la chute devient rapide
	var chute_libre = not is_on_floor() and velocity.y < -vitesse_chute_couche and (peak_y - global_transform.origin.y) > hauteur_chute_couche
	set_model_tilt(lerp(current_tilt, glide_tilt if chute_libre else 0.0, clamp((10.0 if chute_libre else 8.0) * delta, 0.0, 1.0)))

	var entree = entree_deplacement()
	var input_dir = Vector3(entree.x, 0.0, -entree.y)

	var dir = cam_pivot.global_transform.basis.xform(input_dir)
	dir.y = 0

	var running = course_pressee()
	var current_speed = run_speed if running else speed

	velocity.x = dir.x * current_speed
	velocity.z = dir.z * current_speed

	var g = gravity
	if velocity.y < 0.0 and not is_on_floor():
		fall_time += delta
		g = gravity * lerp(fall_multiplier, fall_multiplier_max, clamp(fall_time / max(fall_accel_time, 0.01), 0.0, 1.0))
	else:
		fall_time = 0.0
	velocity.y -= g * delta
	velocity.y = max(velocity.y, -max_fall_speed)

	if is_on_floor() and saut_presse():
		velocity.y = jump_force

	var marche = monter_marche(delta) if monter_marches else false
	if not marche:
		bloquer_pentes_raides()
	detecter_escalier(delta, marche)
	velocity = move_and_slide(velocity, Vector3.UP, true, 4, deg2rad(max_slope_deg))
	track_fall()

	var moving = dir.length() > 0.1
	if moving:
		var target = atan2(dir.x, dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, 10 * delta)

	if chute_libre:
		play_anim("glide", "jump")
	elif not is_on_floor():
		play_anim("jump")
	elif moving and running:
		play_anim("stairs_run" if escalier_timer > 0.0 else "run", "run")
	elif moving:
		play_anim("stairs_walk" if escalier_timer > 0.0 else "walk", "walk")
	else:
		play_anim("idle")

	if global_transform.origin.y < water_level - 0.3:
		fall_in_sea()

# Empêche de grimper une pente plus raide que max_slope_deg : en glissant contre un mur incliné, Godot ferait monter le joueur.
# On regarde juste devant ; si la surface est trop raide, on retire la part du mouvement qui va vers elle.
func bloquer_pentes_raides():
	var h = Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < 0.05:
		return
	var limite = cos(deg2rad(max_slope_deg))
	for i in range(2):
		var c = move_and_collide(h.normalized() * 0.35, true, true, true)
		if c == null:
			return
		var n = c.normal
		if n.y >= limite - 0.001 or n.y < -0.05:
			return                       # sol praticable (ou plafond) : rien à faire
		var nh = Vector3(n.x, 0.0, n.z)
		if nh.length() < 0.001:
			return
		nh = nh.normalized()
		var vers = h.dot(nh)
		if vers < 0.0:
			h -= nh * vers               # on ne garde que le mouvement le long de la pente
			velocity.x = h.x
			velocity.z = h.z
			if h.length() < 0.05:
				return


# ---------------- escaliers ----------------
# Enjambe une marche : si un mur bas bloque le pas et que c'est libre un peu plus haut, on monte doucement.
func monter_marche(delta):
	var h = Vector3(velocity.x, 0.0, velocity.z)
	marche_grace = max(marche_grace - delta, 0.0)
	if (not is_on_floor() and marche_grace <= 0.0) or h.length() < 0.5 or velocity.y > 0.5:
		return false
	var d = h.normalized()
	var o = global_transform.origin
	var espace = get_world().direct_space_state
	# hauteur du sol sous les pieds (indépendant de l'origine du joueur)
	var sol = espace.intersect_ray(o + Vector3(0, 0.5, 0), o + Vector3(0, -2.0, 0), [self])
	var y_sol = sol["position"].y if not sol.empty() else o.y
	if marche_grace <= 0.0 or is_on_floor():
		marche_y0 = y_sol
	elif y_sol - marche_y0 >= hauteur_marche:
		return false
	# 1) un obstacle bas bloque-t-il le pas ? (test avec la vraie capsule, pas un simple rayon)
	if move_and_collide(d * 0.45, true, true, true) == null:
		return false                                      # rien devant
	# la capsule touche surtout avec son bas arrondi (normale penchée) : on identifie le mur avec un rayon bas
	var bas = Vector3(o.x, y_sol + 0.12, o.z)
	var mur = espace.intersect_ray(bas, bas + d * 0.9, [self])
	if mur.empty() or mur["normal"].y > 0.5 or mur["normal"].y < -0.05:
		return false                                      # pas de mur vertical (pente : gérée ailleurs)
	# 2) on cherche la plus petite hauteur qui dégage le passage (jusqu'à hauteur_marche), par paliers de 7 cm
	var transform_haut = global_transform
	var monte = 0.0
	var libre = false
	var h_test = 0.07
	while h_test <= hauteur_marche + 0.001:
		if move_and_collide(Vector3(0, h_test, 0), true, true, true) != null:
			return false                                  # plafond : on ne peut pas monter plus haut
		var t = global_transform
		t.origin.y += h_test
		if not test_move(t, d * 0.45):
			libre = true
			monte = h_test
			break
		h_test += 0.07
	if not libre:
		return false                                      # trop haut : c'est un vrai mur
	# 3) il doit y avoir un dessus de marche plat juste devant (une rampe raide, elle, reste interdite)
	var tread = false
	for dist in [0.25, 0.4, 0.55, 0.7, 0.85, 1.0, 1.2]:
		var haut = o + d * dist
		haut.y = y_sol + hauteur_marche + 0.3
		var r = espace.intersect_ray(haut, haut + Vector3(0, -(hauteur_marche + 0.6), 0), [self])
		if not r.empty() and r["normal"].y > 0.9 and r["position"].y - y_sol > 0.04 and r["position"].y - y_sol <= hauteur_marche + 0.02:
			tread = true
			break
	if not tread:
		return false
	# 4) on monte (un peu au-dessus du dessus de marche, la gravité / le snap recolle ensuite)
	move_and_collide(Vector3(0, min(monte + 0.03, max(6.0 * delta, 0.12) + 0.03), 0))
	marche_grace = 0.15
	return true

# Dit si on est en train de monter un escalier (marches franchies ou sol plat qui monte vite).
func detecter_escalier(delta, marche):
	var y = global_transform.origin.y
	var monte = (y - dernier_sol_y) / max(delta, 0.001)
	dernier_sol_y = y
	var plat = is_on_floor() and get_floor_normal().y > 0.97
	var vit_h = Vector2(velocity.x, velocity.z).length()
	if marche or (plat and vit_h > 0.5 and monte > 0.5):
		escalier_timer = 0.35
	else:
		escalier_timer = max(escalier_timer - delta, 0.0)
	if not is_on_floor():
		escalier_timer = 0.0

# Charge une animation Mixamo (.fbx), la recale sur le squelette du joueur et l'ajoute au lecteur d'animations.
# Cherche le fichier d'animation : le chemin exporté, puis le même nom avec une autre extension, puis n'importe quel
# fichier du projet dont le nom contient "stairs" + walk/run (ex : Walking_Up_The_Stairs.gltf, running_up_stairs.anim).
func trouver_anim_escalier(chemin, course):
	if ResourceLoader.exists(chemin):
		return chemin
	var base = chemin.get_basename()
	for ext in [".anim", ".res", ".tres", ".glb", ".gltf", ".fbx", ".tscn"]:
		if ResourceLoader.exists(base + ext):
			return base + ext
	var pile = ["res://"]
	var profondeur = 0
	while not pile.empty() and profondeur < 400:
		profondeur += 1
		var dossier = pile.pop_back()
		var d = Directory.new()
		if d.open(dossier) != OK:
			continue
		d.list_dir_begin(true, true)
		var f = d.get_next()
		while f != "":
			var bas = f.to_lower()
			if d.current_is_dir():
				if not bas.begins_with(".") and bas != "addons":
					pile.append(dossier.plus_file(f))
			elif bas.find("stairs") != -1 and bas.find("run" if course else "walk") != -1 and not bas.ends_with(".import") and not bas.ends_with(".md5"):
				if bas.ends_with(".anim") or bas.ends_with(".res") or bas.ends_with(".glb") or bas.ends_with(".gltf") or bas.ends_with(".fbx") or bas.ends_with(".tres") or bas.ends_with(".tscn"):
					return dossier.plus_file(f)
			f = d.get_next()
		d.list_dir_end()
	return ""

func charger_anim_escalier(nom, chemin):
	if anim == null or anim.has_animation(nom):
		return
	chemin = trouver_anim_escalier(chemin, nom == "stairs_run")
	if chemin == "":
		print("Player : animation d'escalier '", nom, "' introuvable (mets Walking_Up_The_Stairs / Running_Up_Stairs dans le projet)")
		return
	print("Player : animation d'escalier '", nom, "' chargee depuis ", chemin)
	var res = load(chemin)
	var skel = model.find_node("Skeleton", true, false)
	if skel == null or res == null:
		return
	var a = null
	if res is Animation:
		a = res.duplicate()
	elif res is PackedScene:
		var inst = res.instance()
		var src_player = inst.find_node("AnimationPlayer", true, false)
		if src_player != null:
			var best = null
			for n in src_player.get_animation_list():
				var an = src_player.get_animation(n)
				if n != "RESET" and (best == null or an.get_track_count() > best.get_track_count()):
					best = an
			if best != null:
				a = best.duplicate()
		inst.free()
	if a == null:
		return
	var racine = anim.get_node(anim.root_node)
	var chemin_sq = str(racine.get_path_to(skel))
	var os_ = {}
	for b in range(skel.get_bone_count()):
		os_[nom_os(skel.get_bone_name(b))] = b
	for i in range(a.get_track_count() - 1, -1, -1):
		var p = str(a.track_get_path(i))
		var k = p.find(":")
		var b = os_.get(nom_os(p.substr(k + 1)), -1) if k >= 0 else -1
		if b < 0 or a.track_get_type(i) != Animation.TYPE_TRANSFORM:
			a.remove_track(i)
			continue
		a.track_set_path(i, NodePath(chemin_sq + ":" + skel.get_bone_name(b)))
		# même squelette (Harold Mixamo) : on garde tout, sauf le déplacement avant/côté du bassin (le jeu gère le déplacement)
		if nom_os(skel.get_bone_name(b)) == "hips":
			var moy = 0.0
			var nk = a.track_get_key_count(i)
			for j in range(nk):
				moy += a.track_get_key_value(i, j)["location"].y / nk
			for j in range(nk):        # on garde le rebond du bassin, mais pas la montée (c'est le jeu qui monte)
				var v = a.track_get_key_value(i, j)
				a.transform_track_insert_key(i, a.track_get_key_time(i, j), Vector3(0, v["location"].y - moy, 0), v["rotation"], v["scale"])
	a.loop = true
	anim.add_animation(nom, a)

func nom_os(n):
	return n.replace("mixamorig", "").replace(":", "").replace("_", "").replace(".", "").to_lower()

# incline le corps autour des hanches (et pas autour des pieds)
func set_model_tilt(t):
	current_tilt = t
	model.rotation.x = t
	var off = Vector3(0, hip_height * (1.0 - cos(t)), -hip_height * sin(t))
	model.translation = Basis(Vector3.UP, model.rotation.y).xform(off)

func glide_move(delta):
	var cb = cam_pivot.global_transform.basis
	var fwd = -cb.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right = cb.x
	right.y = 0.0
	right = right.normalized()

	var spd = glide_speed
	var fall = glide_fall
	var entree = entree_deplacement()
	if entree.y > 0.3:
		spd *= 1.6        # piqué : plus vite, tombe plus vite
		fall *= 2.0
	elif entree.y < -0.3:
		spd *= 0.5        # cabré : plus lent, tombe moins vite
		fall *= 0.4

	var lateral = entree.x

	var h = fwd * spd + right * lateral * glide_speed * 0.5
	velocity.x = lerp(velocity.x, h.x, clamp(2.0 * delta, 0.0, 1.0))
	velocity.z = lerp(velocity.z, h.z, clamp(2.0 * delta, 0.0, 1.0))
	velocity.y = lerp(velocity.y, -fall, clamp(4.0 * delta, 0.0, 1.0))
	velocity = move_and_slide(velocity, Vector3.UP)
	track_fall()

	if h.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(h.x, h.z), clamp(6.0 * delta, 0.0, 1.0))
	set_model_tilt(lerp(current_tilt, glide_tilt, clamp(4.0 * delta, 0.0, 1.0)))
	play_anim("glide", "jump")

	if global_transform.origin.y < water_level - 0.3:
		fall_in_sea()

func play_anim(name, fallback = ""):
	if anim == null:
		return
	if not anim.has_animation(name):
		name = fallback
	if name != "" and anim.has_animation(name) and anim.current_animation != name:
		anim.play(name, 0.2)

# Vérifie compétence + achat du dragon (système Jeu.gd). Sans AutoLoad "Jeu", tout est permis.
func autorise_monter(d):
	var jeu = get_node_or_null("/root/Jeu")
	if jeu == null:
		return true
	var id = d.get("id_dragon")
	if id == null:
		return true
	var r = jeu.verifier_monter(id)
	if not r.ok:
		jeu.message(r.texte)
	return r.ok

# ---------------- Krokmou ----------------
func mount(d):
	mounted = d
	last_dragon = d
	gliding = false
	velocity = Vector3.ZERO
	model.rotation = Vector3.ZERO
	model.translation = Vector3.ZERO
	current_tilt = 0.0
	$CollisionShape.set_deferred("disabled", true)
	set_physics_process(false)
	play_anim("sit", "idle")          # assis sur la selle
	d.start(self)
	var jeu = get_node_or_null("/root/Jeu")
	if jeu != null and jeu.has_method("progres"):
		jeu.progres("monter", 1)

func dismount():
	var d = mounted
	mounted = null
	var fwd = -d.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# on descend sur le côté (droite par défaut, gauche si c'est bouché) et pas dans le dragon
	var droite = d.global_transform.basis.x
	droite.y = 0.0
	droite = droite.normalized()
	var cote = droite
	var depart = global_transform.origin
	var espace = get_world().direct_space_state
	if not espace.intersect_ray(depart, depart + droite * 2.0, [self, d]).empty():
		cote = -droite
	var au_sol = d.get("etat") == 0
	d.release()

	var o = depart + cote * 1.9
	peak_y = o.y
	airborne = true
	global_transform = Transform(Basis(), o)
	d.add_collision_exception_with(self)
	add_collision_exception_with(d)

	# face à la direction du vol, caméra alignée
	model.rotation = Vector3(0, atan2(fwd.x, fwd.z), 0)
	cam_pivot.rotation = Vector3(0, atan2(-fwd.x, -fwd.z), 0)

	# s'il est en altitude, il plane tout de suite
	gliding = false               # chute libre rapide ; Espace / croix pour planer
	glide_grace = 0.0
	fall_time = 0.0
	if au_sol:
		velocity = cote * 3.0 + Vector3(0, -1.0, 0)
	else:
		velocity = fwd * glide_speed * 0.5 + cote * 4.0

	$CollisionShape.set_deferred("disabled", false)
	set_physics_process(true)
	cam.current = true
