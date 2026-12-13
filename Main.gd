extends Node3D
## SUPERNATURAL – Die Jagd
## 3D-Fan-Spiel für Sanny. Sam & Dean Winchester, Kampagne aus Staffel 1–3.
## Alles prozedural aufgebaut (Godot 4, Forward+).

const WORLD := 95.0

var rng := RandomNumberGenerator.new()
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.32
var cam_dist := 7.5
var state := "menu" # menu, play, pause, dead, win
var time := 0.0

# Brüder
var brothers := [] # [{name,node,hp,maxhp,parts,walk_phase}]
var active := 1 # 0=Sam, 1=Dean
var player_pos := Vector3(0, 0, 26)
var player_vel_y := 0.0
var on_ground := true
var dodge_t := 0.0
var dodge_dir := Vector3.ZERO
var hurt_cd := 0.0
var ammo := 6
var shells := 40
var reloading := 0.0
var shoot_cd := 0.0
var melee_cd := 0.0
var holy_cd := 0.0
var flashlight: SpotLight3D
var flash_on := true

# Impala
var impala: Node3D
var impala_pos := Vector3(-6.8, 0, 27.5)
var impala_yaw := 1.35
var impala_speed := 0.0
var driving := false
var headlights := []

# Welt
var obstacles := [] # [Vector3 center, Vector3 half]
var lamps := []
var flicker_t := 0.0
var devil_traps := []
var rain: GPUParticles3D

# Fall / Kampagne
var cases := []
var case_idx := 0
var unlocked := 0
var phase := 0 # 1=Spuren, 2=Kampf, 3=Ritual, 4=fertig
var clues := [] # [{pos,node,done,text}]
var clues_found := 0
var enemy = null # Dictionary oder null
var minions := []
var ritual_pos := Vector3.ZERO
var ritual_node: Node3D
var ritual_progress := 0.0
var marker: Node3D
var marker_label: Label3D
var title_t := 0.0

# Dialog
var dialog_queue := []
var dialog_t := 0.0

# Effekte
var effects := [] # [{node,t,life,grow}]
var tracers := []

# Audio
var players := {}
var emf_beep_t := 0.0
var emf_level := 0
var thunder_t := 18.0

# HUD
var hud := {}
var menu_root: Control
var pause_root: Control

func _ready() -> void:
	rng.randomize()
	load_save()
	build_cases()
	build_environment()
	build_world()
	build_brothers()
	build_impala()
	build_marker()
	build_audio()
	build_hud()
	build_menu()
	show_menu()
	var args := OS.get_cmdline_user_args()
	if "shot" in args:
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png("user://menu.png")
		start_game(0, 1)
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png("user://motel.png")
		# Kampfszene an der Brücke
		player_pos = Vector3(-70, 0, -40)
		cam_yaw = 0.0
		cam_pitch = -0.18
		phase = 2
		spawn_enemy()
		enemy.node.position = Vector3(-70, 0, -48)
		brothers[1].node.position = player_pos
		brothers[1].shoot_anim = 0.35
		await get_tree().create_timer(0.8).timeout
		get_viewport().get_texture().get_image().save_png("user://shot.png")
		print("SHOTS SAVED")
		get_tree().quit()
	if "autotest" in args:
		run_autotest()

# ---------------------------------------------------------------- Daten
func build_cases() -> void:
	# Orte: Brücke(-70,-60) Wald(-65,45) Friedhof(60,-55) Spukhaus(68,10)
	# Kirche(-55,-15) Kreuzung(0,-78) Lagerhaus(55,62) Motel(0,18) Diner(-28,30)
	cases = [
		{"season":1,"ep":"S01E01 · Pilot / Die Frau in Weiß","title":"Die Frau in Weiß",
		 "place":Vector3(-70,0,-52),"kind":"ghost","enemy":"Constance Welch","hp":90,"speed":3.4,"dmg":12,
		 "color":Color(0.92,0.95,1.0),"scale":1.0,"ritual":"Bring sie nach Hause – verbrenne ihre Überreste am Haus",
		 "intro":[["Dean","Jericho, Kalifornien. Männer verschwinden auf dieser Brücke, Sammy."],
		          ["Sam","Constance Welch. Sie hat ihre Kinder ertränkt und sich dann selbst umgebracht."],
		          ["Dean","Klassischer Rachegeist. EMF an, Salzflinte bereit. Fahren wir."]],
		 "clues":["Schwefelgeruch und eiskalte Luft an der Brücke.","Ein Foto: Constance mit ihren Kindern vor dem alten Haus.","Die EMF-Anzeige schlägt aus – sie ist noch hier."],
		 "weak":"Salz schwächt sie. Schwäche sie, dann verbrenne ihre Überreste.",
		 "outro":[["Sam","Sie ist zu Hause. Es ist vorbei."],["Dean","Gut. Nächster Fall. Und Sammy – schön, dass du wieder dabei bist."]]},
		{"season":1,"ep":"S01E02 · Wendigo","title":"Wendigo",
		 "place":Vector3(-65,0,45),"kind":"wendigo","enemy":"Wendigo","hp":130,"speed":5.2,"dmg":16,
		 "color":Color(0.55,0.5,0.42),"scale":1.35,"ritual":"Zünde die Leuchtfackel – Feuer ist seine Schwäche",
		 "intro":[["Sam","Blackwater Ridge. Wanderer verschwinden, und etwas imitiert ihre Stimmen."],
		          ["Dean","Wendigo. Schnell, hungrig und fast nicht zu töten. Außer mit Feuer."],
		          ["Sam","Dann bleiben wir zusammen. Niemand geht allein in den Wald."]],
		 "clues":["Kratzspuren, drei Meter hoch an den Bäumen.","Ein zerrissener Rucksack. Kein Blut – er lagert seine Beute.","Es ruft mit der Stimme eines Vermissten. Nicht antworten!"],
		 "weak":"Salz bremst ihn. Schwäche ihn, dann setz ihn mit der Fackel in Brand.",
		 "outro":[["Dean","Gebrutzelt. Ich hasse Wendigos."],["Sam","Du hast ihn mit einer Leuchtfackel erledigt. Respekt."]]},
		{"season":1,"ep":"S01E22 · Teufelsfalle","title":"Teufelsfalle – Meg",
		 "place":Vector3(-55,0,-15),"kind":"demon","enemy":"Meg (Dämonin)","hp":150,"speed":4.2,"dmg":18,
		 "color":Color(0.15,0.1,0.18),"scale":1.0,"ritual":"Sprich den Exorzismus zu Ende – Rituale, Sam!",
		 "intro":[["Sam","Meg hat Dad. Und sie weiß, dass wir kommen."],
		          ["Dean","Dann bekommt sie eine Teufelsfalle und einen Exorzismus."],
		          ["Sam","Weihwasser bereit halten. Sie ist stark."]],
		 "clues":["Schwefel an der Kirchentür. Dämon.","Die Teufelsfalle unter dem Teppich ist bereit.","Sie beobachtet uns. Schwarze Augen."],
		 "weak":"Weihwasser (Q) lähmt sie, Salz verletzt sie. Dann: Exorzismus.",
		 "outro":[["Meg","Ihr werdet alle sterben…"],["Dean","Ja, ja. Grüß Azazel von uns."]]},
		{"season":2,"ep":"S02E02 · Alle lieben einen Clown","title":"Der Rakshasa-Clown",
		 "place":Vector3(68,0,10),"kind":"clown","enemy":"Rakshasa","hp":140,"speed":4.6,"dmg":17,
		 "color":Color(0.85,0.75,0.2),"scale":1.05,"ritual":"Stich mit dem Messingdolch zu, während er geschwächt ist",
		 "intro":[["Dean","Ein Clown, Sam. Von allen Dingen ein Clown."],
		          ["Sam","Rakshasa. Er kommt nur herein, wenn man ihn einlädt. Kinder laden ihn ein."],
		          ["Dean","Messing tötet ihn. Und ich hasse Clowns."]],
		 "clues":["Kinderzeichnungen: ein Clown vor dem Fenster.","Keine Einbruchspuren – er wurde hereingebeten.","EMF-Ausschlag im Kinderzimmer."],
		 "weak":"Salz und Eisen (F) schwächen ihn. Dann der Messingdolch.",
		 "outro":[["Dean","Nie wieder Zirkus."],["Sam","Du hast Angst vor Clowns, Dean."],["Dean","Halt die Klappe, Sam."]]},
		{"season":2,"ep":"S02E08 · Kreuzungs-Blues","title":"Der Kreuzungsdämon",
		 "place":Vector3(0,0,-78),"kind":"hellhound","enemy":"Höllenhund","hp":170,"speed":5.6,"dmg":20,
		 "color":Color(0.25,0.05,0.05),"scale":1.15,"ritual":"Salzlinie schließen und den Pakt brechen",
		 "intro":[["Sam","Hier werden Seelen gegen zehn Jahre Leben getauscht."],
		          ["Dean","Und wenn die Zeit um ist, kommen die Höllenhunde."],
		          ["Sam","Man hört sie, bevor man sie sieht. Hörst du das?"]],
		 "clues":["Vergrabene Kiste an der Kreuzung: Foto, Knochen, Friedhofserde.","Kratzspuren im Asphalt. Groß. Sehr groß.","Es riecht nach Schwefel und nassem Hund."] ,
		 "weak":"Salz verletzt ihn, auch wenn du ihn kaum siehst. Achte auf die roten Augen!",
		 "outro":[["Dean","Kein Pakt. Nicht heute."],["Sam","Wir finden einen anderen Weg, Dean. Versprochen."]]},
		{"season":2,"ep":"S02E21/22 · Cold Oak / Azazel","title":"Azazel – Der gelbäugige Dämon",
		 "place":Vector3(60,0,-55),"kind":"azazel","enemy":"Azazel","hp":220,"speed":4.4,"dmg":24,
		 "color":Color(0.2,0.15,0.1),"scale":1.08,"ritual":"Der Colt! Ein Schuss ins Herz – für Mom, für Jess, für Dad",
		 "intro":[["Sam","Cold Oak. Hier hat er uns alle zusammengebracht. Die besonderen Kinder."],
		          ["Dean","Azazel. Er hat Mom getötet. Er hat Jess getötet. Heute endet das."],
		          ["Sam","Für Dad."]],
		 "clues":["Die Teufelsfalle auf dem Friedhof ist gebrochen.","Gelbe Augen in der Dunkelheit zwischen den Gräbern.","Der Colt hat noch eine Kugel. Eine."] ,
		 "weak":"Alles, was du hast: Salz, Eisen, Weihwasser. Schwäche ihn für den Colt-Schuss.",
		 "outro":[["Dean","Das war für Mom."],["Sam","Es ist vorbei. …Dean? Was hast du getan, um mich zurückzuholen?"]]},
		{"season":3,"ep":"S03E01 · Die glorreichen Sieben","title":"Die sieben Todsünden",
		 "place":Vector3(55,0,62),"kind":"sin","enemy":"Zorn (Todsünde)","hp":200,"speed":4.8,"dmg":22,
		 "color":Color(0.45,0.08,0.08),"scale":1.1,"ritual":"Exorzismus – schick sie zurück in die Hölle",
		 "intro":[["Sam","Das Teufelstor war offen. Hunderte Dämonen sind raus."],
		          ["Dean","Und sieben davon sind die Todsünden. Großartig."],
		          ["Sam","Ein Jahr, Dean. Wir nutzen es. Wir kämpfen."]],
		 "clues":["Schwefel und verdrehte Leichen im Lagerhaus.","Sie sind zu siebt. Wir nehmen uns Zorn vor.","Die Teufelsfalle ist gemalt. Jetzt der Köder: wir."] ,
		 "weak":"Weihwasser (Q) und Salz. Dann der Exorzismus, bevor er dich zerreißt.",
		 "outro":[["Dean","Sieben Sünden, einer erledigt. Läuft doch."],["Sam","Noch 364 Tage. Wir finden einen Ausweg."]]},
		{"season":3,"ep":"S03E07 · Frisches Blut","title":"Vampire – Gordon Walker",
		 "place":Vector3(-28,0,30),"kind":"vampire","enemy":"Gordon Walker (Vampir)","hp":210,"speed":5.4,"dmg":23,
		 "color":Color(0.3,0.28,0.32),"scale":1.05,"ritual":"Kopf ab. Mit dem Eisen (F) den letzten Schlag setzen",
		 "intro":[["Sam","Gordon wurde verwandelt. Er jagt jetzt mich."],
		          ["Dean","Dann jagen wir ihn zuerst. Silber und Enthauptung, wie immer."],
		          ["Sam","Er war ein Jäger, Dean."],["Dean","Jetzt ist er ein Monster."]],
		 "clues":["Ausgesaugte Opfer hinter dem Diner.","Gordon kennt alle unsere Tricks. Vorsicht.","Er wartet. Er will Sam allein."] ,
		 "weak":"Er ist schnell. Salz bremst ihn, Eisen (F) trifft hart.",
		 "outro":[["Sam","Es ist vorbei."],["Dean","Komm. Kuchen im Diner. Du zahlst."]]},
		{"season":3,"ep":"S03E16 · Kein Ausweg für die Bösen","title":"Lilith – Die letzte Nacht",
		 "place":Vector3(68,0,10),"kind":"lilith","enemy":"Lilith","hp":260,"speed":4.6,"dmg":26,
		 "color":Color(0.9,0.88,0.85),"scale":0.82,"ritual":"Halte die Höllenhunde auf – rette Dean!",
		 "intro":[["Dean","Mitternacht, Sammy. Mein Pakt läuft aus."],
		          ["Sam","Wir töten Lilith, dann ist der Pakt gebrochen. Das muss funktionieren."],
		          ["Dean","Falls nicht… pass auf dich auf. Und auf Baby."]],
		 "clues":["Weiße Augen. Lilith ist hier.","Die Höllenhunde kratzen an der Tür.","Salzlinien an jedem Eingang. Bereit."] ,
		 "weak":"Alles auf einmal: Salz, Eisen, Weihwasser. Gib nicht auf!",
		 "outro":[["Sam","Dean? DEAN!"],["Dean","…Sieh mich nicht so an, Sammy. Wir sind noch nicht fertig. (Fortsetzung folgt…)"]]},
	]

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.save("user://save.cfg")

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK:
		unlocked = int(cfg.get_value("progress", "unlocked", 0))

