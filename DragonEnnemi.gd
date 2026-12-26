extends KinematicBody

# DRAGON ENNEMI — créé par code (aucun modèle nécessaire). Combat en face à face au sol ou en plein ciel.
# Il est normalement créé par Combat.gd, mais tu peux aussi en poser un toi-même :
#   var d = KinematicBody.new(); d.set_script(load("res://DragonEnnemi.gd")); d.aerien = true; scene.add_child(d)
# Comportement au sol  : s'approche, garde ses distances, se déplace sur le côté, prépare son tir (la gueule s'allume,
#                        tu as ~0,7 s pour ESQUIVER), tire des boules de feu rouges, et parfois fonce sur toi.
# Comportement en l'air: décolle, tourne autour de toi, plonge pour tirer en rafales, s'écarte, et fuit s'il est presque mort.

signal mort(ennemi)

export var pv_max = 300.0
export var aerien = false                # true = vole ; false = combat au sol (il décolle si tu voles trop haut et peut_voler)
export var peut_voler = true
export var vitesse_marche = 7.0
export var vitesse_charge = 20.0
export var vitesse_vol = 30.0
export var virage_vol = 1.6              # rad/s : plus petit = virages larges, plus facile à suivre
export var degats_tir = 14.0
export var degats_charge = 22.0
export var cadence = 2.4                 # secondes entre deux tirs au sol
export var delai_alerte = 0.7            # durée du signal d'alerte avant le tir (temps pour esquiver)
export var vitesse_tir = 34.0
export var distance_combat = 24.0
export var portee_detection = 140.0
export var couleur = Color(0.45, 0.08, 0.07)
export var couleur_feu = Color(1.0, 0.45, 0.1)
export var recompense_poisson = 150
export var recompense_bois = 0
export var echelle = 1.0

enum E { REPOS, COMBAT, CHARGE, MORT }
var etat = E.REPOS
var hp = 0.0
var cible = null
var velocite = Vector3.ZERO
var t = 0.0
var t_tir = 1.5
var t_alerte = 0.0
var t_charge = 0.0
var t_pas_cote = 0.0
var cote = 1.0
var t_mort = 0.0
var en_vol = false
var phase_vol = 0          # 0 approche, 1 rafale, 2 dégagement, 3 fuite
var t_phase = 0.0
var rafale = 0
var dir_degage = Vector3.ZERO
var altitude_cible = 20.0
var flash = 0.0

var visuel
var ailes = []
var tete
var gueule_lumiere
var yeux_mats = []
var corps_mats = []
var barre
var barre_fond
var base_barre = 3.0

func _ready():
	add_to_group("ennemi")
	hp = pv_max
	en_vol = aerien
	collision_layer = 1
	collision_mask = 1
	var cs = CollisionShape.new()
	var sh = SphereShape.new()
	sh.radius = 1.7 * echelle
	cs.shape = sh
	cs.translation = Vector3(0, 1.7 * echelle, 0)
	add_child(cs)
	construire()
	t_tir = rand_range(1.0, 2.5)
	cote = 1.0 if randf() < 0.5 else -1.0
	altitude_cible = rand_range(14.0, 30.0)

# ---------------- modèle ----------------

func mat(c, brillant = 0.0):
	var m = SpatialMaterial.new()
	m.albedo_color = c
	m.roughness = 0.55
	m.metallic = 0.15
	if brillant > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy = brillant
	return m

func piece(parent, mesh, pos, m, rot = Vector3.ZERO):
	var mi = MeshInstance.new()
	mi.mesh = mesh
	mi.material_override = m
	if mesh is CapsuleMesh:
		# la capsule de Godot 3 est couchée selon Z : on la redresse selon Y pour que « rot » se comporte comme prévu
		mi.transform = Transform(Basis(rot) * Basis(Vector3(PI / 2, 0, 0)), pos)
	else:
		mi.translation = pos
		mi.rotation = rot
	parent.add_child(mi)
	return mi

func capsule(r, h):
	var c = CapsuleMesh.new()
	c.radius = r
	c.mid_height = h
	c.radial_segments = 12
	c.rings = 4
	return c

func cone(r, h):
	var c = CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	return c

