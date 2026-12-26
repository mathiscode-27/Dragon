extends KinematicBody

# ============================================================
#  PNJ : un villageois qui vit sa vie
#  - se balade, s'arrete, parle tout seul
#  - discute avec un autre PNJ (bulles de texte)
#  - rentre chez lui (la nuit si DayNight.gd donne l'heure, sinon de temps en temps)
#  - salue le joueur quand il passe pres de lui
#  Un seul script pour tous les personnages : change juste le modele et le nom.
# ============================================================

enum Etat { ATTENTE, MARCHE, VERS_PNJ, DISCUSSION, VERS_MAISON, DEDANS }
var etat = Etat.ATTENTE

# --- identite ---
export var nom = "Villageois"
export(PackedScene) var modele_scene = null       # glisse ici le .glb du personnage
export var echelle_modele = 1.0
export var orientation_modele_deg = 0.0           # 180 si le personnage marche a reculons
export var caler_au_sol = true                    # place automatiquement les pieds du modele au niveau du sol
export var decalage_modele_y = 0.0                # reglage fin (m) : negatif = descend le modele
export(NodePath) var chemin_maison                # un Position3D place devant sa porte

# --- deplacement ---
export var vitesse_marche = 1.5
export var rayon_balade = 40.0                    # distance max autour de son point de depart
export var groupe_points = "points_village"       # groupe de Position3D pour les balades
export var gravite = 25.0
export var niveau_mer = -1000.0                   # si le PNJ tombe plus bas, il revient au depart

# --- vie quotidienne ---
export var chance_discuter = 0.35
export var chance_rentrer = 0.12
export var duree_dedans_min = 15.0
export var duree_dedans_max = 40.0
export var heure_coucher = 20.0                   # utilises seulement si un noeud du groupe "jour_nuit"
export var heure_lever = 7.0                      # possede une variable "heure" (0 a 24)

# --- performance (important sur un vieux PC) ---
export var distance_active = 100.0                # au-dela, le PNJ est fige et cache
export var distance_bulle = 20.0                  # les bulles ne s'affichent que si le joueur est pres

# --- textes (modifiables pour chaque personnage) ---
export var phrases_discussion = PoolStringArray([
	"Tu as vu le temps qu'il fait aujourd'hui ?",
	"Les moutons ont encore fait des leurs...",
	"On dit qu'un dragon a ete apercu pres des falaises.",
	"Il faut que je repare mon toit avant la tempete.",
	"Cette annee, la peche etait bonne !",
	"Les dragons nous causent bien des soucis.",
	"Il faudra renforcer la palissade avant l'hiver.",
	"Les enfants courent partout depuis ce matin...",
	"Tu viendras au festin, ce soir ?",
	"Mon pere disait toujours : mefie-toi de la mer.",
	"Il parait que le chef a encore une idee folle.",
	"Je n'ai pas dormi, ce vent est insupportable."
])
export var phrases_seul = PoolStringArray([
	"Hmm...",
	"Quelle journee...",
	"Il faut que je pense a rentrer du bois.",
	"J'ai oublie ce que j'allais faire.",
	"Ce vent...",
	"Un jour, je partirai en mer."
])
export var phrases_maison = PoolStringArray([
	"Je rentre me mettre au chaud.",
	"A demain !",
	"Il se fait tard, je rentre."
])
export var phrases_salut = PoolStringArray([
	"Bonjour !",
	"Salut, voyageur !",
	"Bien le bonjour !",
	"Beau temps, hein ?"
])

var velocite = Vector3.ZERO
var depart = Vector3.ZERO
var destination = Vector3.ZERO
var porte = Vector3.ZERO
var partenaire = null
var parle_maintenant = false
var tour_initiateur = true
var t_etat = 0.0
var duree_etat = 3.0
var t_replique = 0.0
var t_bloque = 0.0
var derniere_pos = Vector3.ZERO
var t_pos = 0.0
var attente_depart = 1.5
var cooldown_salut = 0.0
var t_bulle = 0.0
var t_verif = 0.0
var actif = true
var dedans = false

var model
var collision
var anim = null
var a_idle = ""
var a_walk = ""
var a_talk = ""
var joueur = null

var ui
var bulle