# ---------------------------------------------------------------- Helfer
func mat(c: Color, rough := 0.85, metal := 0.0, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emission
	return m

func tex_mat(path: String, tint: Color, uv_scale := 6.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t = load(path)
	if t:
		m.albedo_texture = t
	m.albedo_color = tint
	m.roughness = 0.95
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.set("texture_repeat", 1)
	return m

func add_box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi

func add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = 12
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func add_sphere(parent: Node3D, pos: Vector3, r: float, material: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

func add_label3d(parent: Node3D, pos: Vector3, text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	parent.add_child(l)
	return l

func add_obstacle(center: Vector3, half: Vector3) -> void:
	obstacles.append([center, half])

func resolve_obstacles(p: Vector3, radius: float) -> Vector3:
	for o in obstacles:
		var c: Vector3 = o[0]
		var h: Vector3 = o[1]
		var dx := p.x - c.x
		var dz := p.z - c.z
		if abs(dx) < h.x + radius and abs(dz) < h.z + radius:
			var push_x: float = h.x + radius - abs(dx)
			var push_z: float = h.z + radius - abs(dz)
			if push_x < push_z:
				p.x = c.x + sign(dx if dx != 0 else 1.0) * (h.x + radius)
			else:
				p.z = c.z + sign(dz if dz != 0 else 1.0) * (h.z + radius)
	p.x = clamp(p.x, -WORLD, WORLD)
	p.z = clamp(p.z, -WORLD, WORLD)
	return p

# ---------------------------------------------------------------- Umgebung & Welt
func build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.012, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.42, 0.62)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.08, 0.16)
	env.fog_density = 0.0085
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	we.environment = env
	add_child(we)
	# Mondlicht
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.68, 0.95)
	moon.light_energy = 0.85
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-52, -35, 0)
	add_child(moon)
	add_sphere(self, Vector3(-90, 78, -140), 7.0, mat(Color(0.9, 0.94, 1.0), 1, 0, 2.2))
	add_sphere(self, Vector3(-90, 78, -139), 10.5, mat(Color(0.5, 0.65, 1.0, 0.16), 1, 0, 0.8))
	# Sterne
	var star_mat := mat(Color(0.9, 0.95, 1.0), 1, 0, 1.6)
	for i in 260:
		var a := rng.randf_range(0, TAU)
		var e := rng.randf_range(0.25, 1.35)
		var p := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 260.0
		add_sphere(self, p, rng.randf_range(0.25, 0.6), star_mat)
	# Regen
	rain = GPUParticles3D.new()
	rain.amount = 900
	rain.lifetime = 0.9
	rain.position = Vector3(0, 22, 0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.12, -1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3.ZERO
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(45, 1, 45)
	rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.55, 0.012)
	drop.material = mat(Color(0.65, 0.8, 1.0, 0.4), 0.2, 0, 0.4)
	rain.draw_pass_1 = drop
	add_child(rain)
	# Kamera
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 600.0
	add_child(cam)

func build_world() -> void:
	# Boden
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(WORLD * 2.4, WORLD * 2.4)
	gm.material = tex_mat("res://assets/forest_ground_04.jpg", Color(0.5, 0.58, 0.46), 46.0)
	ground.mesh = gm
	add_child(ground)
	# Straßen (Kreuz + Ring)
	var road_mat := tex_mat("res://assets/grey_stone_path.jpg", Color(0.16, 0.17, 0.2), 30.0)
	for spec in [[Vector3(0, 0.03, 0), Vector3(9, 0.06, WORLD * 2)],
			[Vector3(0, 0.03, 0), Vector3(WORLD * 2, 0.06, 9)],
			[Vector3(-45, 0.03, 0), Vector3(7, 0.06, WORLD * 2)],
			[Vector3(45, 0.03, 0), Vector3(7, 0.06, WORLD * 2)]]:
		add_box(self, spec[0], spec[1], road_mat)
	# Mittelstreifen
	var stripe := mat(Color(0.85, 0.75, 0.4), 0.9, 0, 0.25)
	for i in range(-12, 13):
		add_box(self, Vector3(0, 0.08, i * 7.5), Vector3(0.28, 0.02, 2.6), stripe)
		add_box(self, Vector3(i * 7.5, 0.08, 0), Vector3(2.6, 0.02, 0.28), stripe)
	# Fluss + Brücke (Nordwest)
	add_box(self, Vector3(-70, 0.05, -70), Vector3(70, 0.1, 26), mat(Color(0.03, 0.1, 0.22), 0.15, 0.4, 0.35))
	var bridge_mat := tex_mat("res://assets/brown_planks_03.jpg", Color(0.5, 0.42, 0.34), 5.0)
	add_box(self, Vector3(-70, 0.55, -60), Vector3(7, 0.5, 34), bridge_mat)
	for side in [-3.4, 3.4]:
		add_box(self, Vector3(-70 + side, 1.5, -60), Vector3(0.25, 0.25, 34), mat(Color(0.25, 0.2, 0.16)))
		for i in range(-4, 5):
			add_box(self, Vector3(-70 + side, 1.0, -60 + i * 4), Vector3(0.22, 1.1, 0.22), mat(Color(0.25, 0.2, 0.16)))
	add_label3d(self, Vector3(-70, 5.5, -46), "CENTENNIAL BRIDGE", 64, Color(0.75, 0.85, 1.0))
	build_motel()
	build_diner()
	build_church()
	build_haunted_house()
	build_cemetery()
	build_warehouse()
	build_crossroads()
	build_forest()
	build_lamps()
	for spec in [[Vector3(-70, 4.5, -46), Color(0.7, 0.82, 1.0)], [Vector3(60, 5, -48), Color(0.75, 0.85, 1.0)],
			[Vector3(68, 5, 14), Color(0.8, 0.85, 1.0)], [Vector3(0, 4, -72), Color(1.0, 0.45, 0.3)],
			[Vector3(55, 6, 58), Color(1.0, 0.8, 0.55)], [Vector3(-55, 6, -10), Color(0.7, 0.8, 1.0)]]:
		var ol := OmniLight3D.new()
		ol.position = spec[0]
		ol.light_color = spec[1]
		ol.light_energy = 1.35
		ol.omni_range = 24.0
		add_child(ol)
	# Ortsschilder
	add_label3d(self, Vector3(0, 6, 92), "WELCOME TO NOWHERE · POP. 666", 72, Color(0.9, 0.85, 0.7))
	add_box(self, Vector3(-4, 2.2, 92), Vector3(0.3, 4.4, 0.3), mat(Color(0.3, 0.25, 0.2)))
	add_box(self, Vector3(4, 2.2, 92), Vector3(0.3, 4.4, 0.3), mat(Color(0.3, 0.25, 0.2)))
	add_box(self, Vector3(0, 4.6, 92), Vector3(11, 2.0, 0.25), mat(Color(0.1, 0.22, 0.16)))

func building(pos: Vector3, size: Vector3, wall: Material, roof_color: Color, sign := "", sign_color := Color(1, 0.4, 0.6)) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	add_child(b)
	add_box(b, Vector3(0, size.y / 2, 0), size, wall)
	# Satteldach aus zwei schrägen Platten
	var roof_mat := tex_mat("res://assets/clay_roof_tiles_02.jpg", roof_color, 4.0)
	for s in [-1, 1]:
		var r := add_box(b, Vector3(0, size.y + size.x * 0.14, s * size.z * 0.26), Vector3(size.x + 1.2, 0.25, size.z * 0.62), roof_mat)
		r.rotation.x = s * 0.62
	# Fenster (einige leuchten)
	var win_lit := mat(Color(0.98, 0.72, 0.38), 0.4, 0, 0.85)
	var win_dark := mat(Color(0.05, 0.08, 0.14), 0.2, 0.5)
	var cols := maxi(2, int(size.x / 3.2))
	for i in cols:
		for f in maxi(1, int(size.y / 3.4)):
			var lit := rng.randf() < 0.45
			add_box(b, Vector3(-size.x / 2 + (i + 0.5) * size.x / cols, 1.8 + f * 3.2, size.z / 2 + 0.06),
				Vector3(1.1, 1.5, 0.1), win_lit if lit else win_dark)
	add_box(b, Vector3(0, 1.25, size.z / 2 + 0.08), Vector3(1.3, 2.5, 0.14), mat(Color(0.16, 0.1, 0.07)))
	if sign != "":
		add_label3d(b, Vector3(0, size.y + 1.6, size.z / 2 + 1.2), sign, 110, sign_color)
	add_obstacle(pos, Vector3(size.x / 2, 0, size.z / 2))
	return b

