extends Node3D

const HW = 12.0   # demi-largeur
const HL = 20.0   # demi-longueur
const GOAL = 3.0  # demi-largeur du but

var players = []
var ball: MeshInstance3D
var vel = Vector3.ZERO
var owner_p = null
var human = null
var cam: Camera3D
var hud: Control
var score = [0, 0]
var time_left = 0.0
var playing = false
var cooldown = 0.0
var message = "WSFC"
var stick_id = -1
var stick_origin = Vector2.ZERO
var stick = Vector2.ZERO
const LABELS = ["PASSE", "TIR", "SPRINT", "TACLE", "PROF."]
const POWERS = [["SIROCCO", "GRIFFE", "TOUAREG"], ["TGV", "ROULETTE", "CANON"]]
const NEED = [2, 4, 7]  # points de performance
const CELEBS = [["PAS DU FENNEC", "SAHARA", "ALAOUI"], ["CHARO", "CAFE-CREME", "BANLIEUE"]]
var points = [0, 0]
var used = [[false, false, false], [false, false, false]]
var celeb_t = 0.0
var celeb_team = 0
var celeb_kind = -1
var scorer = null
var last_kicker = null
const MODEL = "res://UAL1_Standard.glb"
const FILES = ["alg1", "alg2", "alg3", "alg4", "amine", "fra1", "fra2", "fra3", "fra4", "fra5"]
var kit_cache = {}
var showing = false
var KITS = [
	["1c241f", "1c241f", "2f5233", "1c241f", "1c241f", "20251f", "20251f", "6b5a42", "b9805a", "14100c", "cheche", "23452c"],
	["f2f2ee", "14663a", "14663a", "f2f2ee", "f2f2ee", "121212", "121212", "8a8f8a", "c68b62", "14100c", "casquette", "14663a"],
	["14663a", "f2f2ee", "f2f2ee", "14663a", "f2f2ee", "3b3f2c", "3b3f2c", "d8d8d0", "c99470", "14100c", "bob", "161616"],
	["f2f2ee", "f2f2ee", "14663a", "f2f2ee", "c68b62", "14663a", "c68b62", "e8e8e2", "c68b62", "14100c", "casquette", "262626"],
	["14663a", "14663a", "101010", "101010", "101010", "1d1f1a", "1d1f1a", "20201e", "b9805a", "14100c", "casquette", "14663a"],
	["232c3f", "232c3f", "1a2233", "232c3f", "232c3f", "2a3142", "2a3142", "e8e8e8", "7a4a30", "0d0b0a", "bob", "1f2940"],
	["17233f", "17233f", "d62828", "17233f", "17233f", "17233f", "17233f", "e8e8e8", "e0ac86", "241a12", "casquette", "17233f"],
	["17233f", "f2f2f2", "d62828", "17233f", "17233f", "17233f", "17233f", "f0f0f0", "6e432c", "0d0b0a", "bonnet", "2b3552"],
	["1d3f9a", "151c2e", "f2f2f2", "151c2e", "7a4a30", "121826", "121826", "c9c9c9", "7a4a30", "0d0b0a", "", "000000"],
	["1a2746", "1a2746", "1a2746", "1a2746", "1a2746", "1a2746", "6e432c", "2b4fa0", "6e432c", "0d0b0a", "casquette", "1a2746"]]
var sprint_id = -1
var charge_id = -1
var charge = 0.0
var buffered = -1
var buffer_t = 0.0
var quality = 1  # 0 bas, 1 moyen, 2 eleve
const Q_NAMES = ["BAS", "MOYEN", "ELEVE"]
var env: WorldEnvironment
var sun: DirectionalLight3D
var smokes = []
var shake = 0.0
var ball_vy = 0.0
var ball_cache = {}
var curl = 0.0
var arrow: MeshInstance3D
var fans = []
var flags = []
var air = 0.0
var super_t = 0.0
var stadium = 0  # 0 = Alger, 1 = Paris
var decor: Node3D
var ring: MeshInstance3D

func mat(c):
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	return m

func part(parent, mesh, pos, color):
	if mesh is TorusMesh:
		mesh.rings = 48 if mesh.outer_radius > 1.0 else 20
		mesh.ring_segments = 6
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat(color)
	n.position = pos
	parent.add_child(n)
	return n

func box(parent, size, pos, color):
	var m = BoxMesh.new()
	m.size = size
	return part(parent, m, pos, color)

func capsule(r, h):
	var m = CapsuleMesh.new()
	m.radius = r
	m.height = h
	return m

func sphere(r):
	var m = SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 10
	m.rings = 5
	return m

# membre articulé : pivot en haut
func limb(parent, pos, r, h, color):
	var pivot = Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	part(pivot, capsule(r, h), Vector3(0, -h / 2, 0), color)
	return pivot

func cyl(top, bottom, h):
	var m = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	return m

func joint(parent, pos):
	var n = Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func make_player(team, i):
	var root = Node3D.new()
	add_child(root)
	root.scale = Vector3.ONE * 1.15
	var shirt = Color("14532d") if team == 0 else Color("14213d")
	var pants = shirt
	if i == 0:
		shirt = Color("e8e8e8") if team == 0 else Color("222222")
	var skin = [Color("c68b62"), Color("8d5a3b"), Color("e0ac86")][(i + team) % 3]
	var hair = [Color("1b120c"), Color("3b2313"), Color("0d0d0d")][(i * 2 + team) % 3]
	var body = joint(root, Vector3(0, 0.95, 0))
	var torso = part(body, cyl(0.29, 0.2, 0.62), Vector3(0, 0.33, 0), shirt)
	torso.scale.z = 0.65
	var hips = part(body, cyl(0.2, 0.19, 0.2), Vector3(0, 0, 0), pants)
	hips.scale.z = 0.7
	part(body, cyl(0.07, 0.08, 0.14), Vector3(0, 0.7, 0), skin)
	var head = part(body, sphere(0.17), Vector3(0, 0.88, 0), skin)
	head.scale.y = 1.15
	for x in [-0.06, 0.06]:
		box(body, Vector3(0.035, 0.025, 0.02), Vector3(x, 0.91, -0.165), Color("111111"))
	if i % 3 == 0:  # casquette
		part(body, cyl(0.12, 0.18, 0.1), Vector3(0, 1.04, 0), shirt)
		box(body, Vector3(0.16, 0.03, 0.14), Vector3(0, 1.0, -0.2), shirt)
	else:  # cheveux
		var h = part(body, sphere(0.175), Vector3(0, 0.96, 0.035), hair)
		h.scale.y = 0.85 if i % 3 == 1 else 1.1
	if (i + team) % 2 == 0:  # barbe
		var b = part(body, sphere(0.1), Vector3(0, 0.79, -0.08), hair)
		b.scale.y = 0.6
	for z in [-0.195, 0.195]:
		box(body, Vector3(0.36, 0.07, 0.02), Vector3(0, 0.47, z), Color.WHITE)
		if team == 1:
			box(body, Vector3(0.36, 0.035, 0.024), Vector3(0, 0.41, z), Color("d62828"))
	var num = Label3D.new()
	num.text = str([1, 4, 5, 8, 10][i])
	num.font_size = 48
	num.pixel_size = 0.006
	num.position = Vector3(0, 0.22, 0.215)
	body.add_child(num)
	var limbs = []
	var knees = []
	var elbows = []
	for x in [-0.12, 0.12]:
		var hip = joint(root, Vector3(x, 0.95, 0))
		part(hip, cyl(0.11, 0.08, 0.46), Vector3(0, -0.22, 0), pants)
		var knee = joint(hip, Vector3(0, -0.45, 0))
		part(knee, sphere(0.08), Vector3.ZERO, pants)
		part(knee, cyl(0.08, 0.055, 0.42), Vector3(0, -0.21, 0), pants)
		box(knee, Vector3(0.14, 0.11, 0.29), Vector3(0, -0.44, -0.06), Color("f2f2f2") if i % 2 == 0 else Color("111111"))
		limbs.append(hip)
		knees.append(knee)
	for x in [-0.34, 0.34]:
		var arm = joint(body, Vector3(x, 0.56, 0))
		part(arm, sphere(0.09), Vector3.ZERO, shirt)
		part(arm, cyl(0.08, 0.06, 0.32), Vector3(0, -0.16, 0), shirt)
		var elbow = joint(arm, Vector3(0, -0.31, 0))
		part(elbow, cyl(0.058, 0.045, 0.28), Vector3(0, -0.14, 0), skin)
		part(elbow, sphere(0.058), Vector3(0, -0.31, 0), skin)
		limbs.append(arm)
		elbows.append(elbow)
	var homes = [Vector2(0, 18.5), Vector2(-6, 10), Vector2(6, 10), Vector2(-4, 3), Vector2(3, 2)]
	var d = 1.0 if team == 0 else -1.0
	var home = Vector3(homes[i].x, 0, homes[i].y * d)
	root.position = home
	players.append({"node": root, "team": team, "keeper": i == 0, "home": home, "limbs": limbs, "knees": knees, "elbows": elbows, "body": body, "kick": 0.0, "phase": 0.0, "stun": 0.0, "slow": 0.0, "safe": 0.0, "spin": 0.0, "dash": 0.0, "zig": false, "dir": Vector3.ZERO, "anim": null})
	add_model(players[-1], team, i, shirt, pants, skin, hair)

