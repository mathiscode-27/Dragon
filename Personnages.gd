# ============================================================
#  TABLE DES PERSONNAGES JOUABLES
#  Pour ajouter un joueur : 1 bloc ici + 1 ligne dans MainMenu.gd
#  (Harold n'a pas de fiche : c'est le joueur de base de la scène.)
#
#  modele          : "res://XxxRig.gd" (modèle fabriqué par le code)
#                    ou une scène/modèle "res://xxx.tscn" / ".glb" (avec un AnimationPlayer)
#  echelle         : taille du modèle (1.0 = inchangé)
#  dragon          : scène du dragon qui remplace Krokmou ("" = on garde Krokmou)
#  decalage_pilote : position du joueur sur la selle de ce dragon
# ============================================================
static func fiche(id):
	var t = {
		"astrid": {
			"modele": "res://Astrid.glb",
			"echelle": 1.0,
			"dragon": "res://Tempete.tscn",
			"decalage_pilote": Vector3(0, -0.45, 0),
		},
		# "nouveau": {
		# 	"modele": "res://NouveauRig.gd",
		# 	"echelle": 1.0,
		# 	"dragon": "",
		# },
	}
	return t.get(id, {})
