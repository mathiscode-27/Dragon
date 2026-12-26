extends CanvasLayer

# Boutique : P (ou Echap) pour ouvrir / fermer. Créée automatiquement par Jeu.gd.

var jeu = null
var panneau
var onglets
var hud
var toast_label
var suivi
var invite_label
var toast_temps = 0.0
var listes = {}          # "poisson" / "bois" / "comp" / "dragon" -> ItemList
var infos = {}           # -> Label de description
var boutons = {}         # -> Button acheter
var apercu_vp
var apercu_pivot
var apercu_modele = null
var apercu_cache = {}

func _ready():
	layer = 50
	pause_mode = Node.PAUSE_MODE_PROCESS
	_hud()
	_panneau()
	jeu.connect("change", self, "maj")
	panneau.visible = false
	maj()

func fond_label(l, alpha = 0.5):
	var f = StyleBoxFlat.new()
	f.bg_color = Color(0, 0, 0, alpha)
	f.set_corner_radius_all(6)
	f.content_margin_left = 12
	f.content_margin_right = 12
	f.content_margin_top = 7
	f.content_margin_bottom = 7
	l.add_stylebox_override("normal", f)
	l.add_constant_override("line_spacing", 5)

func _hud():
	hud = Label.new()
	hud.anchor_left = 1.0
	hud.anchor_right = 1.0
	hud.margin_left = -330
	hud.margin_right = -14
	hud.margin_top = 14
	hud.margin_bottom = 50
	hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hud.align = Label.ALIGN_RIGHT
	hud.add_color_override("font_color", Color(1, 1, 1))
	hud.add_color_override("font_color_shadow", Color(0, 0, 0))
	hud.add_constant_override("shadow_offset_x", 1)
	hud.add_constant_override("shadow_offset_y", 1)
	fond_label(hud)
	add_child(hud)
	# suivi des quêtes (en haut à gauche)
	suivi = Label.new()
	suivi.margin_left = 20
	suivi.margin_top = 62
	suivi.margin_right = 470
	suivi.margin_bottom = 100
	suivi.autowrap = true
	suivi.add_color_override("font_color", Color(1, 0.95, 0.7))
	suivi.add_color_override("font_color_shadow", Color(0, 0, 0))
	suivi.add_constant_override("shadow_offset_x", 1)
	suivi.add_constant_override("shadow_offset_y", 1)
	fond_label(suivi)
	add_child(suivi)
	# « E : ouvrir le coffre » etc.
	invite_label = Label.new()
	invite_label.anchor_left = 0.5
	invite_label.anchor_right = 0.5
	invite_label.anchor_top = 0.70
	invite_label.anchor_bottom = 0.70
	invite_label.margin_left = -250
	invite_label.margin_right = 250
	invite_label.margin_bottom = 30
	invite_label.align = Label.ALIGN_CENTER
	invite_label.add_color_override("font_color", Color(1, 1, 1))
	invite_label.add_color_override("font_color_shadow", Color(0, 0, 0))
	invite_label.add_constant_override("shadow_offset_x", 1)
	invite_label.add_constant_override("shadow_offset_y", 1)
	invite_label.visible = false
	fond_label(invite_label, 0.55)
	add_child(invite_label)
	toast_label = Label.new()
	toast_label.anchor_left = 0.5
	toast_label.anchor_right = 0.5
	toast_label.anchor_top = 0.15
	toast_label.anchor_bottom = 0.15
	toast_label.margin_left = -300
	toast_label.margin_right = 300
	toast_label.margin_bottom = 30
	toast_label.align = Label.ALIGN_CENTER
	toast_label.add_color_override("font_color", Color(1, 0.9, 0.5))
	toast_label.add_color_override("font_color_shadow", Color(0, 0, 0))
	toast_label.add_constant_override("shadow_offset_x", 1)
	toast_label.add_constant_override("shadow_offset_y", 1)
	toast_label.visible = false
	fond_label(toast_label, 0.6)
	add_child(toast_label)