# remplace les formes par le modele humain s'il est present
func add_model(p, team, i, shirt, pants, skin, hair):
	if not ResourceLoader.exists(MODEL):
		push_warning("Modele absent")
		return
	var root = p.node
	for c in root.get_children():
		c.visible = false
	var path = "res://%s.glb" % FILES[team * 5 + i]
	if ResourceLoader.exists(path):
		add_amine(p, root, path)
		return
	var model = load(MODEL).instantiate()
	model.rotation.y = PI
	root.add_child(model)
	var id = team * 5 + i
	var kit = KITS[id]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var key = [mi.mesh.get_rid(), id]
		if not kit_cache.has(key):
			kit_cache[key] = paint(mi.mesh, kit)
		mi.mesh = kit_cache[key]
		mi.material_override = null
	dress(root, model, kit)
	var found = model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		p.anim = found[0]
	var num = Label3D.new()
	num.text = str([1, 4, 5, 8, 10][i])
	num.font_size = 48
	num.pixel_size = 0.006
	num.position = Vector3(0, 1.25, 0.24)
	num.double_sided = false
	root.add_child(num)

# Amine : personnage Meshy, mis a l'echelle d'apres son squelette
func add_amine(p, root, path):
	var model = load(path).instantiate()
	root.add_child(model)
	var found = model.find_children("*", "Skeleton3D", true, false)
	if found.size() > 0:
		var sk = found[0]
		var xf = Transform3D()
		var node = sk
		while node != model:
			xf = node.transform * xf
			node = node.get_parent()
		var low = 1e9
		var high = -1e9
		for n in sk.get_bone_count():
			var y = (xf * sk.get_bone_global_rest(n).origin).y
			low = min(low, y)
			high = max(high, y)
		if high - low > 0.0001:
			var k = 1.7 / (high - low)
			model.scale = Vector3.ONE * k
			model.position.y = -low * k
		p["skel"] = sk
	model.rotation.y = PI
	var players_found = model.find_children("*", "AnimationPlayer", true, false)
	if players_found.size() > 0:
		p.anim = players_found[0]
		p["meshy"] = true
		for n in p.anim.get_animation_list():
			in_place(p.anim.get_animation(n))

# enleve l'avance du bassin pour courir sur place
func in_place(a):
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var count = a.track_get_key_count(t)
		if count < 2:
			continue
		var drift = a.track_get_key_value(t, count - 1) - a.track_get_key_value(t, 0)
		for k in count:
			a.track_set_key_value(t, k, a.track_get_key_value(t, k) - drift * (float(k) / (count - 1)))

func meshy_clip(p, names):
	var run = names[0] in ["sprint", "jog_fwd", "walk", "dance", "jump"]
	var chosen = ""
	for n in p.anim.get_animation_list():
		var low = n.to_lower()
		if run and low.contains("run"):
			chosen = n
		elif not run and low.contains("idle"):
			chosen = n
	if chosen == "":
		if run:
			return
		p.anim.stop()
		if p.has("skel"):
			p["skel"].reset_bone_poses()
		return
	if p.anim.current_animation != chosen:
		p.anim.get_animation(chosen).loop_mode = Animation.LOOP_LINEAR
		p.anim.play(chosen, 0.2)

# coiffe accrochee a l'os de la tete
func dress(root, model, kit):
	var found = model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty() or kit[10] == "":
		return
	var sk = found[0]
	var bone = -1
	for n in sk.get_bone_count():
		if sk.get_bone_name(n).to_lower() == "head":
			bone = n
	if bone < 0:
		return
	var xf = Transform3D()
	var node = sk
	while node != root:
		xf = node.transform * xf
		node = node.get_parent()
	var rest = xf * sk.get_bone_global_rest(bone)
	var at = BoneAttachment3D.new()
	sk.add_child(at)
	at.bone_name = sk.get_bone_name(bone)
	var hat = Node3D.new()
	at.add_child(hat)
	hat.transform = rest.affine_inverse() * Transform3D(Basis(), rest.origin)
	var c = Color(kit[11])
	match kit[10]:
		"casquette":
			part(hat, cyl(0.09, 0.125, 0.09), Vector3(0, 0.19, 0), c)
			box(hat, Vector3(0.13, 0.02, 0.11), Vector3(0, 0.16, -0.15), c)
		"bob":
			part(hat, cyl(0.1, 0.12, 0.11), Vector3(0, 0.2, 0), c)
			part(hat, cyl(0.13, 0.19, 0.04), Vector3(0, 0.14, 0), c)
		"bonnet":
			part(hat, cyl(0.07, 0.125, 0.14), Vector3(0, 0.19, 0), c)
		"cheche":
			part(hat, cyl(0.12, 0.14, 0.13), Vector3(0, 0.18, 0), c)
			part(hat, cyl(0.12, 0.13, 0.09), Vector3(0, 0.02, -0.01), c)
			part(hat, cyl(0.13, 0.17, 0.12), Vector3(0, -0.08, 0), c)

# presentation des deux equipes
func showroom():
	showing = true
	stadium = 0
	build_decor()
	build_ball()
	ball.position = Vector3(1.2, 0.2, 0)
	ring.visible = false
	for n in players.size():
		var p = players[n]
		var i = n % 5
		p.node.position = Vector3(1.0 if i == 3 else 0.0, 0, (6.2 - i * 1.2) if p.team == 0 else (-1.4 - i * 1.2))
		p.node.rotation = Vector3(0, -PI / 2, 0)
		clip(p, ["crouch_idle", "idle"] if i == 3 else ["idle"])
	cam.position = Vector3(15, 2.8, 0)
	cam.rotation_degrees = Vector3(-6, 90, 0)
	cam.fov = 24