func build_motel() -> void:
	var wall := tex_mat("res://assets/clay_plaster.jpg", Color(0.82, 0.74, 0.62), 3.0)
	building(Vector3(-14, 0, 14), Vector3(24, 6.5, 8), wall, Color(0.4, 0.2, 0.16), "★ MOTEL ★", Color(1.0, 0.25, 0.55))
	building(Vector3(16, 0, 14), Vector3(16, 6.5, 8), wall, Color(0.4, 0.2, 0.16), "VACANCY", Color(0.4, 0.9, 1.0))
	# Parkplatz
	add_box(self, Vector3(0, 0.04, 26), Vector3(46, 0.07, 14), tex_mat("res://assets/cobblestone_floor_08.jpg", Color(0.24, 0.25, 0.28), 20.0))

func build_diner() -> void:
	var wall := tex_mat("res://assets/clay_plaster.jpg", Color(0.75, 0.72, 0.66), 3.0)
	building(Vector3(-28, 0, 38), Vector3(18, 5, 9), wall, Color(0.65, 0.15, 0.15), "DINER · PIE", Color(1.0, 0.75, 0.3))
	add_label3d(self, Vector3(-28, 2.2, 43.2), "Deans Kuchenparadies", 48, Color(1.0, 0.85, 0.6))

func build_church() -> void:
	var wall := tex_mat("res://assets/mossy_rock.jpg", Color(0.55, 0.55, 0.58), 3.0)
	var b := building(Vector3(-55, 0, -22), Vector3(14, 8, 18), wall, Color(0.22, 0.22, 0.3), "", Color.WHITE)
	# Turm + Kreuz
	add_box(b, Vector3(0, 8, 7), Vector3(4.5, 9, 4.5), wall)
	add_cyl(b, Vector3(0, 15.2, 7), 0.1, 3.4, 5.0, mat(Color(0.15, 0.15, 0.22)))
	var cross_mat := mat(Color(0.9, 0.85, 0.6), 0.4, 0.6, 0.9)
	add_box(b, Vector3(0, 19.2, 7), Vector3(0.28, 3.2, 0.28), cross_mat)
	add_box(b, Vector3(0, 19.7, 7), Vector3(1.9, 0.28, 0.28), cross_mat)
	# Buntglas
	for i in 3:
		add_box(b, Vector3(-4 + i * 4, 4.6, 9.08), Vector3(1.7, 4.4, 0.1),
			mat(Color(0.35 + i * 0.2, 0.25, 0.85 - i * 0.25), 0.3, 0, 1.3))
	add_label3d(self, Vector3(-55, 7.5, -11), "ST. MARY'S CHURCH", 64, Color(0.8, 0.85, 1.0))
	make_devil_trap(Vector3(-55, 0.09, -8), 3.4)

func build_haunted_house() -> void:
	var wall := tex_mat("res://assets/brown_planks_03.jpg", Color(0.34, 0.3, 0.3), 4.0)
	building(Vector3(68, 0, 2), Vector3(15, 10, 12), wall, Color(0.16, 0.14, 0.18), "", Color.WHITE)
	add_box(self, Vector3(68, 13.5, 2), Vector3(5, 6, 5), wall)
	add_cyl(self, Vector3(68, 18.6, 2), 0.1, 4.2, 4.4, mat(Color(0.1, 0.1, 0.14)))
	add_label3d(self, Vector3(68, 6.5, 10.5), "DAS ALTE HAUS", 64, Color(0.75, 0.8, 0.95))
	# toter Baum davor
	make_tree(Vector3(58, 0, 14), 1.3, true)
	make_tree(Vector3(78, 0, 14), 1.1, true)

func build_cemetery() -> void:
	add_box(self, Vector3(60, 0.05, -55), Vector3(38, 0.1, 30), tex_mat("res://assets/dirt_floor.jpg", Color(0.3, 0.32, 0.26), 14.0))
	var stone := tex_mat("res://assets/mossy_rock.jpg", Color(0.6, 0.62, 0.6), 1.5)
	for i in 46:
		var p := Vector3(60 + rng.randf_range(-17, 17), 0, -55 + rng.randf_range(-13, 13))
		if p.distance_to(Vector3(60, 0, -55)) < 4.5:
			continue
		var g := add_box(self, p + Vector3(0, 0.65, 0), Vector3(0.85, 1.3, 0.18), stone, rng.randf_range(-0.3, 0.3))
		g.rotation.z = rng.randf_range(-0.12, 0.12)
		add_obstacle(p, Vector3(0.5, 0, 0.3))
	# Zaun + Tor
	var iron := mat(Color(0.08, 0.08, 0.1), 0.5, 0.7)
	for x in range(-18, 19, 2):
		if abs(x) > 3:
			add_box(self, Vector3(60 + x, 1.0, -39.5), Vector3(0.12, 2.0, 0.12), iron)
	add_box(self, Vector3(60, 1.85, -39.5), Vector3(38, 0.14, 0.14), iron)
	add_label3d(self, Vector3(60, 4.6, -39), "COLD OAK CEMETERY", 72, Color(0.8, 0.85, 0.9))
	# Mausoleum
	building(Vector3(74, 0, -64), Vector3(8, 5.5, 7), stone, Color(0.2, 0.2, 0.24), "", Color.WHITE)
	make_devil_trap(Vector3(60, 0.12, -55), 4.2)

func build_warehouse() -> void:
	var wall := tex_mat("res://assets/brown_planks_03.jpg", Color(0.42, 0.36, 0.3), 5.0)
	building(Vector3(55, 0, 70), Vector3(26, 9, 14), wall, Color(0.3, 0.3, 0.34), "WAREHOUSE 13", Color(0.85, 0.8, 0.7))
	for i in 9:
		var p := Vector3(55 + rng.randf_range(-16, 16), 0.6, 58 + rng.randf_range(-3, 3))
		add_box(self, p, Vector3(1.2, 1.2, 1.2), tex_mat("res://assets/brown_planks_03.jpg", Color(0.55, 0.45, 0.33), 1.0), rng.randf())
		add_obstacle(p, Vector3(0.7, 0, 0.7))

func build_crossroads() -> void:
	add_box(self, Vector3(0, 0.04, -78), Vector3(26, 0.07, 26), tex_mat("res://assets/dirt_floor.jpg", Color(0.36, 0.3, 0.24), 8.0))
	make_devil_trap(Vector3(0, 0.1, -78), 4.6)
	# Wegweiser
	add_box(self, Vector3(6, 1.6, -72), Vector3(0.22, 3.2, 0.22), mat(Color(0.3, 0.24, 0.18)))
	add_box(self, Vector3(6, 2.9, -72), Vector3(3.4, 0.55, 0.12), mat(Color(0.42, 0.34, 0.24)), 0.4)
	add_label3d(self, Vector3(6, 4.2, -72), "KREUZUNG", 64, Color(0.95, 0.85, 0.65))
	for i in 7:
		make_tree(Vector3(rng.randf_range(-20, 20), 0, -88 + rng.randf_range(-4, 4)), rng.randf_range(0.9, 1.4), rng.randf() < 0.4)

func make_devil_trap(pos: Vector3, r: float) -> void:
	var trap := Node3D.new()
	trap.position = pos
	add_child(trap)
	var glow := mat(Color(1.0, 0.16, 0.1), 0.6, 0, 1.5)
	# Kreis als flacher Torus
	var torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.14
	tm.outer_radius = r
	tm.rings = 48
	tm.ring_segments = 6
	tm.material = glow
	torus.mesh = tm
	trap.add_child(torus)
	# Pentagramm-Linien
	var pts := []
	for i in 5:
		var a := -PI / 2 + i * TAU / 5.0
		pts.append(Vector3(cos(a) * r, 0, sin(a) * r))
	for i in 5:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 2) % 5]
		var mid := (a + b) / 2.0
		var length := a.distance_to(b)
		var line := add_box(trap, mid, Vector3(length, 0.05, 0.16), glow)
		line.rotation.y = -atan2(b.z - a.z, b.x - a.x)
	devil_traps.append(trap)

func make_tree(pos: Vector3, s := 1.0, dead := false) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * s
	t.rotation.y = rng.randf_range(0, TAU)
	add_child(t)
	var bark := tex_mat("res://assets/bark_brown_02.jpg", Color(0.4, 0.32, 0.26), 2.0)
	add_cyl(t, Vector3(0, 2.2, 0), 0.22, 0.42, 4.4, bark)
	if dead:
		for i in 5:
			var br := add_cyl(t, Vector3(rng.randf_range(-1, 1), 4.4 + rng.randf_range(0, 1.6), rng.randf_range(-1, 1)),
				0.03, 0.1, 2.6, bark)
			br.rotation.z = rng.randf_range(0.7, 1.3) * (1 if i % 2 else -1)
			br.rotation.y = rng.randf_range(0, TAU)
	else:
		var leaf := tex_mat("res://assets/forest_leaves_03.jpg", Color(0.16, 0.3, 0.16), 3.0)
		add_cyl(t, Vector3(0, 5.6, 0), 0.1, 2.3, 4.6, leaf)
		add_cyl(t, Vector3(0, 7.8, 0), 0.05, 1.6, 3.6, leaf)
	add_obstacle(pos, Vector3(0.55 * s, 0, 0.55 * s))

func build_forest() -> void:
	# Wald im Westen (Wendigo) + verstreute Bäume
	for i in 90:
		var p := Vector3(-65 + rng.randf_range(-26, 26), 0, 45 + rng.randf_range(-30, 34))
		if p.distance_to(Vector3(-65, 0, 45)) < 7.0:
			continue
		make_tree(p, rng.randf_range(0.9, 1.6), rng.randf() < 0.25)
	for i in 70:
		var p := Vector3(rng.randf_range(-WORLD, WORLD), 0, rng.randf_range(-WORLD, WORLD))
		if abs(p.x) < 9 or abs(p.z) < 9 or p.distance_to(Vector3(0, 0, 22)) < 26:
			continue
		make_tree(p, rng.randf_range(0.8, 1.4), rng.randf() < 0.2)
	# Lagerfeuer im Wald
	var fire_pos := Vector3(-65, 0, 45)
	for i in 8:
		var a := i * TAU / 8.0
		add_sphere(self, fire_pos + Vector3(cos(a) * 1.1, 0.25, sin(a) * 1.1), 0.32,
			tex_mat("res://assets/mossy_rock.jpg", Color(0.5, 0.5, 0.5), 1.0))
	var fl := OmniLight3D.new()
	fl.position = fire_pos + Vector3(0, 1.2, 0)
	fl.light_color = Color(1.0, 0.55, 0.2)
	fl.light_energy = 2.2
	fl.omni_range = 13.0
	add_child(fl)
	lamps.append({"light": fl, "base": 2.2, "fire": true})
	add_cyl(self, fire_pos + Vector3(0, 0.55, 0), 0.05, 0.55, 1.1, mat(Color(1.0, 0.5, 0.1, 0.85), 0.5, 0, 2.4))
	add_label3d(self, fire_pos + Vector3(0, 4.5, 0), "BLACKWATER RIDGE", 64, Color(0.8, 0.9, 0.8))

func build_lamps() -> void:
	var spots := [Vector3(6, 0, 20), Vector3(-6, 0, -20), Vector3(6, 0, -52), Vector3(-20, 0, 6),
		Vector3(24, 0, 6), Vector3(50, 0, -6), Vector3(-50, 0, 6), Vector3(6, 0, 52), Vector3(-6, 0, 78)]
	for p in spots:
		add_cyl(self, p + Vector3(0, 2.6, 0), 0.09, 0.13, 5.2, mat(Color(0.12, 0.12, 0.14), 0.5, 0.6))
		add_sphere(self, p + Vector3(0, 5.35, 0), 0.34, mat(Color(1.0, 0.8, 0.5), 0.4, 0, 2.6))
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 5.3, 0)
		l.light_color = Color(1.0, 0.78, 0.5)
		l.light_energy = 1.5
		l.omni_range = 17.0
		add_child(l)
		lamps.append({"light": l, "base": 1.5, "fire": false})
		add_obstacle(p, Vector3(0.3, 0, 0.3))