func _panneau():
	panneau = Panel.new()
	panneau.anchor_left = 0.1
	panneau.anchor_right = 0.9
	panneau.anchor_top = 0.08
	panneau.anchor_bottom = 0.92
	add_child(panneau)
	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 20
	vb.margin_top = 16
	vb.margin_right = -20
	vb.margin_bottom = -16
	vb.add_constant_override("separation", 12)
	panneau.add_child(vb)
	var titre = Label.new()
	titre.text = "BOUTIQUE DE BERK\nP / Echap / Rond : fermer     L1 / R1 : changer d'onglet     Stick gauche : choisir     Croix : acheter"
	titre.add_constant_override("line_spacing", 6)
	titre.align = Label.ALIGN_CENTER
	vb.add_child(titre)
	onglets = TabContainer.new()
	onglets.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(onglets)
	_onglet("poisson", "Poissons")
	_onglet("bois", "Bois")
	_onglet("comp", "Compétences")
	_onglet("dragon", "Dragons")
	_onglet("quete", "Quêtes")
	boutons["quete"].visible = false
	onglets.connect("tab_changed", self, "maj_onglet")

func _onglet(cle, titre):
	var h = HBoxContainer.new()
	h.name = titre
	h.add_constant_override("separation", 18)
	onglets.add_child(h)
	var liste = ItemList.new()
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.size_flags_vertical = Control.SIZE_EXPAND_FILL
	liste.rect_min_size = Vector2(300, 0)
	liste.add_constant_override("vseparation", 8)
	liste.add_constant_override("hseparation", 8)
	h.add_child(liste)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_constant_override("separation", 12)
	h.add_child(v)
	if cle == "poisson":
		_apercu(v)
	else:
		var vide = Control.new()
		vide.rect_min_size = Vector2(0, 0)
		v.add_child(vide)
	var info = Label.new()
	info.autowrap = true
	info.rect_min_size = Vector2(300, 110)
	info.add_constant_override("line_spacing", 5)
	v.add_child(info)
	var bt = Button.new()
	bt.text = "Acheter"
	bt.rect_min_size = Vector2(0, 44)
	v.add_child(bt)
	listes[cle] = liste
	infos[cle] = info
	boutons[cle] = bt
	liste.connect("item_selected", self, "choisi", [cle])
	liste.connect("item_activated", self, "active", [cle])
	bt.connect("pressed", self, "acheter", [cle])

# L'aperçu 3D est partagé : on le déplace dans l'onglet affiché.
func _apercu(parent):
	var vc = ViewportContainer.new()
	vc.stretch = true
	vc.rect_min_size = Vector2(300, 260)
	vc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(vc)
	apercu_vp = Viewport.new()
	apercu_vp.own_world = true
	apercu_vp.transparent_bg = true
	apercu_vp.size = Vector2(300, 260)
	apercu_vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	vc.add_child(apercu_vp)
	var cam = Camera.new()
	cam.translation = Vector3(0, 0.4, 3.2)
	apercu_vp.add_child(cam)
	var lum = DirectionalLight.new()
	lum.rotation_degrees = Vector3(-35, 30, 0)
	apercu_vp.add_child(lum)
	apercu_pivot = Spatial.new()
	apercu_vp.add_child(apercu_pivot)

func _process(delta):
	if apercu_pivot != null and panneau.visible:
		apercu_pivot.rotate_y(delta * 0.8)
	if toast_temps > 0.0:
		toast_temps -= delta
		if toast_temps <= 0.0:
			toast_label.visible = false

func toast(t):
	toast_label.text = t
	toast_label.visible = true
	toast_temps = 3.0

func _input(event):
	# haut / bas (stick gauche, croix directionnelle, flèches) : on déplace nous-mêmes la sélection de la liste
	if panneau.visible and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")):
		var l = listes[cle_onglet()]
		if panneau.get_focus_owner() == l and l.get_item_count() > 0:
			var s = l.get_selected_items()
			var i = s[0] if s.size() > 0 else -1
			i = clamp(i + (1 if event.is_action_pressed("ui_down") else -1), 0, l.get_item_count() - 1)
			l.select(i)
			l.ensure_current_is_visible()
			choisi(i, cle_onglet())
			get_tree().set_input_as_handled()
			return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == 3:
			basculer()          # triangle sur manette
		elif panneau.visible and event.button_index == 1:
			basculer()          # rond : fermer
		elif panneau.visible and event.button_index == 4:
			changer_onglet(-1)  # L1
		elif panneau.visible and event.button_index == 5:
			changer_onglet(1)   # R1

