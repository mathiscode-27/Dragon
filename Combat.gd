extends Node

# COMBAT DE DRAGONS — vagues d'ennemis au sol et en l'air, verrouillage de cible, interface de combat.
#
# Installation (au choix) :
#   a) Projet > Paramètres du projet > AutoLoad : ajoute Combat.gd (nom "Combat"). Rien d'autre à faire.
#   b) ou ajoute un nœud "Node" dans beurk.tscn et attache ce script.
# Mets aussi DragonEnnemi.gd dans le projet (res://DragonEnnemi.gd).
#
# Commandes (Krokmou monté par Harold) :
#   F / clic maintenu / R2 : boule de feu (elle est guidée vers la cible verrouillée)
#   X ou R3                : ESQUIVE (dash sur le côté avec invincibilité ; en vol = tonneau)
#   Tab, clic molette ou Select : verrouiller / changer de cible
#   F6                     : lance une vague tout de suite     F7 : supprime les ennemis
# Les ennemis préviennent avant de tirer (la gueule s'allume) : c'est le moment d'esquiver.

export var actif = true
export var vagues_auto = true             # une nouvelle vague arrive quand la précédente est vaincue
export var delai_vague = 8.0              # pause entre deux vagues (s)
export var ennemis_premiere_vague = 1
export var ennemis_par_vague_en_plus = 1  # ennemis supplémentaires à chaque vague
export var ennemis_max = 5
export(int, "Sol", "Air", "Mixte") var mode = 2
export var rayon_apparition = 85.0
export var pv_ennemi = 300.0
export var croissance_pv = 1.2            # les ennemis sont plus costauds à chaque vague
export var degats_ennemi = 14.0
export var script_ennemi = "res://DragonEnnemi.gd"
export var portee_verrou = 260.0
export var demarrer_apres = 4.0           # secondes après le début du jeu avant la 1re vague (0 = tout de suite)
export var seulement_si_en_jeu = true     # attend que le joueur ait cliqué sur « Commencer » (AutoLoad Jeu)

var vague = 0
var ennemis = []
var attente = 0.0
var verrou = null
var joueur = null
var krokmou = null
var hud
var l_vague
var l_krok
var barre_krok
var barre_krok_fond
var barre_cible
var barre_cible_fond
var l_cible
var viseur
var l_esquive
var t_msg = 0.0
var l_msg
var demarre = false

func _ready():
	attente = demarrer_apres
	creer_hud()

# ---------------- interface ----------------

func label(taille_police = 16):
	var l = Label.new()
	l.add_color_override("font_color", Color(1, 0.95, 0.85))
	l.add_color_override("font_color_shadow", Color(0, 0, 0))
	l.add_constant_override("shadow_offset_x", 1)
	l.add_constant_override("shadow_offset_y", 1)
	return l

func fond_barre(c):
	var cr = ColorRect.new()
	cr.color = c
	return cr

