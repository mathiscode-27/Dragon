extends Node

# Données du jeu : ressources, compétences, dragons, sauvegarde.
# À ajouter en AutoLoad : Projet > Paramètres du projet > AutoLoad
#   Chemin : res://Jeu.gd    Nom : Jeu    puis "Ajouter".
# Ce script crée tout seul la boutique (Boutique.gd) : rien d'autre à mettre dans les scènes.

signal change

const FICHIER = "user://sauvegarde.json"
const TAUX_ECHANGE = 1.0        # 1.0 = 1 bois pour 1 poisson (et inversement). 1.5 = échange plus cher.
const MODE_TEST = true          # F9 : +1000 poissons et +1000 bois pour tester (à mettre false à la fin)
const DEBLOQUER_TOUT = false    # true = toutes les compétences et tous les dragons dès le départ

var poisson = 0
var bois = 0
var competences = {}
var dragons = {}
var boutique = null
var quetes_prog = {}          # id de quête -> progression
var quetes_finies = {}        # id de quête -> true
var coffres_ouverts = {}      # coffres déjà ouverts (mémorisés entre deux parties)
var proche = null             # objet interactif le plus proche (coffre, arbre...)
var en_jeu = false            # false sur le menu d'accueil : pas de ressources ni de boutique à l'écran
var personnage = "harold"     # personnage choisi dans le menu

# ---------------------------------------------------------------------------
# CATALOGUES  (c'est ici que tu modifies les prix, les noms et les modèles)
# "modele" = chemin de ton .glb. Laisse "" ou un fichier absent : une forme simple s'affiche à la place.
# Le modèle change selon la quantité achetée : plus le paquet est gros, plus l'objet est beau.
# ---------------------------------------------------------------------------

var paquets_poisson = [
	{"nom": "Poisson ordinaire", "quantite": 100, "modele": "res://box_of_fish.glb", "couleur": Color(0.55, 0.65, 0.72), "desc": "Un simple poisson de la pêche du jour."},
	{"nom": "Belle prise", "quantite": 1000, "modele": "res://modeles/poisson_belle_prise.glb", "couleur": Color(0.45, 0.6, 0.8), "desc": "Un gros poisson, bien dodu."},
	{"nom": "Poisson de choix", "quantite": 10000, "modele": "res://modeles/poisson_de_choix.glb", "couleur": Color(0.9, 0.55, 0.35), "desc": "Une caisse de poissons de première qualité."},
	{"nom": "Saumon coupé", "quantite": 100000, "modele": "res://salmon_fish.glb", "couleur": Color(0.98, 0.5, 0.4), "desc": "Un magnifique saumon, finement découpé. Les dragons l'adorent."}
]

var paquets_bois = [
	{"nom": "Fagot de bois", "quantite": 100, "modele": "res://buches.glb", "couleur": Color(0.55, 0.38, 0.2), "desc": "Quelques branches pour commencer."},
	{"nom": "Tronc d'arbre", "quantite": 1000, "modele": "res://woodpile_game_ready_asset.glb", "couleur": Color(0.5, 0.33, 0.17), "desc": "Un solide tronc, prêt à être scié."},
	{"nom": "Tonneau de planches", "quantite": 10000, "modele": "res://firewood_low_poly.glb", "couleur": Color(0.6, 0.42, 0.22), "desc": "Un tonneau rempli de planches taillées."},
	{"nom": "Grande réserve", "quantite": 100000, "modele": "res://firewood_pile_game_ready_asset.glb", "couleur": Color(0.65, 0.45, 0.25), "desc": "Une énorme réserve de bois et de tonneaux."}
]

# "requis" : compétences à débloquer avant celle-ci.
var competences_def = [
	{"id": "lien", "nom": "Lien avec les dragons", "desc": "Apprends à gagner la confiance d'un dragon.", "poisson": 500, "bois": 0, "requis": [], "couleur": Color(0.4, 0.7, 0.9)},
	{"id": "selle", "nom": "Sellerie", "desc": "Fabrique une selle solide pour voler en sécurité.", "poisson": 0, "bois": 500, "requis": [], "couleur": Color(0.7, 0.5, 0.3)},
	{"id": "dressage", "nom": "Dressage", "desc": "Indispensable pour piloter un dragon.", "poisson": 2000, "bois": 2000, "requis": ["lien", "selle"], "couleur": Color(0.9, 0.7, 0.3)},
	{"id": "vol_avance", "nom": "Vol avancé", "desc": "Pour les dragons les plus puissants.", "poisson": 10000, "bois": 10000, "requis": ["dressage"], "couleur": Color(0.8, 0.4, 0.8)}
]

