extends Spatial

# Leviers de l'arène : E près d'un gros levier = ouvre / ferme la cage reliée.
# À mettre sur la racine de l'arène (le nœud arena_httyd dans ta scène).
# Les distances sont en unités du modèle (l'arène fait ~2000 de large), donc ça
# s'adapte tout seul si tu redimensionnes l'arène.

export var distance_levier = 250.0        # distance pour pouvoir actionner un levier
export var vitesse_porte = 150.0          # unités du modèle par seconde
export var vitesse_levier = 3.0           # vitesse de rotation de la poignée (rad/s)

# déplacement des portes quand on actionne le levier (en unités du modèle)
export var porte_est_deplacement = Vector3(0, 310, 0)     # grille de l'est (gateIn)
export var porte_ouest_deplacement = Vector3(0, 350, 0)   # herse de l'ouest (Plane)

# quelle porte commande chaque levier : 0 = grille est, 1 = herse ouest, -1 = aucune
export var levier_1_porte = 0     # levier de l'est (près de la grille)
export var levier_2_porte = 1     # levier du côté z négatif
export var levier_3_porte = 1     # levier du côté z positif

var portes = []
var leviers = []
var invite = null
var proche = -1

func _ready():
	var motifs = ["gateIn", "Plane"]
	var deltas = [porte_est_deplacement, porte_ouest_deplacement]
	for i in range(motifs.size()):
		var n = chercher(motifs[i])
		if n == null:
			print("Arène : porte introuvable : ", motifs[i])
			portes.append(null)
		else:
			portes.append({"n": n, "base": n.global_transform, "delta": deltas[i], "actif": false, "pos": 0.0})

	var cylindres = []
	var cubes = []
	collecter(self, cylindres, cubes)
	var items = []
	for c in cylindres:
		var b = boite(c)
		if b != null:
			items.append({"n": c, "centre": b.position + b.size * 0.5})
	# tri : levier 1 = le plus à l'est (x max), puis z négatif, puis z positif
	var ordre = []
	if items.size() > 0:
		var best = 0
		for i in range(items.size()):
			if items[i].centre.x > items[best].centre.x:
				best = i
		ordre.append(items[best])
		items.remove(best)
		items.sort_custom(self, "trier_z")
		for it in items:
			ordre.append(it)
	var assign = [levier_1_porte, levier_2_porte, levier_3_porte]
	var utilises = []
	for i in range(ordre.size()):
		var it = ordre[i]
		var poignee = null
		var pivot = Vector3.ZERO
		var dmin = 1e20
		for cu in cubes:
			if cu in utilises:
				continue
			var bc = boite(cu)
			if bc == null:
				continue
			var cc = bc.position + bc.size * 0.5
			var d = Vector2(cc.x - it.centre.x, cc.z - it.centre.z).length()
			if d < dmin:
				dmin = d
				poignee = cu
				pivot = cc
		if poignee != null:
			utilises.append(poignee)
		leviers.append({
			"n": it.n,
			"centre": it.centre,
			"poignee": poignee,
			"pivot": pivot,
			"base": poignee.global_transform if poignee != null else Transform(),
			"actif": false,
			"angle": 0.0,
			"porte": assign[i] if i < assign.size() else -1
		})
	print("Arène : ", leviers.size(), " leviers et ", portes.size(), " portes trouvés")
	creer_interface()

func trier_z(a, b):
	return a.centre.z < b.centre.z

func chercher(nom):
	var n = find_node(nom, true, false)
	if n == null:
		n = find_node("*" + nom + "*", true, false)
	return n

func collecter(n, cylindres, cubes):
	var nom = n.name.to_lower()
	if nom.find("arena") == -1:
		if nom.begins_with("cylinder"):
			cylindres.append(n)
		elif nom.begins_with("cube"):
			cubes.append(n)
	for c in n.get_children():
		collecter(c, cylindres, cubes)

func meshes(n):
	var r = []
	if n is MeshInstance:
		r.append(n)
	for c in n.get_children():
		r += meshes(c)
	return r

# boîte englobante d'un nœud, dans le repère de l'arène
func boite(n):
	var inv = global_transform.affine_inverse()
	var res = null
	for m in meshes(n):
		var b = (inv * m.global_transform).xform(m.get_aabb())
		if res == null:
			res = b
		else:
			res = res.merge(b)
	return res

func creer_interface():
	var ui = CanvasLayer.new()
	add_child(ui)
	invite = Label.new()
	invite.text = "Appuie sur E pour actionner le levier"
	invite.align = Label.ALIGN_CENTER
	invite.anchor_left = 0.5
	invite.anchor_right = 0.5
	invite.anchor_top = 0.8
	invite.anchor_bottom = 0.8
	invite.margin_left = -250
	invite.margin_right = 250
	invite.margin_top = 0
	invite.margin_bottom = 30
	invite.add_color_override("font_color", Color(1, 1, 1))
	invite.add_color_override("font_color_shadow", Color(0, 0, 0))
	invite.add_constant_override("shadow_offset_x", 1)
	invite.add_constant_override("shadow_offset_y", 1)
	invite.visible = false
	ui.add_child(invite)

func vers(a, b, pas):
	if a < b:
		return min(a + pas, b)
	return max(a - pas, b)

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.scancode == KEY_E and proche != -1:
		basculer(proche)

func basculer(i):
	var l = leviers[i]
	var k = l.porte
	if k >= 0 and k < portes.size() and portes[k] != null:
		portes[k].actif = not portes[k].actif
		for autre in leviers:
			if autre.porte == k:
				autre.actif = portes[k].actif
	else:
		l.actif = not l.actif

func trouver_joueur():
	for p in get_tree().get_nodes_in_group("player"):
		if p.get("mounted") == null and not p.get("dead"):
			return p
	return null

func _process(delta):
	# --- levier le plus proche du joueur ---
	proche = -1
	var j = trouver_joueur()
	if j != null:
		var pos = global_transform.affine_inverse().xform(j.global_transform.origin)
		var dmin = distance_levier
		for i in range(leviers.size()):
			var c = leviers[i].centre
			var d = Vector2(pos.x - c.x, pos.z - c.z).length()
			if d < dmin and abs(pos.y - c.y) < distance_levier * 2.0:
				dmin = d
				proche = i
	if invite != null:
		invite.visible = proche != -1

	# --- portes ---
	for p in portes:
		if p == null:
			continue
		var cible = 1.0 if p.actif else 0.0
		var longueur = max(p.delta.length(), 0.001)
		p.pos = vers(p.pos, cible, vitesse_porte * delta / longueur)
		var off = global_transform.basis.xform(p.delta) * p.pos
		p.n.global_transform = Transform(p.base.basis, p.base.origin + off)

	# --- poignées des leviers (quart de tour autour de la verticale) ---
	var axe = global_transform.basis.y.normalized()
	for l in leviers:
		var cible_a = PI * 0.5 if l.actif else 0.0
		l.angle = vers(l.angle, cible_a, vitesse_levier * delta)
		if l.poignee != null:
			var c = global_transform.xform(l.pivot)
			var rot = Transform(Basis(axe, l.angle), Vector3.ZERO)
			l.poignee.global_transform = Transform(Basis(), c) * rot * Transform(Basis(), -c) * l.base
