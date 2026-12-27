extends Reference
# Animations procédurales du Cauchemar monstrueux (Tempête) : le modèle .dae n'en contient aucune.
# Toutes les rotations sont données en degrés, dans les axes du MODÈLE : X = côté gauche, Y = haut, Z = avant.
#   rx > 0 : le nez plonge   ry > 0 : l'extrémité d'une aile gauche part vers l'arrière   rz > 0 : l'aile gauche monte
# "s" vaut +1 pour le côté gauche et -1 pour le droit (les rotations ry et rz sont inversées pour la droite).

var sk
var chemin_sk = "Armature/Skeleton"
var idx = {}
var rest_loc = {}
var rest_basis = {}
var par_basis = {}

const OS = ["Root_J", "Hips_J", "Spine_J", "Shoulders_J", "Neck_J", "Head_J", "Jaw_J", "Tail01_J", "Tail02_J", "Tail03_J", "Tail04_J",
	"Leg_L_J", "Knee_L_J", "Ankle_L_J", "Ball_L_J", "Leg_R_J", "Knee_R_J", "Ankle_R_J", "Ball_R_J",
	"Arm_L_J", "Elbow_L_J", "Wrist_L_J", "WingFan_L_J", "WingFinger_L_J", "WingTip_L_J",
	"Arm_R_J", "Elbow_R_J", "Wrist_R_J", "WingFan_R_J", "WingFinger_R_J", "WingTip_R_J", "HeadSpikes_J", "Tongue_J"]

func _init(skeleton):
	sk = skeleton
	for n in OS:
		var i = sk.find_bone(n)
		if i == -1:
			continue
		idx[n] = i
		var rl = sk.get_bone_rest(i)
		rest_loc[n] = rl.origin
		rest_basis[n] = rl.basis.orthonormalized()
		var p = sk.get_bone_parent(i)
		var g = Basis()
		while p != -1:
			g = sk.get_bone_rest(p).basis.orthonormalized() * g
			p = sk.get_bone_parent(p)
		par_basis[n] = g

func eul(v):
	return Basis(Vector3(0, 0, 1), deg2rad(v.z)) * Basis(Vector3(0, 1, 0), deg2rad(v.y)) * Basis(Vector3(1, 0, 0), deg2rad(v.x))

# pose locale (relative au repos) d'un os, pour une rotation exprimée dans les axes du modèle
func pose_os(nom, v, loc = Vector3.ZERO):
	var pg = par_basis[nom]
	var rb = rest_basis[nom]
	var nouveau = pg.inverse() * eul(v) * pg * rb
	var b = rb.inverse() * nouveau
	return Transform(b, rb.inverse() * (pg.inverse().xform(loc)))

func appliquer_pose(R, T = {}):
	for n in idx.keys():
		var v = R[n] if R.has(n) else Vector3.ZERO
		var l = T[n] if T.has(n) else Vector3.ZERO
		sk.set_bone_pose(idx[n], pose_os(n, v, l))

# ---------------- poses de base ----------------
func aile(R, s, haut, balayage, coude, poignet, doigt, eventail, vrille = 0.0):
	var c = "L" if s > 0 else "R"
	R["Arm_" + c + "_J"] = Vector3(vrille, s * balayage, s * haut)
	R["Elbow_" + c + "_J"] = Vector3(0, s * coude, s * haut * 0.2)
	R["Wrist_" + c + "_J"] = Vector3(0, s * poignet, s * haut * 0.25)
	R["WingFinger_" + c + "_J"] = Vector3(0, s * doigt, s * haut * 0.15)
	R["WingFan_" + c + "_J"] = Vector3(0, s * eventail, 0)

func ailes_repliees(R, t = 1.0):
	for s in [1.0, -1.0]:
		aile(R, s, 12.0 * t, 62.0 * t, -150.0 * t, 125.0 * t, 30.0 * t, 40.0 * t)

func pattes_repliees(R, t = 1.0):
	for c in ["L", "R"]:
		R["Leg_" + c + "_J"] = Vector3(95.0 * t, 0, 0)
		R["Knee_" + c + "_J"] = Vector3(-120.0 * t, 0, 0)
		R["Ankle_" + c + "_J"] = Vector3(70.0 * t, 0, 0)
		R["Ball_" + c + "_J"] = Vector3(30.0 * t, 0, 0)