func creer_hud():
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	l_vague = label()
	l_vague.anchor_left = 0.5
	l_vague.anchor_right = 0.5
	l_vague.margin_left = -200
	l_vague.margin_right = 200
	l_vague.margin_top = 8
	l_vague.align = Label.ALIGN_CENTER
	hud.add_child(l_vague)
	# vie de Krokmou (bas, au centre)
	barre_krok_fond = fond_barre(Color(0, 0, 0, 0.6))
	barre_krok_fond.anchor_left = 0.5
	barre_krok_fond.anchor_right = 0.5
	barre_krok_fond.anchor_top = 1.0
	barre_krok_fond.anchor_bottom = 1.0
	barre_krok_fond.margin_left = -150
	barre_krok_fond.margin_right = 150
	barre_krok_fond.margin_top = -46
	barre_krok_fond.margin_bottom = -28
	hud.add_child(barre_krok_fond)
	barre_krok = fond_barre(Color(0.2, 0.65, 1.0))
	barre_krok_fond.add_child(barre_krok)
	barre_krok.rect_position = Vector2(2, 2)
	barre_krok.rect_size = Vector2(296, 14)
	l_krok = label()
	l_krok.anchor_left = 0.5
	l_krok.anchor_right = 0.5
	l_krok.anchor_top = 1.0
	l_krok.anchor_bottom = 1.0
	l_krok.margin_left = -150
	l_krok.margin_right = 150
	l_krok.margin_top = -70
	l_krok.margin_bottom = -48
	l_krok.align = Label.ALIGN_CENTER
	hud.add_child(l_krok)
	l_esquive = label()
	l_esquive.anchor_left = 0.5
	l_esquive.anchor_right = 0.5
	l_esquive.anchor_top = 1.0
	l_esquive.anchor_bottom = 1.0
	l_esquive.margin_left = -150
	l_esquive.margin_right = 150
	l_esquive.margin_top = -26
	l_esquive.margin_bottom = -6
	l_esquive.align = Label.ALIGN_CENTER
	hud.add_child(l_esquive)
	# cible verrouillée (haut)
	barre_cible_fond = fond_barre(Color(0, 0, 0, 0.6))
	barre_cible_fond.anchor_left = 0.5
	barre_cible_fond.anchor_right = 0.5
	barre_cible_fond.margin_left = -170
	barre_cible_fond.margin_right = 170
	barre_cible_fond.margin_top = 58
	barre_cible_fond.margin_bottom = 76
	hud.add_child(barre_cible_fond)
	barre_cible = fond_barre(Color(0.95, 0.2, 0.15))
	barre_cible_fond.add_child(barre_cible)
	barre_cible.rect_position = Vector2(2, 2)
	l_cible = label()
	l_cible.anchor_left = 0.5
	l_cible.anchor_right = 0.5
	l_cible.margin_left = -170
	l_cible.margin_right = 170
	l_cible.margin_top = 32
	l_cible.margin_bottom = 56
	l_cible.align = Label.ALIGN_CENTER
	hud.add_child(l_cible)
	viseur = Viseur.new()
	viseur.set_anchors_preset(Control.PRESET_WIDE)
	viseur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(viseur)
	l_msg = label()
	l_msg.anchor_left = 0.5
	l_msg.anchor_right = 0.5
	l_msg.margin_left = -300
	l_msg.margin_right = 300
	l_msg.margin_top = 120
	l_msg.align = Label.ALIGN_CENTER
	hud.add_child(l_msg)

class Viseur extends Control:
	var point = Vector2.ZERO
	var visible_cible = false
	var arriere = false
	var t = 0.0
	func _process(delta):
		t += delta
		update()
	func _draw():
		if not visible_cible:
			return
		var c = Color(1.0, 0.25, 0.2, 0.95)
		var r = 26.0 + sin(t * 6.0) * 2.0
		draw_arc(point, r, 0, TAU, 40, c, 2.5)
		for i in range(4):
			var a = i * PI / 2.0 + t * 0.8
			var u = Vector2(cos(a), sin(a))
			draw_line(point + u * (r + 3), point + u * (r + 12), c, 2.5)
		draw_circle(point, 2.0, c)

func message(txt, duree = 3.0):
	l_msg.text = txt
	t_msg = duree

# ---------------- recherche des acteurs ----------------

func trouver_acteurs():
	if joueur == null or not is_instance_valid(joueur):
		var l = get_tree().get_nodes_in_group("player")
		joueur = l[0] if l.size() > 0 else null
	krokmou = null
	for d in get_tree().get_nodes_in_group("dragon"):
		if d.get("id_dragon") == "krokmou" or d.has_method("basculer_chute"):
			krokmou = d
			break

