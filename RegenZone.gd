extends Area

# Zone de régénération : cercle vert holographique au sol + colonne de lumière.
# À mettre sur un nœud Area (pas besoin d'y ajouter de CollisionShape : le script le crée).
# Le joueur qui entre dans le cercle récupère de la vie.

export var rayon = 4.0
export var hauteur = 3.0
export var soin_par_seconde = 15.0
export var couleur = Color(0.2, 1.0, 0.4)
export var lumiere = true            # petite lumière verte (décocher sur un PC lent)
export var particules = true         # petits points qui montent

var mat_tube
var mat_sol
var intensite = 1.0

const SHADER_TUBE = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 couleur : hint_color = vec4(0.2, 1.0, 0.4, 1.0);
uniform float hauteur = 3.0;
uniform float intensite = 1.0;
varying float h;
varying vec3 ln;
void vertex() {
	h = clamp(VERTEX.y / hauteur + 0.5, 0.0, 1.0);
	ln = NORMAL;
}
void fragment() {
	if (abs(ln.y) > 0.5) {
		discard;
	}
	float scan = 0.5 + 0.5 * sin(h * 60.0 - TIME * 3.0);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float fade = 1.0 - h;
	float a = (0.10 + 0.30 * scan) * fade + fres * 0.6 * fade;
	float flick = 0.9 + 0.1 * sin(TIME * 25.0);
	ALBEDO = couleur.rgb * 1.5;
	ALPHA = clamp(a * flick * intensite, 0.0, 1.0);
}
"""

const SHADER_SOL = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 couleur : hint_color = vec4(0.2, 1.0, 0.4, 1.0);
uniform float rayon = 4.0;
uniform float intensite = 1.0;
varying vec2 lp;
varying vec3 ln;
void vertex() {
	lp = VERTEX.xz / rayon;
	ln = NORMAL;
}
void fragment() {
	if (ln.y < 0.5) {
		discard;
	}
	float r = length(lp);
	if (r > 1.0) {
		discard;
	}
	float anneau = smoothstep(0.90, 0.96, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float onde = pow(0.5 + 0.5 * sin(r * 14.0 - TIME * 2.5), 6.0) * (1.0 - r);
	float ang = atan(lp.y, lp.x);
	float rayons = pow(0.5 + 0.5 * sin(ang * 12.0 + TIME * 0.6), 8.0) * 0.25 * (1.0 - r);
	float fond = 0.12 * (1.0 - r);
	float a = anneau + onde * 0.5 + rayons + fond;
	ALBEDO = couleur.rgb * 1.5;
	ALPHA = clamp(a * intensite, 0.0, 1.0);
}
"""

func _ready():
	add_to_group("regen_zone")
	collision_layer = 0
	monitoring = true
	collision_mask = 0xFFFFF
	creer_collision()
	creer_visuel()

func creer_collision():
	for c in get_children():
		if c is CollisionShape:
			c.queue_free()
	var cs = CollisionShape.new()
	var sh = CylinderShape.new()
	sh.radius = rayon
	sh.height = hauteur
	cs.shape = sh
	cs.translation = Vector3(0, hauteur * 0.5, 0)
	add_child(cs)

func materiau(code, params):
	var s = Shader.new()
	s.code = code
	var m = ShaderMaterial.new()
	m.shader = s
	for k in params.keys():
		m.set_shader_param(k, params[k])
	return m

func creer_visuel():
	# disque holographique au sol
	mat_sol = materiau(SHADER_SOL, {"couleur": couleur, "rayon": rayon, "intensite": 1.0})
	var disque = CylinderMesh.new()
	disque.top_radius = rayon
	disque.bottom_radius = rayon
	disque.height = 0.02
	disque.radial_segments = 48
	disque.rings = 1
	var mi_sol = MeshInstance.new()
	mi_sol.mesh = disque
	mi_sol.material_override = mat_sol
	mi_sol.translation = Vector3(0, 0.06, 0)
	mi_sol.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(mi_sol)

	# colonne / cylindre holographique
	mat_tube = materiau(SHADER_TUBE, {"couleur": couleur, "hauteur": hauteur, "intensite": 1.0})
	var tube = CylinderMesh.new()
	tube.top_radius = rayon
	tube.bottom_radius = rayon
	tube.height = hauteur
	tube.radial_segments = 48
	tube.rings = 1
	var mi_tube = MeshInstance.new()
	mi_tube.mesh = tube
	mi_tube.material_override = mat_tube
	mi_tube.translation = Vector3(0, hauteur * 0.5, 0)
	mi_tube.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(mi_tube)

	if lumiere:
		var l = OmniLight.new()
		l.light_color = couleur
		l.light_energy = 0.8
		l.omni_range = rayon * 1.5
		l.translation = Vector3(0, 0.6, 0)
		l.shadow_enabled = false
		add_child(l)

	if particules:
		var pm = SpatialMaterial.new()
		pm.flags_unshaded = true
		pm.albedo_color = couleur
		var sm = SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 6
		sm.rings = 3
		sm.material = pm
		var p = CPUParticles.new()
		p.mesh = sm
		p.amount = 50
		p.lifetime = 2.5
		p.emission_shape = CPUParticles.EMISSION_SHAPE_POINTS
		var pts = PoolVector3Array()
		for i in range(150):
			var a = randf() * TAU
			var r = sqrt(randf()) * rayon * 0.95
			pts.append(Vector3(cos(a) * r, 0.05, sin(a) * r))
		p.emission_points = pts
		p.direction = Vector3.UP
		p.spread = 8.0
		p.gravity = Vector3.ZERO
		p.initial_velocity = 1.0
		p.initial_velocity_random = 0.5
		p.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		p.emitting = true
		add_child(p)

func _physics_process(delta):
	var soigne = false
	for b in get_overlapping_bodies():
		if b.is_in_group("player") and b.has_method("heal"):
			b.heal(soin_par_seconde * delta)
			soigne = true
	var cible = 1.8 if soigne else 1.0
	intensite = lerp(intensite, cible, clamp(5.0 * delta, 0.0, 1.0))
	if mat_tube != null:
		mat_tube.set_shader_param("intensite", intensite)
	if mat_sol != null:
		mat_sol.set_shader_param("intensite", intensite)