func ajoute(R, nom, v):
	R[nom] = (R[nom] if R.has(nom) else Vector3.ZERO) + v

# queue qui ondule : n = 0..3
func queue(R, t, periode, amp, dephasage = 0.7, base = 0.0):
	for n in range(4):
		ajoute(R, "Tail0%d_J" % (n + 1), Vector3(0, base + amp * sin(TAU * t / periode - n * dephasage), 0))

# ---------------- animations : chaque fonction renvoie {R: rotations, T: translations} à l'instant t ----------------

func pose_idle(t):
	var R = {}
	var T = {}
	ailes_repliees(R)
	var p = TAU * t / 4.0
	ajoute(R, "Spine_J", Vector3(1.5 * sin(p), 0, 0))
	ajoute(R, "Neck_J", Vector3(-2.0 * sin(p + 0.5), 3.0 * sin(p * 0.5), 0))
	ajoute(R, "Head_J", Vector3(2.0 * sin(p + 1.0), 4.0 * sin(p * 0.5 + 1.0), 0))
	T["Root_J"] = Vector3(0, 0.015 * sin(p), 0)
	queue(R, t, 4.0, 6.0, 0.8)
	ajoute(R, "Jaw_J", Vector3(1.5 + 1.5 * sin(p), 0, 0))
	return {"R": R, "T": T}

func pose_walk(t):
	var R = {}
	var T = {}
	ailes_repliees(R)
	var p = t * TAU          # période 1 s
	for c in ["L", "R"]:
		var ph = 0.0 if c == "L" else PI
		var av = sin(p + ph)                 # > 0 : la patte part vers l'avant
		R["Leg_" + c + "_J"] = Vector3(-28.0 * av, 0, 0)
		R["Knee_" + c + "_J"] = Vector3(-30.0 * max(0.0, cos(p + ph)) + 6.0, 0, 0)
		R["Ankle_" + c + "_J"] = Vector3(14.0 * av + 12.0 * max(0.0, cos(p + ph)), 0, 0)
		R["Ball_" + c + "_J"] = Vector3(-12.0 * max(0.0, cos(p + ph)), 0, 0)
	T["Root_J"] = Vector3(0, 0.07 * abs(sin(p)) - 0.03, 0)
	ajoute(R, "Hips_J", Vector3(0, 6.0 * sin(p), 3.0 * sin(p)))
	ajoute(R, "Spine_J", Vector3(0, -8.0 * sin(p), 0))
	ajoute(R, "Neck_J", Vector3(-6.0 * abs(sin(p)), 5.0 * sin(p), 0))
	ajoute(R, "Head_J", Vector3(6.0 * abs(sin(p)), -5.0 * sin(p), 0))
	queue(R, t, 1.0, 10.0, 0.8)
	return {"R": R, "T": T}

# battement : phase = 0..1 ; haut = amplitude (°) ; v = ailes plus ou moins repliées à la remontée
func ailes_battement(R, ph, ampli, centre, balayage = 0.0):
	var a = TAU * ph
	for s in [1.0, -1.0]:
		var haut = centre + ampli * sin(a)
		# à la remontée (cos < 0) le coude et le poignet se plient un peu, à la descente l'aile est tendue
		var pli = max(0.0, -cos(a)) * 0.6 + 0.0
		aile(R, s, haut, balayage + 6.0 * pli, -34.0 * pli - 3.0, 26.0 * pli + 2.0, 8.0 * pli, 5.0 * pli, 4.0 * cos(a))
		# décalage en cascade : le bout de l'aile suit avec du retard
		var lag = ampli * 0.55 * sin(a - 1.0)
		var c = "L" if s > 0 else "R"
		R["Wrist_" + c + "_J"] += Vector3(0, 0, s * lag * 0.5)
		R["WingFinger_" + c + "_J"] += Vector3(0, 0, s * lag * 0.5)