func leave_showroom():
	showing = false
	ring.visible = true
	cam.position = Vector3(22, 13, 0)
	cam.rotation_degrees = Vector3(-30, 90, 0)
	cam.fov = 30
	ball.position = Vector3(0, 0.2, 0)
	for p in players:
		p.node.position = p.home
		p.node.rotation = Vector3(0, 0 if p.team == 0 else PI, 0)

# colorie la tenue selon la hauteur et l'ecart des bras (pose de repos)
func paint(mesh, c):
	var box3 = mesh.get_aabb()
	var up = 1 if box3.size.y >= box3.size.z else 2
	var out = ArrayMesh.new()
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	for si in mesh.get_surface_count():
		var arr = mesh.surface_get_arrays(si)
		var colors = PackedColorArray()
		for v in arr[Mesh.ARRAY_VERTEX]:
			var h = (v[up] - box3.position[up]) / box3.size[up]
			var w = abs(v.x) / (box3.size.x * 0.5)
			var k = 5
			if h < 0.07:
				k = 7
			elif w > 0.52 and h > 0.55:
				k = 4
			elif h > 0.945 and w < 0.25:
				k = 9
			elif h > 0.85 and w < 0.18:
				k = 8
			elif w > 0.22 and h > 0.6:
				k = 3
			elif h > 0.77:
				k = 1
			elif h > 0.70 and h < 0.745:
				k = 2
			elif h > 0.54:
				k = 0
			elif h < 0.28:
				k = 6
			var col = Color(c[k])
			colors.append(col)
		arr[Mesh.ARRAY_COLOR] = colors
		var flags = mesh.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		out.surface_set_material(si, m)
	return out

# joue la premiere animation trouvee parmi les noms demandes
func clip(p, names):
	if p.anim == null:
		return
	if p.has("meshy"):
		meshy_clip(p, names)
		return
	for k in names:
		for n in p.anim.get_animation_list():
			if n.to_lower().begins_with(k):
				if p.anim.current_animation != n:
					p.anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
					p.anim.play(n, 0.2)
				return

# course, attente et frappe
func pose(p, running, dt):
	if running:
		clip(p, ["sprint"] if p.dash > 0 or (p == human and sprint_id >= 0) else ["jog_fwd", "jog"])
	else:
		clip(p, ["idle"])
	var t = Time.get_ticks_msec() / 1000.0
	var a = sin(p.phase) if running else 0.0
	var breath = 0.0 if running else sin(t * 2.5 + p.home.x) * 0.03
	p.body.rotation = Vector3(-0.22 if running else breath, a * 0.15, 0)
	p.body.position.y = 0.95 + (abs(cos(p.phase)) * 0.07 if running else breath * 0.3)
	for k in 2:
		var side = 1.0 if k == 0 else -1.0
		var swing = a * side
		p.limbs[k].rotation = Vector3(swing * 0.85, 0, 0)
		var lift = max(cos(p.phase) * side, 0.0) if running else 0.0
		p.knees[k].rotation.x = -(0.15 + lift * 1.3)
		p.limbs[k + 2].rotation = Vector3(-swing * 0.8, 0, -0.12 * side)
		p.elbows[k].rotation.x = 1.3 if running else 0.25
	p.kick -= dt
	if p.kick > 0:
		p.limbs[1].rotation.x = 1.4 - p.kick * 4.0
		p.knees[1].rotation.x = -p.kick * 4.0
		p.body.rotation.x = 0.15

func _ready():
	env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("87b5d9")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.34, 0.38, 0.5)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment.tonemap_exposure = 0.9
	env.environment.fog_light_color = Color("e8c9a0")
	env.environment.fog_density = 0.0015
	env.environment.glow_intensity = 0.5
	env.environment.glow_hdr_threshold = 1.0
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("fff0da")
	sun.light_energy = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	var ground = box(self, Vector3(HW * 2, 0.2, HL * 2), Vector3(0, -0.1, 0), Color("36383e"))
	rough(ground.material_override, 0.35)
	for z in [-HL, 0.0, HL]:
		box(self, Vector3(HW * 2, 0.02, 0.15), Vector3(0, 0.01, z), Color.WHITE)
	var circle = TorusMesh.new()
	circle.inner_radius = 3.85
	circle.outer_radius = 4.0
	part(self, circle, Vector3(0, 0.01, 0), Color.WHITE)
	for e in [-1, 1]:
		box(self, Vector3(12, 0.02, 0.12), Vector3(0, 0.01, e * (HL - 6)), Color.WHITE)
		for x in [-6, 6]:
			box(self, Vector3(0.12, 0.02, 6), Vector3(x, 0.01, e * (HL - 3)), Color.WHITE)
	arrow = part(self, cyl(0.28, 0.0, 0.4), Vector3.ZERO, Color("2ff5ff"))
	arrow.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	build_crowd()
	decor = Node3D.new()
	add_child(decor)
	build_decor()
	for z in [-HL, HL]:
		for x in [-GOAL, GOAL]:
			box(self, Vector3(0.2, 2.4, 0.2), Vector3(x, 1.2, z), Color.WHITE)
		box(self, Vector3(GOAL * 2, 0.2, 0.2), Vector3(0, 2.4, z), Color.WHITE)
	for t in 2:
		for i in 5:
			make_player(t, i)
	var ball_mesh = sphere(0.2)
	ball_mesh.radial_segments = 32
	ball_mesh.rings = 16
	ball = part(self, ball_mesh, Vector3(0, 0.2, 0), Color.WHITE)
	build_ball()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.65
	torus.outer_radius = 0.8
	ring = part(self, torus, Vector3.ZERO, Color("3dffb0"))
	cam = Camera3D.new()
	cam.fov = 30
	add_child(cam)
	cam.position = Vector3(22, 13, 0)
	cam.rotation_degrees = Vector3(-30, 90, 0)
	human = players[4]
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	layer.add_child(hud)
	for p in players:
		blob(p.node)
	for z in [-HL, HL]:
		net(z)
	apply_quality()
	street_art()

# foule en groupes, drapeaux et fumigenes
func crowd_mesh(parent, mesh, list):
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis(), list[i][0]))
		mm.set_instance_color(i, list[i][1])
	var n = MultiMeshInstance3D.new()
	n.multimesh = mm
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	n.material_override = m
	parent.add_child(n)