func changer_onglet(d):
	var n = onglets.get_tab_count()
	onglets.current_tab = (onglets.current_tab + d + n) % n
	maj()
	focus_liste()

func active(_i, cle):
	acheter(cle)

func focus_liste():
	var cle = cle_onglet()
	var l = listes[cle]
	if l.get_item_count() > 0 and l.get_selected_items().size() == 0:
		l.select(0)
		choisi(0, cle)
	l.grab_focus()

func _unhandled_key_input(event):
	if not event.pressed or event.echo:
		return
	if event.scancode == KEY_J and jeu.en_jeu:
		if panneau.visible and onglets.current_tab == 4:
			basculer()
		else:
			if not panneau.visible:
				basculer()
			onglets.current_tab = 4
			maj()
		get_tree().set_input_as_handled()
		return
	if event.scancode == KEY_P or (event.scancode == KEY_ESCAPE and panneau.visible):
		basculer()
		get_tree().set_input_as_handled()

func basculer():
	if not jeu.en_jeu and not panneau.visible:
		return
	panneau.visible = not panneau.visible
	get_tree().paused = panneau.visible
	if panneau.visible:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		maj()
		focus_liste()
	else:
		var f = panneau.get_focus_owner()
		if f != null:
			f.release_focus()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func cle_onglet():
	return ["poisson", "bois", "comp", "dragon", "quete"][onglets.current_tab]

func maj_onglet(_i = 0):
	maj()
	if panneau.visible:
		focus_liste()

func invite(texte):
	invite_label.text = texte
	invite_label.visible = texte != "" and jeu.en_jeu

func texte_suivi():
	var lignes = []
	for q in jeu.quetes_def:
		if jeu.quete_active(q):
			lignes.append("- " + q.titre + " : " + q.desc + " (" + str(jeu.prog_quete(q.id)) + "/" + str(q.objectif) + ")")
			if lignes.size() >= 3:
				break
	if lignes.size() == 0:
		return ""
	return "QUÊTES  (J : journal)\n" + PoolStringArray(lignes).join("\n")

func maj():
	hud.visible = jeu.en_jeu
	suivi.visible = jeu.en_jeu and not panneau.visible
	suivi.text = texte_suivi()
	suivi.rect_size = Vector2(suivi.rect_size.x, 0)
	suivi.visible = suivi.visible and suivi.text != ""
	hud.text = "Poissons : " + str(jeu.poisson) + "    Bois : " + str(jeu.bois)
	if not panneau.visible:
		return
	remplir("poisson")
	remplir("bois")
	remplir("comp")
	remplir("dragon")
	remplir("quete")
	choisi(-1, cle_onglet())

func remplir(cle):
	var l = listes[cle]
	var sel = l.get_selected_items()
	l.clear()
	if cle == "poisson" or cle == "bois":
		var autre = "bois" if cle == "poisson" else "poissons"
		for i in range(jeu.liste_paquets(cle).size()):
			var p = jeu.liste_paquets(cle)[i]
			l.add_item(p.nom + " — " + str(p.quantite) + "   (coût : " + str(jeu.cout_paquet(cle, i)) + " " + autre + ")")
	elif cle == "comp":
		for c in jeu.competences_def:
			var etat = "✔ " if jeu.a_competence(c.id) else ""
			l.add_item(etat + c.nom + "   (" + str(c.poisson) + " poissons, " + str(c.bois) + " bois)")
	elif cle == "quete":
		l.fixed_icon_size = Vector2(40, 40)
		for q in jeu.quetes_def:
			var etat = "✔ " if jeu.quete_finie(q.id) else ("   " if jeu.quete_active(q) else "🔒 ")
			l.add_item(etat + q.titre + "   (" + str(jeu.prog_quete(q.id)) + "/" + str(q.objectif) + ")", jeu.icone_quete(q.id))
	else:
		for d in jeu.dragons_def:
			var etat = "✔ " if jeu.a_dragon(d.id) else ""
			l.add_item(etat + d.nom + "   (" + str(d.poisson) + " poissons, " + str(d.bois) + " bois)")
	if sel.size() > 0:
		l.select(sel[0])