# ---------------------------------------------------------------- Figuren
func build_brothers() -> void:
	brothers = [
		make_brother("Sam", 1.94, Color(0.38, 0.32, 0.27), Color(0.24, 0.15, 0.09), true),
		make_brother("Dean", 1.86, Color(0.45, 0.3, 0.18), Color(0.3, 0.2, 0.1), false),
	]
	brothers[0].node.position = Vector3(-1.6, 0, 26)
	brothers[1].node.position = Vector3(0, 0, 26)
	# Taschenlampe am aktiven Bruder
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.95, 0.85)
	flashlight.light_energy = 3.2
	flashlight.spot_range = 34.0
	flashlight.spot_angle = 26.0
	add_child(flashlight)

func make_brother(bname: String, height: float, jacket: Color, hair: Color, long_hair: bool) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var s := height / 1.86
	var skin := mat(Color(0.92, 0.72, 0.58), 0.7)
	var jacket_m := mat(jacket, 0.75)
	var jeans := mat(Color(0.14, 0.17, 0.26), 0.9)
	var hair_m := mat(hair, 0.95)
	var parts := {}
	# Beine (mit Pivot oben fürs Gehen)
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.14 * s, 0.92 * s, 0)
		n.add_child(leg)
		add_box(leg, Vector3(0, -0.42 * s, 0), Vector3(0.19, 0.86, 0.22) * s, jeans)
		add_box(leg, Vector3(0, -0.88 * s, 0.06), Vector3(0.2, 0.12, 0.34) * s, mat(Color(0.12, 0.09, 0.07)))
		parts["leg_l" if side < 0 else "leg_r"] = leg
	# Torso: Jacke + Hemd
	add_box(n, Vector3(0, 1.28 * s, 0), Vector3(0.56, 0.78, 0.32) * s, jacket_m)
	add_box(n, Vector3(0, 1.3 * s, 0.17 * s), Vector3(0.3, 0.66, 0.04) * s,
		mat(Color(0.45, 0.12, 0.12) if bname == "Dean" else Color(0.22, 0.3, 0.38), 0.9))
	# Amulett (Dean) / Anti-Besessenheits-Tattoo-Andeutung (Sam)
	if bname == "Dean":
		add_sphere(n, Vector3(0, 1.44 * s, 0.22 * s), 0.045, mat(Color(0.85, 0.7, 0.3), 0.3, 0.8, 0.6))
	# Arme
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.36 * s, 1.58 * s, 0)
		n.add_child(arm)
		add_box(arm, Vector3(0, -0.34 * s, 0), Vector3(0.16, 0.7, 0.18) * s, jacket_m)
		add_sphere(arm, Vector3(0, -0.74 * s, 0), 0.085 * s, skin)
		parts["arm_l" if side < 0 else "arm_r"] = arm
	# Salzflinte in rechter Hand
	var gun := Node3D.new()
	gun.position = Vector3(0, -0.74 * s, 0.1)
	parts.arm_r.add_child(gun)
	add_box(gun, Vector3(0, 0.02, 0.34), Vector3(0.07, 0.09, 0.78), mat(Color(0.1, 0.1, 0.12), 0.35, 0.7))
	add_box(gun, Vector3(0, -0.03, 0.05), Vector3(0.08, 0.11, 0.3), mat(Color(0.32, 0.2, 0.11), 0.8))
	parts["gun"] = gun
	# Kopf
	var head := Node3D.new()
	head.position = Vector3(0, 1.78 * s, 0)
	n.add_child(head)
	add_sphere(head, Vector3.ZERO, 0.155 * s, skin, Vector3(0.92, 1.12, 0.98))
	for side in [-1, 1]:
		add_sphere(head, Vector3(side * 0.055 * s, 0.02, 0.14 * s), 0.018,
			mat(Color(0.25, 0.45, 0.3) if bname == "Dean" else Color(0.3, 0.22, 0.12), 0.3, 0, 0.4))
	if long_hair: # Sam: längere Haare
		add_sphere(head, Vector3(0, 0.07 * s, -0.03), 0.165 * s, hair_m, Vector3(1.0, 1.05, 1.0))
		add_box(head, Vector3(0, -0.12 * s, -0.1 * s), Vector3(0.3, 0.34, 0.12) * s, hair_m)
		for side in [-1, 1]:
			add_box(head, Vector3(side * 0.15 * s, -0.08 * s, 0.02), Vector3(0.07, 0.3, 0.16) * s, hair_m)
	else: # Dean: kurz, hochgestylt
		add_sphere(head, Vector3(0, 0.085 * s, -0.02), 0.16 * s, hair_m, Vector3(0.98, 0.82, 0.98))
	parts["head"] = head
	# Namensschild
	var tag := add_label3d(n, Vector3(0, height + 0.42, 0), bname.to_upper(), 56,
		Color(0.55, 0.85, 1.0) if bname == "Sam" else Color(1.0, 0.72, 0.4))
	tag.pixel_size = 0.004
	return {"name": bname, "node": n, "hp": 100.0, "maxhp": 100.0, "parts": parts,
		"walk": 0.0, "height": height, "shoot_anim": 0.0}

func build_impala() -> void:
	impala = Node3D.new()
	add_child(impala)
	var paint := mat(Color(0.02, 0.02, 0.03), 0.22, 0.85)
	var chrome := mat(Color(0.85, 0.88, 0.92), 0.15, 1.0)
	var glass := mat(Color(0.1, 0.18, 0.28, 0.85), 0.1, 0.6)
	# Karosserie '67 Impala (stilisiert)
	add_box(impala, Vector3(0, 0.62, 0), Vector3(2.0, 0.62, 5.6), paint)
	add_box(impala, Vector3(0, 0.98, 1.95), Vector3(1.94, 0.34, 1.7), paint) # Motorhaube vorn (+Z)
	add_box(impala, Vector3(0, 1.18, -0.25), Vector3(1.78, 0.62, 2.5), glass) # Kabine
	add_box(impala, Vector3(0, 1.52, -0.3), Vector3(1.84, 0.12, 2.6), paint) # Dach
	add_box(impala, Vector3(0, 0.5, 2.86), Vector3(2.02, 0.3, 0.14), chrome) # Stoßstange vorn
	add_box(impala, Vector3(0, 0.5, -2.86), Vector3(2.02, 0.3, 0.14), chrome)
	add_box(impala, Vector3(0, 0.78, 2.82), Vector3(1.7, 0.34, 0.1), chrome) # Grill
	for side in [-1, 1]:
		for zz in [1.85, -1.85]:
			var wheel := add_cyl(impala, Vector3(side * 0.95, 0.42, zz), 0.42, 0.42, 0.3, mat(Color(0.03, 0.03, 0.03), 0.95))
			wheel.rotation.z = PI / 2
			var hub := add_cyl(impala, Vector3(side * 1.11, 0.42, zz), 0.2, 0.2, 0.04, chrome)
			hub.rotation.z = PI / 2
		# Scheinwerfer
		add_sphere(impala, Vector3(side * 0.72, 0.82, 2.86), 0.14, mat(Color(1, 0.95, 0.8), 0.3, 0, 1.2))
		var hl := SpotLight3D.new()
		hl.position = Vector3(side * 0.72, 0.85, 2.9)
		hl.light_color = Color(1.0, 0.94, 0.8)
		hl.light_energy = 0.0
		hl.spot_range = 42.0
		hl.spot_angle = 24.0
		impala.add_child(hl)
		headlights.append(hl)
		# Rücklichter
		add_box(impala, Vector3(side * 0.75, 0.78, -2.84), Vector3(0.42, 0.16, 0.08),
			mat(Color(0.9, 0.08, 0.08), 0.4, 0, 1.4))
	add_label3d(impala, Vector3(0, 2.35, 0), "BABY · '67 IMPALA", 52, Color(0.9, 0.9, 0.95)).pixel_size = 0.004
	update_impala_transform()

func update_impala_transform() -> void:
	impala.position = impala_pos
	impala.rotation.y = impala_yaw

func build_marker() -> void:
	marker = Node3D.new()
	add_child(marker)
	var beam := add_cyl(marker, Vector3(0, 9, 0), 0.34, 0.34, 18.0, mat(Color(0.45, 0.8, 1.0, 0.16), 0.5, 0, 1.1))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker_label = add_label3d(marker, Vector3(0, 4.2, 0), "!", 160, Color(0.6, 0.9, 1.0))
	marker.visible = false
	ritual_node = Node3D.new()
	add_child(ritual_node)
	var rb := add_cyl(ritual_node, Vector3(0, 7, 0), 1.1, 1.1, 14.0, mat(Color(1.0, 0.55, 0.15, 0.3), 0.5, 0, 1.8))
	rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_label3d(ritual_node, Vector3(0, 3.4, 0), "RITUAL", 110, Color(1.0, 0.7, 0.3))
	ritual_node.visible = false

