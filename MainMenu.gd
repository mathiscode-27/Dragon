extends Control

# Menu d'accueil : Jouer (choix du personnage), Crédits, Quitter.
# Garde tes réglages d'origine : game_scene, music, background, title_text.

export(String, FILE, "*.tscn") var game_scene = "res://beurk.tscn"
export(AudioStream) var music
export(Texture) var background
export var title_text = "Dragon"
export var sous_titre = ""
export var texte_credits = "Jeu créé par Mathis"

# dispo = false : personnage visible mais pas encore jouable (« bientôt »)
var personnages = [
	{"id": "harold", "nom": "Harold", "dragon": "Krokmou", "dispo": true},
	{"id": "astrid", "nom": "Astrid", "dragon": "Tempête", "dispo": false},
	{"id": "rustik", "nom": "Rustik", "dragon": "Krochefer", "dispo": false},
	{"id": "varek", "nom": "Varek", "dragon": "Gronck", "dispo": false}
]

var choix = "harold"
var menu_principal
var panneau_credits
var panneau_perso
var cartes = {}
var bouton_commencer
var erreur

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	set_anchors_and_margins_preset(Control.PRESET_WIDE)
	if background:
		var tr = TextureRect.new()
		tr.texture = background
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(tr)
		tr.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	else:
		var fond = ColorRect.new()
		fond.color = Color(0.05, 0.12, 0.22)
		add_child(fond)
		fond.set_anchors_and_margins_preset(Control.PRESET_WIDE)

	var centre = CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_margins_preset(Control.PRESET_WIDE)

	var pile = Control.new()
	pile.rect_min_size = Vector2(760, 520)
	centre.add_child(pile)

	_construire_principal(pile)
	_construire_credits(pile)
	_construire_perso(pile)
	montrer(menu_principal)
	if music:
		if "loop" in music:
			music.loop = true
		var p = AudioStreamPlayer.new()
		p.stream = music
		add_child(p)
		p.play()

func _titre(parent, texte, echelle):
	var l = Label.new()
	l.text = texte
	l.align = Label.ALIGN_CENTER
	l.rect_min_size = Vector2(400, 40)
	l.rect_scale = Vector2(echelle, echelle)
	l.rect_pivot_offset = Vector2(200, 20)
	parent.add_child(l)
	return l

func _bouton(parent, texte, cible, methode):
	var b = Button.new()
	b.text = texte
	b.rect_min_size = Vector2(300, 46)
	b.connect("pressed", cible, methode)
	parent.add_child(b)
	return b

func _construire_principal(pile):
	menu_principal = VBoxContainer.new()
	menu_principal.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	menu_principal.alignment = BoxContainer.ALIGN_CENTER
	menu_principal.add_constant_override("separation", 14)
	pile.add_child(menu_principal)
	var t = _titre(menu_principal, title_text, 3.0)
	t.rect_min_size = Vector2(400, 90)
	t.valign = Label.VALIGN_CENTER
	t.rect_pivot_offset = Vector2(200, 45)
	var st = Label.new()
	st.text = sous_titre
	st.visible = sous_titre != ""
	st.align = Label.ALIGN_CENTER
	menu_principal.add_child(st)
	var sep = Control.new()
	sep.rect_min_size = Vector2(0, 30)
	menu_principal.add_child(sep)
	for d in [["Jouer", "ouvrir_perso"], ["Crédits", "ouvrir_credits"], ["Quitter", "quitter"]]:
		var h = HBoxContainer.new()
		h.alignment = BoxContainer.ALIGN_CENTER
		menu_principal.add_child(h)
		_bouton(h, d[0], self, d[1])

func _construire_credits(pile):
	panneau_credits = VBoxContainer.new()
	panneau_credits.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	panneau_credits.alignment = BoxContainer.ALIGN_CENTER
	panneau_credits.add_constant_override("separation", 24)
	pile.add_child(panneau_credits)
	var t = _titre(panneau_credits, "CRÉDITS", 2.0)
	t.rect_min_size = Vector2(400, 60)
	t.valign = Label.VALIGN_CENTER
	t.rect_pivot_offset = Vector2(200, 30)
	var l = Label.new()
	l.text = texte_credits
	l.align = Label.ALIGN_CENTER
	panneau_credits.add_child(l)
	var h = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGN_CENTER
	panneau_credits.add_child(h)
	_bouton(h, "Retour", self, "retour")

func _construire_perso(pile):
	panneau_perso = VBoxContainer.new()
	panneau_perso.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	panneau_perso.alignment = BoxContainer.ALIGN_CENTER
	panneau_perso.add_constant_override("separation", 28)
	pile.add_child(panneau_perso)
	var t = _titre(panneau_perso, "CHOISIS TON PERSONNAGE", 1.6)
	t.rect_min_size = Vector2(400, 50)
	t.valign = Label.VALIGN_CENTER
	t.rect_pivot_offset = Vector2(200, 25)
	var ligne = HBoxContainer.new()
	ligne.alignment = BoxContainer.ALIGN_CENTER
	ligne.add_constant_override("separation", 18)
	panneau_perso.add_child(ligne)
	for p in personnages:
		var b = Button.new()
		b.rect_min_size = Vector2(160, 130)
		if p.dispo:
			b.text = p.nom + "\n&\n" + p.dragon
			b.toggle_mode = true
			b.connect("pressed", self, "choisir", [p.id])
		else:
			b.text = p.nom + "\n&\n" + p.dragon + "\n(bientôt)"
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
		ligne.add_child(b)
		cartes[p.id] = b
	erreur = Label.new()
	erreur.align = Label.ALIGN_CENTER
	erreur.add_color_override("font_color", Color(1, 0.5, 0.4))
	panneau_perso.add_child(erreur)
	var h = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGN_CENTER
	h.add_constant_override("separation", 16)
	panneau_perso.add_child(h)
	_bouton(h, "Retour", self, "retour")
	bouton_commencer = _bouton(h, "Commencer", self, "commencer")

func montrer(p):
	for x in [menu_principal, panneau_credits, panneau_perso]:
		x.visible = x == p
	# la première touche est sélectionnée : la manette (croix) et le clavier (Entrée) marchent aussi
	var b = _premier_bouton(p)
	if b != null:
		b.grab_focus()

func _premier_bouton(n):
	if n is Button and not n.disabled:
		return n
	for c in n.get_children():
		var r = _premier_bouton(c)
		if r != null:
			return r
	return null

func ouvrir_perso():
	erreur.text = ""
	choisir(choix)
	montrer(panneau_perso)

func ouvrir_credits():
	montrer(panneau_credits)

func retour():
	montrer(menu_principal)

func quitter():
	get_tree().quit()

func choisir(id):
	choix = id
	if bouton_commencer != null and panneau_perso.visible:
		bouton_commencer.grab_focus()   # manette : après le choix, on peut valider « Commencer » direct
	for k in cartes:
		if not cartes[k].disabled:
			cartes[k].pressed = k == id

func commencer():
	var jeu = get_node_or_null("/root/Jeu")
	if jeu != null and jeu.has_method("demarrer"):
		jeu.demarrer(choix)
	elif jeu != null:
		print("MainMenu : ton Jeu.gd est l'ancienne version (pas de fonction demarrer), remplace-le")
	if get_tree().change_scene(game_scene) != OK:
		erreur.text = "Impossible de charger la scène : " + game_scene