func membrane(envergure, corde, avant):
	# aile : triangle élargi (bras + membrane), double face
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts = [Vector3(0, 0, 0), Vector3(envergure, 0.35, -corde * 0.1), Vector3(envergure * 0.78, 0.1, corde * 0.55), Vector3(envergure * 0.45, 0.05, corde * 0.9), Vector3(0.1, 0, corde * 0.75)]
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st.add_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()

func construire():
	visuel = Spatial.new()
	visuel.scale = Vector3.ONE * echelle
	add_child(visuel)
	var peau = mat(couleur)
	var ventre = mat(couleur.lightened(0.25))
	var os = mat(Color(0.85, 0.8, 0.65))
	corps_mats = [peau, ventre]
	# corps (avant = -Z)
	var corps = piece(visuel, capsule(0.95, 2.0), Vector3(0, 2.0, 0), peau, Vector3(PI / 2, 0, 0))
	corps.scale = Vector3(1.0, 1.0, 0.95)
	piece(visuel, capsule(0.75, 1.6), Vector3(0, 1.72, 0.05), ventre, Vector3(PI / 2, 0, 0))
	# cou + tête
	var cou = Spatial.new()
	cou.translation = Vector3(0, 2.4, -1.9)
	visuel.add_child(cou)
	piece(cou, capsule(0.45, 1.1), Vector3(0, 0.55, -0.55), peau, Vector3(-0.9, 0, 0))
	tete = Spatial.new()
	tete.translation = Vector3(0, 1.25, -1.25)
	cou.add_child(tete)
	var crane = piece(tete, capsule(0.46, 0.5), Vector3(0, 0, -0.35), peau, Vector3(PI / 2, 0, 0))
	crane.scale = Vector3(1.0, 1.0, 1.0)
	piece(tete, cone(0.3, 0.55), Vector3(0, -0.1, -0.95), peau, Vector3(-PI / 2, 0, 0))
	for s in [-1, 1]:
		piece(tete, cone(0.11, 0.9), Vector3(0.3 * s, 0.4, 0.1), os, Vector3(-1.1, 0, -0.3 * s))
		var oeil = piece(tete, SphereMesh.new(), Vector3(0.27 * s, 0.2, -0.55), mat(Color(1.0, 0.75, 0.1), 3.0))
		oeil.scale = Vector3(0.12, 0.09, 0.12)
		yeux_mats.append(oeil.material_override)
	gueule_lumiere = OmniLight.new()
	gueule_lumiere.light_color = couleur_feu
	gueule_lumiere.light_energy = 0.0
	gueule_lumiere.omni_range = 9.0
	gueule_lumiere.translation = Vector3(0, -0.1, -1.4)
	tete.add_child(gueule_lumiere)
	# queue
	var segment = Spatial.new()
	segment.translation = Vector3(0, 2.0, 1.8)
	visuel.add_child(segment)
	var parent = segment
	var r = 0.55
	for i in range(5):
		var c = piece(parent, capsule(r, 0.9), Vector3(0, 0, 0.55), peau, Vector3(PI / 2, 0, 0))
		var suivant = Spatial.new()
		suivant.translation = Vector3(0, -0.05, 1.0)
		parent.add_child(suivant)
		piece(suivant, cone(0.12, 0.45), Vector3(0, 0.3, 0.1), os)
		parent = suivant
		r *= 0.78
	piece(parent, cone(0.22, 1.0), Vector3(0, 0, 0.5), os, Vector3(PI / 2, 0, 0))
	# dos : pointes
	for i in range(7):
		piece(visuel, cone(0.13, 0.5), Vector3(0, 3.05 - abs(i - 3) * 0.12, -1.4 + i * 0.5), os)
	# pattes
	for s in [-1, 1]:
		for z in [-1.0, 1.0]:
			piece(visuel, capsule(0.22, 0.9), Vector3(0.85 * s, 0.95, z * 0.9), peau, Vector3(0, 0, 0.1 * s))
			piece(visuel, SphereMesh.new(), Vector3(0.85 * s, 0.1, z * 0.9 - 0.15), os).scale = Vector3(0.28, 0.14, 0.38)
	# ailes
	var mem = SpatialMaterial.new()
	mem.albedo_color = couleur.lightened(0.1)
	mem.params_cull_mode = SpatialMaterial.CULL_DISABLED
	mem.roughness = 0.8
	corps_mats.append(mem)
	for s in [-1, 1]:
		var pivot = Spatial.new()
		pivot.translation = Vector3(0.7 * s, 2.7, -0.4)
		visuel.add_child(pivot)
		var mi = MeshInstance.new()
		mi.mesh = membrane(5.2, 3.2, true)
		mi.material_override = mem
		mi.scale = Vector3(s, 1, 1)
		pivot.add_child(mi)
		piece(pivot, capsule(0.12, 4.2), Vector3(2.6 * s, 0.17, -0.05), peau, Vector3(0, 0, PI / 2))
		ailes.append([pivot, s])
	# barre de vie (face à la caméra)
	var bm = SpatialMaterial.new()
	bm.flags_unshaded = true
	bm.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
	bm.params_billboard_keep_scale = true
	bm.flags_no_depth_test = true
	bm.render_priority = 5
	var fm = bm.duplicate()
	bm.albedo_color = Color(0.9, 0.1, 0.1)
	fm.albedo_color = Color(0.1, 0.1, 0.1, 0.8)
	fm.flags_transparent = true
	fm.render_priority = 4
	var q = QuadMesh.new()
	q.size = Vector2(1, 0.16)
	barre_fond = MeshInstance.new()
	barre_fond.mesh = q
	barre_fond.material_override = fm
	barre_fond.translation = Vector3(0, 5.8 * echelle, 0)
	barre_fond.scale = Vector3(base_barre, 1.3, 1)
	barre_fond.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(barre_fond)
	barre = MeshInstance.new()
	barre.mesh = q
	barre.material_override = bm
	barre.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	barre.translation = Vector3(0, 5.8 * echelle, 0)
	add_child(barre)
	maj_barre()