func def_choisie(cle, i):
	if cle == "poisson" or cle == "bois":
		return jeu.liste_paquets(cle)[i]
	if cle == "comp":
		return jeu.competences_def[i]
	if cle == "quete":
		return jeu.quetes_def[i]
	return jeu.dragons_def[i]

func choisi(i, cle):
	var l = listes[cle]
	if i < 0:
		var s = l.get_selected_items()
		if s.size() == 0:
			infos[cle].text = "Choisis un objet dans la liste."
			boutons[cle].disabled = true
			return
		i = s[0]
	var d = def_choisie(cle, i)
	if cle == "quete":
		var tq = d.titre + "\n" + d.desc + " : " + str(jeu.prog_quete(d.id)) + " / " + str(d.objectif)
		var rec = ""
		if d.poisson > 0:
			rec += " " + str(d.poisson) + " poissons"
		if d.bois > 0:
			rec += " " + str(d.bois) + " bois"
		tq += "\nRécompense :" + rec
		if jeu.quete_finie(d.id):
			tq += "\n(terminée)"
		elif not jeu.quete_active(d):
			var noms = []
			for a in d.apres:
				noms.append(jeu.def_quete(a).titre)
			tq += "\nVerrouillée : termine d'abord " + PoolStringArray(noms).join(", ")
		infos[cle].text = tq
		return
	var t = d.nom + "\n" + d.desc
	if cle == "comp" and d.requis.size() > 0:
		t += "\nRequis : " + jeu.noms_comp(d.requis)
	if cle == "dragon" and d.competences.size() > 0:
		t += "\nCompétences requises : " + jeu.noms_comp(d.competences)
	infos[cle].text = t
	boutons[cle].disabled = false
	if cle == "poisson" or cle == "bois" or cle == "dragon":
		montrer_modele(d)

func acheter(cle):
	var s = listes[cle].get_selected_items()
	if s.size() == 0:
		return
	var i = s[0]
	var msg
	if cle == "poisson" or cle == "bois":
		msg = jeu.acheter_paquet(cle, i)
	elif cle == "comp":
		msg = jeu.acheter_competence(jeu.competences_def[i].id)
	else:
		msg = jeu.acheter_dragon(jeu.dragons_def[i].id)
	toast(msg)
	infos[cle].text = msg

# ---------- aperçu 3D ----------

func montrer_modele(d):
	# l'aperçu n'est dans l'arbre que dans l'onglet "Poissons" : on le replace dans l'onglet actif
	var vc = apercu_vp.get_parent()
	var cible = infos[cle_onglet()].get_parent()
	if vc.get_parent() != cible:
		vc.get_parent().remove_child(vc)
		cible.add_child(vc)
		cible.move_child(vc, 0)
	if apercu_modele != null:
		apercu_pivot.remove_child(apercu_modele)
		apercu_modele = null
	var m = null
	var chemin = d.get("modele", "")
	if chemin != "" and ResourceLoader.exists(chemin):
		var res = load(chemin)
		if res is PackedScene:
			m = res.instance()
	if m == null:
		m = forme_simple(d.couleur)
	apercu_pivot.add_child(m)
	apercu_modele = m
	ajuster(m)

func forme_simple(couleur):
	var mi = MeshInstance.new()
	var sph = SphereMesh.new()
	mi.mesh = sph
	var mat = SpatialMaterial.new()
	mat.albedo_color = couleur
	mi.material_override = mat
	return mi

func meshes(n):
	var r = []
	if n is MeshInstance:
		r.append(n)
	for c in n.get_children():
		r += meshes(c)
	return r

# met le modèle à l'échelle (~1,6 unités) et au centre, quel que soit sa taille d'origine
func ajuster(m):
	var res = null
	for mi in meshes(m):
		var b = mi.get_aabb()
		var t = mi.transform
		var p = m
		var n = mi
		while n != m and n != null:
			t = n.transform if n == mi else n.transform * t
			n = n.get_parent()
		b = t.xform(b)
		res = b if res == null else res.merge(b)
	if res == null:
		return
	var taille = max(res.size.x, max(res.size.y, res.size.z))
	if taille <= 0.0001:
		return
	var s = 1.6 / taille
	m.scale = Vector3(s, s, s)
	m.translation = -(res.position + res.size * 0.5) * s