# "id" doit correspondre à la variable "id_dragon" du script du dragon (Krokmou.gd : "krokmou").
# "competences" : à avoir débloquées pour acheter ET piloter ce dragon.
var dragons_def = [
	{"id": "krokmou", "nom": "Krokmou", "desc": "Furie Nocturne, le dragon le plus rapide. Ton compagnon, gratuit.", "poisson": 0, "bois": 0, "competences": [], "modele": "res://Krokmou_seul.glb", "couleur": Color(0.15, 0.15, 0.18)},
	{"id": "gronck", "nom": "Gronck", "desc": "Un dragon costaud, solide comme un roc.", "poisson": 15000, "bois": 15000, "competences": ["dressage"], "modele": "", "couleur": Color(0.5, 0.45, 0.35)},
	{"id": "tempete", "nom": "Tempête", "desc": "Un Nadder rapide et acrobatique.", "poisson": 30000, "bois": 30000, "competences": ["dressage", "vol_avance"], "modele": "", "couleur": Color(0.3, 0.5, 0.9)},
	{"id": "cauchemar", "nom": "Cauchemar monstrueux", "desc": "Le plus impressionnant. Il faut le mériter.", "poisson": 100000, "bois": 100000, "competences": ["dressage", "vol_avance"], "modele": "", "couleur": Color(0.8, 0.2, 0.15)}
]

# Quêtes. "type" : ce qui fait avancer la quête (appelé par les scripts avec Jeu.progres(type, n)) :
#   arbre, coffre, monter, tir, super_tir, mega_tir, gain_poisson, gain_bois,
#   ennemi (dragon ennemi vaincu), ennemi_air (vaincu en plein vol), esquive, vague (vague de combat survécue)
# Icône d'une quête : res://icones_quetes/<id>.png (64x64) — affichée dans le journal des quêtes.
# "apres" : quêtes à terminer avant. "poisson" / "bois" : récompense.
var quetes_def = [
	{"id": "q_arbres1", "titre": "Premiers pas de bûcheron", "desc": "Coupe des arbres", "type": "arbre", "objectif": 3, "apres": [], "poisson": 100, "bois": 0},
	{"id": "q_coffres1", "titre": "Un petit trésor", "desc": "Ouvre des coffres", "type": "coffre", "objectif": 2, "apres": [], "poisson": 0, "bois": 150},
	{"id": "q_monter", "titre": "Le dresseur", "desc": "Monte sur Krokmou", "type": "monter", "objectif": 1, "apres": [], "poisson": 200, "bois": 200},
	{"id": "q_tir", "titre": "Feu bleu", "desc": "Tire des boules de plasma", "type": "tir", "objectif": 10, "apres": ["q_monter"], "poisson": 0, "bois": 300},
	{"id": "q_super", "titre": "Le super tir", "desc": "Réussis des super tirs (charge 3 s)", "type": "super_tir", "objectif": 3, "apres": ["q_tir"], "poisson": 800, "bois": 0},
	{"id": "q_mega", "titre": "Le méga tir", "desc": "Lance un méga tir (charge de 5 à 10 s)", "type": "mega_tir", "objectif": 1, "apres": ["q_super"], "poisson": 2000, "bois": 2000},
	{"id": "q_arbres2", "titre": "Bûcheron de Berk", "desc": "Coupe des arbres", "type": "arbre", "objectif": 15, "apres": ["q_arbres1"], "poisson": 300, "bois": 300},
	{"id": "q_coffres2", "titre": "Pilleur de coffres", "desc": "Ouvre des coffres", "type": "coffre", "objectif": 8, "apres": ["q_coffres1"], "poisson": 500, "bois": 500},
	{"id": "q_poisson", "titre": "Le grand pêcheur", "desc": "Récupère des poissons", "type": "gain_poisson", "objectif": 3000, "apres": ["q_coffres1"], "poisson": 0, "bois": 600},
	{"id": "q_bois", "titre": "Grand bâtisseur", "desc": "Récupère du bois", "type": "gain_bois", "objectif": 3000, "apres": ["q_arbres1"], "poisson": 600, "bois": 0},
	{"id": "q_duel", "titre": "Premier duel", "desc": "Vaincs un dragon ennemi", "type": "ennemi", "objectif": 1, "apres": ["q_monter"], "poisson": 300, "bois": 300},
	{"id": "q_esquive", "titre": "La danse du dragon", "desc": "Esquive avec Krokmou (X / R3)", "type": "esquive", "objectif": 10, "apres": ["q_duel"], "poisson": 0, "bois": 400},
	{"id": "q_chasseur", "titre": "Chasseur de dragons", "desc": "Vaincs des dragons ennemis", "type": "ennemi", "objectif": 10, "apres": ["q_duel"], "poisson": 1500, "bois": 1500},
	{"id": "q_ciel", "titre": "Maître du ciel", "desc": "Abats des dragons en plein vol", "type": "ennemi_air", "objectif": 5, "apres": ["q_duel"], "poisson": 2500, "bois": 2500},
	{"id": "q_vagues", "titre": "Survivant de Berk", "desc": "Survis à des vagues de dragons", "type": "vague", "objectif": 5, "apres": ["q_duel"], "poisson": 2000, "bois": 2000}
]