func _ready():
	randomize()
	add_to_group("pnj")
	collision_layer = 2           # les PNJ ne bloquent ni le joueur ni les autres PNJ
	collision_mask = 1            # ils ne rencontrent que le monde (terrain, maisons)
	depart = global_transform.origin
	attente_depart = 1.5 + rand_range(0.0, 3.0)

	model = get_node_or_null("Model")
	if model == null:
		model = Spatial.new()
		model.name = "Model"
		add_child(model)
	if modele_scene != null:
		model.add_child(modele_scene.instance())
	model.scale = Vector3(echelle_modele, echelle_modele, echelle_modele)

	collision = get_node_or_null("CollisionShape")
	if collision == null:
		collision = CollisionShape.new()
		collision.name = "CollisionShape"
		var caps = CapsuleShape.new()
		caps.radius = 0.4
		caps.height = 1.0
		collision.shape = caps
		collision.rotation_degrees = Vector3(90, 0, 0)
		collision.translation = Vector3(0, 0.9, 0)
		add_child(collision)

	if caler_au_sol:
		caler_modele()
	model.translation.y += decalage_modele_y

	if chemin_maison != NodePath(""):
		var n = get_node_or_null(chemin_maison)
		if n != null:
			porte = n.global_transform.origin
		else:
			porte = depart
	else:
		porte = depart

	anim = trouver_anim(model)
	if anim != null:
		a_idle = chercher(["idle"])
		a_walk = chercher(["walk", "marche"])
		a_talk = chercher(["talk", "speak", "conv", "parle"])
		for n in [a_idle, a_walk, a_talk]:
			if n != "":
				anim.get_animation(n).loop = true
	creer_bulle()
	jouer(a_idle, 1.0)

# ---------------- outils ----------------

# Calcule le point le plus bas du modele (dans le repere du PNJ) et le pose sur le bas de la collision
func bas_modele(n, acc):
	if n is MeshInstance and n.mesh != null:
		var t = global_transform.affine_inverse() * n.global_transform
		var bb = n.get_aabb()
		for i in range(8):
			var c = t.xform(bb.position + Vector3((i & 1) * bb.size.x, ((i >> 1) & 1) * bb.size.y, ((i >> 2) & 1) * bb.size.z))
			acc[0] = min(acc[0], c.y)
	for c in n.get_children():
		bas_modele(c, acc)

func bas_collision():
	var sh = collision.shape
	var y = collision.translation.y
	if sh is CapsuleShape:
		return y - (sh.height / 2.0 + sh.radius)
	if sh is CylinderShape:
		return y - sh.height / 2.0
	if sh is SphereShape:
		return y - sh.radius
	if sh is BoxShape:
		return y - sh.extents.y
	return y

func caler_modele():
	var acc = [INF]
	bas_modele(model, acc)
	if acc[0] == INF:
		return
	# le bas du modele doit arriver au bas de la collision (le PNJ marche sur ses pieds)
	model.translation.y += bas_collision() - acc[0]

func trouver_anim(n):
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r = trouver_anim(c)
		if r != null:
			return r
	return null

func chercher(mots):
	if anim == null:
		return ""
	for nom_anim in anim.get_animation_list():
		var bas = nom_anim.to_lower()
		for m in mots:
			if bas.find(m) != -1:
				return nom_anim
	return ""

func jouer(nom_anim, vitesse):
	if anim == null or nom_anim == "" or not anim.has_animation(nom_anim):
		return
	anim.playback_speed = vitesse
	if anim.current_animation != nom_anim or not anim.is_playing():
		anim.play(nom_anim, 0.25)

func est_nuit():
	for n in get_tree().get_nodes_in_group("jour_nuit"):
		var h = n.get("heure")
		if h != null:
			return h >= heure_coucher or h < heure_lever
	return false

func occupe():
	return etat == Etat.DISCUSSION or etat == Etat.VERS_PNJ or etat == Etat.VERS_MAISON or etat == Etat.DEDANS

func changer_etat(e, duree):
	etat = e
	t_etat = 0.0
	duree_etat = duree
	t_bloque = 0.0

func choisir_texte(liste):
	if liste.size() == 0:
		return ""
	return liste[randi() % liste.size()]

# ---------------- bulle de texte ----------------

func creer_bulle():
	ui = CanvasLayer.new()
	add_child(ui)
	bulle = Label.new()
	bulle.autowrap = true
	bulle.align = Label.ALIGN_CENTER
	bulle.valign = Label.VALIGN_CENTER
	bulle.rect_min_size = Vector2(230, 0)
	bulle.add_color_override("font_color", Color(1, 1, 1))
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.65)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	bulle.add_stylebox_override("normal", sb)
	bulle.visible = false
	ui.add_child(bulle)

func dire(texte, duree):
	if texte == "" or bulle == null:
		return
	bulle.text = nom + "\n" + texte
	bulle.rect_size = Vector2(230, 10)
	t_bulle = duree
	bulle.visible = true

func cacher_bulle():
	t_bulle = 0.0
	if bulle != null:
		bulle.visible = false

func placer_bulle():
	var cam = get_viewport().get_camera()
	if cam == null or joueur == null:
		bulle.visible = false
		return
	if global_transform.origin.distance_to(joueur.global_transform.origin) > distance_bulle:
		bulle.visible = false
		return
	var p = global_transform.origin + Vector3(0, 2.2, 0)
	if cam.is_position_behind(p):
		bulle.visible = false
		return
	bulle.visible = true
	var pos = cam.unproject_position(p)
	bulle.rect_position = pos - Vector2(bulle.rect_size.x / 2.0, bulle.rect_size.y + 6.0)