# ---------------------------------------------------------------- Gegner
func make_enemy(kind: String, color: Color, scl: float) -> Node3D:
	var n := Node3D.new()
	n.scale = Vector3.ONE * scl
	add_child(n)
	var body_m := mat(color, 0.8)
	if kind in ["ghost", "lilith"]:
		body_m = mat(Color(color.r, color.g, color.b, 0.72), 0.6, 0, 0.7)
	if kind == "hellhound":
		body_m = mat(Color(color.r, color.g, color.b, 0.4), 0.9, 0, 0.3)
	var skin := mat(Color(0.88, 0.7, 0.56), 0.7)
	if kind == "ghost":
		add_cyl(n, Vector3(0, 0.95, 0), 0.3, 0.72, 1.9, body_m) # weißes Kleid
		add_sphere(n, Vector3(0, 2.05, 0), 0.17, mat(Color(0.93, 0.9, 0.88, 0.85), 0.6, 0, 0.5))
		add_box(n, Vector3(0, 1.82, -0.08), Vector3(0.36, 0.75, 0.16), mat(Color(0.08, 0.06, 0.05, 0.9)))
		for side in [-1, 1]:
			var arm := add_cyl(n, Vector3(side * 0.42, 1.45, 0.1), 0.05, 0.07, 0.95, body_m)
			arm.rotation.z = side * 0.5
	elif kind == "wendigo":
		add_cyl(n, Vector3(0, 1.5, 0), 0.3, 0.48, 2.1, body_m)
		add_sphere(n, Vector3(0, 2.85, 0), 0.24, mat(Color(0.75, 0.68, 0.55)), Vector3(0.85, 1.25, 1.1))
		for side in [-1, 1]:
			add_sphere(n, Vector3(side * 0.1, 2.92, 0.2), 0.04, mat(Color(1, 0.2, 0.1), 0.3, 0, 2.4))
			var arm := add_cyl(n, Vector3(side * 0.55, 1.7, 0), 0.05, 0.09, 2.0, body_m)
			arm.rotation.z = side * 0.35
			for c in 3:
				var claw := add_cyl(n, Vector3(side * 0.85 + (c - 1) * 0.09, 0.62, 0.05), 0.005, 0.03, 0.34,
					mat(Color(0.9, 0.88, 0.8)))
				claw.rotation.x = 0.4
			var antler := add_cyl(n, Vector3(side * 0.22, 3.35, -0.05), 0.01, 0.05, 0.9, mat(Color(0.6, 0.52, 0.4)))
			antler.rotation.z = side * -0.55
		for side in [-1, 1]:
			add_cyl(n, Vector3(side * 0.2, 0.45, 0), 0.07, 0.11, 0.95, body_m)
	elif kind == "hellhound":
		add_box(n, Vector3(0, 0.85, 0), Vector3(0.75, 0.8, 1.7), body_m)
		add_box(n, Vector3(0, 1.15, 1.05), Vector3(0.55, 0.55, 0.8), body_m)
		for side in [-1, 1]:
			add_sphere(n, Vector3(side * 0.16, 1.28, 1.42), 0.055, mat(Color(1, 0.1, 0.05), 0.3, 0, 3.0))
			var ear := add_cyl(n, Vector3(side * 0.2, 1.62, 0.85), 0.01, 0.1, 0.4, body_m)
			ear.rotation.z = side * 0.3
			for zz in [0.6, -0.6]:
				add_cyl(n, Vector3(side * 0.28, 0.35, zz), 0.07, 0.1, 0.75, body_m)
		var tail := add_cyl(n, Vector3(0, 1.1, -1.05), 0.02, 0.07, 0.9, body_m)
		tail.rotation.x = -0.9
	else:
		# Menschliche Gegner: Dämon, Clown, Azazel, Sünde, Vampir, Lilith
		var outfit := body_m
		if kind == "clown":
			outfit = mat(Color(0.8, 0.65, 0.15), 0.85)
		if kind == "lilith":
			outfit = mat(Color(0.92, 0.9, 0.88, 0.9), 0.7, 0, 0.4)
		for side in [-1, 1]:
			add_box(n, Vector3(side * 0.14, 0.46, 0), Vector3(0.19, 0.92, 0.22), mat(Color(0.12, 0.12, 0.16)))
			var arm := add_box(n, Vector3(side * 0.38, 1.28, 0), Vector3(0.16, 0.78, 0.18), outfit)
			arm.rotation.z = side * 0.18
		add_box(n, Vector3(0, 1.3, 0), Vector3(0.56, 0.8, 0.32), outfit)
		var face := skin
		if kind == "clown":
			face = mat(Color(0.96, 0.94, 0.9), 0.6)
		if kind == "vampire":
			face = mat(Color(0.82, 0.78, 0.74), 0.6)
		add_sphere(n, Vector3(0, 1.88, 0), 0.16, face, Vector3(0.92, 1.12, 0.98))
		var eye_color := Color(0.02, 0.02, 0.02) # schwarze Dämonenaugen
		if kind == "azazel":
			eye_color = Color(1.0, 0.8, 0.1)
		if kind == "lilith":
			eye_color = Color(0.97, 0.97, 0.97)
		if kind == "vampire":
			eye_color = Color(0.8, 0.1, 0.1)
		for side in [-1, 1]:
			add_sphere(n, Vector3(side * 0.055, 1.92, 0.145), 0.026, mat(eye_color, 0.25, 0, 1.8))
		if kind == "clown":
			add_sphere(n, Vector3(0, 1.86, 0.16), 0.045, mat(Color(0.9, 0.1, 0.1), 0.4, 0, 0.5))
			for side in [-1, 1]:
				add_sphere(n, Vector3(side * 0.16, 2.02, 0), 0.1, mat(Color(0.85, 0.2, 0.1), 0.95))
		elif kind == "lilith":
			add_box(n, Vector3(0, 1.62, -0.09), Vector3(0.34, 0.6, 0.14), mat(Color(0.75, 0.6, 0.35)))
		else:
			add_sphere(n, Vector3(0, 1.99, -0.02), 0.16, mat(Color(0.1, 0.08, 0.06)), Vector3(0.98, 0.8, 0.98))
		if kind == "vampire":
			for side in [-1, 1]:
				add_cyl(n, Vector3(side * 0.05, 1.76, 0.15), 0.002, 0.014, 0.09, mat(Color(0.95, 0.95, 0.9)))
	return n

# ---------------------------------------------------------------- Audio
func build_audio() -> void:
	for name in ["shotgun", "reload", "emf", "ghost", "exorcism", "hurt", "splash", "thunder"]:
		var p := AudioStreamPlayer.new()
		var stream = load("res://assets/" + name + ".wav")
		p.stream = stream
		add_child(p)
		players[name] = p
	for name in ["wind", "rock", "engine"]:
		var p := AudioStreamPlayer.new()
		var stream: AudioStreamWAV = load("res://assets/" + name + ".wav")
		if stream:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		p.stream = stream
		add_child(p)
		players[name] = p
	players.wind.volume_db = -16.0
	if players.wind.stream:
		players.wind.play()
	players.rock.volume_db = -30.0
	players.engine.volume_db = -40.0