func pose_flap(t):
	var R = {}
	var T = {}
	var ph = t / 1.2
	var a = TAU * ph
	ailes_battement(R, ph, 34.0, 4.0)
	pattes_repliees(R, 0.8)
	T["Root_J"] = Vector3(0, -0.22 * sin(a - 0.4), 0)        # le corps monte à la descente des ailes
	ajoute(R, "Spine_J", Vector3(-3.0 * sin(a - 0.4), 0, 0))
	ajoute(R, "Neck_J", Vector3(3.0 * sin(a - 0.4), 0, 0))
	ajoute(R, "Head_J", Vector3(-2.0 * sin(a - 0.4), 0, 0))
	queue(R, t, 1.2, 5.0, 0.6)
	ajoute(R, "Hips_J", Vector3(-4.0 * sin(a - 0.4), 0, 0))
	return {"R": R, "T": T}

func pose_glide(t):
	var R = {}
	var T = {}
	var p = TAU * t / 3.0
	for s in [1.0, -1.0]:
		aile(R, s, 12.0 + 2.0 * sin(p), 4.0, -2.0, 3.0, 0.0, 0.0)
	pattes_repliees(R, 1.0)
	queue(R, t, 3.0, 4.0, 0.7)
	ajoute(R, "Neck_J", Vector3(-4.0, 2.0 * sin(p), 0))
	ajoute(R, "Head_J", Vector3(5.0, 0, 0))
	T["Root_J"] = Vector3(0, 0.03 * sin(p), 0)
	return {"R": R, "T": T}

func pose_boost(t):
	var R = {}
	var T = {}
	var p = TAU * t / 0.6
	for s in [1.0, -1.0]:
		aile(R, s, 6.0 + 3.0 * sin(p), 40.0, -60.0, 45.0, 12.0, 15.0)
	pattes_repliees(R, 1.0)
	ajoute(R, "Neck_J", Vector3(10.0, 0, 0))
	ajoute(R, "Head_J", Vector3(-6.0, 0, 0))
	ajoute(R, "Spine_J", Vector3(4.0, 0, 0))
	queue(R, t, 0.6, 3.0, 0.5)
	return {"R": R, "T": T}

func pose_dive(t):
	var R = {}
	var T = {}
	var p = TAU * t / 0.5
	for s in [1.0, -1.0]:
		aile(R, s, 2.0 + 1.5 * sin(p), 58.0, -120.0, 100.0, 25.0, 32.0)
	pattes_repliees(R, 1.0)
	ajoute(R, "Neck_J", Vector3(14.0, 0, 0))
	ajoute(R, "Head_J", Vector3(-8.0, 0, 0))
	queue(R, t, 0.5, 2.0, 0.5)
	return {"R": R, "T": T}