func build_crowd():
	var shirts = [Color("0b7a3b"), Color("f4f4f4"), Color("0b7a3b"), Color("c1121f"), Color("14213d")]
	var skins = [Color("c68b62"), Color("8d5a3b"), Color("e0ac86")]
	for row in 4:
		var x = -HW - 1.2 - row * 0.9
		var y = 0.3 + row * 0.5
		box(self, Vector3(0.9, y, HL * 2), Vector3(x, y / 2, 0), Color("6b6f76"))
		for g in 4:
			var group = Node3D.new()
			add_child(group)
			fans.append(group)
			var bodies = []
			var heads = []
			var arms = []
			for k in 14:
				var p = Vector3(x, y, -HL + 0.5 + g * 10 + k * 0.7 + randf() * 0.2)
				var c = shirts[randi() % shirts.size()]
				bodies.append([p + Vector3(0, 0.4, 0), c])
				heads.append([p + Vector3(0, 0.98, 0), skins[randi() % 3]])
				if randf() < 0.55:
					for side in [-0.27, 0.27]:
						arms.append([p + Vector3(0, 0.95, side), c])
			var body = BoxMesh.new()
			body.size = Vector3(0.3, 0.8, 0.45)
			var arm = BoxMesh.new()
			arm.size = Vector3(0.1, 0.6, 0.1)
			crowd_mesh(group, body, bodies)
			crowd_mesh(group, sphere(0.19), heads)
			crowd_mesh(group, arm, arms)
	for i in 9:
		var flag = Node3D.new()
		add_child(flag)
		flag.position = Vector3(-HW - 2.0 - (i % 3) * 0.9, 2.6 + (i % 3) * 0.3, -16.0 + i * 4)
		box(flag, Vector3(0.07, 2.2, 0.07), Vector3(0, -0.9, 0.8), Color("dddddd"))
		if i % 4 == 3:  # France
			for k in 3:
				box(flag, Vector3(0.05, 1.0, 0.53), Vector3(0, 0, 0.53 - k * 0.53), [Color("1d3f9a"), Color.WHITE, Color("d62828")][k])
		else:  # Algerie
			box(flag, Vector3(0.05, 1.0, 0.8), Vector3(0, 0, 0.4), Color("006233"))
			box(flag, Vector3(0.05, 1.0, 0.8), Vector3(0, 0, -0.4), Color.WHITE)
			var t = TorusMesh.new()
			t.inner_radius = 0.17
			t.outer_radius = 0.25
			var ringf = part(flag, t, Vector3(0.05, 0, 0), Color("d21034"))
			ringf.rotation.z = PI / 2
		flags.append(flag)
	for i in 6:  # fumigenes
		var pos = Vector3(-HW - 1.8, 1.9, -15.0 + i * 6)
		var col = [Color("ff2a1a"), Color("18c45a"), Color("f5f5f5")][i % 3]
		var light = part(self, sphere(0.14), pos, col)
		light.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var smoke = CPUParticles3D.new()
		var puff = sphere(0.25)
		puff.radial_segments = 6
		puff.rings = 3
		var m = StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = m
		smoke.mesh = puff
		smoke.amount = 18
		smoke.lifetime = 2.2
		smoke.direction = Vector3.UP
		smoke.spread = 20
		smoke.gravity = Vector3(0, 0.3, -0.4)
		smoke.initial_velocity_min = 0.5
		smoke.initial_velocity_max = 1.1
		smoke.scale_amount_min = 0.5
		smoke.scale_amount_max = 1.6
		smoke.color = Color(col.r, col.g, col.b, 0.3)
		smoke.position = pos
		add_child(smoke)
		smokes.append(smoke)
	var banner = Label3D.new()
	banner.text = "ONE, TWO, THREE, VIVA L'ALGERIE !"
	banner.font_size = 96
	banner.pixel_size = 0.009
	banner.position = Vector3(-HW + 0.25, 0.65, 0)
	banner.rotation.y = PI / 2
	add_child(banner)

func animate_crowd():
	var t = Time.get_ticks_msec() / 1000.0
	var power = 0.45 if celeb_t > 0 else 0.15
	for i in fans.size():
		fans[i].position.y = abs(sin(t * 5.0 + (i % 4) * 0.8)) * power
	for i in flags.size():
		flags[i].rotation.y = sin(t * 3.0 + i) * 0.35

func build_ball():
	for c in ball.get_children():
		c.free()
	if not ball_cache.has(stadium):
		ball_cache[stadium] = ball_material()
	ball.material_override = ball_cache[stadium]

# 12 pentagones et 20 hexagones avec coutures, peints dans une texture
func ball_material():
	var g = (1.0 + sqrt(5.0)) / 2.0
	var pent = []
	for a in [-1.0, 1.0]:
		for b in [-g, g]:
			pent.append(Vector3(0, a, b).normalized())
			pent.append(Vector3(a, b, 0).normalized())
			pent.append(Vector3(b, 0, a).normalized())
	var centers = pent.duplicate()
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				if pent[i].dot(pent[j]) > 0.4 and pent[j].dot(pent[k]) > 0.4 and pent[i].dot(pent[k]) > 0.4:
					centers.append((pent[i] + pent[j] + pent[k]).normalized())
	var img = Image.create(256, 128, false, Image.FORMAT_RGB8)
	var glow = Image.create(256, 128, false, Image.FORMAT_RGB8)
	for py in 128:
		var th = (py + 0.5) / 128.0 * PI
		for px in 256:
			var ph = (px + 0.5) / 256.0 * TAU
			var d = Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
			var best = -2.0
			var second = -2.0
			var id = 0
			for n in centers.size():
				var v = d.dot(centers[n]) - (0.012 if n < 12 else 0.0)
				if v > best:
					second = best
					best = v
					id = n
				elif v > second:
					second = v
			var col: Color
			if stadium == 0:  # Alger : cuir noir, eclair orange
				col = Color("242428") if id < 12 else Color("17171b")
			else:  # Paris : blanc, bleu et rouge
				col = Color("f2f2f0")
				if id < 12:
					col = Color("14213d") if id % 2 == 0 else Color("c1121f")
			if best - second < 0.012:
				col = Color("55555c") if stadium == 0 else Color("8a8a8a")
			var light = Color.BLACK
			if stadium == 0:
				var line = abs(d.x - 0.18 * asin(sin(d.y * 11.0)) - 0.05 * sin(d.y * 29.0))
				if line < 0.045 and d.z > 0:
					col = Color("ffb000") if line < 0.018 else Color("ff5500")
					light = col
			img.set_pixel(px, py, col)
			glow.set_pixel(px, py, light)
	img.generate_mipmaps()
	var m = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.38
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if stadium == 0:
		m.emission_enabled = true
		m.emission = Color.BLACK
		m.emission_texture = ImageTexture.create_from_image(glow)
	return m


# asphalte et murs : texture procedurale, triplanaire, filtrage anisotrope
func rough(m, scale):
	var noise = FastNoiseLite.new()
	noise.frequency = 0.08
	noise.fractal_octaves = 4
	var ramp = Gradient.new()
	ramp.set_color(0, Color(0.72, 0.72, 0.72))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	var tex = NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.color_ramp = ramp
	var bump = NoiseTexture2D.new()
	bump.noise = noise
	bump.seamless = true
	bump.as_normal_map = true
	m.albedo_texture = tex
	m.normal_enabled = true
	m.normal_texture = bump
	m.normal_scale = 0.6
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

# ombre de contact sous chaque joueur
func blob(root):
	var g = Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.6))
	g.set_color(1, Color(0, 0, 0, 0))
	var t = GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	var mesh = PlaneMesh.new()
	mesh.size = Vector2(1.2, 1.2)
	var n = part(root, mesh, Vector3(0, 0.025, 0), Color.WHITE)
	n.material_override.albedo_texture = t
	n.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	n.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func net(z):
	var im = ImmediateMesh.new()
	var back = z + sign(z) * 1.3
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 21:
		var x = -GOAL + i * GOAL / 10.0
		for v in [Vector3(x, 2.4, z), Vector3(x, 1.8, back), Vector3(x, 1.8, back), Vector3(x, 0, back)]:
			im.surface_add_vertex(v)
	for i in 7:
		var y = i * 0.3
		for v in [Vector3(-GOAL, y, back), Vector3(GOAL, y, back)]:
			im.surface_add_vertex(v)
		for x in [-GOAL, GOAL]:
			im.surface_add_vertex(Vector3(x, y, z))
			im.surface_add_vertex(Vector3(x, y, back))
	im.surface_end()
	var n = part(self, im, Vector3.ZERO, Color(0.92, 0.92, 0.92))
	n.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func apply_quality():
	sun.shadow_enabled = quality > 0
	env.environment.glow_enabled = quality == 2
	env.environment.fog_enabled = quality > 0
	get_viewport().msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	for sm in smokes:
		sm.visible = quality > 0