func maj_barre():
	var k = clamp(hp / max(pv_max, 1.0), 0.0, 1.0)
	barre.scale = Vector3(base_barre * 0.96 * max(k, 0.001), 1.0, 1)
	barre_fond.visible = etat != E.MORT
	barre.visible = etat != E.MORT
	# la barre se décale pour rester alignée à gauche : on la met au centre du fond avec un petit retrait
	barre.translation = Vector3(0, 5.8 * echelle, 0)

# ---------------- dégâts ----------------

func take_damage(n):
	if etat == E.MORT:
		return
	hp -= n
	flash = 0.25
	if hp <= 0.0:
		mourir()
	else:
		maj_barre()
		if etat == E.REPOS:
			etat = E.COMBAT

func mourir():
	etat = E.MORT
	t_mort = 0.0
	velocite = velocite * 0.5
	maj_barre()
	emit_signal("mort", self)
	var jeu = get_node_or_null("/root/Jeu")
	if jeu != null:
		if jeu.has_method("progres"):
			jeu.progres("ennemi", 1)
			if en_vol:
				jeu.progres("ennemi_air", 1)
		if jeu.has_method("ajouter"):
			if recompense_poisson > 0:
				jeu.ajouter("poisson", recompense_poisson)
			if recompense_bois > 0:
				jeu.ajouter("bois", recompense_bois)
	explosion()

func explosion():
	var p = CPUParticles.new()
	var sm = SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 6
	sm.rings = 3
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.albedo_color = couleur_feu
	sm.material = m
	p.mesh = sm
	p.amount = 60
	p.lifetime = 1.2
	p.one_shot = true
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.5
	p.spread = 180.0
	p.initial_velocity = 9.0
	p.initial_velocity_random = 0.6
	p.gravity = Vector3(0, -6, 0)
	p.emitting = true
	get_parent().add_child(p)
	p.global_transform.origin = global_transform.origin + Vector3(0, 2.5, 0)
	var l = OmniLight.new()
	l.light_color = couleur_feu
	l.light_energy = 6.0
	l.omni_range = 25.0
	p.add_child(l)
	var tm = Timer.new()
	tm.wait_time = 1.6
	tm.one_shot = true
	tm.autostart = true
	p.add_child(tm)
	tm.connect("timeout", p, "queue_free")

# ---------------- cible ----------------

func pos_cible():
	if cible == null or not is_instance_valid(cible):
		return null
	var c = cible.global_transform.origin
	return c + Vector3(0, 1.0, 0)

func vit_cible():
	if cible == null or not is_instance_valid(cible):
		return Vector3.ZERO
	var v = cible.get("velocite")
	if v == null:
		v = cible.get("velocity")
	return v if v is Vector3 else Vector3.ZERO