# virage : t = 0 (vol plané) -> 1.3 (virage plein) puis maintenu. cote = +1 virage à gauche
func pose_bank(t, cote):
	var k = clamp(t / 1.3, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var base = pose_glide(0.0)["R"]
	var R = base
	for s in [1.0, -1.0]:
		var interieur = (s == cote)
		var haut = 12.0 + (-26.0 if interieur else 22.0) * k
		var bal = 4.0 + (30.0 if interieur else -2.0) * k
		var c = -22.0 * k if interieur else -2.0
		aile(R, s, haut, bal, c, 3.0 + (18.0 * k if interieur else 0.0), 0.0 + (8.0 * k if interieur else 0.0), 0.0)
	ajoute(R, "Spine_J", Vector3(0, 6.0 * cote * k, 0))
	ajoute(R, "Neck_J", Vector3(0, 12.0 * cote * k, 0))
	ajoute(R, "Head_J", Vector3(0, 8.0 * cote * k, 0))
	for n in range(4):
		ajoute(R, "Tail0%d_J" % (n + 1), Vector3(0, -8.0 * cote * k, 0))
	return {"R": R, "T": {}}

func pose_takeoff(t):
	var R = {}
	var T = {}
	# 0-0.45 : accroupi, ailes levées ; 0.45-0.9 : poussée ; 0.9-1.6 : battement puis pattes repliées
	var accroupi = clamp(t / 0.45, 0.0, 1.0) * (1.0 - clamp((t - 0.45) / 0.2, 0.0, 1.0))
	var poussee = clamp((t - 0.45) / 0.3, 0.0, 1.0)
	var replie = clamp((t - 0.9) / 0.7, 0.0, 1.0)
	var rep = clamp(1.0 - poussee * 1.2, 0.0, 1.0) * (1.0 - accroupi * 0.4)
	var a = TAU * (t / 0.8)
	for s in [1.0, -1.0]:
		var haut = lerp(12.0, 55.0, accroupi) + (-35.0 * sin(clamp((t - 0.45) / 0.5, 0.0, 1.0) * PI)) + 30.0 * clamp(sin(TAU * (t - 0.9) / 0.8) , 0.0, 1.0) * replie
		var bal = 62.0 * rep + 4.0 * (1.0 - rep)
		var cou = -150.0 * rep - 2.0 * (1.0 - rep)
		var poi = 125.0 * rep + 3.0 * (1.0 - rep)
		aile(R, s, haut, bal, cou, poi, 30.0 * rep, 40.0 * rep)
	for c in ["L", "R"]:
		var jambe = lerp(0.0, 40.0, accroupi) + lerp(0.0, -20.0, poussee) + 80.0 * replie
		R["Leg_" + c + "_J"] = Vector3(jambe * 0.7, 0, 0)
		R["Knee_" + c + "_J"] = Vector3(-60.0 * accroupi - 95.0 * replie, 0, 0)
		R["Ankle_" + c + "_J"] = Vector3(20.0 * accroupi + 45.0 * replie, 0, 0)
		R["Ball_" + c + "_J"] = Vector3(25.0 * replie, 0, 0)
	T["Root_J"] = Vector3(0, -0.35 * accroupi + 0.25 * poussee * (1.0 - replie), 0)
	ajoute(R, "Spine_J", Vector3(8.0 * accroupi - 6.0 * poussee, 0, 0))
	ajoute(R, "Neck_J", Vector3(-10.0 * accroupi + 6.0 * poussee, 0, 0))
	queue(R, t, 1.2, 4.0, 0.6)
	return {"R": R, "T": T}

func pose_landing(t):
	var R = {}
	var T = {}
	# 0-0.7 : ailes cabrées (freinage), pattes tendues vers l'avant ; 0.7-1.3 : pose ; 1.3-2.0 : ailes repliées
	var frein = clamp(t / 0.35, 0.0, 1.0) * (1.0 - clamp((t - 0.8) / 0.4, 0.0, 1.0))
	var rep = clamp((t - 1.1) / 0.9, 0.0, 1.0)
	var pose = clamp((t - 0.5) / 0.4, 0.0, 1.0)
	for s in [1.0, -1.0]:
		var haut = lerp(12.0, 42.0, frein) + 6.0 * sin(TAU * t / 0.5) * frein
		var r = rep
		aile(R, s, lerp(haut, 12.0, r), lerp(4.0, 62.0, r), lerp(-2.0, -150.0, r), lerp(3.0, 125.0, r), 30.0 * r, 40.0 * r)
	for c in ["L", "R"]:
		var av = lerp(60.0, -20.0, pose)         # pattes d'abord repliées, puis tendues vers l'avant, puis posées
		R["Leg_" + c + "_J"] = Vector3(lerp(av, 0.0, clamp((t - 1.0) / 0.6, 0.0, 1.0)), 0, 0)
		R["Knee_" + c + "_J"] = Vector3(lerp(-95.0, 0.0, pose), 0, 0)
		R["Ankle_" + c + "_J"] = Vector3(lerp(45.0, 5.0, pose), 0, 0)
		R["Ball_" + c + "_J"] = Vector3(lerp(25.0, 0.0, pose), 0, 0)
	T["Root_J"] = Vector3(0, -0.12 * sin(clamp((t - 0.5) / 0.6, 0.0, 1.0) * PI), 0)
	ajoute(R, "Spine_J", Vector3(-10.0 * frein, 0, 0))
	ajoute(R, "Neck_J", Vector3(10.0 * frein, 0, 0))
	queue(R, t, 2.0, 5.0, 0.7)
	return {"R": R, "T": T}

func pose_catch(t):
	var R = {}
	var T = {}
	var k = sin(clamp(t / 1.0, 0.0, 1.0) * PI)
	for s in [1.0, -1.0]:
		aile(R, s, 20.0 + 15.0 * sin(TAU * t / 0.5), 8.0, -4.0, 4.0, 0.0, 0.0)
	for c in ["L", "R"]:
		R["Leg_" + c + "_J"] = Vector3(lerp(60.0, -35.0, k), 0, 0)
		R["Knee_" + c + "_J"] = Vector3(lerp(-95.0, -10.0, k), 0, 0)
		R["Ankle_" + c + "_J"] = Vector3(lerp(45.0, 25.0, k), 0, 0)
		R["Ball_" + c + "_J"] = Vector3(lerp(25.0, 40.0, k), 0, 0)
	ajoute(R, "Neck_J", Vector3(10.0 * k, 0, 0))
	return {"R": R, "T": T}

func pose_roar(t):
	var R = {}
	var T = {}
	var k = sin(clamp(t / 2.0, 0.0, 1.0) * PI)
	k = clamp(k * 1.6, 0.0, 1.0)
	ailes_repliees(R, 1.0 - 0.7 * k)
	for s in [1.0, -1.0]:
		var c = "L" if s > 0 else "R"
		R["Arm_" + c + "_J"] += Vector3(0, 0, s * 30.0 * k)
	ajoute(R, "Spine_J", Vector3(-10.0 * k, 0, 0))
	ajoute(R, "Neck_J", Vector3(-22.0 * k, 0, 0))
	ajoute(R, "Head_J", Vector3(-18.0 * k, 0, 0))
	ajoute(R, "Jaw_J", Vector3(34.0 * k + 3.0 * sin(t * 30.0) * k, 0, 0))
	T["Root_J"] = Vector3(0, 0.04 * k, 0)
	queue(R, t, 1.0, 8.0 * k, 0.7)
	return {"R": R, "T": T}

# tir : la tête se renverse pour charger puis se projette en avant (animation tête / cou / mâchoire utilisée en calque)
func pose_fire(t):
	var R = {}
	var T = {}
	var charge = clamp(t / 0.5, 0.0, 1.0)
	var tire = clamp((t - 0.5) / 0.18, 0.0, 1.0) * (1.0 - clamp((t - 0.75) / 0.45, 0.0, 1.0))
	ajoute(R, "Neck_J", Vector3(-16.0 * charge * (1.0 - tire) + 12.0 * tire * (1.0 - clamp((t - 0.75) / 0.45, 0.0, 1.0)), 0, 0))
	ajoute(R, "Head_J", Vector3(-12.0 * charge * (1.0 - tire) + 10.0 * tire, 0, 0))
	ajoute(R, "Jaw_J", Vector3(30.0 * clamp(charge * 1.4, 0.0, 1.0) * (1.0 - clamp((t - 0.9) / 0.3, 0.0, 1.0)), 0, 0))
	ajoute(R, "Spine_J", Vector3(-4.0 * charge * (1.0 - tire), 0, 0))
	return {"R": R, "T": T}

# ---------------- fabrication des Animation ----------------
func fabrique(f, longueur, boucle, pas = 24, args = []):
	var an = Animation.new()
	an.length = longueur
	an.loop = boucle
	var pistes = {}
	var nb = int(ceil(longueur * pas))
	for i in range(nb + 1):
		var t = min(float(i) / pas, longueur)
		var r = f.call_funcv([t] + args)
		for n in idx.keys():
			var v = r["R"][n] if r["R"].has(n) else Vector3.ZERO
			var l = r["T"][n] if r["T"].has(n) else Vector3.ZERO
			if not pistes.has(n):
				var k = an.add_track(Animation.TYPE_TRANSFORM)
				an.track_set_path(k, NodePath(chemin_sk + ":" + sk.get_bone_name(idx[n])))
				pistes[n] = k
			var tr = pose_os(n, v, l)
			an.transform_track_insert_key(pistes[n], t, tr.origin, Quat(tr.basis), Vector3.ONE)
	return an
