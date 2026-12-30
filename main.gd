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
const LABELS = ["PASSE", "TIR", "DRIBBLE", "TACLE", "PROF."]
var stadium = 0  # 0 = Alger, 1 = Paris
var decor: Node3D
var ring: MeshInstance3D

func mat(c):
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	return m

func part(parent, mesh, pos, color):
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
	return m

# membre articulé : pivot en haut
func limb(parent, pos, r, h, color):
	var pivot = Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	part(pivot, capsule(r, h), Vector3(0, -h / 2, 0), color)
	return pivot

func make_player(team, i):
	var root = Node3D.new()
	add_child(root)
	var shirt = Color("14532d") if team == 0 else Color("14213d")
	var shorts = shirt
	if i == 0:
		shirt = Color("e8e8e8") if team == 0 else Color("222222")
	var skin = [Color("c68b62"), Color("8d5a3b"), Color("e0ac86")][(i + team) % 3]
	part(root, capsule(0.3, 0.8), Vector3(0, 1.25, 0), shirt)
	part(root, sphere(0.23), Vector3(0, 1.85, 0), skin)
	part(root, sphere(0.22), Vector3(0, 1.93, 0.05), Color("1b120c"))
	box(root, Vector3(0.52, 0.25, 0.32), Vector3(0, 0.9, 0), shorts)
	for z in [-0.29, 0.29]:
		box(root, Vector3(0.4, 0.12, 0.04), Vector3(0, 1.38, z), Color.WHITE)
		if team == 1:
			box(root, Vector3(0.4, 0.06, 0.045), Vector3(0, 1.29, z), Color("d62828"))
	var limbs = []
	for s in [-1, 1]:
		var leg = limb(root, Vector3(0.16 * s, 0.85, 0), 0.13, 0.8, shorts)
		box(leg, Vector3(0.2, 0.14, 0.36), Vector3(0, -0.78, -0.07), Color("111111"))
		limbs.append(leg)
	for s in [-1, 1]:
		limbs.append(limb(root, Vector3(0.39 * s, 1.55, 0), 0.09, 0.68, shirt))
	var homes = [Vector2(0, 18.5), Vector2(-6, 10), Vector2(6, 10), Vector2(-4, 3), Vector2(3, 2)]
	var d = 1.0 if team == 0 else -1.0
	var home = Vector3(homes[i].x, 0, homes[i].y * d)
	root.position = home
	players.append({"node": root, "team": team, "keeper": i == 0, "home": home, "limbs": limbs, "phase": 0.0, "stun": 0.0})

func _ready():
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("87b5d9")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	box(self, Vector3(HW * 2, 0.2, HL * 2), Vector3(0, -0.1, 0), Color("4a4d52"))
	for z in [-HL, 0.0, HL]:
		box(self, Vector3(HW * 2, 0.02, 0.15), Vector3(0, 0.01, z), Color.WHITE)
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
	ball = part(self, sphere(0.27), Vector3(0, 0.27, 0), Color.WHITE)
	build_ball()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.65
	torus.outer_radius = 0.8
	ring = part(self, torus, Vector3.ZERO, Color("3dffb0"))
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.position = Vector3(0, 11, 17)
	cam.rotation_degrees = Vector3(-35, 0, 0)
	human = players[4]
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	layer.add_child(hud)

func build_ball():
	for c in ball.get_children():
		c.free()
	ball.material_override = mat(Color("17171a") if stadium == 0 else Color.WHITE)
	if stadium == 0:  # noir a eclair orange
		var pts = [Vector3(0, .27, .03), Vector3(.07, .17, .2), Vector3(-.04, .06, .27), Vector3(.06, -.07, .26), Vector3(-.02, -.19, .19)]
		for p in pts:
			var n = part(ball, sphere(0.055), p, Color("ff6a00"))
			n.material_override.emission_enabled = true
			n.material_override.emission = Color("ff6a00")
	else:
		var dirs = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
		for k in 6:
			part(ball, sphere(0.11), dirs[k] * 0.18, Color("14213d") if k % 2 == 0 else Color("d62828"))

func build_decor():
	for c in decor.get_children():
		c.free()
	for side in [-1, 1]:
		box(decor, Vector3(0.4, 1.2, HL * 2), Vector3(side * HW, 0.6, 0), Color("e9e4d8") if stadium == 0 else Color("8d8f94"))
		for k in 8:
			var h = 3.5 + (k * 3) % 5
			var x = side * 16.0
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
	return [Vector2(s.x - 330, s.y - 110), Vector2(s.x - 120, s.y - 130), Vector2(s.x - 110, s.y - 320), Vector2(s.x - 300, s.y - 270), Vector2(s.x - 490, s.y - 130)][i]

func menu_rect(i):
	return Rect2(hud.size.x / 2 - 330 + i * 230, hud.size.y / 2, 200, 110)

func stadium_rect():
	return Rect2(hud.size.x / 2 - 220, hud.size.y / 2 + 150, 440, 90)