func altitude_sol():
	var o = global_transform.origin
	var r = get_world().direct_space_state.intersect_ray(o + Vector3(0, 1, 0), o + Vector3.DOWN * 200.0, [self])
	if r.empty():
		return 200.0
	return o.y - r.position.y

# ---------------- boucle ----------------

func _physics_process(delta):
	t += delta
	flash = max(flash - delta, 0.0)
	var pulse = flash > 0.0
	for m in corps_mats:
		m.emission_enabled = pulse
		m.emission = Color(1, 1, 1)
		m.emission_energy = 1.5 if pulse else 0.0
	animer(delta)
	if etat == E.MORT:
		mort_physique(delta)
		return
	var pc = pos_cible()
	if pc == null:
		return
	var d = global_transform.origin.distance_to(pc)
	if etat == E.REPOS:
		if d < portee_detection:
			etat = E.COMBAT
		else:
			return
	if hp < pv_max * 0.25 and peut_voler and en_vol:
		phase_vol = 3
	# au sol : décolle si l'ennemi est trop haut
	if not en_vol and peut_voler:
		var hautcible = pc.y - global_transform.origin.y
		if hautcible > 14.0 and etat != E.CHARGE:
			en_vol = true
			velocite = Vector3(0, 8.0, 0)
			phase_vol = 0
	if en_vol:
		vol(delta, pc, d)
	else:
		sol(delta, pc, d)
	maj_alerte(delta)

func animer(delta):
	var rythme = 3.0
	var amp = 0.15
	if en_vol:
		rythme = 7.0 if etat != E.MORT else 2.0
		amp = 0.55 if etat != E.MORT else 0.9
	elif t_alerte > 0.0:
		amp = 0.45
		rythme = 9.0
	for a in ailes:
		var cible_r = sin(t * rythme) * amp * a[1]
		a[0].rotation.z = lerp(a[0].rotation.z, cible_r + (0.25 * a[1] if not en_vol else 0.0), clamp(8.0 * delta, 0.0, 1.0))
	var coup = 0.0
	if t_alerte > 0.0:
		coup = 1.0 - t_alerte / max(delai_alerte, 0.01)
		tete.rotation.x = lerp(tete.rotation.x, 0.45, clamp(10.0 * delta, 0.0, 1.0))
	else:
		tete.rotation.x = lerp(tete.rotation.x, 0.0, clamp(6.0 * delta, 0.0, 1.0))
	gueule_lumiere.light_energy = coup * 4.0
	for m in yeux_mats:
		m.emission_energy = 3.0 + coup * 6.0
		m.albedo_color = Color(1.0, 0.75 - coup * 0.5, 0.1)

func mort_physique(delta):
	t_mort += delta
	velocite.y -= 22.0 * delta
	velocite.x = lerp(velocite.x, 0.0, delta)
	velocite.z = lerp(velocite.z, 0.0, delta)
	velocite = move_and_slide(velocite, Vector3.UP)
	visuel.rotation.z += delta * 1.2
	visuel.rotation.x += delta * 0.5
	if t_mort > 3.0:
		visuel.scale = visuel.scale * max(1.0 - delta * 2.0, 0.0)
	if t_mort > 4.5:
		queue_free()

# ---------------- au sol ----------------

func tourner_vers(point, vitesse, delta):
	var dir = point - global_transform.origin
	dir.y = 0.0
	if dir.length() < 0.1:
		return
	var cap = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, cap, clamp(vitesse * delta, 0.0, 1.0))

func sol(delta, pc, d):
	var plat = pc - global_transform.origin
	plat.y = 0.0
	var avant = -global_transform.basis.z
	avant.y = 0.0
	avant = avant.normalized()
	var droite = global_transform.basis.x
	var v = Vector3.ZERO
	if etat == E.CHARGE:
		tourner_vers(pc, 3.0 if t_alerte > 0.0 else 1.5, delta)
		if t_alerte <= 0.0:
			t_charge -= delta
			v = avant * vitesse_charge
		if d < 3.5 and t_alerte <= 0.0:
			degat_contact()
			etat = E.COMBAT
			t_tir = cadence
			t_alerte = 0.0
		elif t_charge <= 0.0:
			etat = E.COMBAT
	else:
		tourner_vers(pc, 3.0, delta)
		t_pas_cote -= delta
		if t_pas_cote <= 0.0:
			t_pas_cote = rand_range(1.2, 3.0)
			if randf() < 0.5:
				cote = -cote
		if d > distance_combat + 6.0:
			v += avant * vitesse_marche
		elif d < distance_combat - 6.0:
			v -= avant * vitesse_marche * 0.8
		v += droite * cote * vitesse_marche * 0.6
		t_tir -= delta
		if t_alerte > 0.0:
			v *= 0.2
		elif t_tir <= 0.0:
			if randf() < 0.22 and d < distance_combat * 1.8:
				etat = E.CHARGE
				t_charge = 1.6
				t_alerte = delai_alerte * 0.7
			else:
				t_alerte = delai_alerte
				rafale = 1
			t_tir = cadence * rand_range(0.8, 1.4)
	velocite.x = v.x
	velocite.z = v.z
	velocite.y = max(velocite.y - 25.0 * delta, -40.0)
	velocite = move_and_slide(velocite, Vector3.UP, true, 4, deg2rad(50.0))