# ---------------- mise en veille quand le joueur est loin ----------------

func verifier_distance():
	var js = get_tree().get_nodes_in_group("player")
	if js.size() > 0:
		joueur = js[0]
	if joueur == null:
		return
	var proche = global_transform.origin.distance_to(joueur.global_transform.origin) < distance_active
	if proche != actif:
		actif = proche
		set_physics_process(actif)
		model.visible = actif and not dedans
		if anim != null:
			anim.playback_active = actif
		if not actif:
			cacher_bulle()

func _process(delta):
	t_verif += delta
	if t_verif >= 0.5:
		t_verif = 0.0
		verifier_distance()
	if not actif:
		return
	if t_bulle > 0.0:
		t_bulle -= delta
		if t_bulle <= 0.0:
			cacher_bulle()
	if bulle != null and t_bulle > 0.0:
		placer_bulle()
	cooldown_salut = max(cooldown_salut - delta, 0.0)

# ---------------- boucle principale ----------------

func _physics_process(delta):
	if attente_depart > 0.0:
		attente_depart -= delta
		appliquer_gravite(delta)
		return
	t_etat += delta
	if global_transform.origin.y < niveau_mer:
		global_transform.origin = depart
		velocite = Vector3.ZERO
	match etat:
		Etat.ATTENTE:
			attente(delta)
		Etat.MARCHE:
			marche(delta)
		Etat.VERS_PNJ:
			vers_pnj(delta)
		Etat.DISCUSSION:
			discussion(delta)
		Etat.VERS_MAISON:
			vers_maison(delta)
		Etat.DEDANS:
			dedans_maison(delta)

func appliquer_gravite(delta):
	velocite.x = 0.0
	velocite.z = 0.0
	velocite.y = max(velocite.y - gravite * delta, -40.0)
	velocite = move_and_slide(velocite, Vector3.UP, true, 4, deg2rad(50.0))

# Avance vers un point (a plat) ; renvoie la distance restante
func aller_vers(cible, delta):
	var plat = cible - global_transform.origin
	plat.y = 0.0
	var dist = plat.length()
	if dist > 0.05:
		var dir = plat / dist
		velocite.x = dir.x * vitesse_marche
		velocite.z = dir.z * vitesse_marche
		tourner_vers(dir, delta, 6.0)
		jouer(a_walk if a_walk != "" else a_idle, vitesse_marche / 1.4)
	else:
		velocite.x = 0.0
		velocite.z = 0.0
	velocite.y = max(velocite.y - gravite * delta, -40.0)
	velocite = move_and_slide(velocite, Vector3.UP, true, 4, deg2rad(50.0))
	detecter_blocage(delta)
	return dist

func tourner_vers(dir, delta, vitesse):
	if dir.length() < 0.01:
		return
	var cible = atan2(dir.x, dir.z) + deg2rad(orientation_modele_deg)
	model.rotation.y = lerp_angle(model.rotation.y, cible, clamp(vitesse * delta, 0.0, 1.0))

func detecter_blocage(delta):
	t_pos += delta
	if t_pos >= 0.5:
		t_pos = 0.0
		var d = global_transform.origin.distance_to(derniere_pos)
		if d < 0.15:
			t_bloque += 0.5
		else:
			t_bloque = 0.0
		derniere_pos = global_transform.origin

func choisir_destination():
	var proches = []
	for p in get_tree().get_nodes_in_group(groupe_points):
		if p.global_transform.origin.distance_to(depart) <= rayon_balade:
			proches.append(p)
	if proches.size() > 0:
		return proches[randi() % proches.size()].global_transform.origin
	var a = rand_range(0.0, TAU)
	var r = rand_range(3.0, rayon_balade)
	return depart + Vector3(cos(a) * r, 0.0, sin(a) * r)

# ---------------- etats ----------------

func attente(delta):
	appliquer_gravite(delta)
	jouer(a_idle, 1.0)
	# salue le joueur qui passe
	if joueur != null and cooldown_salut <= 0.0:
		var dj = joueur.global_transform.origin - global_transform.origin
		if dj.length() < 5.0:
			dj.y = 0.0
			tourner_vers(dj.normalized(), delta, 4.0)
			dire(choisir_texte(phrases_salut), 3.0)
			cooldown_salut = 25.0
	if t_etat < duree_etat:
		return
	# decision suivante
	if est_nuit():
		aller_a_la_maison()
		return
	var tirage = randf()
	if tirage < chance_discuter and chercher_partenaire():
		return
	if tirage < chance_discuter + chance_rentrer:
		aller_a_la_maison()
		return
	if randf() < 0.25:
		dire(choisir_texte(phrases_seul), 3.5)
	destination = choisir_destination()
	changer_etat(Etat.MARCHE, 0.0)

