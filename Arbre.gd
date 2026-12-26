extends Spatial

# ARBRE À COUPER : E près de l'arbre = un coup de hache. Au dernier coup il tombe, donne du bois,
# disparaît, puis repousse tout seul au bout de 5 minutes.
# Utilisation : attache ce script au nœud de ton arbre (l'origine du nœud doit être au pied de l'arbre).
# Les collisions de l'arbre (StaticBody / CollisionShape dans le nœud) sont retirées pendant qu'il est coupé.
# Il faut l'AutoLoad « Jeu » (Jeu.gd).

export var distance_interaction = 4.0
export var coups = 4                       # nombre de coups de hache pour abattre l'arbre
export var bois_min = 20
export var bois_max = 60
export var delai_repousse = 300.0          # secondes avant que l'arbre réapparaisse (300 = 5 min)
export var pause_entre_coups = 0.45
export var hauteur_impact = 1.2            # hauteur des copeaux
export var temps_chute = 1.3

enum Etat { ENTIER, TOMBE, ABSENT, REPOUSSE }
var etat = Etat.ENTIER
var coups_donnes = 0
var base = Transform()
var t = 0.0
var pause = 0.0
var secousse = 0.0
var dir_chute = Vector3.FORWARD
var axe_chute = Vector3.RIGHT
var dir_secousse = Vector3.RIGHT
var formes = []
var layers = {}
var secoue = false

func _ready():
	add_to_group("interactif")
	base = global_transform
	collecter(self)

func collecter(n):
	for c in n.get_children():
		if c is CollisionShape:
			formes.append(c)
		collecter(c)
	if n is CollisionObject:
		layers[n] = [n.collision_layer, n.collision_mask]

func collisions(actives):
	for f in formes:
		if is_instance_valid(f):
			f.set_deferred("disabled", not actives)

# ----- interface avec Jeu.gd -----
func est_actif():
	return etat == Etat.ENTIER

func texte_interaction():
	return "couper l'arbre (" + str(coups_donnes) + "/" + str(coups) + ")"

func interagir(joueur):
	if etat != Etat.ENTIER or pause > 0.0:
		return
	var d = global_transform.origin - joueur.global_transform.origin
	d.y = 0.0
	if d.length() < 0.01:
		d = Vector3.FORWARD
	dir_chute = d.normalized()
	dir_secousse = dir_chute.cross(Vector3.UP).normalized()
	coups_donnes += 1
	pause = pause_entre_coups
	secousse = 1.0
	copeaux()
	if coups_donnes >= coups:
		abattre()

func copeaux():
	var pm = SpatialMaterial.new()
	pm.albedo_color = Color(0.55, 0.38, 0.2)
	var bm = CubeMesh.new()
	bm.size = Vector3(0.12, 0.05, 0.05)
	bm.material = pm
	var p = CPUParticles.new()
	p.mesh = bm
	p.amount = 14
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity = 3.0
	p.initial_velocity_random = 0.5
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity = 300.0
	p.angular_velocity_random = 1.0
	get_tree().current_scene.add_child(p)
	p.global_transform.origin = global_transform.origin + Vector3(0, hauteur_impact, 0) - dir_chute * 0.4
	p.emitting = true
	var tm = Timer.new()
	tm.wait_time = 1.2
	tm.one_shot = true
	tm.autostart = true
	p.add_child(tm)
	tm.connect("timeout", p, "queue_free")

func abattre():
	etat = Etat.TOMBE
	t = 0.0
	axe_chute = Vector3.UP.cross(dir_chute).normalized()
	collisions(false)
	var n = int(rand_range(bois_min, bois_max + 1))
	var jeu = get_node_or_null("/root/Jeu")
	if jeu != null:
		jeu.ajouter("bois", n)
		jeu.message("Arbre abattu !  +" + str(n) + " bois")
		jeu.progres("arbre", 1)

# ----- animations -----
func poser(angle, echelle):
	var b = base.basis.scaled(Vector3(echelle, echelle, echelle))
	global_transform = Transform(Basis(axe_chute, angle) * b, base.origin)

func _process(delta):
	if pause > 0.0:
		pause -= delta
	match etat:
		Etat.ENTIER:
			if secousse > 0.0:
				secousse = max(secousse - delta * 3.0, 0.0)
				var a = sin(secousse * 28.0) * 0.05 * secousse
				secoue = true
				global_transform = Transform(Basis(dir_secousse, a) * base.basis, base.origin)
			elif secoue:
				secoue = false
				global_transform = base
		Etat.TOMBE:
			t += delta
			var k = clamp(t / temps_chute, 0.0, 1.0)
			var angle = (PI * 0.5) * pow(k, 2.2)
			var e = 1.0
			if t > temps_chute + 0.8:
				e = max(1.0 - (t - temps_chute - 0.8) / 0.6, 0.0)
			poser(angle, max(e, 0.001))
			if e <= 0.001:
				etat = Etat.ABSENT
				t = 0.0
				visible = false
		Etat.ABSENT:
			t += delta
			if t >= delai_repousse:
				etat = Etat.REPOUSSE
				t = 0.0
				coups_donnes = 0
				secousse = 0.0
				axe_chute = Vector3.RIGHT
				visible = true
				poser(0.0, 0.05)
		Etat.REPOUSSE:
			t += delta
			var k2 = clamp(t / 3.0, 0.0, 1.0)
			poser(0.0, 0.05 + 0.95 * (1.0 - pow(1.0 - k2, 3.0)))
			if k2 >= 1.0:
				etat = Etat.ENTIER
				global_transform = base
				collisions(true)
