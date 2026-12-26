extends Spatial

export var sensibilite = 0.003
export var distance_min = 1.5      # zoom maximum (le plus pres)
export var distance_max = 15.0     # zoom minimum (le plus loin)
export var lissage = 8.0           # vitesse du zoom (plus grand = plus vif)

var yaw = 0.0
var pitch = 0.0
var direction = Vector3(0, 0, 1)
var distance = 4.0
var distance_cible = 4.0

onready var camera = $Camera

func _ready():
	distance = camera.translation.length()
	if distance > 0.01:
		direction = camera.translation.normalized()
	else:
		distance = 4.0
	distance_cible = distance
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _input(event):
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * sensibilite
		pitch = clamp(pitch - event.relative.y * sensibilite, -1.2, 1.2)
		rotation = Vector3(pitch, yaw, 0)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == BUTTON_WHEEL_UP:
			distance_cible = clamp(distance_cible * 0.9, distance_min, distance_max)
		elif event.button_index == BUTTON_WHEEL_DOWN:
			distance_cible = clamp(distance_cible * 1.1, distance_min, distance_max)
	if event.is_action_pressed("ui_cancel"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _process(delta):
	distance = lerp(distance, distance_cible, clamp(lissage * delta, 0.0, 1.0))
	camera.translation = direction * distance