func cible_ennemie():
	# l'ennemi attaque Krokmou si Harold le chevauche (ou si Krokmou est le plus proche), sinon Harold
	if krokmou != null and is_instance_valid(krokmou) and krokmou.get("joueur") != null:
		return krokmou
	if joueur != null and is_instance_valid(joueur) and not joueur.get("dead"):
		return joueur
	return krokmou

# ---------------- vagues ----------------

func lancer_vague():
	trouver_acteurs()
	var centre_n = cible_ennemie()
	if centre_n == null:
		return
	vague += 1
	var n = int(min(ennemis_premiere_vague + (vague - 1) * ennemis_par_vague_en_plus, ennemis_max))
	var centre = centre_n.global_transform.origin
	var script = load(script_ennemi)
	if script == null:
		print("Combat : script introuvable : ", script_ennemi)
		return
	for i in range(n):
		var e = KinematicBody.new()
		e.set_script(script)
		var m = mode
		if m == 2:
			var vol_j = centre_n.has_method("en_vol") and centre_n.en_vol()
			m = 1 if (i % 2 == 1 or vol_j) else 0
		e.aerien = (m == 1)
		e.pv_max = pv_ennemi * pow(croissance_pv, vague - 1)
		e.degats_tir = degats_ennemi * (1.0 + 0.08 * (vague - 1))
		e.recompense_poisson = 120 + 40 * vague
		var ang = randf() * TAU
		var p = centre + Vector3(cos(ang), 0, sin(ang)) * rayon_apparition
		if e.aerien:
			p.y = centre.y + rand_range(15.0, 35.0)
		else:
			var r = get_viewport().get_world().direct_space_state.intersect_ray(Vector3(p.x, centre.y + 200.0, p.z), Vector3(p.x, centre.y - 300.0, p.z), [], 1)
			p.y = (r.position.y + 0.3) if not r.empty() else centre.y
		e.cible = centre_n
		get_tree().current_scene.add_child(e)
		e.global_transform.origin = p
		e.look_at(Vector3(centre.x, p.y, centre.z), Vector3.UP)
		e.connect("mort", self, "_ennemi_mort")
		ennemis.append(e)
	message("VAGUE " + str(vague) + " — " + str(n) + (" dragon !" if n == 1 else " dragons !"), 3.5)
	var jeu = get_node_or_null("/root/Jeu")
	if jeu != null and jeu.has_method("progres") and vague > 1:
		jeu.progres("vague", 1)

func _ennemi_mort(e):
	if e == verrou:
		verrou = null
	ennemis.erase(e)
	if ennemis.empty():
		message("Vague terminée !", 3.0)
		attente = delai_vague

func supprimer_ennemis():
	for e in ennemis:
		if is_instance_valid(e):
			e.queue_free()
	ennemis.clear()
	verrou = null

# ---------------- verrouillage ----------------

func cam():
	return get_viewport().get_camera()

func vivants():
	var r = []
	for e in ennemis:
		if is_instance_valid(e) and e.etat != 3:
			r.append(e)
	return r

func choisir_verrou():
	var c = cam()
	if c == null:
		return
	var vues = vivants()
	if vues.empty():
		verrou = null
		return
	var avant = -c.global_transform.basis.z
	var o = c.global_transform.origin
	var meilleur = null
	var meilleur_score = 1e20
	var courant_trouve = false
	for e in vues:
		var v = e.global_transform.origin + Vector3(0, 2, 0) - o
		var d = v.length()
		if d > portee_verrou:
			continue
		var a = acos(clamp(avant.dot(v.normalized()), -1.0, 1.0))
		var score = a * 80.0 + d * 0.3
		if e == verrou:
			courant_trouve = true
			continue            # on passe à la cible suivante
		if score < meilleur_score:
			meilleur_score = score
			meilleur = e
	if meilleur == null and courant_trouve:
		meilleur = verrou
	verrou = meilleur