func play_sfx(name: String, vol := 0.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = players.get(name)
	if p and p.stream:
		p.volume_db = vol
		p.pitch_scale = pitch * rng.randf_range(0.96, 1.04)
		p.play()

# ---------------------------------------------------------------- HUD
func hud_label(text: String, size: int, color: Color, pos: Vector2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = pos
	l.horizontal_alignment = align
	return l

func panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(14)
	return s

func build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.layer = layer
	# Ziel / Fall oben links
	var obj_panel := PanelContainer.new()
	obj_panel.position = Vector2(18, 16)
	obj_panel.add_theme_stylebox_override("panel", panel_style(Color(0.02, 0.03, 0.08, 0.78), Color(0.3, 0.55, 0.9, 0.8)))
	layer.add_child(obj_panel)
	var obj_v := VBoxContainer.new()
	obj_panel.add_child(obj_v)
	hud.case_title = hud_label("", 26, Color(0.75, 0.88, 1.0), Vector2.ZERO)
	hud.objective = hud_label("", 20, Color(0.95, 0.95, 0.9), Vector2.ZERO)
	hud.objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.objective.custom_minimum_size = Vector2(430, 0)
	obj_v.add_child(hud.case_title)
	obj_v.add_child(hud.objective)
	# Brüder-Status unten links
	hud.brothers = hud_label("", 22, Color.WHITE, Vector2(20, -120))
	hud.brothers.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud.brothers.position = Vector2(20, -118)
	layer.add_child(hud.brothers)
	# Munition + EMF unten rechts
	hud.ammo = hud_label("", 26, Color(1.0, 0.85, 0.5), Vector2(-330, -118), HORIZONTAL_ALIGNMENT_RIGHT)
	hud.ammo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hud.ammo.position = Vector2(-350, -118)
	hud.ammo.size = Vector2(330, 90)
	layer.add_child(hud.ammo)
	# Fadenkreuz
	hud.cross = hud_label("+", 30, Color(0.8, 0.92, 1.0, 0.9), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	hud.cross.set_anchors_preset(Control.PRESET_CENTER)
	hud.cross.position = Vector2(-15, -22)
	hud.cross.size = Vector2(30, 40)
	layer.add_child(hud.cross)
	# Interaktions-Hinweis Mitte unten
	hud.prompt = hud_label("", 24, Color(1.0, 0.9, 0.6), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	hud.prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.prompt.position = Vector2(-400, -248)
	hud.prompt.size = Vector2(800, 40)
	layer.add_child(hud.prompt)
	# Ritual-Balken
	hud.ritual_bar = ProgressBar.new()
	hud.ritual_bar.min_value = 0
	hud.ritual_bar.max_value = 100
	hud.ritual_bar.value = 0
	hud.ritual_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.ritual_bar.position = Vector2(-220, -292)
	hud.ritual_bar.size = Vector2(440, 26)
	hud.ritual_bar.visible = false
	layer.add_child(hud.ritual_bar)
	# Gegner-Lebensbalken oben Mitte
	hud.enemy_bar = ProgressBar.new()
	hud.enemy_bar.min_value = 0
	hud.enemy_bar.max_value = 100
	hud.enemy_bar.value = 100
	hud.enemy_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.enemy_bar.position = Vector2(-260, 26)
	hud.enemy_bar.size = Vector2(520, 24)
	hud.enemy_bar.visible = false
	hud.enemy_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.78, 0.1, 0.1)
	fill.set_corner_radius_all(6)
	hud.enemy_bar.add_theme_stylebox_override("fill", fill)
	hud.enemy_bar.add_theme_stylebox_override("background", panel_style(Color(0.05, 0.02, 0.02, 0.85), Color(0.6, 0.2, 0.2, 0.8)))
	layer.add_child(hud.enemy_bar)
	hud.enemy_name = hud_label("", 22, Color(1.0, 0.55, 0.45), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	hud.enemy_name.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.enemy_name.position = Vector2(-260, 52)
	hud.enemy_name.size = Vector2(520, 32)
	layer.add_child(hud.enemy_name)
	# Dialog unten
	var dlg_panel := PanelContainer.new()
	dlg_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dlg_panel.position = Vector2(-440, -196)
	dlg_panel.size = Vector2(880, 108)
	dlg_panel.add_theme_stylebox_override("panel", panel_style(Color(0.01, 0.02, 0.06, 0.88), Color(0.55, 0.7, 1.0, 0.7)))
	layer.add_child(dlg_panel)
	hud.dialog_panel = dlg_panel
	var dlg_v := VBoxContainer.new()
	dlg_panel.add_child(dlg_v)
	hud.dialog_name = hud_label("", 22, Color(0.6, 0.85, 1.0), Vector2.ZERO)
	hud.dialog_text = hud_label("", 25, Color(0.97, 0.97, 0.94), Vector2.ZERO)
	hud.dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_v.add_child(hud.dialog_name)
	dlg_v.add_child(hud.dialog_text)
	dlg_panel.visible = false
	# Fall-Titelkarte Mitte
	hud.title_card = hud_label("", 54, Color(0.92, 0.95, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	hud.title_card.set_anchors_preset(Control.PRESET_CENTER)
	hud.title_card.position = Vector2(-700, -190)
	hud.title_card.size = Vector2(1400, 160)
	hud.title_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.add_child(hud.title_card)
	# Schadens-Vignette (roter Rand über Farbfläche mit Alpha)
	hud.hurt_flash = ColorRect.new()
	hud.hurt_flash.color = Color(0.8, 0.05, 0.05, 0.0)
	hud.hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud.hurt_flash)
	layer.move_child(hud.hurt_flash, 0)
	hud.layer.visible = false

func menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 54)
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_stylebox_override("normal", panel_style(Color(0.03, 0.05, 0.12, 0.92), Color(0.35, 0.6, 1.0, 0.9)))
	b.add_theme_stylebox_override("hover", panel_style(Color(0.1, 0.16, 0.34, 0.97), Color(0.7, 0.85, 1.0)))
	b.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	return b

func build_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu_root)
	var bg := ColorRect.new()
	bg.color = Color(0.005, 0.008, 0.025, 0.42)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-480, -420)
	v.size = Vector2(960, 840)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 13)
	menu_root.add_child(v)
	var title := hud_label("SUPERNATURAL", 92, Color(0.93, 0.96, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(title)
	var sub := hud_label("— DIE JAGD —  ·  Staffel 1–3  ·  für Sanny ♥", 30, Color(0.65, 0.82, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(sub)
	var quote := hud_label("„Rette Menschen. Jage Dinge. Das Familiengeschäft.“", 23, Color(0.85, 0.8, 0.7), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(quote)
	var btn_dean := menu_button("▶  Als DEAN spielen (Salzflinte + Impala)")
	btn_dean.pressed.connect(func() -> void: start_game(unlocked, 1))
	v.add_child(btn_dean)
	var btn_sam := menu_button("▶  Als SAM spielen (EMF + Exorzismus)")
	btn_sam.pressed.connect(func() -> void: start_game(unlocked, 0))
	v.add_child(btn_sam)
	var btn_new := menu_button("↺  Neue Kampagne von vorne (Staffel 1)")
	btn_new.pressed.connect(func() -> void: unlocked = 0; save_game(); start_game(0, active))
	v.add_child(btn_new)
	hud.menu_progress = hud_label("", 21, Color(0.75, 0.85, 0.95), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(hud.menu_progress)
	var controls := hud_label(
		"WASD laufen · Maus zielen · Linksklick Salzflinte · R nachladen · F Eisen · Q Weihwasser\n" +
		"Tab Bruder wechseln · E untersuchen/Ritual · V Impala fahren · Shift sprinten · Leertaste ausweichen\n" +
		"L Taschenlampe · Esc Pause — Folge dem blauen Lichtstrahl zum Fall. EMF piept bei Geistern!",
		20, Color(0.8, 0.84, 0.9), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(controls)
	# Pause
	pause_root = Control.new()
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(pause_root)
	var pbg := ColorRect.new()
	pbg.color = Color(0.005, 0.01, 0.03, 0.78)
	pbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(pbg)
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_CENTER)
	pv.position = Vector2(-240, -220)
	pv.size = Vector2(480, 440)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 14)
	pause_root.add_child(pv)
	pv.add_child(hud_label("PAUSE", 52, Color.WHITE, Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	var btn_resume := menu_button("Weiter jagen")
	btn_resume.pressed.connect(resume_game)
	pv.add_child(btn_resume)
	var btn_restart := menu_button("Fall neu starten")
	btn_restart.pressed.connect(func() -> void: start_case(case_idx); resume_game())
	pv.add_child(btn_restart)
	var btn_menu := menu_button("Zum Hauptmenü")
	btn_menu.pressed.connect(show_menu)
	pv.add_child(btn_menu)
	pause_root.visible = false

func show_menu() -> void:
	state = "menu"
	driving = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_root.visible = true
	pause_root.visible = false
	hud.layer.visible = false
	hud.menu_progress.text = "Fortschritt: Fall %d von %d freigeschaltet (%s)" % [
		mini(unlocked + 1, cases.size()), cases.size(),
		cases[mini(unlocked, cases.size() - 1)].title]
	if players.rock.stream and not players.rock.playing:
		players.rock.play()
	players.rock.volume_db = -19.0
	players.engine.stop()

func resume_game() -> void:
	if state in ["pause", "dead"]:
		state = "play"
	pause_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- Spielfluss
func start_game(from_case: int, start_brother := 1) -> void:
	active = start_brother
	menu_root.visible = false
	pause_root.visible = false
	hud.layer.visible = true
	state = "play"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	players.rock.volume_db = -27.0
	if players.rock.stream and not players.rock.playing:
		players.rock.play()
	player_pos = Vector3(0, 0, 26)
	cam_yaw = 0.0 # Kamera hinter den Bruedern, Blick zum Motel
	for i in 2:
		brothers[i].hp = brothers[i].maxhp
	ammo = 6
	shells = 60
	start_case(clampi(from_case, 0, cases.size() - 1))

func start_case(idx: int) -> void:
	case_idx = idx
	var c: Dictionary = cases[idx]
	phase = 1
	clues_found = 0
	ritual_progress = 0.0
	clear_enemy()
	for cl in clues:
		if is_instance_valid(cl.node):
			cl.node.queue_free()
	clues.clear()
	# Spuren rund um den Fall-Ort
	var offsets := [Vector3(7, 0, 4), Vector3(-8, 0, 6), Vector3(2, 0, -9)]
	for i in 3:
		var p: Vector3 = c.place + offsets[i]
		p = resolve_obstacles(p, 0.6)
		var node := Node3D.new()
		node.position = p
		add_child(node)
		add_sphere(node, Vector3(0, 0.55, 0), 0.3, mat(Color(0.5, 0.85, 1.0, 0.85), 0.4, 0, 2.2))
		add_cyl(node, Vector3(0, 3.2, 0), 0.11, 0.11, 6.4, mat(Color(0.5, 0.85, 1.0, 0.18), 0.5, 0, 1.1))
		add_label3d(node, Vector3(0, 1.7, 0), "SPUR", 64, Color(0.65, 0.9, 1.0)).pixel_size = 0.004
		clues.append({"pos": p, "node": node, "done": false, "text": c.clues[i]})
	ritual_node.visible = false
	marker.visible = true
	marker.position = c.place
	marker_label.text = "FALL"
	hud.case_title.text = c.ep
	show_title_card("STAFFEL %d\n%s" % [c.season, c.title])
	queue_dialog(c.intro)
	update_objective()
	play_sfx("thunder", -6.0)

func update_objective() -> void:
	var c: Dictionary = cases[case_idx]
	match phase:
		1:
			hud.objective.text = "Untersuche die Spuren (%d/3) – folge dem blauen Strahl, E zum Untersuchen." % clues_found
		2:
			hud.objective.text = "%s ist hier! %s" % [c.enemy, c.weak]
		3:
			hud.objective.text = "%s – halte E am orangen Ritualkreis!" % c.ritual
		4:
			hud.objective.text = "Fall gelöst!"

func show_title_card(text: String) -> void:
	hud.title_card.text = text
	hud.title_card.modulate = Color(1, 1, 1, 1)
	title_t = 3.6

func queue_dialog(lines: Array) -> void:
	for line in lines:
		dialog_queue.append(line)
	if dialog_t <= 0.0:
		next_dialog()

func next_dialog() -> void:
	if dialog_queue.is_empty():
		hud.dialog_panel.visible = false
		dialog_t = 0.0
		return
	var line: Array = dialog_queue.pop_front()
	hud.dialog_name.text = line[0].to_upper()
	hud.dialog_name.add_theme_color_override("font_color",
		Color(1.0, 0.72, 0.4) if line[0] == "Dean" else
		Color(0.55, 0.85, 1.0) if line[0] == "Sam" else Color(1.0, 0.45, 0.4))
	hud.dialog_text.text = line[1]
	hud.dialog_panel.visible = true
	dialog_t = 4.6

func clear_enemy() -> void:
	if enemy and is_instance_valid(enemy.node):
		enemy.node.queue_free()
	enemy = null
	for m in minions:
		if is_instance_valid(m.node):
			m.node.queue_free()
	minions.clear()
	hud.enemy_bar.visible = false
	hud.enemy_name.text = ""

func spawn_enemy() -> void:
	var c: Dictionary = cases[case_idx]
	var node := make_enemy(c.kind, c.color, c.scale)
	node.position = c.place + Vector3(0, 0, 6)
	enemy = {"node": node, "hp": float(c.hp), "maxhp": float(c.hp), "kind": c.kind,
		"speed": c.speed, "dmg": c.dmg, "attack_cd": 1.2, "stun": 0.0, "flicker": 0.0,
		"name": c.enemy, "walk": 0.0}
	hud.enemy_bar.visible = true
	hud.enemy_name.text = "☠ " + c.enemy
	play_sfx("ghost", -2.0)
	# Bei Sünden/Vampir/Lilith: zwei Diener
	if c.kind in ["sin", "vampire", "lilith"]:
		for i in 2:
			var mn := make_enemy("demon", Color(0.12, 0.1, 0.14), 0.98)
			mn.position = c.place + Vector3(-6 + i * 12, 0, -4)
			minions.append({"node": mn, "hp": 55.0, "maxhp": 55.0, "kind": "demon",
				"speed": 4.0, "dmg": 10, "attack_cd": 1.5, "stun": 0.0, "flicker": 0.0,
				"name": "Dämon", "walk": 0.0})

func complete_case() -> void:
	phase = 4
	var c: Dictionary = cases[case_idx]
	clear_enemy()
	ritual_node.visible = false
	marker.visible = false
	play_sfx("exorcism", -3.0)
	queue_dialog(c.outro)
	for i in 2:
		brothers[i].hp = minf(brothers[i].maxhp, brothers[i].hp + 55.0)
	shells += 24
	if case_idx + 1 < cases.size():
		unlocked = maxi(unlocked, case_idx + 1)
		save_game()
		show_title_card("FALL GELÖST ✔\n%s" % c.title)
		update_objective()
		await get_tree().create_timer(6.5).timeout
		if state == "play" and phase == 4:
			start_case(case_idx + 1)
	else:
		unlocked = cases.size() - 1
		save_game()
		show_title_card("STAFFEL 1–3 GESCHAFFT!\nFür Sanny ♥ – Die Jagd geht weiter…")
		queue_dialog([["Dean", "Wir haben es geschafft, Sammy. Alle Fälle."],
			["Sam", "Und jetzt?"], ["Dean", "Kuchen. Und dann Staffel 4."]])
		update_objective()

func die() -> void:
	state = "dead"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_title_card("DU BIST TOT\nDie Winchester geben nicht auf!")
	pause_root.visible = true
	play_sfx("ghost", 0.0, 0.7)

# ---------------------------------------------------------------- Eingabe
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state == "play":
		cam_yaw -= event.relative.x * 0.0026
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.0022, -1.05, 0.55)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if state == "play":
					state = "pause"
					pause_root.visible = true
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				elif state == "pause":
					resume_game()
			KEY_TAB:
				if state == "play" and not driving:
					switch_brother()
			KEY_L:
				flash_on = not flash_on
			KEY_ENTER, KEY_KP_ENTER:
				if dialog_t > 0.0:
					next_dialog()
	if event is InputEventMouseButton and event.pressed and state == "play":
		if event.button_index == MOUSE_BUTTON_LEFT:
			shoot()
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clamp(cam_dist - 0.7, 4.0, 12.0)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clamp(cam_dist + 0.7, 4.0, 12.0)

func switch_brother() -> void:
	var old_pos: Vector3 = brothers[active].node.position
	active = 1 - active
	player_pos = brothers[active].node.position
	brothers[1 - active].node.position = old_pos
	queue_dialog([[brothers[active].name,
		"Ich übernehme." if active == 0 else "Lass mich mal, Sammy."]])
	play_sfx("reload", -10.0, 1.3)

# ---------------------------------------------------------------- Kampf
func aim_direction() -> Vector3:
	return -cam.global_transform.basis.z

func all_enemies() -> Array:
	var list := []
	if enemy:
		list.append(enemy)
	list.append_array(minions)
	return list

func shoot() -> void:
	if driving or shoot_cd > 0.0 or reloading > 0.0:
		return
	if ammo <= 0:
		start_reload()
		return
	ammo -= 1
	shoot_cd = 0.62
	brothers[active].shoot_anim = 0.35
	play_sfx("shotgun", -3.0)
	var from := player_pos + Vector3(0, 1.55, 0)
	var dir := aim_direction()
	# Zielhilfe: nächster Gegner im Kegel
	var best = null
	var best_score := 0.86
	for e in all_enemies():
		var to: Vector3 = (e.node.position + Vector3(0, 1.2, 0)) - from
		var dist: float = to.length()
		if dist > 42.0:
			continue
		var score := dir.dot(to.normalized())
		if score > best_score:
			best_score = score
			best = e
	var hit_pos := from + dir * 30.0
	if best:
		hit_pos = best.node.position + Vector3(0, 1.25, 0)
		var dmg := 17.0 if active == 1 else 13.0 # Dean trifft härter
		if best.kind in ["ghost", "hellhound"]:
			dmg *= 1.5 # Salz gegen Geister/Höllenhunde
		damage_enemy(best, dmg, true)
	spawn_tracer(from + dir * 0.8, hit_pos)
	spawn_burst(hit_pos, Color(1.0, 0.85, 0.5), 7)
	if ammo == 0:
		start_reload()

func start_reload() -> void:
	if reloading > 0.0 or shells <= 0:
		return
	reloading = 1.15
	play_sfx("reload", -5.0)

func melee() -> void:
	if melee_cd > 0.0 or driving:
		return
	melee_cd = 0.55
	brothers[active].shoot_anim = 0.3
	play_sfx("splash", -12.0, 0.6)
	for e in all_enemies():
		if e.node.position.distance_to(player_pos) < 3.1:
			var dmg := 15.0
			if e.kind in ["clown", "vampire", "ghost"]:
				dmg = 24.0 # Eisen/Messing
			damage_enemy(e, dmg, true)
			e.node.position += (e.node.position - player_pos).normalized() * 1.4

func holy_water() -> void:
	if holy_cd > 0.0 or driving:
		return
	holy_cd = 2.6
	play_sfx("splash", -4.0)
	spawn_burst(player_pos + aim_direction() * 2.2 + Vector3(0, 1.3, 0), Color(0.6, 0.85, 1.0), 16)
	for e in all_enemies():
		if e.node.position.distance_to(player_pos) < 6.5:
			var dmg := 20.0 if e.kind in ["demon", "meg", "azazel", "sin", "lilith"] else 6.0
			if active == 0:
				dmg *= 1.4 # Sam: Exorzismus-Profi
			e.stun = maxf(e.stun, 2.2)
			damage_enemy(e, dmg, false)

func damage_enemy(e: Dictionary, dmg: float, stuns: bool) -> void:
	e.hp -= dmg
	if stuns:
		e.stun = maxf(e.stun, 0.55)
	spawn_burst(e.node.position + Vector3(0, 1.3, 0), Color(0.75, 0.9, 1.0), 10)
	play_sfx("ghost", -11.0, rng.randf_range(1.1, 1.5))
	if e == enemy:
		hud.enemy_bar.value = clamp(e.hp / e.maxhp, 0, 1) * 100.0
		if phase == 2 and e.hp <= e.maxhp * 0.25:
			phase = 3
			var c: Dictionary = cases[case_idx]
			ritual_pos = c.place
			ritual_node.position = ritual_pos
			ritual_node.visible = true
			marker.visible = false
			queue_dialog([[brothers[active].name, "Jetzt! " + c.ritual + "!"]])
			update_objective()
			play_sfx("exorcism", -6.0)
	if e.hp <= 0.0:
		if e == enemy:
			e.hp = e.maxhp * 0.25 # Boss stirbt erst durchs Ritual
			e.stun = maxf(e.stun, 1.6)
		else:
			spawn_burst(e.node.position + Vector3(0, 1.2, 0), Color(1.0, 0.4, 0.2), 26)
			e.node.queue_free()
			minions.erase(e)
			play_sfx("ghost", -4.0, 0.8)

func hurt_player(dmg: float) -> void:
	if hurt_cd > 0.0 or state != "play":
		return
	hurt_cd = 0.7
	brothers[active].hp -= dmg
	hud.hurt_flash.color.a = 0.42
	play_sfx("hurt", -4.0)
	if brothers[active].hp <= 0.0:
		brothers[active].hp = 0.0
		if brothers[1 - active].hp > 0.0:
			queue_dialog([[brothers[1 - active].name, "Nein! Ich hab dich – bleib bei mir!"]])
			brothers[active].hp = 25.0 # Bruder zieht ihn raus
			switch_brother()
		else:
			die()

func spawn_burst(pos: Vector3, color: Color, count: int) -> void:
	for i in count:
		var n := Node3D.new()
		n.position = pos
		add_child(n)
		add_sphere(n, Vector3.ZERO, rng.randf_range(0.05, 0.13), mat(color, 0.5, 0, 1.8))
		effects.append({"node": n, "t": 0.0, "life": rng.randf_range(0.35, 0.7),
			"vel": Vector3(rng.randf_range(-2.4, 2.4), rng.randf_range(0.5, 3.2), rng.randf_range(-2.4, 2.4))})

func spawn_tracer(from: Vector3, to: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	var mid := (from + to) / 2.0
	var length := from.distance_to(to)
	var line := add_box(n, mid, Vector3(0.035, 0.035, length), mat(Color(1.0, 0.8, 0.45, 0.85), 0.4, 0, 2.2))
	line.look_at_from_position(mid, to, Vector3.UP)
	tracers.append({"node": n, "t": 0.0})

# ---------------------------------------------------------------- Haupt-Loop
func _process(delta: float) -> void:
	time += delta
	animate_world(delta)
	if state == "menu":
		# Menü-Kamera: langsame Fahrt um Motel + Impala
		cam.position = Vector3(10.0 + sin(time * 0.11) * 3.0, 5.4 + sin(time * 0.17) * 0.7, 47.0)
		cam.look_at(Vector3(-4, 2.0, 18), Vector3.UP)
		rain.position = cam.position + Vector3(0, 20, 0)
		return
	if state != "play":
		return
	# Timer
	shoot_cd = maxf(0, shoot_cd - delta)
	melee_cd = maxf(0, melee_cd - delta)
	holy_cd = maxf(0, holy_cd - delta)
	hurt_cd = maxf(0, hurt_cd - delta)
	dodge_t = maxf(0, dodge_t - delta)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			var take := mini(6 - ammo, shells)
			ammo += take
			shells -= take
	if dialog_t > 0.0:
		dialog_t -= delta
		if dialog_t <= 0.0:
			next_dialog()
	if title_t > 0.0:
		title_t -= delta
		hud.title_card.modulate.a = clamp(title_t / 1.2, 0, 1)
	hud.hurt_flash.color.a = maxf(0, hud.hurt_flash.color.a - delta * 0.9)
	if Input.is_key_pressed(KEY_R):
		start_reload()
	if Input.is_key_pressed(KEY_F):
		melee()
	if Input.is_key_pressed(KEY_Q):
		holy_water()
	if driving:
		update_driving(delta)
	else:
		update_player(delta)
	update_companion(delta)
	update_enemies(delta)
	update_interactions(delta)
	update_camera(delta)
	update_hud(delta)
	update_effects(delta)
	rain.position = player_pos + Vector3(0, 22, 0)

func animate_world(delta: float) -> void:
	# Lampen flackern, wenn ein Geist nah ist
	flicker_t -= delta
	var ghost_near: bool = enemy != null and enemy.node.position.distance_to(player_pos) < 26.0
	for l in lamps:
		var light: OmniLight3D = l.light
		if l.fire:
			light.light_energy = l.base + sin(time * 11.0) * 0.45 + rng.randf_range(-0.2, 0.2)
		elif ghost_near and rng.randf() < 0.35:
			light.light_energy = l.base * rng.randf_range(0.05, 1.15)
		else:
			light.light_energy = lerpf(light.light_energy, l.base, delta * 6.0)
	for trap in devil_traps:
		var s := 1.0 + sin(time * 2.4) * 0.02
		trap.scale = Vector3(s, 1, s)
	if marker.visible:
		marker.rotation.y += delta * 0.8
		marker.position.y = sin(time * 2.0) * 0.4
	if ritual_node.visible:
		ritual_node.rotation.y -= delta * 1.4
	thunder_t -= delta
	if thunder_t <= 0.0:
		thunder_t = rng.randf_range(16.0, 38.0)
		if state == "play":
			play_sfx("thunder", -13.0)

func input_dir() -> Vector3:
	var d := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.z += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1
	return d.normalized() if d.length() > 0 else Vector3.ZERO

func update_player(delta: float) -> void:
	var d := input_dir()
	var basis := Basis(Vector3.UP, cam_yaw)
	var move := (basis * d)
	move.y = 0
	var speed := 5.6
	if Input.is_key_pressed(KEY_SHIFT):
		speed = 8.6
	if Input.is_key_pressed(KEY_SPACE) and dodge_t <= 0.0 and move.length() > 0:
		dodge_t = 0.42
		dodge_dir = move.normalized()
		play_sfx("splash", -16.0, 0.7)
	var vel := move * speed
	if dodge_t > 0.0:
		vel = dodge_dir * 13.0
	player_pos += vel * delta
	player_pos = resolve_obstacles(player_pos, 0.55)
	# Impala ist auch ein Hindernis
	if player_pos.distance_to(impala_pos) < 2.6:
		player_pos = impala_pos + (player_pos - impala_pos).normalized() * 2.6
	var b: Dictionary = brothers[active]
	b.node.position = player_pos
	if move.length() > 0:
		var target_yaw := atan2(move.x, move.z)
		b.node.rotation.y = lerp_angle(b.node.rotation.y, target_yaw, delta * 12.0)
		b.walk += delta * speed * 1.7
	else:
		# Im Stand Richtung Kamera-Ziel schauen (Zielen)
		var aim := aim_direction()
		aim.y = 0
		if aim.length() > 0.1:
			b.node.rotation.y = lerp_angle(b.node.rotation.y, atan2(aim.x, aim.z), delta * 10.0)
	animate_brother(b, move.length() > 0, delta)
	# Taschenlampe
	flashlight.visible = flash_on
	flashlight.position = player_pos + Vector3(0, 1.7, 0)
	var look := player_pos + aim_direction() * 20.0 + Vector3(0, 1.2, 0)
	flashlight.look_at(look, Vector3.UP)

func animate_brother(b: Dictionary, moving: bool, delta: float) -> void:
	var swing := sin(b.walk) * 0.62 if moving else 0.0
	b.parts.leg_l.rotation.x = lerpf(b.parts.leg_l.rotation.x, swing, delta * 12.0)
	b.parts.leg_r.rotation.x = lerpf(b.parts.leg_r.rotation.x, -swing, delta * 12.0)
	b.shoot_anim = maxf(0, b.shoot_anim - delta)
	var aim_pose := -1.25 if b.shoot_anim > 0 else 0.0
	b.parts.arm_r.rotation.x = lerpf(b.parts.arm_r.rotation.x, aim_pose if b.shoot_anim > 0 else -swing * 0.8, delta * 14.0)
	b.parts.arm_l.rotation.x = lerpf(b.parts.arm_l.rotation.x, -0.9 if b.shoot_anim > 0 else swing * 0.8, delta * 14.0)
	b.node.position.y = abs(sin(b.walk)) * 0.06 if moving else 0.0

func update_companion(delta: float) -> void:
	var comp: Dictionary = brothers[1 - active]
	if driving:
		comp.node.visible = false
		brothers[active].node.visible = false
		return
	comp.node.visible = true
	brothers[active].node.visible = true
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var side := Vector3(back.z, 0, -back.x)
	var target := player_pos + back * 1.7 + side * 1.5
	var to: Vector3 = target - comp.node.position
	to.y = 0
	var dist: float = to.length()
	if dist > 26.0:
		comp.node.position = target # aufholen (Teleport, wenn abgehängt)
	elif dist > 0.4:
		var sp: float = clamp(dist * 2.2, 2.0, 9.5)
		comp.node.position += to.normalized() * sp * delta
		comp.node.position = resolve_obstacles(comp.node.position, 0.55)
		comp.node.rotation.y = lerp_angle(comp.node.rotation.y, atan2(to.x, to.z), delta * 10.0)
		comp.walk += delta * sp * 1.7
		animate_brother(comp, true, delta)
	else:
		animate_brother(comp, false, delta)
	# Begleiter schießt gelegentlich mit
	if enemy and rng.randf() < delta * 0.32 and comp.node.position.distance_to(enemy.node.position) < 24.0:
		comp.shoot_anim = 0.35
		play_sfx("shotgun", -14.0, 0.92)
		spawn_tracer(comp.node.position + Vector3(0, 1.5, 0), enemy.node.position + Vector3(0, 1.25, 0))
		damage_enemy(enemy, 5.0, false)

func update_driving(delta: float) -> void:
	var throttle := 0.0
	if Input.is_key_pressed(KEY_W):
		throttle += 1.0
	if Input.is_key_pressed(KEY_S):
		throttle -= 1.0
	var steer := 0.0
	if Input.is_key_pressed(KEY_A):
		steer += 1.0
	if Input.is_key_pressed(KEY_D):
		steer -= 1.0
	impala_speed += throttle * 15.0 * delta
	impala_speed -= impala_speed * 0.55 * delta
	if Input.is_key_pressed(KEY_SPACE):
		impala_speed -= impala_speed * 3.2 * delta
	impala_speed = clamp(impala_speed, -11.0, 27.0)
	if abs(impala_speed) > 0.4:
		impala_yaw += steer * delta * 1.25 * sign(impala_speed) * clamp(abs(impala_speed) / 9.0, 0.35, 1.0)
	var forward := Vector3(sin(impala_yaw), 0, cos(impala_yaw))
	var next := impala_pos + forward * impala_speed * delta
	next = resolve_obstacles(next, 1.7)
	if next.distance_to(impala_pos) < abs(impala_speed) * delta * 0.35 and abs(impala_speed) > 6.0:
		impala_speed *= 0.35
		play_sfx("hurt", -8.0, 0.6)
	impala_pos = next
	player_pos = impala_pos
	update_impala_transform()
	impala.rotation.z = steer * clamp(abs(impala_speed) / 27.0, 0, 1) * 0.045
	# Motor + Kamera folgt
	if players.engine.stream and not players.engine.playing:
		players.engine.play()
	players.engine.volume_db = -17.0 + clamp(abs(impala_speed) / 27.0, 0, 1) * 7.0
	players.engine.pitch_scale = 0.75 + clamp(abs(impala_speed) / 27.0, 0, 1) * 0.9
	cam_yaw = lerp_angle(cam_yaw, impala_yaw + PI, delta * 2.2)
	# Gegner überfahren schadet ihnen (Salz im Kofferraum zählt nicht, aber Masse schon)
	for e in all_enemies():
		if e.node.position.distance_to(impala_pos) < 3.0 and abs(impala_speed) > 7.0:
			damage_enemy(e, 26.0, true)
			e.node.position += forward * 5.0

func update_enemies(delta: float) -> void:
	for e in all_enemies():
		var node: Node3D = e.node
		e.attack_cd -= delta
		e.stun = maxf(0, e.stun - delta)
		var to_player := player_pos - node.position
		to_player.y = 0
		var dist := to_player.length()
		# Geister flackern / teleportieren
		if e.kind in ["ghost", "lilith"]:
			e.flicker -= delta
			node.visible = rng.randf() > 0.16
			if e.flicker <= 0.0 and dist > 9.0 and e.stun <= 0.0:
				e.flicker = rng.randf_range(2.4, 4.2)
				var a := rng.randf_range(0, TAU)
				node.position = player_pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(5.5, 8.0)
				spawn_burst(node.position + Vector3(0, 1.3, 0), Color(0.8, 0.9, 1.0), 14)
				play_sfx("ghost", -10.0, 1.25)
		if e.stun > 0.0:
			node.position.x += rng.randf_range(-0.03, 0.03)
			continue
		if dist > 1.9:
			var sp: float = e.speed * (1.25 if phase == 3 and e == enemy else 1.0)
			node.position += to_player.normalized() * sp * delta
			node.position = resolve_obstacles(node.position, 0.6)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(to_player.x, to_player.z), delta * 7.0)
		e.walk += delta * e.speed * 1.8
		node.position.y = abs(sin(e.walk)) * (0.22 if e.kind == "ghost" else 0.07)
		if dist < 2.3 and e.attack_cd <= 0.0 and not driving:
			e.attack_cd = rng.randf_range(0.95, 1.45)
			hurt_player(float(e.dmg) * rng.randf_range(0.8, 1.2))
			spawn_burst(player_pos + Vector3(0, 1.3, 0), Color(1.0, 0.25, 0.2), 12)

func update_interactions(delta: float) -> void:
	var prompt := ""
	var c: Dictionary = cases[case_idx]
	# Impala ein-/aussteigen
	if Input.is_key_pressed(KEY_V):
		if not has_meta("v_cd") or Time.get_ticks_msec() - int(get_meta("v_cd")) > 450:
			set_meta("v_cd", Time.get_ticks_msec())
			if driving:
				driving = false
				impala_speed = 0.0
				player_pos = impala_pos + Vector3(sin(impala_yaw + PI / 2), 0, cos(impala_yaw + PI / 2)) * 2.6
				for hl in headlights:
					hl.light_energy = 0.0
				players.engine.stop()
				queue_dialog([["Dean", "Pass auf Baby auf, Sammy."]])
			elif player_pos.distance_to(impala_pos) < 4.2:
				driving = true
				for hl in headlights:
					hl.light_energy = 4.2
				queue_dialog([["Dean", "Steig ein. Wir haben einen Fall."]])
	if not driving and player_pos.distance_to(impala_pos) < 4.2:
		prompt = "V – In die Impala steigen (WASD fahren, Leertaste bremsen)"
	# Spuren
	if phase == 1 and not driving:
		for cl in clues:
			if not cl.done and player_pos.distance_to(cl.pos) < 2.6:
				prompt = "E – Spur untersuchen"
				if Input.is_key_pressed(KEY_E):
					cl.done = true
					clues_found += 1
					cl.node.queue_free()
					spawn_burst(cl.pos + Vector3(0, 1, 0), Color(0.55, 0.85, 1.0), 18)
					play_sfx("emf", -4.0, 1.6)
					queue_dialog([[brothers[active].name, cl.text]])
					if clues_found >= 3:
						phase = 2
						marker.visible = false
						queue_dialog([[brothers[1 - active].name, c.weak],
							[brothers[active].name, "Es ist hier. Waffen bereit!"]])
						spawn_enemy()
					update_objective()
					break
	# Ritual
	hud.ritual_bar.visible = phase == 3
	if phase == 3 and not driving:
		hud.ritual_bar.value = ritual_progress * 100.0
		if player_pos.distance_to(ritual_pos) < 3.4:
			prompt = "E HALTEN – " + c.ritual
			if Input.is_key_pressed(KEY_E):
				var rate := 0.34 if active == 0 else 0.26 # Sam ritualisiert schneller
				ritual_progress += delta * rate
				if rng.randf() < delta * 9.0:
					spawn_burst(ritual_pos + Vector3(rng.randf_range(-1.6, 1.6), 0.6, rng.randf_range(-1.6, 1.6)),
						Color(1.0, 0.6, 0.2), 3)
				if ritual_progress >= 1.0:
					complete_case()
			else:
				ritual_progress = maxf(0.0, ritual_progress - delta * 0.08)
	hud.prompt.text = prompt

func update_camera(delta: float) -> void:
	var target := player_pos + Vector3(0, 1.85, 0)
	var back := Vector3(sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
	var dist := cam_dist + (3.6 if driving else 0.0)
	var desired := target + back * dist + Vector3(0, 0.7, 0)
	desired.y = maxf(desired.y, 0.7)
	cam.position = cam.position.lerp(desired, clamp(delta * 14.0, 0, 1)) if cam.position.length() > 0.1 else desired
	cam.look_at(target + aim_offset(), Vector3.UP)

func aim_offset() -> Vector3:
	return Vector3.ZERO

func update_hud(delta: float) -> void:
	var sam: Dictionary = brothers[0]
	var dean: Dictionary = brothers[1]
	var mark_s := "▶" if active == 0 else "  "
	var mark_d := "▶" if active == 1 else "  "
	hud.brothers.text = "%s SAM   %s %d HP\n%s DEAN  %s %d HP   [Tab wechseln]" % [
		mark_s, hp_bar(sam.hp), int(sam.hp), mark_d, hp_bar(dean.hp), int(dean.hp)]
	# EMF: Nähe zu Spur oder Gegner
	var nearest := 999.0
	if phase == 1:
		for cl in clues:
			if not cl.done:
				nearest = minf(nearest, player_pos.distance_to(cl.pos))
	for e in all_enemies():
		nearest = minf(nearest, player_pos.distance_to(e.node.position))
	var emf_range := 34.0 if active == 0 else 24.0 # Sam: besseres EMF
	emf_level = 0
	if nearest < emf_range:
		emf_level = clampi(int((1.0 - nearest / emf_range) * 5.99), 0, 5)
	emf_beep_t -= delta
	if emf_level > 0 and emf_beep_t <= 0.0:
		emf_beep_t = lerpf(1.15, 0.16, emf_level / 5.0)
		play_sfx("emf", -13.0 + emf_level * 1.6, 0.9 + emf_level * 0.14)
	var emf_text := ""
	for i in 5:
		emf_text += "#" if i < emf_level else "-"
	var dist_text := ""
	var target_pos := Vector3.ZERO
	var has_target := false
	if phase == 1:
		target_pos = cases[case_idx].place
		has_target = true
	elif phase == 3:
		target_pos = ritual_pos
		has_target = true
	if has_target:
		dist_text = "  ·  Ziel %d m" % int(player_pos.distance_to(target_pos))
	hud.ammo.text = "EMF [%s]%s\nSalzpatronen %d / %d%s\nF Eisen · Q Weihwasser%s" % [
		emf_text, dist_text, ammo, shells,
		"  (lädt…)" if reloading > 0 else "",
		"  ·  %d km/h" % int(abs(impala_speed) * 3.6) if driving else ""]

func hp_bar(hp: float) -> String:
	var filled := clampi(int(hp / 20.0), 0, 5)
	var s := "["
	for i in 5:
		s += "#" if i < filled else "-"
	return s + "]"

func update_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		e.t += delta
		e.node.position += e.vel * delta
		e.vel.y -= 4.5 * delta
		if e.t >= e.life:
			e.node.queue_free()
			effects.remove_at(i)
	for i in range(tracers.size() - 1, -1, -1):
		var t: Dictionary = tracers[i]
		t.t += delta
		if t.t > 0.07:
			t.node.queue_free()
			tracers.remove_at(i)

# ---------------------------------------------------------------- Autotest
func run_autotest() -> void:
	start_game(0, 1)
	await get_tree().create_timer(0.4).timeout
	assert(state == "play")
	assert(cases.size() == 9)
	# Spuren einsammeln simulieren
	for cl in clues:
		player_pos = cl.pos
		Input.action_press("ui_accept") # Platzhalter, Logik direkt:
		cl.done = true
		clues_found += 1
	phase = 2
	spawn_enemy()
	assert(enemy != null)
	# Boss schwächen bis Ritual-Phase
	damage_enemy(enemy, 999.0, true)
	assert(phase == 3, "Ritual-Phase muss starten")
	ritual_progress = 1.0
	complete_case()
	assert(phase == 4)
	# Bruderwechsel + Impala
	switch_brother()
	assert(active == 0)
	driving = true
	impala_speed = 12.0
	update_driving(0.1)
	driving = false
	# Alle Fälle laden
	for i in cases.size():
		start_case(i)
		assert(clues.size() == 3)
	print("AUTOTEST OK: 9 Faelle, Kampf, Ritual, Bruderwechsel, Impala")
	get_tree().quit()