func shock(pos):
	var t = TorusMesh.new()
	t.inner_radius = 0.4
	t.outer_radius = 0.5
	var n = part(self, t, pos, Color("ffd27a"))
	n.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tw = create_tween()
	tw.tween_property(n, "scale", Vector3(7, 1, 7), 0.35)
	tw.tween_callback(n.queue_free)

# grillage et graffitis derriere le mur
func street_art():
	var im = ImmediateMesh.new()
	var x = -HW - 0.1
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var z = -HL
	while z < HL - 1.0:
		for v in [Vector3(x, 1.2, z), Vector3(x, 2.4, z + 1.2), Vector3(x, 1.2, z + 1.2), Vector3(x, 2.4, z)]:
			im.surface_add_vertex(v)
		z += 0.5
	for v in [Vector3(x, 2.4, -HL), Vector3(x, 2.4, HL)]:
		im.surface_add_vertex(v)
	im.surface_end()
	var n = part(self, im, Vector3.ZERO, Color(0.55, 0.57, 0.6))
	n.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tags = [["WSFC", "ff2e88", -15.0], ["DZ 213", "18c45a", -9.5], ["STREET", "ffb000", 9.5], ["PANAME", "2f7bff", 15.0]]
	for t in tags:
		var l = Label3D.new()
		l.text = t[0]
		l.modulate = Color(t[1])
		l.outline_modulate = Color("111111")
		l.outline_size = 40
		l.font_size = 140
		l.pixel_size = 0.007
		l.position = Vector3(-HW + 0.23, 0.65, t[2])
		l.rotation = Vector3(0, PI / 2, randf_range(-0.1, 0.1))
		add_child(l)

	# fissures
	var cracks = ImmediateMesh.new()
	cracks.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in 28:
		var p = Vector3(randf_range(-HW + 1, HW - 1), 0.014, randf_range(-HL + 1, HL - 1))
		var dir = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		for k in 7:
			var q = p + dir.rotated(Vector3.UP, randf_range(-0.8, 0.8)) * 0.35
			cracks.surface_add_vertex(p)
			cracks.surface_add_vertex(q)
			p = q
	cracks.surface_end()
	var c = part(self, cracks, Vector3.ZERO, Color("17181b"))
	c.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# taches d'huile et usure de la peinture
	for i in 40:
		var disc = cyl(0.5, 0.5, 0.004)
		var worn = i >= 14
		var pos = Vector3(randf_range(-HW + 1, HW - 1), 0.026, randf_range(-HL + 1, HL - 1))
		if worn:
			pos = Vector3(randf_range(-HW, HW), 0.027, [-HL + 6, 0.0, HL - 6][i % 3] + randf_range(-0.1, 0.1))
		var d = part(self, disc, pos, Color(0.21, 0.22, 0.24, 0.75) if worn else Color(0.04, 0.04, 0.05, 0.4))
		d.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		d.scale = Vector3(randf_range(0.2, 0.6), 1, randf_range(0.2, 0.5)) if worn else Vector3(randf_range(0.5, 1.8), 1, randf_range(0.4, 1.2))
	# drapeaux accroches au grillage
	var hang = [[-13.0, ["006233", "ffffff"]], [-4.0, ["1d3f9a", "ffffff", "d62828"]], [4.0, ["006233", "ffffff"]], [13.0, ["1d3f9a", "ffffff", "d62828"]]]
	for f in hang:
		var count = f[1].size()
		for k in count:
			var w = 2.1 / count
			box(self, Vector3(0.04, 1.0, w), Vector3(x + 0.08, 1.85, f[0] + 1.05 - w * (k + 0.5)), Color(f[1][k]))
		if count == 2:
			var ringm = TorusMesh.new()
			ringm.inner_radius = 0.2
			ringm.outer_radius = 0.29
			var r = part(self, ringm, Vector3(x + 0.12, 1.85, f[0]), Color("d21034"))
			r.rotation.z = PI / 2
	var title = Label3D.new()
	title.text = "WSFC  -  WORLD STREET FOOTBALL CHAMPIONSHIP"
	title.font_size = 96
	title.outline_size = 36
	title.outline_modulate = Color("111111")
	title.pixel_size = 0.005
	title.position = Vector3(x + 0.2, 2.65, 0)
	title.rotation.y = PI / 2
	add_child(title)

func quality_rect():
	return Rect2(hud.size.x - 340, 30, 310, 70)

func build_decor():
	for c in decor.get_children():
		c.free()
	var curb = box(decor, Vector3(0.4, 0.25, HL * 2), Vector3(HW, 0.12, 0), Color("8d8f94"))
	rough(curb.material_override, 0.6)
	for side in [-1]:
		var wall = box(decor, Vector3(0.4, 1.2, HL * 2), Vector3(side * HW, 0.6, 0), Color("b9b2a0") if stadium == 0 else Color("8d8f94"))
		rough(wall.material_override, 0.5)
		for k in 8:
			var h = 3.5 + (k * 3) % 5
			var x = side * 22.0
			var z = -HL + 2.5 + k * 5
			if stadium == 0:  # maisons blanches, volets bleus, toits de tuiles
				box(decor, Vector3(3, h, 4.4), Vector3(x, h / 2, z), Color("f5f1e6"))
				box(decor, Vector3(3.3, 0.3, 4.6), Vector3(x, h, z), Color("b5542f"))
			else:  # immeubles haussmanniens
				h += 2
				box(decor, Vector3(3, h, 4.6), Vector3(x, h / 2, z), Color("ddd0b3"))
				box(decor, Vector3(3.1, 1.0, 4.7), Vector3(x, h + 0.5, z), Color("56616e"))
			for y in range(1, int(h), 2):
				box(decor, Vector3(0.1, 0.9, 0.7), Vector3(x - side * 1.52, y + 0.4, z), Color("1f6fb2") if stadium == 0 else Color("3a3f46"))
	if stadium == 0:  # mer et minaret
		box(decor, Vector3(80, 0.1, 30), Vector3(0, -0.3, -45), Color("2a7fb8"))
		box(decor, Vector3(2, 12, 2), Vector3(-8, 6, -28), Color("f5f1e6"))
		box(decor, Vector3(1.2, 2.5, 1.2), Vector3(-8, 13, -28), Color("e9e4d8"))
	else:  # tour Eiffel et metro aerien
		for k in 9:
			var w = 6.0 * pow(0.75, k)
			box(decor, Vector3(w, 1.8, w), Vector3(7, 1 + k * 1.8, -40), Color("4a4038"))
		box(decor, Vector3(30, 0.8, 1.5), Vector3(0, 4, -25), Color("2f4a44"))
		for x in range(-12, 13, 6):
			box(decor, Vector3(0.5, 4, 0.5), Vector3(x, 2, -25), Color("2f4a44"))

func button_pos(i):
	var s = hud.size
	return [Vector2(s.x - 300, s.y - 90), Vector2(s.x - 110, s.y - 290), Vector2(s.x - 130, s.y - 110), Vector2(s.x - 440, s.y - 150), Vector2(s.x - 270, s.y - 240)][i]

func menu_rect(i):
	return Rect2(hud.size.x / 2 - 330 + i * 230, hud.size.y / 2, 200, 110)