func marche(delta):
	var d = aller_vers(destination, delta)
	if d < 1.0 or t_bloque >= 2.0:
		changer_etat(Etat.ATTENTE, rand_range(3.0, 8.0))
	elif est_nuit():
		aller_a_la_maison()

func aller_a_la_maison():
	dire(choisir_texte(phrases_maison), 3.0)
	changer_etat(Etat.VERS_MAISON, 0.0)

func vers_maison(delta):
	var d = aller_vers(porte, delta)
	var trop_longtemps = t_etat > 60.0
	var bloque_pres = t_bloque >= 2.0 and d < 10.0
	if d < 1.2 or bloque_pres or trop_longtemps:
		entrer_maison()

func entrer_maison():
	dedans = true
	model.visible = false
	collision.set_deferred("disabled", true)
	velocite = Vector3.ZERO
	cacher_bulle()
	changer_etat(Etat.DEDANS, rand_range(duree_dedans_min, duree_dedans_max))

func dedans_maison(_delta):
	var peut_sortir = t_etat >= duree_etat and not est_nuit()
	if peut_sortir:
		dedans = false
		global_transform.origin = porte + Vector3(0, 0.3, 0)
		model.visible = actif
		collision.set_deferred("disabled", false)
		changer_etat(Etat.ATTENTE, rand_range(1.0, 3.0))

# ---------------- discussion entre PNJ ----------------

# Cherche un PNJ libre a proximite ; renvoie true si une discussion commence
func chercher_partenaire():
	var candidats = []
	for p in get_tree().get_nodes_in_group("pnj"):
		if p == self or p.occupe() or not p.actif:
			continue
		if p.global_transform.origin.distance_to(global_transform.origin) <= 25.0:
			candidats.append(p)
	if candidats.size() == 0:
		return false
	var autre = candidats[randi() % candidats.size()]
	partenaire = autre
	autre.recevoir_invitation(self)
	changer_etat(Etat.VERS_PNJ, 0.0)
	return true

func recevoir_invitation(initiateur):
	partenaire = initiateur
	parle_maintenant = false
	tour_initiateur = false
	cacher_bulle()
	changer_etat(Etat.DISCUSSION, 70.0)    # delai de securite si l'initiateur disparait

func vers_pnj(delta):
	if partenaire == null or partenaire.partenaire != self:
		partenaire = null
		changer_etat(Etat.ATTENTE, 2.0)
		return
	var d = aller_vers(partenaire.global_transform.origin, delta)
	if d < 1.8 or t_bloque >= 3.0 or t_etat > 40.0:
		commencer_discussion()

func commencer_discussion():
	var duree = rand_range(12.0, 25.0)
	tour_initiateur = true
	t_replique = 0.0
	parle_maintenant = true
	partenaire.parle_maintenant = false
	partenaire.duree_etat = duree + 5.0
	partenaire.t_etat = 0.0
	changer_etat(Etat.DISCUSSION, duree)
	dire(choisir_texte(phrases_discussion), 4.0)

func discussion(delta):
	if partenaire == null:
		changer_etat(Etat.ATTENTE, 2.0)
		return
	velocite.x = 0.0
	velocite.z = 0.0
	velocite.y = max(velocite.y - gravite * delta, -40.0)
	velocite = move_and_slide(velocite, Vector3.UP, true, 4, deg2rad(50.0))
	var vers = partenaire.global_transform.origin - global_transform.origin
	vers.y = 0.0
	tourner_vers(vers.normalized(), delta, 5.0)
	jouer(a_talk if (parle_maintenant and a_talk != "") else a_idle, 1.0)

	# c'est l'initiateur (celui qui est venu parler) qui rythme la conversation
	if tour_initiateur:
		t_replique += delta
		if t_replique >= 4.5:
			t_replique = 0.0
			parle_maintenant = not parle_maintenant
			partenaire.parle_maintenant = not parle_maintenant
			var celui_qui_parle = self if parle_maintenant else partenaire
			var autre = partenaire if parle_maintenant else self
			celui_qui_parle.dire(choisir_texte(phrases_discussion), 4.0)
			autre.cacher_bulle()
		if t_etat >= duree_etat:
			terminer_discussion()
	elif t_etat >= duree_etat:
		partenaire = null
		cacher_bulle()
		changer_etat(Etat.ATTENTE, rand_range(2.0, 6.0))

func terminer_discussion():
	var autre = partenaire
	partenaire = null
	cacher_bulle()
	changer_etat(Etat.ATTENTE, rand_range(2.0, 6.0))
	if autre != null:
		autre.partenaire = null
		autre.cacher_bulle()
		autre.changer_etat(Etat.ATTENTE, rand_range(2.0, 6.0))