func degat_contact():
	if cible != null and is_instance_valid(cible) and cible.has_method("take_damage"):
		cible.take_damage(degats_charge)

# alerte puis tir
func maj_alerte(delta):
	if t_alerte > 0.0:
		t_alerte -= delta
		if t_alerte <= 0.0 and etat != E.CHARGE:
			tirer()

func tirer():
	var pc = pos_cible()
	if pc == null:
		return
	var o = tete.global_transform.origin + (-tete.global_transform.basis.z) * 1.4
	var dist = o.distance_to(pc)
	var vc = vit_cible()
	var vp = vitesse_tir
	if en_vol:
		vp = clamp(max(vitesse_tir, vc.length() * 1.4), vitesse_tir, 95.0)       # en l'air, le tir doit pouvoir rattraper un dragon rapide
	var prevoit = pc + vc * (dist / vp) * 0.9
	var dir = (prevoit - o).normalized()
	var b = Tir.new()
	b.direction = dir
	b.speed = vp
	b.degats = degats_tir
	b.couleur = couleur_feu
	b.ignore = [self]
	get_parent().add_child(b)
	b.global_transform.origin = o

# ---------------- en l'air ----------------

func vol(delta, pc, d):
	t_phase -= delta
	var pos = global_transform.origin
	var vers = pc - pos
	var dir_voulue = vers.normalized()
	var alt = altitude_sol()
	match phase_vol:
		0:     # approche : cap sur la cible, un peu au-dessus
			dir_voulue = (pc + Vector3(0, 6, 0) - pos).normalized()
			if d < 55.0:
				phase_vol = 1
				t_phase = 1.8
				rafale = 3
				t_tir = 0.0
		1:     # rafale en passant
			dir_voulue = (pc + vit_cible() * 0.4 - pos).normalized()
			t_tir -= delta
			if t_tir <= 0.0 and rafale > 0 and t_alerte <= 0.0 and d < 80.0:
				rafale -= 1
				t_tir = 0.35
				tirer()
			if (t_phase <= 0.0 and rafale <= 0) or d < 14.0:
				phase_vol = 2
				t_phase = rand_range(2.5, 4.0)
				var lat = vers.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
				dir_degage = (lat + Vector3(0, rand_range(-0.2, 0.5), 0) - vers.normalized() * 0.2).normalized()
		2:     # dégagement
			dir_voulue = dir_degage
			if t_phase <= 0.0:
				phase_vol = 0
		3:     # fuite (presque mort)
			dir_voulue = (-vers.normalized() + Vector3(0, 0.3, 0)).normalized()
	# évite le sol / garde une altitude mini
	if alt < 12.0:
		dir_voulue.y = max(dir_voulue.y, 0.5)
		dir_voulue = dir_voulue.normalized()
	elif alt > 110.0:
		dir_voulue.y = min(dir_voulue.y, -0.15)
		dir_voulue = dir_voulue.normalized()
	# orientation progressive (virage limité) : on peut le suivre et le rattraper
	var fwd = -global_transform.basis.z
	var q_now = Quat(global_transform.basis.orthonormalized())
	var cible_b = Transform(Basis(), Vector3.ZERO).looking_at(dir_voulue, Vector3.UP).basis
	var angle = acos(clamp(fwd.dot(dir_voulue), -1.0, 1.0))
	var pas = clamp(virage_vol * delta / max(angle, 0.001), 0.0, 1.0)
	var q = q_now.slerp(Quat(cible_b), pas)
	global_transform = Transform(Basis(q), global_transform.origin)
	# inclinaison du corps dans les virages
	var vit = vitesse_vol * (0.75 if phase_vol == 3 else 1.0)
	if phase_vol == 0 and d > 40.0:
		vit = clamp(max(vit, vit_cible().length() * 1.15), vit, vitesse_vol * 2.2)      # il rattrape un dragon qui file droit
	velocite = -global_transform.basis.z * vit
	velocite = move_and_slide(velocite, Vector3.UP)
	visuel.rotation.z = lerp(visuel.rotation.z, clamp(-global_transform.basis.x.dot(dir_voulue) * 0.9, -0.7, 0.7), clamp(4.0 * delta, 0.0, 1.0))
	if is_on_floor() and phase_vol == 0 and alt < 1.0:
		global_translate(Vector3(0, 0.5, 0))
	# alerte : la gueule s'allume aussi en vol (pour la rafale)
	if t_alerte > 0.0:
		t_alerte = 0.0

