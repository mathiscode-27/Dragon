extends KinematicBody

enum Etat { MONTE, CHUTE, RATTRAPAGE, REMONTEE }
var etat = Etat.MONTE
var velocite = Vector3.ZERO
var t = 0.0
var transform_depart

const GRAVITE = -25.0
const VITESSE_CHUTE_MAX = -45.0
const DISTANCE_CAPTURE = 4.0
const DUREE_REMONTEE = 0.5

export var impulsion_saut = 8.0

onready var krokmou = get_node("../Krokmou")
onready var selle = get_node("../Krokmou/Selle")

func _physics_process(delta):
	match etat:
		Etat.MONTE:
			# colle a la selle de Krokmou
			global_transform = selle.global_transform
			if Input.is_action_just_pressed("lacher"):
				velocite = krokmou.velocite + Vector3.UP * impulsion_saut
				etat = Etat.CHUTE

		Etat.CHUTE:
			tomber(delta)
			if Input.is_action_just_pressed("appel_dragon"):
				krokmou.appeler(self)
				etat = Etat.RATTRAPAGE

		Etat.RATTRAPAGE:
			tomber(delta)
			var d = global_transform.origin.distance_to(selle.global_transform.origin)
			if d < DISTANCE_CAPTURE:
				krokmou.capturer()
				t = 0.0
				transform_depart = global_transform
				etat = Etat.REMONTEE

		Etat.REMONTEE:
			# Harold glisse en douceur sur la selle, qui continue de bouger
			t += delta / DUREE_REMONTEE
			var k = min(t, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			global_transform = transform_depart.interpolate_with(selle.global_transform, k)
			if t >= 1.0:
				etat = Etat.MONTE

func tomber(delta):
	velocite.y = max(velocite.y + GRAVITE * delta, VITESSE_CHUTE_MAX)
	velocite = move_and_slide(velocite, Vector3.UP)
