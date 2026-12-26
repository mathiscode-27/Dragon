tool
extends StaticBody

export var map_size = Vector2(100, 100) setget set_size  # largeur X, longueur Z
export var wall_height = 50.0
export var wall_thickness = 2.0

func _ready():
	var terrain = get_node_or_null("../untitled/RootNode/Plane")
	if terrain:
		var aabb = terrain.get_aabb()
		var s = terrain.global_transform.basis.get_scale()
		map_size = Vector2(aabb.size.x * s.x, aabb.size.z * s.z)
		translation = terrain.global_transform.xform(aabb.position + aabb.size / 2)
	build()

func set_size(v):
	map_size = v
	if is_inside_tree():
		build()

func build():
	for c in get_children():
		c.queue_free()

	var w = map_size.x
	var l = map_size.y
	var h = wall_height
	var t = wall_thickness

	# [position, taille de la boîte]
	var walls = [
		[Vector3(0, h / 2, -l / 2 - t / 2), Vector3(w + t * 2, h, t)],  # nord
		[Vector3(0, h / 2,  l / 2 + t / 2), Vector3(w + t * 2, h, t)],  # sud
		[Vector3(-w / 2 - t / 2, h / 2, 0), Vector3(t, h, l)],          # ouest
		[Vector3( w / 2 + t / 2, h / 2, 0), Vector3(t, h, l)],          # est
	]

	for data in walls:
		var shape = CollisionShape.new()
		var box = BoxShape.new()
		box.extents = data[1] / 2
		shape.shape = box
		shape.translation = data[0]
		add_child(shape)
