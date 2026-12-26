extends Control

# Navigation des menus avec le STICK GAUCHE de la manette (menu d'accueil, boutique).
# Créé automatiquement par Jeu.gd. Croix = valider, Rond = retour (réglages Godot par défaut).
# N'agit que lorsqu'un bouton / une liste a le focus (donc jamais pendant le jeu).

const ZONE_MORTE = 0.55
const DELAI_PREMIER = 0.35
const DELAI_REPETE = 0.14

var dir_actuelle = ""
var minuteur = 0.0

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	rect_size = Vector2(0, 0)

func _process(delta):
	if get_focus_owner() == null:
		dir_actuelle = ""
		return
	var x = Input.get_joy_axis(0, 0)
	var y = Input.get_joy_axis(0, 1)
	var d = ""
	if abs(x) > abs(y):
		if x > ZONE_MORTE:
			d = "ui_right"
		elif x < -ZONE_MORTE:
			d = "ui_left"
	else:
		if y > ZONE_MORTE:
			d = "ui_down"
		elif y < -ZONE_MORTE:
			d = "ui_up"
	if d == "":
		dir_actuelle = ""
		return
	if d != dir_actuelle:
		dir_actuelle = d
		minuteur = DELAI_PREMIER
		envoyer(d)
		return
	minuteur -= delta
	if minuteur <= 0.0:
		minuteur = DELAI_REPETE
		envoyer(d)

func envoyer(action):
	var e = InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	var r = InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