func _unhandled_input(event):
	if not actif:
		return
	var press = false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode == KEY_TAB:
			press = true
		elif event.scancode == KEY_F6:
			lancer_vague()
		elif event.scancode == KEY_F7:
			supprimer_ennemis()
	elif event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_MIDDLE:
		press = true
	elif event is InputEventJoypadButton and event.pressed and event.button_index == 8:
		press = true
	if press:
		choisir_verrou()

# ---------------- boucle ----------------

func _process(delta):
	if not actif:
		hud.visible = false
		return
	var jeu = get_node_or_null("/root/Jeu")
	var en_jeu = true
	if seulement_si_en_jeu and jeu != null and jeu.get("en_jeu") != null:
		en_jeu = jeu.en_jeu
	hud.visible = en_jeu
	if not en_jeu:
		return
	trouver_acteurs()
	if joueur == null and krokmou == null:
		return
	# nouvelle vague
	ennemis = vivants()
	if vagues_auto and ennemis.empty():
		attente -= delta
		if attente <= 0.0:
			lancer_vague()
	# la cible des ennemis suit celui qui est piloté
	var cn = cible_ennemie()
	for e in ennemis:
		e.cible = cn
	# verrou
	if verrou != null and (not is_instance_valid(verrou) or verrou.etat == 3 or cam() == null or verrou.global_transform.origin.distance_to(cam().global_transform.origin) > portee_verrou * 1.4):
		verrou = null
	if verrou == null and not ennemis.empty() and krokmou != null and krokmou.get("joueur") != null:
		choisir_verrou()            # verrouillage automatique sur le plus proche
	if krokmou != null:
		krokmou.set("cible_verrou", verrou)
	maj_hud(delta)

func maj_hud(delta):
	var nb = vivants().size()
	if nb > 0:
		l_vague.text = "Vague " + str(vague) + "   —   " + str(nb) + (" ennemi" if nb == 1 else " ennemis")
	elif vague > 0 and vagues_auto:
		l_vague.text = "Prochaine vague dans " + str(int(max(attente, 0.0)) + 1) + " s"
	else:
		l_vague.text = ""
	if t_msg > 0.0:
		t_msg -= delta
		if t_msg <= 0.0:
			l_msg.text = ""
	var monte = krokmou != null and krokmou.get("joueur") != null
	barre_krok_fond.visible = monte
	l_krok.visible = monte
	l_esquive.visible = monte
	if monte:
		var hp = krokmou.get("hp_dragon")
		var mx = krokmou.get("hp_dragon_max")
		if hp != null and mx != null:
			var k = clamp(hp / max(mx, 1.0), 0.0, 1.0)
			barre_krok.rect_size = Vector2(296.0 * k, 14)
			barre_krok.color = Color(0.2, 0.65, 1.0).linear_interpolate(Color(1.0, 0.25, 0.15), 1.0 - k)
			l_krok.text = "Krokmou  " + str(int(hp)) + " / " + str(int(mx))
		var cd = krokmou.get("esquive_cd")
		if cd != null:
			l_esquive.text = "Esquive prête  (X / R3)" if cd <= 0.0 else "Esquive : " + str(stepify(cd, 0.1)) + " s"
	var c = cam()
	if verrou != null and is_instance_valid(verrou) and c != null:
		var p = verrou.global_transform.origin + Vector3(0, 2.5, 0)
		if not c.is_position_behind(p):
			viseur.point = c.unproject_position(p)
			viseur.visible_cible = true
		else:
			viseur.visible_cible = false
		barre_cible_fond.visible = true
		l_cible.visible = true
		var k2 = clamp(verrou.hp / max(verrou.pv_max, 1.0), 0.0, 1.0)
		barre_cible.rect_size = Vector2(336.0 * k2, 14)
		l_cible.text = "Dragon ennemi " + ("(en vol)" if verrou.en_vol else "(au sol)") + "  " + str(int(max(verrou.hp, 0.0)))
	else:
		viseur.visible_cible = false
		barre_cible_fond.visible = false
		l_cible.visible = false