# ---------------------------------------------------------------------------

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	charger()
	dragons["krokmou"] = true      # Krokmou est gratuit et toujours disponible
	var b = CanvasLayer.new()
	b.set_script(load("res://Boutique.gd"))
	b.jeu = self
	add_child(b)
	boutique = b
	var m = Control.new()
	m.set_script(load("res://ManetteUI.gd"))
	add_child(m)

# Appelé par le menu quand on clique sur « Commencer ».
func demarrer(perso):
	personnage = perso
	en_jeu = true
	emit_signal("change")

func _unhandled_key_input(event):
	if MODE_TEST and en_jeu and event.pressed and not event.echo and event.scancode == KEY_F9:
		ajouter("poisson", 1000)
		ajouter("bois", 1000)
		message("Test : +1000 poissons et +1000 bois")

# ---------- ressources ----------

# À appeler depuis n'importe quel script quand le joueur pêche ou coupe du bois :
#   get_node("/root/Jeu").ajouter("poisson", 10)
func ajouter(type, n):
	if type == "poisson":
		poisson += int(n)
		progres("gain_poisson", int(n))
	elif type == "bois":
		bois += int(n)
		progres("gain_bois", int(n))
	sauver()
	emit_signal("change")

# ---------- quêtes ----------

func icone_quete(id):
	var chemin = "res://icones_quetes/" + str(id) + ".png"
	if ResourceLoader.exists(chemin):
		return load(chemin)
	return null

func def_quete(id):
	for q in quetes_def:
		if q.id == id:
			return q
	return null

func quete_finie(id):
	return quetes_finies.has(id)

func quete_active(q):
	if quete_finie(q.id):
		return false
	for a in q.apres:
		if not quete_finie(a):
			return false
	return true

func prog_quete(id):
	return int(quetes_prog.get(id, 0))

# Fait avancer toutes les quêtes actives de ce type.
func progres(type, n = 1):
	var termine = []
	for q in quetes_def:
		if q.type == type and quete_active(q):
			quetes_prog[q.id] = min(prog_quete(q.id) + int(n), q.objectif)
			if prog_quete(q.id) >= q.objectif:
				termine.append(q)
	for q in termine:
		quetes_finies[q.id] = true
		var r = ""
		if q.poisson > 0:
			r += " +" + str(q.poisson) + " poissons"
		if q.bois > 0:
			r += " +" + str(q.bois) + " bois"
		message("Quête terminée : " + q.titre + "  (" + r.strip_edges() + ")")
		if q.poisson > 0:
			ajouter("poisson", q.poisson)
		if q.bois > 0:
			ajouter("bois", q.bois)
	sauver()
	emit_signal("change")

# ---------- interaction (E sur les coffres, arbres...) ----------
# Un objet interactif est dans le groupe "interactif" et a : distance_interaction, est_actif(), texte_interaction(), interagir(joueur).

func joueur_libre():
	for p in get_tree().get_nodes_in_group("player"):
		if p.get("mounted") == null and not p.get("dead"):
			return p
	return null

func _process(_delta):
	if not en_jeu:
		# lancé directement sans passer par le menu (F6) : on démarre dès qu'un joueur existe
		if get_tree().get_nodes_in_group("player").size() > 0:
			demarrer(personnage)
		return
	proche = null
	var j = joueur_libre()
	if j != null and not get_tree().paused:
		var pos = j.global_transform.origin
		var dmin = 1e20
		for n in get_tree().get_nodes_in_group("interactif"):
			if not n.is_inside_tree() or not n.has_method("est_actif") or not n.est_actif():
				continue
			var c = n.global_transform.origin
			var d = Vector2(c.x - pos.x, c.z - pos.z).length()
			if d < n.distance_interaction and abs(c.y - pos.y) < 6.0 and d < dmin:
				dmin = d
				proche = n
	if boutique != null:
		boutique.invite("E : " + proche.texte_interaction() if proche != null else "")