func stadium_rect():
	return Rect2(hud.size.x / 2 - 220, hud.size.y / 2 + 150, 440, 90)

func team_rect():
	return Rect2(hud.size.x / 2 - 220, hud.size.y / 2 + 255, 440, 80)

func text(pos, t, size):
	var f = ThemeDB.fallback_font
	var w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	hud.draw_string(f, pos + Vector2(-w / 2, size * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("f2f2ea"))

func draw_hud():
	var chalk = Color(0.95, 0.95, 0.9, 0.8)
	var mid = hud.size.x / 2
	if showing:
		text(Vector2(mid * 0.5, 80), "ALGERIE", 56)
		text(Vector2(mid * 1.5, 80), "FRANCE", 56)
		text(Vector2(mid, hud.size.y - 40), "TOUCHEZ POUR REVENIR", 28)
		return
	if not playing:
		hud.draw_rect(Rect2(Vector2.ZERO, hud.size), Color(0.08, 0.15, 0.12, 0.85))
		text(Vector2(mid, 130), message, 64)
		text(Vector2(mid, 220), "ALGERIE  vs  FRANCE", 40)
		text(Vector2(160, hud.size.y - 25), "Joueurs : Meshy (CC BY 4.0)", 18)
		hud.draw_rect(stadium_rect(), chalk, false, 4)
		hud.draw_rect(team_rect(), chalk, false, 4)
		hud.draw_rect(quality_rect(), chalk, false, 4)
		text(quality_rect().get_center(), "QUALITE : " + Q_NAMES[quality], 28)
		text(team_rect().get_center(), "VOIR LES EQUIPES", 32)
		text(stadium_rect().get_center(), "STADE : " + ["ALGER", "PARIS"][stadium], 36)
		for i in 3:
			hud.draw_rect(menu_rect(i), chalk, false, 4)
			text(menu_rect(i).get_center(), str(3 + i) + " MIN", 36)
		return
	var sec = int(ceil(time_left))
	hud.draw_rect(Rect2(20, 20, 470, 70), Color(0.08, 0.08, 0.1, 0.85))
	hud.draw_rect(Rect2(130, 24, 120, 62), Color.WHITE)
	text(Vector2(75, 55), "ALG", 34)
	var f = ThemeDB.fallback_font
	hud.draw_string(f, Vector2(145, 68), "%d - %d" % [score[0], score[1]], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.BLACK)
	text(Vector2(305, 55), "FRA", 34)
	text(Vector2(420, 55), "%d:%02d" % [sec / 60, sec % 60], 34)
	if celeb_t > 0:
		text(Vector2(mid, 140), "BUT !", 72)
		if celeb_team == 0 and celeb_kind < 0:
			for k in 3:
				hud.draw_rect(menu_rect(k), chalk, false, 4)
				text(menu_rect(k).get_center(), CELEBS[0][k], 20)
		else:
			text(Vector2(mid, 220), CELEBS[celeb_team][celeb_kind], 36)
			if celeb_team == 0 and celeb_kind == 0:
				text(Vector2(mid, 280), "ONE, TWO, THREE, VIVA L'ALGERIE !", 30)
		return
	for k in 3:
		var usable = not used[0][k] and points[0] >= NEED[k]
		hud.draw_arc(power_pos(k), 60, 0, TAU, 40, Color("ffd23f") if usable else Color(1, 1, 1, 0.3), 8 if usable else 3)
		text(power_pos(k), POWERS[0][k], 20)
		text(power_pos(k) + Vector2(0, 30), "X" if used[0][k] else "%d/%d" % [min(points[0], NEED[k]), NEED[k]], 16)
	text(Vector2(75, 110), "%d FPS" % Engine.get_frames_per_second(), 20)
	if charge_id >= 0:
		hud.draw_arc(button_pos(1), 76, -PI / 2, -PI / 2 + TAU * charge, 48, Color(1.0, 1.0 - charge, 0.1), 12)
	var o = stick_origin if stick_id >= 0 else Vector2(180, hud.size.y - 180)
	hud.draw_arc(o, 100, 0, TAU, 48, chalk, 4)
	hud.draw_circle(o + stick * 100, 40, chalk)
	for i in 5:
		hud.draw_circle(button_pos(i), 66, Color(0, 0, 0, 0.35))
		hud.draw_arc(button_pos(i), 66, 0, TAU, 48, chalk, 4)
		text(button_pos(i), LABELS[i], 22)

func _input(e):
	if e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == charge_id:
				charge_id = -1
				if playing and celeb_t <= 0:
					if owner_p == human:
						action(1)
					else:
						buffered = 1
						buffer_t = 0.15
			if e.index == sprint_id:
				sprint_id = -1
			if e.index == stick_id:
				stick_id = -1
				stick = Vector2.ZERO
		elif showing:
			leave_showroom()
		elif not playing:
			if quality_rect().has_point(e.position):
				quality = (quality + 1) % 3
				apply_quality()
				return
			if team_rect().has_point(e.position):
				showroom()
				return
			if stadium_rect().has_point(e.position):
				stadium = 1 - stadium
				build_decor()
				build_ball()
			for i in 3:
				if menu_rect(i).has_point(e.position):
					start((3 + i) * 60)
		elif celeb_t > 0:
			for k in 3:
				if celeb_team == 0 and celeb_kind < 0 and menu_rect(k).has_point(e.position):
					celeb_kind = k
					celeb_t = 3.5
		elif e.position.x < hud.size.x * 0.4:
			stick_id = e.index
			stick_origin = e.position
		else:
			for i in 5:
				if e.position.distance_to(button_pos(i)) < 76:
					if i == 1:
						charge_id = e.index
						charge = 0.0
						continue
					if i == 0 and owner_p != human:
						buffered = 0
						buffer_t = 0.15
					if i == 2:
						sprint_id = e.index
					action(i)
			for k in 3:
				if e.position.distance_to(power_pos(k)) < 65:
					use_power(0, k)
	elif e is InputEventScreenDrag and e.index == stick_id:
		stick = ((e.position - stick_origin) / 100.0).limit_length(1.0)

func start(seconds):
	score = [0, 0]
	points = [0, 0]
	used = [[false, false, false], [false, false, false]]
	celeb_t = 0.0
	time_left = seconds
	playing = true
	kickoff(0)

func kickoff(team):
	for p in players:
		p.node.position = p.home
		for k in ["stun", "slow", "safe", "spin", "dash"]:
			p[k] = 0.0
		p.node.rotation = Vector3(0, 0 if p.team == 0 else PI, 0)
		p["v"] = Vector3.ZERO
		for l in p.limbs:
			l.rotation = Vector3.ZERO
	air = 0.0
	super_t = 0.0
	ball_vy = 0.0
	curl = 0.0
	charge_id = -1
	buffer_t = 0.0
	cam.rotation_degrees = Vector3(-30, 90, 0)
	ball.position = Vector3(0, 0.25, 0)
	vel = Vector3.ZERO
	owner_p = players[team * 5 + 4]
	owner_p.node.position = Vector3(0, 0, 0.6 if team == 0 else -0.6)
	human = players[4]

func kick(p, target, power):
	last_kicker = p
	p.kick = 0.25
	var dir = target - ball.position
	dir.y = 0
	vel = dir.normalized() * power
	owner_p = null
	cooldown = 0.25
	ball_vy = randf_range(2.0, 4.5) if power >= 23 else 0.0
	curl = randf_range(-0.35, 0.35) if power >= 23 else 0.0
	if power >= 23:
		shake = 0.18
	if power >= 26 and quality > 0:
		shock(Vector3(ball.position.x, 0.1, ball.position.z))

func mate(p):
	var best = null
	var best_score = -1e9
	var fwd = -p.node.global_transform.basis.z
	for q in players:
		if q.team != p.team or q == p or q.keeper:
			continue
		var d = q.node.position - p.node.position
		var s = fwd.dot(d.normalized()) * 10 - d.length() * 0.3
		if s > best_score:
			best = q
			best_score = s
	return best

func action(i):
	if human.stun > 0:
		return
	var has = owner_p == human
	if i == 0 and has:
		var q = mate(human)
		kick(human, q.node.position, 17.0)
		human = q
		points[0] += 1
	elif i == 1 and has:
		var aim = stick.y * GOAL * 0.9 if stick.length() > 0.25 else randf_range(-GOAL, GOAL) * 0.7
		aim += randf_range(-1.5, 1.5) * pow(charge, 3)
		kick(human, Vector3(aim, 0, -HL), lerp(20.0, 32.0, charge))
	elif i == 4 and has:
		var q = mate(human)
		kick(human, q.node.position + Vector3(0, 0, -4), 19.0)
		human = q
	elif i == 2 and has:
		human.node.position += -human.node.global_transform.basis.z * 2.2
		for q in players:
			if q.team == 1 and q.node.position.distance_to(human.node.position) < 3:
				points[0] += 1
				break
	elif i == 3 and not has:
		human.kick = 0.25
		if owner_p != null and owner_p.team == 1 and owner_p.safe <= 0 and human.node.position.distance_to(owner_p.node.position) < 2.2:
			owner_p.stun = 0.8
			owner_p = human
			points[0] += 2
		else:
			var near = human
			for q in players:
				if q.team == 0 and not q.keeper and q.node.position.distance_to(ball.position) < near.node.position.distance_to(ball.position):
					near = q
			human = near

func power_pos(k):
	return Vector2(hud.size.x - 390 + k * 150, 110)

func fx(pos, color, r, life):
	var n = part(self, sphere(r), pos, color)
	n.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	n.material_override.albedo_color.a = 0.45
	get_tree().create_timer(life).timeout.connect(n.queue_free)

func use_power(team, k):
	if used[team][k] or points[team] < NEED[k]:
		return
	var p = human
	if team == 1:
		if owner_p == null or owner_p.team != 1:
			return
		p = owner_p
	var has = owner_p == p
	if (k == 2 or (team == 1 and k == 1)) and not has:
		return
	used[team][k] = true
	var goal_z = -HL if team == 0 else HL
	var fwd = -p.node.global_transform.basis.z
	if team == 0 and k == 0:  # Souffle du Sirocco
		for q in players:
			if q.team != team and q.node.position.distance_to(p.node.position) < 8:
				q.slow = 4.0
		for j in 30:
			fx(p.node.position + Vector3(randf_range(-4, 4), randf_range(0, 2), randf_range(-4, 4)), Color("d9a55b"), 0.5, 1.5)
	elif k == 2:  # Tempete Touareg / Canon du Coq
		var side = -1 if randf() < 0.5 else 1
		kick(p, Vector3(side * GOAL * 0.8, 0, goal_z), 30.0 if team == 0 else 36.0)
		super_t = 1.2
		if team == 0:
			air = 1.0
	elif team == 1 and k == 1:  # Roulette de Paname
		p.safe = 5.0
		p.spin = 5.0
	else:  # Griffe du Fennec / Vitesse TGV
		p.zig = team == 0
		p.dir = fwd
		p.dash = 1.2 if p.zig else 2.0
		if p.zig:
			p.safe = 1.5

func celebrate(t):
	for q in players:
		q.dash = 0.0
		if q.team != t:
			clip(q, ["idle"])
	celeb_team = t
	celeb_kind = -1 if t == 0 else randi() % 3
	celeb_t = 3.0 if t == 0 else 3.5
	scorer = last_kicker if last_kicker != null and last_kicker.team == t else players[t * 5 + 4]
	points[t] += 3
	message = "BUT !"
	ball.position = Vector3(0, 0.2, -8 if t == 0 else 8)
	vel = Vector3.ZERO
	owner_p = null
	air = 0.0
	stick = Vector2.ZERO

func animate(dt):
	var z = -8.0 if celeb_team == 0 else 8.0
	var w = Time.get_ticks_msec() / 1000.0
	var beat = sin(w * 9)
	var i = 0
	for p in players:
		if p.team != celeb_team:
			continue
		p.body.rotation = Vector3.ZERO
		p.body.position.y = 0.95
		for k in 2:
			p.knees[k].rotation.x = -1.5 if celeb_kind == 1 and celeb_team == 1 and p == scorer else 0.0
			p.elbows[k].rotation.x = 0.6
		var n = p.node
		var pos = Vector3((i - 2) * 1.3, 0, z)
		var legs = [0.0, 0.0]
		var arms = [0.0, 0.0]
		var fwd = [0.0, 0.0]
		n.rotation = Vector3(0, -PI / 2, 0)
		match celeb_team * 3 + max(celeb_kind, 0):
			0:  # sauts, bras balances puis doigt au ciel
				pos.y = abs(beat) * 0.5
				arms = [2.0 + beat * 0.6, 2.0 - beat * 0.6] if celeb_t > 1.2 else [0.2, 3.0]
			1:  # frappes de pieds et cape
				legs = [max(beat, 0.0), max(-beat, 0.0)]
				arms = [1.3 + beat * 0.3, 1.3 + beat * 0.3]
			2:  # Alaoui : epaule contre epaule, mains, epaules
				pos.x = (i - 2) * 0.85
				pos.y = abs(sin(w * 14)) * 0.12
				fwd = [1.3 + beat * 0.3, 1.3 + beat * 0.3]
			3:  # Charo : ailes deployees
				arms = [1.6 + beat * 0.3, 1.6 + beat * 0.3]
				pos.z += 2.0 - celeb_t
			4:  # Cafe-creme : assis sur le ballon
				if p == scorer:
					pos = Vector3(0, -0.35, z)
					legs = [1.5, 1.5]
					fwd = [0.0, 1.8 + beat * 0.3]
				else:
					pos = Vector3((i - 2) * 1.5, 0, z - 1.5)
					arms = [2.6, 2.6]
			5:  # Synchro banlieue puis bras croises
				pos.x += beat * 0.25 * (1 if i % 2 == 0 else -1)
				fwd = [1.4 + beat * 0.5, 1.4 - beat * 0.5] if celeb_t > 1.2 else [1.2, 1.2]
		var moves = [["jump"], ["dance"], ["dance"], ["walk"], ["idle_talking", "idle"], ["dance"]][celeb_team * 3 + max(celeb_kind, 0)]
		if celeb_kind == 1 and celeb_team == 1 and p == scorer:
			moves = ["sitting_idle", "sitting"]
			pos.y = 0.0
		clip(p, moves)
		pos = Vector3(pos.z - z, pos.y, z - pos.x)
		n.position = n.position.lerp(pos, min(dt * 10, 1.0))
		for k in 2:
			p.limbs[k].rotation = Vector3(legs[k], 0, 0)
			p.limbs[k + 2].rotation = Vector3(fwd[k], 0, arms[k] * (-1 if k == 0 else 1))
		i += 1
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cam.position = cam.position.lerp(Vector3(7.0 + celeb_t * 1.5, 2.5 + celeb_t * 0.8, z + sin(celeb_t) * 4.0), min(4 * dt, 1.0))
	cam.look_at(Vector3(0, 1.2, z))

func move(p, dir, speed, dt):
	var n = p.node
	if p.slow > 0:
		speed *= 0.4
	p["v"] = p.get("v", Vector3.ZERO).move_toward(dir * speed, 40.0 * dt)
	n.position += p["v"] * dt
	if speed > 9 and quality > 0 and randf() < dt * 10:
		fx(n.position + Vector3(0, 0.1, 0), Color("b9ab95"), 0.18, 0.35)
	n.position.x = clamp(n.position.x, -HW + 0.6, HW - 0.6)
	n.position.z = clamp(n.position.z, -HL + 0.6, HL - 0.6)
	if dir.length() > 0.1:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.z), 12 * dt)
		p.phase += dt * speed * 2.2
	else:
		p.phase = 0.0
	pose(p, dir.length() > 0.1, dt)