func text(pos, t, size):
	var f = ThemeDB.fallback_font
	var w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	hud.draw_string(f, pos + Vector2(-w / 2, size * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("f2f2ea"))

func draw_hud():
	var chalk = Color(0.95, 0.95, 0.9, 0.8)
	var mid = hud.size.x / 2
	if not playing:
		hud.draw_rect(Rect2(Vector2.ZERO, hud.size), Color(0.08, 0.15, 0.12, 0.85))
		text(Vector2(mid, 130), message, 64)
		text(Vector2(mid, 220), "ALGERIE  vs  FRANCE", 40)
		hud.draw_rect(stadium_rect(), chalk, false, 4)
		text(stadium_rect().get_center(), "STADE : " + ["ALGER", "PARIS"][stadium], 36)
		for i in 3:
			hud.draw_rect(menu_rect(i), chalk, false, 4)
			text(menu_rect(i).get_center(), str(3 + i) + " MIN", 36)
		return
	var sec = int(ceil(time_left))
	text(Vector2(mid, 40), "ALG %d - %d FRA   %d:%02d" % [score[0], score[1], sec / 60, sec % 60], 40)
	var o = stick_origin if stick_id >= 0 else Vector2(180, hud.size.y - 180)
	hud.draw_arc(o, 100, 0, TAU, 48, chalk, 4)
	hud.draw_circle(o + stick * 100, 40, chalk)
	for i in 5:
		hud.draw_arc(button_pos(i), 80, 0, TAU, 48, chalk, 4)
		text(button_pos(i), LABELS[i], 26)

func _input(e):
	if e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == stick_id:
				stick_id = -1
				stick = Vector2.ZERO
		elif not playing:
			if stadium_rect().has_point(e.position):
				stadium = 1 - stadium
				build_decor()
				build_ball()
			for i in 3:
				if menu_rect(i).has_point(e.position):
					start((3 + i) * 60)
		elif e.position.x < hud.size.x * 0.4:
			stick_id = e.index
			stick_origin = e.position
		else:
			for i in 5:
				if e.position.distance_to(button_pos(i)) < 90:
					action(i)
	elif e is InputEventScreenDrag and e.index == stick_id:
		stick = ((e.position - stick_origin) / 100.0).limit_length(1.0)

func start(seconds):
	score = [0, 0]
	time_left = seconds
	playing = true
	kickoff(0)

func kickoff(team):
	for p in players:
		p.node.position = p.home
		p.stun = 0.0
	ball.position = Vector3(0, 0.25, 0)
	vel = Vector3.ZERO
	owner_p = players[team * 5 + 4]
	owner_p.node.position = Vector3(0, 0, 0.6 if team == 0 else -0.6)
	human = players[4]

func kick(p, target, power):
	var dir = target - ball.position
	dir.y = 0
	vel = dir.normalized() * power
	owner_p = null
	cooldown = 0.25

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
	elif i == 1 and has:
		kick(human, Vector3(randf_range(-GOAL, GOAL) * 1.1, 0, -HL), 26.0)
	elif i == 4 and has:
		var q = mate(human)
		kick(human, q.node.position + Vector3(0, 0, -4), 19.0)
		human = q
	elif i == 2 and has:
		human.node.position += -human.node.global_transform.basis.z * 2.2
	elif i == 3 and not has:
		if owner_p != null and owner_p.team == 1 and human.node.position.distance_to(owner_p.node.position) < 2.2:
			owner_p.stun = 0.8
			owner_p = human
		else:
			var near = human
			for q in players:
				if q.team == 0 and not q.keeper and q.node.position.distance_to(ball.position) < near.node.position.distance_to(ball.position):
					near = q
			human = near

func move(p, dir, speed, dt):
	var n = p.node
	n.position += dir * speed * dt
	n.position.x = clamp(n.position.x, -HW + 0.6, HW - 0.6)
	n.position.z = clamp(n.position.z, -HL + 0.6, HL - 0.6)
	if dir.length() > 0.1:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.z), 12 * dt)
		p.phase += dt * speed * 2.2
	else:
		p.phase = 0.0
	var a = sin(p.phase) * 0.8
	for k in 4:
		p.limbs[k].rotation.x = a if k == 0 or k == 3 else -a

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
		if owner_p != null and owner_p.team != p.team and pos.distance_to(target) < 1.2 and randf() < dt * 1.2:
			owner_p = p
			cooldown = 0.6
	else:
		target.z = clamp(p.home.z * 0.5 + ball.position.z * 0.6, -HL + 3, HL - 3)
	var d = target - pos
	d.y = 0
	move(p, d.normalized() if d.length() > 0.4 else Vector3.ZERO, speed, dt)

func _process(dt):
	hud.queue_redraw()
	if not playing:
		return
	time_left -= dt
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
		p.stun -= dt
		if p.stun > 0:
			continue
		if p == human:
			move(p, Vector3(stick.x, 0, stick.y), 7.0, dt)
		else:
			think(p, chasers[p.team], dt)
	if owner_p != null:
		ball.position = owner_p.node.position - owner_p.node.global_transform.basis.z * 0.7 + Vector3(0, 0.25, 0)
		vel = Vector3.ZERO
	else:
		ball.position += vel * dt
		vel *= pow(0.45, dt)
		if abs(ball.position.x) > HW - 0.45:
			ball.position.x = sign(ball.position.x) * (HW - 0.45)
			vel.x = -vel.x
		if abs(ball.position.z) > HL:
			if abs(ball.position.x) < GOAL:
				var t = 0 if ball.position.z < 0 else 1
				score[t] += 1
				kickoff(1 - t)
				return
			ball.position.z = sign(ball.position.z) * HL
			vel.z = -vel.z
		if cooldown <= 0:
			for p in players:
				var reach = 1.3 if p.keeper else 0.9
				if p.stun <= 0 and Vector2(p.node.position.x - ball.position.x, p.node.position.z - ball.position.z).length() < reach:
					owner_p = p
					if p.team == 0 and not p.keeper:
						human = p
					break
	ring.position = human.node.position + Vector3(0, 0.05, 0)
	ball.rotate_x(-vel.length() * dt * 2)
	cam.position = cam.position.lerp(Vector3(ball.position.x * 0.5, 11, ball.position.z + 14), 4 * dt)
