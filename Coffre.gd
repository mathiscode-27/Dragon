extends Spatial

# COFFRE : E près du coffre = il s'ouvre et lâche du poisson, du bois, ou les deux (au hasard).
# Utilisation : attache ce script à ton nœud de coffre (n'importe quel nœud 3D : MeshInstance, Spatial, StaticBody...).
# Si ton coffre a un couvercle séparé (nœud nommé « couvercle », « lid », « top »...), il se soulève tout seul.
# Il faut l'AutoLoad « Jeu » (Jeu.gd) : c'est lui qui garde les ressources.

export var distance_interaction = 3.5
export var poisson_min = 30
export var poisson_max = 300
export var bois_min = 30
export var bois_max = 300
export(float, 0, 1) var chance_poisson = 0.6     # probabilité de trouver du poisson
export(float, 0, 1) var chance_bois = 0.6        # probabilité de trouver du bois (au moins l'un des deux est toujours trouvé)
export(float, 0, 1) var chance_jackpot = 0.08    # petite chance de tout trouver, en grande quantité (x4)
export var regeneration = true                   # le coffre se remplit de nouveau tout seul après ouverture
export var regen_min = 120.0                     # délai mini avant qu'il soit de nouveau plein (secondes) = 2 min
export var regen_max = 300.0                     # délai maxi (secondes) = 5 min ; le délai est tiré au hasard entre les deux
export var memoriser = true                      # si regeneration = false : un coffre ouvert le reste quand on relance le jeu
export var angle_ouverture = -105.0              # rotation du couvercle (degrés)
export var axe_ouverture = Vector3(1, 0, 0)

var ouvert = false
var couvercle = null
var couvercle_base = Transform()
var t_ouverture = -1.0
var t_depuis_ouverture = 0.0
var cle = ""
var lumiere = null

func _ready():
	add_to_group("interactif")
	cle = str(get_tree().current_scene.filename) + ":" + str(get_path())
	couvercle = trouver_couvercle(self)
	if couvercle != null:
		couvercle_base = couvercle.transform
	var jeu = get_node_or_null("/root/Jeu")
	if memoriser and not regeneration and jeu != null and jeu.coffres_ouverts.has(cle):
		ouvert = true
		t_ouverture = 1.0
		appliquer_ouverture(1.0)

func trouver_couvercle(n):
	for c in n.get_children():
		var nom = c.name.to_lower()
		if c is Spatial and (nom.find("couvercle") != -1 or nom.find("lid") != -1 or nom.find("cover") != -1 or nom.find("top") != -1 or nom.find("haut") != -1):
			return c
		var r = trouver_couvercle(c)
		if r != null:
			return r
	return null

# ----- interface avec Jeu.gd -----
func est_actif():
	return not ouvert

func texte_interaction():
	return "ouvrir le coffre"

func interagir(joueur):
	if ouvert:
		return
	ouvrir(joueur)

# ----- ouverture -----
func tirer_butin():
	var p = 0
	var b = 0
	if randf() < chance_jackpot:
		p = int(rand_range(poisson_min, poisson_max + 1) * 4)
		b = int(rand_range(bois_min, bois_max + 1) * 4)
		return {"poisson": p, "bois": b, "jackpot": true}
	var veut_p = randf() < chance_poisson
	var veut_b = randf() < chance_bois
	if not veut_p and not veut_b:
		if randf() < 0.5:
			veut_p = true
		else:
			veut_b = true
	if veut_p:
		p = int(rand_range(poisson_min, poisson_max + 1))
	if veut_b:
		b = int(rand_range(bois_min, bois_max + 1))
	return {"poisson": p, "bois": b, "jackpot": false}

func ouvrir(joueur):
	ouvert = true
	t_ouverture = 0.0
	t_depuis_ouverture = 0.0
	reapparait_apres_t = 0.0
	delai_regen = rand_range(min(regen_min, regen_max), max(regen_min, regen_max))
	var butin = tirer_butin()
	var jeu = get_node_or_null("/root/Jeu")
	var txt = "Coffre ouvert !"
	if butin.jackpot:
		txt = "JACKPOT !"
	if butin.poisson > 0:
		txt += "  +" + str(butin.poisson) + " poissons"
	if butin.bois > 0:
		txt += "  +" + str(butin.bois) + " bois"
	if jeu != null:
		if butin.poisson > 0:
			jeu.ajouter("poisson", butin.poisson)
		if butin.bois > 0:
			jeu.ajouter("bois", butin.bois)
		jeu.message(txt)
		jeu.progres("coffre", 1)
		if memoriser and not regeneration:
			jeu.coffres_ouverts[cle] = true
			jeu.sauver()
	effet_ouverture(butin, joueur)