# Appelé par Player.gd quand on appuie sur E / carré. Renvoie true si un objet a réagi.
func interagir_proche(joueur):
	if proche != null and is_instance_valid(proche):
		proche.interagir(joueur)
		return true
	return false

func message(texte):
	if boutique != null:
		boutique.toast(texte)

func payer(p, b):
	if poisson < p or bois < b:
		return false
	poisson -= p
	bois -= b
	return true

# ---------- paquets de ressources ----------

func liste_paquets(type):
	return paquets_poisson if type == "poisson" else paquets_bois

func cout_paquet(type, i):
	return int(round(liste_paquets(type)[i].quantite * TAUX_ECHANGE))

func acheter_paquet(type, i):
	var p = liste_paquets(type)[i]
	var cout = cout_paquet(type, i)
	if type == "poisson":
		if bois < cout:
			return "Pas assez de bois : il en faut " + str(cout) + "."
		bois -= cout
		poisson += p.quantite
	else:
		if poisson < cout:
			return "Pas assez de poissons : il en faut " + str(cout) + "."
		poisson -= cout
		bois += p.quantite
	sauver()
	emit_signal("change")
	return "Acheté : " + p.nom + " (+" + str(p.quantite) + ")"

# ---------- compétences ----------

func def_comp(id):
	for c in competences_def:
		if c.id == id:
			return c
	return null

func a_competence(id):
	return DEBLOQUER_TOUT or competences.has(id)

func comp_manquantes(liste):
	var r = []
	for id in liste:
		if not a_competence(id):
			r.append(id)
	return r

func noms_comp(ids):
	var noms = []
	for id in ids:
		var c = def_comp(id)
		noms.append(c.nom if c != null else id)
	return PoolStringArray(noms).join(", ")

func acheter_competence(id):
	var c = def_comp(id)
	if c == null:
		return "Compétence inconnue."
	if a_competence(id):
		return "Déjà débloquée."
	var man = comp_manquantes(c.requis)
	if man.size() > 0:
		return "Il faut d'abord : " + noms_comp(man)
	if not payer(c.poisson, c.bois):
		return "Pas assez de ressources."
	competences[id] = true
	sauver()
	emit_signal("change")
	return "Compétence débloquée : " + c.nom

# ---------- dragons ----------

func def_dragon(id):
	for d in dragons_def:
		if d.id == id:
			return d
	return null

func a_dragon(id):
	return DEBLOQUER_TOUT or dragons.has(id)

func acheter_dragon(id):
	var d = def_dragon(id)
	if d == null:
		return "Dragon inconnu."
	if a_dragon(id):
		return "Il est déjà à toi."
	var man = comp_manquantes(d.competences)
	if man.size() > 0:
		return "Compétence requise : " + noms_comp(man)
	if not payer(d.poisson, d.bois):
		return "Pas assez de ressources."
	dragons[id] = true
	sauver()
	emit_signal("change")
	return d.nom + " est maintenant à toi !"

# Appelé par Player.gd (touche E) et Krokmou.gd (message à l'écran).
func verifier_monter(id):
	var d = def_dragon(id)
	if d == null:
		return {"ok": true, "texte": ""}
	var man = comp_manquantes(d.competences)
	if man.size() > 0:
		return {"ok": false, "texte": "Compétence requise : " + noms_comp(man) + "   (P : boutique)"}
	if not a_dragon(id):
		return {"ok": false, "texte": d.nom + " n'est pas encore à toi   (P : boutique)"}
	return {"ok": true, "texte": ""}

# ---------- sauvegarde ----------

func sauver():
	var f = File.new()
	if f.open(FICHIER, File.WRITE) != OK:
		return
	f.store_string(to_json({"poisson": poisson, "bois": bois, "competences": competences.keys(), "dragons": dragons.keys(), "quetes_prog": quetes_prog, "quetes_finies": quetes_finies.keys(), "coffres": coffres_ouverts.keys()}))
	f.close()

func charger():
	var f = File.new()
	if not f.file_exists(FICHIER):
		return
	if f.open(FICHIER, File.READ) != OK:
		return
	var d = parse_json(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	poisson = int(d.get("poisson", 0))
	bois = int(d.get("bois", 0))
	for c in d.get("competences", []):
		competences[str(c)] = true
	for g in d.get("dragons", []):
		dragons[str(g)] = true
	var qp = d.get("quetes_prog", {})
	if typeof(qp) == TYPE_DICTIONARY:
		for k in qp:
			quetes_prog[str(k)] = int(qp[k])
	for q in d.get("quetes_finies", []):
		quetes_finies[str(q)] = true
	for c in d.get("coffres", []):
		coffres_ouverts[str(c)] = true