# ---------------- projectile ----------------
class Tir extends Area:
	var direction = Vector3.FORWARD
	var speed = 34.0
	var degats = 14.0
	var couleur = Color(1.0, 0.45, 0.1)
	var ignore = []
	var vie = 5.0
	var fini = false
	var t_fin = 0.0
	var visuel
	var lumiere

	func _ready():
		add_to_group("tir_ennemi")
		collision_layer = 0
		collision_mask = 0xFFFFF
		var cs = CollisionShape.new()
		var sh = SphereShape.new()
		sh.radius = 1.0
		cs.shape = sh
		add_child(cs)
		var m = SpatialMaterial.new()
		m.flags_unshaded = true
		m.albedo_color = couleur.lightened(0.5)
		m.emission_enabled = true
		m.emission = couleur
		m.emission_energy = 3.0
		var sm = SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 14
		sm.rings = 7
		visuel = MeshInstance.new()
		visuel.mesh = sm
		visuel.material_override = m
		add_child(visuel)
		var hm = SpatialMaterial.new()
		hm.flags_unshaded = true
		hm.flags_transparent = true
		hm.albedo_color = Color(couleur.r, couleur.g * 0.6, couleur.b * 0.3, 0.3)
		var hs = SphereMesh.new()
		hs.radius = 0.9
		hs.height = 1.8
		hs.radial_segments = 14
		hs.rings = 7
		var halo = MeshInstance.new()
		halo.mesh = hs
		halo.material_override = hm
		visuel.add_child(halo)
		lumiere = OmniLight.new()
		lumiere.light_color = couleur
		lumiere.light_energy = 3.0
		lumiere.omni_range = 12.0
		add_child(lumiere)
		var pm = SpatialMaterial.new()
		pm.flags_unshaded = true
		pm.albedo_color = couleur
		var ps = SphereMesh.new()
		ps.radius = 0.2
		ps.height = 0.4
		ps.radial_segments = 6
		ps.rings = 3
		ps.material = pm
		var traine = CPUParticles.new()
		traine.mesh = ps
		traine.amount = 22
		traine.lifetime = 0.6
		traine.local_coords = false
		traine.spread = 180.0
		traine.gravity = Vector3.ZERO
		traine.initial_velocity = 1.0
		traine.emitting = true
		add_child(traine)
		connect("body_entered", self, "_touche")

	func _physics_process(delta):
		if fini:
			return
		var p0 = global_transform.origin
		var pas = direction * speed * delta
		# test sur toute la distance parcourue : un tir rapide ne traverse jamais sa cible
		var r = get_world().direct_space_state.intersect_ray(p0, p0 + pas * 1.2, ignore + [self], 0xFFFFF)
		if not r.empty():
			_touche(r.collider)
			if fini:
				global_transform.origin = r.position
				return
		global_translate(pas)
		vie -= delta
		if vie <= 0.0:
			queue_free()

	func _process(delta):
		if not fini:
			return
		t_fin += delta
		visuel.scale = Vector3.ONE * (1.0 + t_fin * 10.0)
		lumiere.light_energy = max(3.0 - t_fin * 12.0, 0.0)
		if t_fin > 0.25:
			queue_free()

	func _touche(corps):
		if fini or corps in ignore or corps.is_in_group("ennemi") or corps.is_in_group("tir_ennemi"):
			return
		if corps.has_method("take_damage"):
			corps.take_damage(degats)
		fini = true