func think(p, chaser, dt):
	var pos = p.node.position
	var goal_z = -HL if p.team == 0 else HL
	var target = p.home
	var speed = 5.0
	if p.keeper:
		target = Vector3(clamp(ball.position.x, -GOAL + 0.4, GOAL - 0.4), 0, p.home.z)
		if owner_p == p:
			kick(p, mate(p).node.position, 18.0)
	elif owner_p == p:
		target = Vector3(pos.x * 0.6, 0, goal_z)
		if abs(goal_z - pos.z) < 11 and randf() < dt * 2.5:
			kick(p, Vector3(randf_range(-GOAL, GOAL) * 1.2, 0, goal_z), 23.0)
	elif p == chaser:
		target = ball.position
		if owner_p != null and owner_p.team != p.team and owner_p.safe <= 0 and pos.distance_to(target) < 1.2 and randf() < dt * 1.2:
			owner_p = p
			cooldown = 0.6
			points[p.team] += 2
	else:
		target.z = clamp(p.home.z * 0.5 + ball.position.z * 0.6, -HL + 3, HL - 3)
	var d = target - pos
	d.y = 0
	move(p, d.normalized() if d.length() > 0.4 else Vector3.ZERO, speed, dt)

func _process(dt):
	hud.queue_redraw()
	animate_crowd()
	arrow.visible = playing and celeb_t <= 0
	arrow.position = human.node.position + Vector3(0, 2.7, 0)
	if not playing:
		return
	if celeb_t > 0:
		celeb_t -= dt
		if celeb_kind < 0 and celeb_t <= 0:
			celeb_kind = randi() % 3
			celeb_t = 3.5
		if celeb_kind >= 0:
			animate(dt)
		if celeb_t <= 0:
			kickoff(1 - celeb_team)
		return
	time_left -= dt
	super_t -= dt
	if charge_id >= 0:
		charge = min(charge + dt / 0.8, 1.0)
	buffer_t -= dt
	if buffer_t > 0 and owner_p == human:
		buffer_t = 0.0
		action(buffered)
	for k in 3:
		if randf() < dt * 0.3:
			use_power(1, k)
	cooldown -= dt
	if time_left <= 0:
		playing = false
		message = "%d - %d" % [score[0], score[1]]
		return
	var chasers = [null, null]
	for p in players:
		if p.keeper or (p == human):
			continue
		var c = chasers[p.team]
		if c == null or p.node.position.distance_to(ball.position) < c.node.position.distance_to(ball.position):
			chasers[p.team] = p
	for p in players:
		for k in ["stun", "slow", "safe", "spin"]:
			p[k] -= dt
		p.dash -= dt
		if p.stun > 0:
			continue
		if p.dash > 0:
			var side = Vector3(-p.dir.z, 0, p.dir.x) * (sin(p.dash * 14) if p.zig else 0.0)
			move(p, (p.dir + side).normalized(), 13.0, dt)
			fx(p.node.position + Vector3(0, 0.2, 0), Color("ff6a00") if p.zig else Color("2f7bff"), 0.25, 0.4)
		elif p == human:
			move(p, Vector3(stick.y, 0, -stick.x), 10.0 if sprint_id >= 0 else 7.0, dt)
		else:
			think(p, chasers[p.team], dt)
	if owner_p != null:
		ball.position = owner_p.node.position - owner_p.node.global_transform.basis.z * 0.7 + Vector3(0, 0.25, 0)
		vel = Vector3.ZERO
	else:
		ball.position += vel * dt
		vel *= pow(0.45 if ball.position.y < 0.35 else 0.85, dt)
		vel = vel.rotated(Vector3.UP, curl * dt)
		if abs(ball.position.x) > HW - 0.45:
			ball.position.x = sign(ball.position.x) * (HW - 0.45)
			vel.x = -vel.x
		if abs(ball.position.z) > HL:
			# poteaux et barre transversale
			var post = abs(abs(ball.position.x) - GOAL) < 0.25 and ball.position.y < 2.5
			var bar = abs(ball.position.x) < GOAL and abs(ball.position.y - 2.4) < 0.25
			if post or bar:
				shake = 0.15
			if abs(ball.position.x) < GOAL and ball.position.y < 2.3 and not post:
				var t = 0 if ball.position.z < 0 else 1
				score[t] += 1
				celebrate(t)
				return
			ball.position.z = sign(ball.position.z) * HL
			vel.z = -vel.z
		if cooldown <= 0 and ball.position.y < 1.5:
			for p in players:
				var reach = (0.5 if super_t > 0 else 1.3) if p.keeper else 0.9
				if p.stun <= 0 and Vector2(p.node.position.x - ball.position.x, p.node.position.z - ball.position.z).length() < reach:
					owner_p = p
					if p.team == 0 and not p.keeper:
						human = p
					break
	for p in players:
		if p.spin > 0:
			p.node.rotation.y += 14 * dt
	if owner_p == null:
		if air > 0:
			air -= dt
		if air > 0:
			ball.position.y = 0.2 + sin(clamp(1.0 - air, 0.0, 1.0) * PI) * 4.0
		else:
			ball_vy -= 9.8 * dt
			ball.position.y += ball_vy * dt
			if ball.position.y < 0.2:
				ball.position.y = 0.2
				ball_vy = -ball_vy * 0.55 if ball_vy < -1.5 else 0.0
		if super_t > 0:
			fx(ball.position, Color("0b8f4d") if last_kicker.team == 0 else Color("2f7bff"), 0.35, 0.3)
	else:
		air = 0.0
		super_t = 0.0
	ring.position = human.node.position + Vector3(0, 0.05, 0)
	if vel.length() > 0.2:
		ball.rotate(vel.normalized().cross(Vector3.DOWN).normalized(), vel.length() * dt / 0.2)
	# contacts entre joueurs
	for i in players.size():
		for j in range(i + 1, players.size()):
			var a = players[i].node
			var b = players[j].node
			var d = b.position - a.position
			d.y = 0
			if d.length() < 0.7 and d.length() > 0.01:
				var push = d.normalized() * (0.7 - d.length()) * 0.5
				a.position -= push
				b.position += push
	shake = move_toward(shake, 0.0, dt * 0.6)
	cam.h_offset = randf_range(-shake, shake)
	cam.v_offset = randf_range(-shake, shake)
	cam.position = cam.position.lerp(Vector3(22 + ball.position.x * 0.5, 13, clamp(ball.position.z, -HL + 11, HL - 11)), min(4 * dt, 1.0))
