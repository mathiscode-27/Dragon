extends Node

const VERSION_LOCALE = 1
const URL_VERSION = "https://ton-site/version.txt"      # contient juste un nombre : 2
const URL_PCK = "https://ton-site/maj.pck"
const FICHIER = "user://maj.pck"

var http

func _init():
	# chargé avant les autres AutoLoad : les fichiers mis à jour remplacent les anciens
	var f = File.new()
	if f.file_exists(FICHIER):
		ProjectSettings.load_resource_pack(FICHIER)

func _ready():
	http = HTTPRequest.new()
	add_child(http)
	http.connect("request_completed", self, "_version_recue")
	http.request(URL_VERSION)

func _version_recue(_r, code, _h, corps):
	if code != 200:
		return                                   # pas d'internet : on joue avec la version actuelle
	var derniere = int(corps.get_string_from_utf8())
	if derniere > VERSION_LOCALE and derniere > version_installee():
		http.disconnect("request_completed", self, "_version_recue")
		http.connect("request_completed", self, "_pck_recu", [derniere])
		http.request(URL_PCK)

func _pck_recu(_r, code, _h, corps, derniere):
	if code != 200:
		return
	var f = File.new()
	f.open(FICHIER, File.WRITE)
	f.store_buffer(corps)
	f.close()
	var v = File.new()
	v.open("user://version.txt", File.WRITE)
	v.store_string(str(derniere))
	v.close()
	print("Mise à jour téléchargée, elle sera appliquée au prochain lancement.")

func version_installee():
	var v = File.new()
	if v.file_exists("user://version.txt"):
		v.open("user://version.txt", File.READ)
		return int(v.get_as_text())
	return 0