func effet_ouverture(butin, joueur):
	# éclat de lumière + étincelles dorées
	lumiere = OmniLight.new()
	lumiere.light_color = Color(1.0, 0.85, 0.4) if not butin.jackpot else Color(1.0, 0.5, 1.0)
	lumiere.light_energy = 3.0
	lumiere.omni_range = 6.0
	lumiere.translation = Vector3(0, 1.0, 0)
	add_child(lumiere)
	var pm = SpatialMaterial.new()
	pm.flags_unshaded = true
	pm.albedo_color = Color(1.0, 0.85, 0.3)
	var sm = SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = pm
	var p = CPUParticles.new()
	p.mesh = sm
	p.amount = 40 if not butin.jackpot else 120
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 1.2
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity = 4.0
	p.initial_velocity_random = 0.5
	p.gravity = Vector3(0, -6, 0)
	p.translation = Vector3(0, 0.8, 0)
	add_child(p)
	p.emitting = true
	# objets qui jaillissent puis volent vers le joueur
	var nb_p = int(clamp(butin.poisson / 60.0, 0, 6)) + (1 if butin.poisson > 0 else 0)
	var nb_b = int(clamp(butin.bois / 60.0, 0, 6)) + (1 if butin.bois > 0 else 0)
	for i in range(nb_p):
		jaillir("poisson", joueur)
	for i in range(nb_b):
		jaillir("bois", joueur)

func jaillir(type, joueur):
	var b = Butin.new()
	b.type = type
	b.cible = joueur
	b.depart = global_transform.origin + Vector3(0, 0.9, 0)
	b.delai = randf() * 0.25
	get_tree().current_scene.add_child(b)

# ----- animation du couvercle -----
func appliquer_ouverture(k):
	if couvercle == null:
		return
	var a = deg2rad(angle_ouverture) * k
	var rot = Transform(Basis(axe_ouverture.normalized(), a), Vector3.ZERO)
	couvercle.transform = couvercle_base * rot

func _process(delta):
	if t_ouverture >= 0.0 and t_ouverture < 1.0:
		t_ouverture = min(t_ouverture + delta * 2.5, 1.0)
		var k = 1.0 - pow(1.0 - t_ouverture, 3.0)
		appliquer_ouverture(k)
	if lumiere != null:
		t_depuis_ouverture += delta
		lumiere.light_energy = max(3.0 * (1.0 - t_depuis_ouverture / 1.5), 0.0)
		if t_depuis_ouverture > 1.5:
			lumiere.queue_free()
			lumiere = null
	if ouvert and regeneration and t_ouverture >= 1.0:
		reapparait_apres_t += delta
		if reapparait_apres_t >= delai_regen:
			regenerer()

var reapparait_apres_t = 0.0
var delai_regen = 0.0

# le coffre se referme et se remplit de nouveau (2 à 5 min après l'ouverture)
func regenerer():
	reapparait_apres_t = 0.0
	ouvert = false
	t_ouverture = -1.0
	appliquer_ouverture(0.0)
	if lumiere != null:
		lumiere.queue_free()
	lumiere = OmniLight.new()
	lumiere.light_color = Color(0.5, 0.8, 1.0)
	lumiere.light_energy = 2.0
	lumiere.omni_range = 5.0
	lumiere.translation = Vector3(0, 1.0, 0)
	add_child(lumiere)
	t_depuis_ouverture = 0.0       # le petit éclat bleu s'éteint tout seul

# ----- butin visuel : un poisson ou une bûche qui saute puis file vers le joueur -----
class Butin extends Spatial:
	var type = "poisson"
	var cible = null
	var depart = Vector3.ZERO
	var delai = 0.0
	var t = 0.0
	var vel = Vector3.ZERO
	var phase = 0

	func _ready():
		var mi = MeshInstance.new()
		var m = SpatialMaterial.new()
		m.flags_unshaded = true
		if type == "poisson":
			var s = SphereMesh.new()
			s.radius = 0.12
			s.height = 0.24
			mi.mesh = s
			mi.scale = Vector3(0.7, 0.6, 1.8)
			m.albedo_color = Color(0.6, 0.8, 1.0)
		else:
			var c = CylinderMesh.new()
			c.top_radius = 0.08
			c.bottom_radius = 0.08
			c.height = 0.4
			mi.mesh = c
			mi.rotation_degrees = Vector3(0, 0, 90)
			m.albedo_color = Color(0.6, 0.4, 0.2)
		mi.material_override = m
		add_child(mi)
		global_transform.origin = depart
		vel = Vector3(rand_range(-2.0, 2.0), rand_range(4.0, 6.0), rand_range(-2.0, 2.0))
		visible = false

	func _process(delta):
		t += delta
		if t < delai:
			return
		visible = true
		if phase == 0:
			vel.y -= 14.0 * delta
			global_translate(vel * delta)
			if t > delai + 0.55:
				phase = 1
		else:
			if cible == null or not is_instance_valid(cible):
				queue_free()
				return
			var but = cible.global_transform.origin + Vector3(0, 1.0, 0)
			var dir = but - global_transform.origin
			var d = dir.length()
			if d < 0.5:
				queue_free()
				return
			vel = vel.linear_interpolate(dir.normalized() * 14.0, clamp(8.0 * delta, 0.0, 1.0))
			global_translate(vel * delta)

