extends Node3D
## SUPERNATURAL – Die Jagd
## 3D-Fan-Spiel für Sanny. Sam & Dean Winchester, Kampagne aus Staffel 1–3.
## Alles prozedural aufgebaut (Godot 4, Forward+).

const WORLD := 95.0
const EpisodesData = preload("res://Episodes.gd")
const STORY_TEXTS := [
	"Lawrence, Kansas, 1983. Mary Winchester verbrennt an der Decke des Kinderzimmers. Zweiundzwanzig Jahre später holt Dean seinen Bruder Sam aus Stanford: Ihr Vater ist auf einer Jagd verschwunden. In Jericho jagt die Frau in Weiß Männer auf der Centennial Bridge. Und Sam ahnt nicht, dass er alles verlieren wird.",
	"Die Brüder folgen den Koordinaten ihres Vaters nach Blackwater Ridge. In den Wäldern lebt etwas, das Stimmen imitiert und seine Beute lebendig in einer Mine lagert. Ein Wendigo – nur Feuer kann ihn töten.",
	"Meg hat John Winchester. In der Kirche stellen die Brüder ihr eine Teufelsfalle. Doch Azazel, der gelbäugige Dämon, spielt ein größeres Spiel – und ein Truck wird alles verändern.",
	"John ist tot. Er hat seine Seele für Deans Leben gegeben. Auf einem Jahrmarkt jagt ein Rakshasa in Clownsgestalt die Kinder, die ihn ins Haus einladen. Dean hasst Clowns. Sam weiß, warum.",
	"An einer Kreuzung kann man seine Seele verkaufen: zehn Jahre Leben, dann holen einen die Höllenhunde. Dean erfährt, was sein Vater für ihn getan hat. Und er hört das Kratzen an der Tür.",
	"Cold Oak. Azazel versammelt seine besonderen Kinder – und Sam stirbt in Deans Armen. Dean verkauft seine Seele, um ihn zurückzuholen: Ein Jahr bleibt ihm. Heute Nacht stirbt der gelbäugige Dämon. Für Mom. Für Jess. Für Dad.",
	"Das Teufelstor war offen, hunderte Dämonen sind entkommen – darunter die sieben Todsünden. Dean hat noch ein Jahr zu leben, und er will jeden Tag davon jagen.",
	"Gordon Walker, der Jäger, ist jetzt selbst ein Vampir. Er jagt Sam, weil er glaubt, Sam werde böse. Die Brüder müssen einen der ihren töten.",
	"Die letzte Nacht. Deans Pakt läuft um Mitternacht aus. Lilith hält seinen Vertrag, und die Höllenhunde sind schon unterwegs. Sam und Dean kämpfen um Deans Seele. Kein Ausweg für die Bösen.",
]
var settings := {"music": 0.45, "sfx": 0.85, "voice": true, "voice_vol": 1.0, "sens": 1.0, "quality": 2, "fullscreen": false}
var voice_player: AudioStreamPlayer
var bark_cd := 0.0
var step_t := 0.0
var heart_t := 0.0
var cam_shake := 0.0
var muzzle: OmniLight3D
var muzzle_t := 0.0
var menu_screens := {}
var story_root: Control
var pending_case := 0
var env_ref: Environment
var battle_mode := false
var start_brother_sel := 1
var skip_story := false
var journal_season := 1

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
	load_settings()
	build_cases()
	build_environment()
	build_world()
	build_brothers()
	build_impala()
	build_marker()
	build_audio()
	build_hud()
	build_menu()
	apply_quality()
	show_menu()
	var args := OS.get_cmdline_user_args()
	skip_story = "autotest" in args or "shot" in args
	if "shot" in args:
		settings.quality = 0
		apply_quality()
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
	cfg.load("user://save.cfg")
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.save("user://save.cfg")

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://save.cfg")
	for k in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.save("user://save.cfg")

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") == OK:
		for k in settings:
			if cfg.has_section_key("settings", k):
				settings[k] = cfg.get_value("settings", k)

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

const TEX_MAP := {
	"forest_ground_04": "grass", "grey_stone_path": "asphalt", "brown_planks_03": "planks",
	"clay_plaster": "plaster", "mossy_rock": "stone", "cobblestone_floor_08": "cobble",
	"clay_roof_tiles_02": "roof", "dirt_floor": "dirt", "bark_brown_02": "planks",
	"forest_leaves_03": "grass",
}
var pbr_cache := {}
func pbr_mat(name: String, tint: Color, uv_scale := 6.0) -> StandardMaterial3D:
	var key := name + "|" + str(tint) + "|" + str(uv_scale)
	if pbr_cache.has(key):
		return pbr_cache[key]
	var m := StandardMaterial3D.new()
	var diff = load("res://assets/tex2/" + name + "_diff.jpg")
	if diff:
		m.albedo_texture = diff
	var nor = load("res://assets/tex2/" + name + "_nor.jpg")
	if nor:
		m.normal_enabled = true
		m.normal_texture = nor
		m.normal_scale = 0.85
	var rough = load("res://assets/tex2/" + name + "_rough.jpg")
	if rough:
		m.roughness_texture = rough
	m.albedo_color = tint
	m.roughness = 0.92
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.set("texture_repeat", 1)
	pbr_cache[key] = m
	return m

func tex_mat(path: String, tint: Color, uv_scale := 6.0) -> StandardMaterial3D:
	var base := path.get_file().get_basename()
	if TEX_MAP.has(base):
		return pbr_mat(TEX_MAP[base], tint, uv_scale)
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
	env_ref = env
	var hdri = load("res://assets/night_sky.hdr")
	if hdri:
		var sky := Sky.new()
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = hdri
		pano.energy_multiplier = 1.0
		sky.sky_material = pano
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 1.2
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.008, 0.012, 0.035)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.34, 0.42, 0.62)
		env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.08, 0.16)
	env.fog_density = 0.0075
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.35, 0.45, 0.65)
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_strength = 1.15
	env.glow_bloom = 0.12
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.08
	we.environment = env
	add_child(we)
	# Mondlicht mit Schatten
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.68, 0.95)
	moon.light_energy = 1.7
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 220.0
	moon.rotation_degrees = Vector3(-52, -35, 0)
	add_child(moon)
	add_sphere(self, Vector3(-90, 78, -140), 7.0, mat(Color(0.9, 0.94, 1.0), 1, 0, 2.2))
	add_sphere(self, Vector3(-90, 78, -139), 10.5, mat(Color(0.5, 0.65, 1.0, 0.16), 1, 0, 0.8))
	# Ferne Berge / Horizont
	for i in 14:
		var a := TAU * i / 14.0
		var hill := add_sphere(self, Vector3(cos(a) * 240.0, -18, sin(a) * 240.0), rng.randf_range(55, 95),
			mat(Color(0.03, 0.05, 0.09), 1.0), Vector3(1.4, 0.42, 1.0))
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Regen
	rain = GPUParticles3D.new()
	rain.amount = 1400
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
	# Muendungsfeuer-Licht (wird beim Schuss kurz hell)
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1.0, 0.72, 0.35)
	muzzle.light_energy = 0.0
	muzzle.omni_range = 13.0
	add_child(muzzle)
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
	gm.material = pbr_mat("grass", Color(0.42, 0.5, 0.4), 52.0)
	ground.mesh = gm
	add_child(ground)
	# Straßen (Kreuz + Ring)
	var road_mat := pbr_mat("asphalt", Color(0.32, 0.33, 0.38), 34.0)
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
	build_details()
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

func find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := find_anim_player(c)
		if r:
			return r
	return null

func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := find_skeleton(c)
		if r:
			return r
	return null

func tint_model(n: Node, tint: Color) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m = mi.get_surface_override_material(i)
			if m == null:
				m = mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D:
				var dup: StandardMaterial3D = m.duplicate()
				dup.albedo_color = dup.albedo_color * tint
				mi.set_surface_override_material(i, dup)
	for c in n.get_children():
		tint_model(c, tint)

func load_character(path: String, tint: Color, height: float) -> Dictionary:
	var root := Node3D.new()
	var model_root := Node3D.new()
	root.add_child(model_root)
	var packed = load(path)
	var anim: AnimationPlayer = null
	var skel: Skeleton3D = null
	if packed is PackedScene:
		var inst = packed.instantiate()
		model_root.add_child(inst)
		var sc := height / 1.8
		inst.scale = Vector3.ONE * sc
		tint_model(inst, tint)
		hide_weapon_meshes(inst)
		anim = find_anim_player(inst)
		skel = find_skeleton(inst)
		if anim:
			for clip_name in anim.get_animation_list():
				var a := anim.get_animation(clip_name)
				if a and clip_name in ["Idle", "Walking_A", "Walking_B", "Running_A", "Running_B",
						"2H_Ranged_Shooting", "2H_Ranged_Aiming", "idle", "walk", "run"]:
					a.loop_mode = Animation.LOOP_LINEAR
	return {"node": root, "model": model_root, "anim": anim, "skel": skel, "clip": ""}

const HIDE_NODES := ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable",
	"Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff", "1H_Sword", "2H_Sword", "1H_Axe",
	"2H_Axe", "Shield", "Mage_Hat"]
func hide_weapon_meshes(n: Node) -> void:
	if (n.name in HIDE_NODES or "Joints" in n.name) and n is Node3D:
		n.visible = false
	for c in n.get_children():
		hide_weapon_meshes(c)

const CLIP_MAP := {"idle": "Idle", "walk": "Walking_A", "run": "Running_A",
	"shoot": "2H_Ranged_Shooting", "reload": "2H_Ranged_Reload",
	"melee": "1H_Melee_Attack_Slice_Horizontal", "hit": "Hit_A",
	"dodge": "Dodge_Forward", "death": "Death_A", "aim": "2H_Ranged_Aiming"}
func play_clip(ch: Dictionary, clip: String, speed := 1.0) -> void:
	var anim: AnimationPlayer = ch.get("anim")
	if anim == null:
		return
	# Clip-Namen je Modell: Idle/idle, Walk/walk, Run/run
	var want := ""
	for cand in [CLIP_MAP.get(clip, clip), clip, clip.capitalize(), clip.to_lower()]:
		if anim.has_animation(cand):
			want = cand
			break
	if want == "":
		return
	if ch.get("clip", "") != want:
		ch.clip = want
		anim.play(want, 0.28)
	anim.speed_scale = speed

func bone_attach(ch: Dictionary, bone_hint: String) -> Node3D:
	var skel: Skeleton3D = ch.get("skel")
	if skel == null:
		return null
	for i in skel.get_bone_count():
		var bn := skel.get_bone_name(i)
		if bone_hint in bn and not ("Thumb" in bn or "Index" in bn or "Middle" in bn or "Ring" in bn or "Pinky" in bn):
			var ba := BoneAttachment3D.new()
			ba.bone_name = bn
			skel.add_child(ba)
			# Mixamo-Skelett ist in cm skaliert: Anhaenge sonst 100x zu klein
			var gs := ba.global_transform.basis.get_scale()
			var holder := Node3D.new()
			if gs.x > 0.0001 and gs.x < 0.5:
				holder.scale = Vector3(1.0 / gs.x, 1.0 / gs.y, 1.0 / gs.z)
			ba.add_child(holder)
			return holder
	return null

func set_model_material(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, m)
	for c in n.get_children():
		set_model_material(c, m)

func add_hair(ch: Dictionary, who: String) -> void:
	var head_ba := bone_attach(ch, "Head")
	if head_ba == null:
		return
	var hair_colors := {"Dean": Color(0.3, 0.2, 0.11), "Sam": Color(0.22, 0.15, 0.09),
		"ghost": Color(0.05, 0.05, 0.08), "lilith": Color(0.85, 0.72, 0.4),
		"clown": Color(0.8, 0.15, 0.1), "demon": Color(0.06, 0.05, 0.05),
		"azazel": Color(0.35, 0.33, 0.3), "sin": Color(0.1, 0.07, 0.06),
		"vampire": Color(0.12, 0.1, 0.09)}
	var hc: Color = hair_colors.get(who, Color(0.2, 0.14, 0.09))
	var long_hair := who in ["Sam", "ghost", "lilith", "demon"]
	var cap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.115
	sm.height = 0.23
	sm.radial_segments = 20
	sm.rings = 12
	cap.mesh = sm
	cap.material_override = mat(hc, 0.92)
	cap.scale = Vector3(0.92, 1.02, 0.98)
	cap.position = Vector3(0, 0.055, 0.018)
	head_ba.add_child(cap)
	if long_hair:
		var back := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.11
		bm.height = 0.22
		bm.radial_segments = 16
		bm.rings = 10
		back.mesh = bm
		back.material_override = mat(hc, 0.92)
		back.scale = Vector3(0.95, 2.1, 0.55)
		back.position = Vector3(0, -0.14, 0.075)
		head_ba.add_child(back)

func apply_clothing_shader(ch: Dictionary, who: String) -> void:
	# Kleidung per Koerperzone im Shader: folgt jeder Animation perfekt
	var palettes := {
		"Dean": [Color(0.42, 0.27, 0.16), Color(0.62, 0.18, 0.16), Color(0.32, 0.21, 0.12)],
		"Sam": [Color(0.23, 0.24, 0.22), Color(0.3, 0.42, 0.58), Color(0.24, 0.16, 0.1)],
		"ghost": [Color(0.92, 0.94, 1.0), Color(0.92, 0.94, 1.0), Color(0.05, 0.05, 0.08)],
		"demon": [Color(0.08, 0.08, 0.11), Color(0.35, 0.05, 0.08), Color(0.06, 0.05, 0.05)],
		"lilith": [Color(0.95, 0.93, 0.88), Color(0.95, 0.93, 0.88), Color(0.85, 0.72, 0.4)],
		"clown": [Color(0.85, 0.62, 0.1), Color(0.7, 0.12, 0.12), Color(0.8, 0.15, 0.1)],
		"azazel": [Color(0.16, 0.14, 0.12), Color(0.55, 0.45, 0.2), Color(0.3, 0.28, 0.26)],
		"sin": [Color(0.45, 0.1, 0.1), Color(0.15, 0.05, 0.05), Color(0.1, 0.07, 0.06)],
		"vampire": [Color(0.14, 0.16, 0.22), Color(0.4, 0.08, 0.12), Color(0.12, 0.1, 0.09)],
	}
	var pal: Array = palettes.get(who, palettes["Sam"])
	var jacket: Color = pal[0]
	var shirt: Color = pal[1]
	var hair_c: Color = pal[2]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec4 jacket : source_color;
uniform vec4 shirt : source_color;
uniform vec4 jeans : source_color = vec4(0.12, 0.15, 0.27, 1.0);
uniform vec4 skin : source_color = vec4(0.93, 0.7, 0.54, 1.0);
uniform vec4 hairc : source_color;
uniform float hairline = 1.66;
uniform float beard = 0.0;
varying vec3 lp;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 45.164))) * 43758.5453); }
void vertex() { lp = VERTEX.y > 10.0 ? VERTEX * 0.01 : VERTEX; }
void fragment() {
	vec3 c = skin.rgb;
	float y = lp.y;
	float noise = 0.92 + 0.16 * hash(floor(lp * 90.0));
	if (y < 0.14) { c = vec3(0.09, 0.06, 0.04); }
	else if (y < 0.98) {
		c = jeans.rgb * noise;
		if (y > 0.9) { c *= 0.8; }
		if (abs(lp.x) < 0.012 && lp.z > 0.05) { c *= 0.75; }
	}
	else if (y < 1.52) {
		c = jacket.rgb * noise;
		if (abs(lp.x) < 0.085 && lp.z < -0.02) {
			c = shirt.rgb;
			float plaid = step(0.5, fract(lp.x * 22.0)) * 0.18 + step(0.5, fract(y * 22.0)) * 0.18;
			c *= 0.85 + plaid;
			if (abs(lp.x) < 0.008) { c *= 0.6; }
		}
		if (abs(abs(lp.x) - 0.085) < 0.006 && lp.z < -0.02) { c *= 0.55; }
	}
	if (y > 1.5 && abs(lp.x) > 0.3) { c = jacket.rgb * noise; }
	if (y > 1.52 && y < 1.56 && abs(lp.x) < 0.09 && lp.z < 0.0) { c = shirt.rgb * 0.9; }
	// Gesicht
	if (lp.z < -0.07 && y > 1.54 && y < 1.76) {
		float ax = abs(lp.x);
		if (y > 1.655 && y < 1.685 && ax > 0.022 && ax < 0.058) { c = vec3(0.08, 0.06, 0.05); }
		if (y > 1.695 && y < 1.715 && ax > 0.02 && ax < 0.062) { c = hairc.rgb; }
		if (y > 1.575 && y < 1.595 && ax < 0.032) { c = vec3(0.45, 0.22, 0.2); }
		if (beard > 0.5 && y < 1.62 && y > 1.53) { c = mix(c, hairc.rgb, 0.45); }
	}
	if (y > hairline) { c = hairc.rgb * (0.9 + 0.2 * hash(floor(lp * 140.0))); }
	if (y > 1.56 && lp.z > 0.04) { c = hairc.rgb; }
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("jacket", jacket)
	sm.set_shader_parameter("shirt", shirt)
	sm.set_shader_parameter("hairc", hair_c)
	sm.set_shader_parameter("beard", 1.0 if who in ["Dean", "azazel", "vampire"] else 0.0)
	sm.set_shader_parameter("hairline", 1.68 if who == "Dean" else (1.6 if who in ["ghost", "lilith", "Sam"] else 1.66))
	set_model_material(ch.node, sm)


func dress_character(ch: Dictionary, skin_c: Color, jacket_c: Color, shirt_c: Color,
		pants_c: Color, hair_c: Color, long_hair: bool, dress_c := Color(0, 0, 0, 0)) -> void:
	set_model_material(ch.node, mat(skin_c, 0.72))
	var jacket_m := mat(jacket_c, 0.82)
	var shirt_m := mat(shirt_c, 0.9)
	var pants_m := mat(pants_c, 0.92)
	var hair_m := mat(hair_c, 0.95)
	var boot_m := mat(Color(0.1, 0.08, 0.06), 0.85)
	# Torso: Jacke + Hemd
	var spine := bone_attach(ch, "Spine2")
	if spine:
		add_sphere(spine, Vector3(0, 0.08, 0), 0.24, jacket_m, Vector3(1.18, 1.35, 0.78))
		add_box(spine, Vector3(0, 0.05, 0.16), Vector3(0.2, 0.42, 0.07), shirt_m)
	var spine1 := bone_attach(ch, "Spine1")
	if spine1:
		add_sphere(spine1, Vector3(0, 0.02, 0), 0.21, jacket_m, Vector3(1.12, 1.15, 0.75))
	var hips := bone_attach(ch, "Hips")
	if hips:
		add_sphere(hips, Vector3(0, -0.02, 0), 0.2, pants_m, Vector3(1.15, 0.95, 0.8))
		if dress_c.a > 0:
			var skirt := add_cyl(hips, Vector3(0, -0.48, 0), 0.2, 0.52, 1.0, mat(dress_c, 0.85))
			skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Arme: Aermel
	for hint in ["LeftArm", "RightArm"]:
		var ba := bone_attach(ch, hint)
		if ba:
			add_cyl(ba, Vector3(0, 0.14, 0), 0.085, 0.075, 0.34, jacket_m)
	for hint in ["LeftForeArm", "RightForeArm"]:
		var ba2 := bone_attach(ch, hint)
		if ba2:
			add_cyl(ba2, Vector3(0, 0.12, 0), 0.068, 0.058, 0.3, jacket_m)
	# Beine: Jeans + Stiefel
	for hint in ["LeftUpLeg", "RightUpLeg"]:
		var ba3 := bone_attach(ch, hint)
		if ba3:
			add_cyl(ba3, Vector3(0, 0.2, 0), 0.105, 0.085, 0.46, pants_m)
	for hint in ["LeftLeg", "RightLeg"]:
		var ba4 := bone_attach(ch, hint)
		if ba4:
			add_cyl(ba4, Vector3(0, 0.2, 0), 0.08, 0.062, 0.44, pants_m)
	for hint in ["LeftFoot", "RightFoot"]:
		var ba5 := bone_attach(ch, hint)
		if ba5:
			add_box(ba5, Vector3(0, 0.02, 0.06), Vector3(0.11, 0.09, 0.3), boot_m)
	# Haare
	var head_ba := bone_attach(ch, "Head")
	if head_ba:
		if long_hair:
			add_sphere(head_ba, Vector3(0, 0.09, -0.03), 0.145, hair_m, Vector3(1.04, 1.14, 1.04))
			add_box(head_ba, Vector3(0, -0.16, -0.1), Vector3(0.27, 0.46, 0.1), hair_m)
			for side in [-1, 1]:
				add_box(head_ba, Vector3(side * 0.135, -0.1, 0.01), Vector3(0.06, 0.36, 0.15), hair_m)
		else:
			add_sphere(head_ba, Vector3(0, 0.1, -0.02), 0.14, hair_m, Vector3(1.0, 0.86, 1.0))

func make_brother(bname: String, height: float, jacket: Color, hair: Color, long_hair: bool) -> Dictionary:
	var ch := load_character("res://assets/models/Xbot.glb", Color.WHITE, height)
	apply_clothing_shader(ch, bname)
	add_hair(ch, bname)
	var n: Node3D = ch.node
	add_child(n)
	if bname == "Dean":
		n.scale = Vector3(1.1, 1.0, 1.1)
	# Salzflinte in der rechten Hand
	var hand_ba := bone_attach(ch, "RightHand")
	var gun_parent: Node3D = hand_ba if hand_ba else ch.model
	var gun := Node3D.new()
	gun.position = Vector3(0, 0.02, 0.05) if hand_ba else Vector3(0.42, 1.05, 0.15)
	gun.rotation_degrees = Vector3(90, 0, 0) if hand_ba else Vector3.ZERO
	gun_parent.add_child(gun)
	var steel := mat(Color(0.09, 0.09, 0.11), 0.32, 0.85)
	var wood := pbr_mat("planks", Color(0.55, 0.38, 0.24), 1.0)
	add_cyl(gun, Vector3(0, 0.03, 0.42), 0.028, 0.028, 0.72, steel).rotation.x = PI / 2
	add_cyl(gun, Vector3(0, -0.015, 0.34), 0.024, 0.024, 0.5, steel).rotation.x = PI / 2
	add_box(gun, Vector3(0, -0.01, 0.08), Vector3(0.055, 0.09, 0.24), wood)
	add_box(gun, Vector3(0, -0.05, -0.16), Vector3(0.05, 0.13, 0.3), wood).rotation.x = 0.35
	ch["gun"] = gun
	# Deans Amulett
	if bname == "Dean":
		var chest_ba := bone_attach(ch, "Spine2")
		if chest_ba:
			add_sphere(chest_ba, Vector3(0, 0.12, 0.17), 0.035, mat(Color(0.9, 0.72, 0.3), 0.25, 0.9, 0.7))
	# Namensschild
	var tag := add_label3d(n, Vector3(0, height + 0.42, 0), bname.to_upper(), 56,
		Color(0.55, 0.85, 1.0) if bname == "Sam" else Color(1.0, 0.72, 0.4))
	tag.pixel_size = 0.004
	play_clip(ch, "idle")
	return {"name": bname, "node": n, "hp": 100.0, "maxhp": 100.0, "parts": {},
		"walk": 0.0, "height": height, "shoot_anim": 0.0, "ch": ch, "speed_now": 0.0, "melee_anim": 0.0}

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
	if kind in ["ghost", "demon", "clown", "azazel", "sin", "vampire", "lilith"]:
		var h := 1.95
		match kind:
			"lilith": h = 1.58
			"azazel": h = 2.02
			"sin": h = 2.08
			"ghost": h = 1.88
		var ch := load_character("res://assets/models/Xbot.glb", Color.WHITE, h)
		apply_clothing_shader(ch, kind)
		add_hair(ch, kind)
		n.add_child(ch.node)
		n.set_meta("ch", ch)
		play_clip(ch, "run", 1.0)
		# Augen am Kopf: schwarz / gelb / weiss / rot
		var eye_color := Color(0.02, 0.02, 0.02)
		if kind == "azazel":
			eye_color = Color(1.0, 0.8, 0.1)
		elif kind == "lilith":
			eye_color = Color(0.97, 0.97, 0.97)
		elif kind == "vampire":
			eye_color = Color(0.85, 0.1, 0.1)
		elif kind == "ghost":
			eye_color = Color(0.1, 0.12, 0.2)
		var head_ba := bone_attach(ch, "Head")
		if head_ba:
			for side in [-1, 1]:
				add_sphere(head_ba, Vector3(side * 0.07, 0.05, 0.16), 0.032, mat(eye_color, 0.25, 0, 2.2))
			if kind == "clown":
				add_sphere(head_ba, Vector3(0, -0.01, 0.15), 0.042, mat(Color(0.92, 0.08, 0.08), 0.4, 0, 0.6))
				for side in [-1, 1]:
					add_sphere(head_ba, Vector3(side * 0.15, 0.13, 0), 0.095, mat(Color(0.85, 0.18, 0.08), 0.95))
			if kind == "ghost":
				add_box(head_ba, Vector3(0, -0.22, -0.09), Vector3(0.3, 0.62, 0.1), mat(Color(0.06, 0.05, 0.05, 0.92)))
			if kind == "vampire":
				for side in [-1, 1]:
					add_cyl(head_ba, Vector3(side * 0.04, -0.09, 0.13), 0.002, 0.013, 0.08, mat(Color(0.96, 0.96, 0.92)))
		# Geist/Lilith: unheimliches Leuchten
		if kind in ["ghost", "lilith"]:
			var gl := OmniLight3D.new()
			gl.position = Vector3(0, 1.5, 0)
			gl.light_color = Color(0.65, 0.8, 1.0) if kind == "ghost" else Color(1.0, 0.85, 0.7)
			gl.light_energy = 0.85
			gl.omni_range = 6.5
			n.add_child(gl)
	elif kind == "wendigo":
		var fur := pbr_mat("dirt", Color(0.62, 0.56, 0.46), 2.0)
		add_cyl(n, Vector3(0, 1.5, 0), 0.3, 0.48, 2.1, fur)
		add_sphere(n, Vector3(0, 2.85, 0), 0.24, mat(Color(0.78, 0.7, 0.56)), Vector3(0.85, 1.25, 1.1))
		add_box(n, Vector3(0, 2.62, 0.18), Vector3(0.2, 0.16, 0.34), mat(Color(0.7, 0.62, 0.48)))
		for side in [-1, 1]:
			add_sphere(n, Vector3(side * 0.1, 2.92, 0.2), 0.045, mat(Color(1, 0.2, 0.1), 0.3, 0, 2.6))
			var arm := add_cyl(n, Vector3(side * 0.55, 1.7, 0), 0.05, 0.09, 2.0, fur)
			arm.rotation.z = side * 0.35
			for c in 3:
				var claw := add_cyl(n, Vector3(side * 0.85 + (c - 1) * 0.09, 0.62, 0.05), 0.005, 0.03, 0.34,
					mat(Color(0.9, 0.88, 0.8)))
				claw.rotation.x = 0.4
			var antler := add_cyl(n, Vector3(side * 0.22, 3.35, -0.05), 0.01, 0.05, 0.9, mat(Color(0.62, 0.54, 0.42)))
			antler.rotation.z = side * -0.55
			var antler2 := add_cyl(n, Vector3(side * 0.42, 3.55, -0.05), 0.008, 0.03, 0.55, mat(Color(0.62, 0.54, 0.42)))
			antler2.rotation.z = side * -1.15
		for side in [-1, 1]:
			add_cyl(n, Vector3(side * 0.2, 0.45, 0), 0.07, 0.11, 0.95, fur)
	elif kind == "hellhound":
		var fur2 := mat(Color(0.08, 0.05, 0.05, 0.55), 0.95, 0, 0.25)
		add_box(n, Vector3(0, 0.85, 0), Vector3(0.75, 0.8, 1.7), fur2)
		add_box(n, Vector3(0, 1.15, 1.05), Vector3(0.55, 0.55, 0.8), fur2)
		add_box(n, Vector3(0, 0.95, 1.5), Vector3(0.34, 0.3, 0.45), fur2)
		for side in [-1, 1]:
			add_sphere(n, Vector3(side * 0.16, 1.28, 1.42), 0.06, mat(Color(1, 0.1, 0.05), 0.3, 0, 3.2))
			var ear := add_cyl(n, Vector3(side * 0.2, 1.62, 0.85), 0.01, 0.1, 0.4, fur2)
			ear.rotation.z = side * 0.3
			for zz in [0.6, -0.6]:
				add_cyl(n, Vector3(side * 0.28, 0.35, zz), 0.07, 0.1, 0.75, fur2)
			for t_i in 3:
				add_cyl(n, Vector3(side * 0.1, 0.78, 1.55 + t_i * 0.1), 0.002, 0.016, 0.11, mat(Color(0.92, 0.9, 0.82)))
		var tail := add_cyl(n, Vector3(0, 1.1, -1.05), 0.02, 0.07, 0.9, fur2)
		tail.rotation.x = -0.9
		var gl2 := OmniLight3D.new()
		gl2.position = Vector3(0, 1.1, 0.8)
		gl2.light_color = Color(0.9, 0.25, 0.15)
		gl2.light_energy = 0.6
		gl2.omni_range = 5.0
		n.add_child(gl2)
	return n

# ---------------------------------------------------------------- Audio
func build_audio() -> void:
	for name in ["shotgun", "reload", "emf", "ghost", "exorcism", "hurt", "splash", "thunder",
			"swing", "scream", "monster", "stinger", "solved", "heartbeat", "ui_click", "ui_hover",
			"step0", "step1", "step2", "step3"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio2/" + name + ".ogg")
		add_child(p)
		players[name] = p
	for name in ["wind", "rain", "engine", "menu_music", "battle_music"]:
		var p := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load("res://assets/audio2/" + name + ".ogg")
		if stream:
			stream.loop = true
		p.stream = stream
		add_child(p)
		players[name] = p
	players.wind.volume_db = -30.0
	players.rain.volume_db = -34.0
	for nm in ["wind", "rain"]:
		if players[nm].stream:
			players[nm].play()
	players.engine.volume_db = -40.0
	players.menu_music.volume_db = -60.0
	players.battle_music.volume_db = -60.0
	voice_player = AudioStreamPlayer.new()
	add_child(voice_player)
	apply_audio_settings()

func apply_audio_settings() -> void:
	var mv := linear_to_db(maxf(settings.music, 0.001))
	if players.has("menu_music"):
		players.menu_music.volume_db = mv - 16.0 if not battle_mode else -60.0
		players.battle_music.volume_db = mv - 14.0 if battle_mode else -60.0

func set_battle_music(on: bool) -> void:
	battle_mode = on
	for nm in ["menu_music", "battle_music"]:
		if players[nm].stream and not players[nm].playing:
			players[nm].play()
	apply_audio_settings()

func play_sfx(name: String, vol := 0.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = players.get(name)
	if p and p.stream:
		p.volume_db = vol + linear_to_db(maxf(settings.sfx, 0.001))
		p.pitch_scale = pitch * rng.randf_range(0.96, 1.04)
		p.play()

func play_voice(id: String) -> float:
	if not settings.voice or id == "":
		return 0.0
	var stream = load("res://assets/voice/" + id + ".ogg")
	if stream == null:
		return 0.0
	voice_player.stream = stream
	voice_player.volume_db = linear_to_db(maxf(settings.voice_vol, 0.001)) - 1.0
	voice_player.play()
	return stream.get_length()

const BARKS := {
	"clue": [["Dean", "Da ist was. Salzspur und Schwefel. Klassisch.", "bark_clue_dean"],
		["Sam", "EMF schlägt aus. Hier war etwas Übernatürliches.", "bark_clue_sam"]],
	"boss": [["Dean", "Da ist es! Waffen bereit, Sammy!", "bark_boss_dean"],
		["Sam", "Es ist hier! Bleib hinter mir, Dean!", "bark_boss_sam"]],
	"ritual": [["Dean", "Jetzt, Sam! Das Ritual! Ich halte es auf!", "bark_ritual_dean"],
		["Sam", "Jetzt! Ich spreche das Ritual, deck mich!", "bark_ritual_sam"]],
	"hurt": [["Dean", "Verdammt! Das hat gesessen.", "bark_hurt_dean"],
		["Sam", "Ah! Dean, ich brauche Hilfe!", "bark_hurt_sam"]],
	"reload": [["Dean", "Nachladen! Deckung!", "bark_reload_dean"],
		["Sam", "Ich lade nach, halt es auf!", "bark_reload_sam"]],
	"holy": [["Dean", "Weihwasser, du Mistvieh!", "bark_holy_dean"],
		["Sam", "Exorzisamus te, omnis immundus spiritus!", "bark_holy_sam"]],
	"melee": [["Dean", "Eisen frisst du, ja?", "bark_melee_dean"],
		["Sam", "Zurück!", "bark_melee_sam"]],
	"lowhp": [["Dean", "Sammy… mir geht es nicht gut.", "bark_lowhp_dean"],
		["Sam", "Dean… ich kann nicht mehr lange.", "bark_lowhp_sam"]],
}
func play_bark(kind: String) -> void:
	if bark_cd > 0.0 or state != "play" or dialog_t > 0.0:
		return
	var options: Array = BARKS.get(kind, [])
	if options.is_empty():
		return
	bark_cd = 7.0
	queue_dialog([options[active]])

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

func menu_screen(name: String) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(root)
	menu_screens[name] = root
	var bg := ColorRect.new()
	bg.color = Color(0.005, 0.008, 0.025, 0.55 if name == "main" else 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-520, -440)
	v.size = Vector2(1040, 880)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 11)
	root.add_child(v)
	root.visible = name == "main"
	return v

func show_screen(name: String) -> void:
	for k in menu_screens:
		menu_screens[k].visible = k == name
	play_sfx("ui_click", -8.0)
	if name == "journal":
		refresh_journal()
	if name == "cases":
		refresh_cases()

func scroll_box(parent: VBoxContainer, height: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(1000, height)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	return v

func back_button(parent: VBoxContainer) -> void:
	var b := menu_button("←  Zurück zum Hauptmenü")
	b.pressed.connect(func() -> void: show_screen("main"))
	parent.add_child(b)

func build_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu_root)
	# ---------- Hauptmenü ----------
	var v := menu_screen("main")
	v.add_child(hud_label("SUPERNATURAL", 96, Color(0.93, 0.96, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(hud_label("— DIE JAGD —  ·  Staffel 1–3  ·  Version 3  ·  für Sanny ♥", 30, Color(0.65, 0.82, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(hud_label("„Rette Menschen. Jage Dinge. Das Familiengeschäft.“", 23, Color(0.85, 0.8, 0.7), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	var btn_cont := menu_button("▶  Kampagne fortsetzen")
	btn_cont.pressed.connect(func() -> void: start_game(unlocked, start_brother_sel))
	v.add_child(btn_cont)
	var btn_new := menu_button("↺  Neue Kampagne (Staffel 1, Folge 1)")
	btn_new.pressed.connect(func() -> void: unlocked = 0; save_game(); start_game(0, start_brother_sel))
	v.add_child(btn_new)
	var btn_cases := menu_button("☠  Folgenauswahl – Fälle der Staffeln 1–3")
	btn_cases.pressed.connect(func() -> void: show_screen("cases"))
	v.add_child(btn_cases)
	var btn_journal := menu_button("📖  Story-Journal – alle 60 Folgen")
	btn_journal.pressed.connect(func() -> void: show_screen("journal"))
	v.add_child(btn_journal)
	var btn_chars := menu_button("👥  Charaktere – Sam, Dean & die anderen")
	btn_chars.pressed.connect(func() -> void: show_screen("chars"))
	v.add_child(btn_chars)
	var btn_opt := menu_button("⚙  Optionen – Sound, Stimme, Grafik")
	btn_opt.pressed.connect(func() -> void: show_screen("options"))
	v.add_child(btn_opt)
	var btn_ctrl := menu_button("🎮  Steuerung")
	btn_ctrl.pressed.connect(func() -> void: show_screen("controls"))
	v.add_child(btn_ctrl)
	var btn_quit := menu_button("✖  Beenden")
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	v.add_child(btn_quit)
	hud.menu_progress = hud_label("", 21, Color(0.75, 0.85, 0.95), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(hud.menu_progress)
	# ---------- Folgenauswahl ----------
	var cv := menu_screen("cases")
	cv.add_child(hud_label("FOLGENAUSWAHL", 52, Color.WHITE, Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	cv.add_child(hud_label("Spielbare Hauptfälle aus Staffel 1–3. Alle 60 Folgen findest du im Story-Journal.", 21, Color(0.8, 0.85, 0.95), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	var brother_row := HBoxContainer.new()
	brother_row.alignment = BoxContainer.ALIGNMENT_CENTER
	brother_row.add_theme_constant_override("separation", 12)
	cv.add_child(brother_row)
	hud.btn_sam_sel = menu_button("Als SAM starten")
	hud.btn_sam_sel.custom_minimum_size = Vector2(300, 50)
	hud.btn_sam_sel.pressed.connect(func() -> void: start_brother_sel = 0; refresh_cases())
	brother_row.add_child(hud.btn_sam_sel)
	hud.btn_dean_sel = menu_button("Als DEAN starten")
	hud.btn_dean_sel.custom_minimum_size = Vector2(300, 50)
	hud.btn_dean_sel.pressed.connect(func() -> void: start_brother_sel = 1; refresh_cases())
	brother_row.add_child(hud.btn_dean_sel)
	hud.cases_box = scroll_box(cv, 520)
	back_button(cv)
	# ---------- Story-Journal ----------
	var jv := menu_screen("journal")
	jv.add_child(hud_label("STORY-JOURNAL", 52, Color.WHITE, Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	jv.add_child(hud_label("Die komplette Geschichte von Staffel 1 Folge 1 bis Staffel 3 Folge 16. ▶ = im Spiel spielbar.", 21, Color(0.8, 0.85, 0.95), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	var season_row := HBoxContainer.new()
	season_row.alignment = BoxContainer.ALIGNMENT_CENTER
	season_row.add_theme_constant_override("separation", 12)
	jv.add_child(season_row)
	for sn in [1, 2, 3]:
		var sb := menu_button("Staffel %d" % sn)
		sb.custom_minimum_size = Vector2(220, 50)
		var captured: int = sn
		sb.pressed.connect(func() -> void: journal_season = captured; refresh_journal())
		season_row.add_child(sb)
	hud.journal_box = scroll_box(jv, 540)
	back_button(jv)
	# ---------- Charaktere ----------
	var chv := menu_screen("chars")
	chv.add_child(hud_label("CHARAKTERE", 52, Color.WHITE, Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	var chars_box := scroll_box(chv, 620)
	for entry in EpisodesData.CHARACTERS:
		var name_l := hud_label(entry[0], 27, Color(1.0, 0.78, 0.45), Vector2.ZERO)
		chars_box.add_child(name_l)
		var desc := hud_label(entry[1], 21, Color(0.9, 0.92, 0.96), Vector2.ZERO)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(980, 0)
		chars_box.add_child(desc)
	back_button(chv)
	# ---------- Optionen ----------
	var ov := menu_screen("options")
	ov.add_child(hud_label("OPTIONEN", 52, Color.WHITE, Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	add_option_slider(ov, "Musik-Lautstärke", "music", 0.0, 1.0)
	add_option_slider(ov, "Effekt-Lautstärke", "sfx", 0.0, 1.0)
	add_option_slider(ov, "Stimmen-Lautstärke", "voice_vol", 0.0, 1.0)
	add_option_slider(ov, "Maus-Empfindlichkeit", "sens", 0.4, 2.2)
	var voice_check := CheckBox.new()
	voice_check.text = "Sprachausgabe (Sam, Dean & Erzählerin)"
	voice_check.button_pressed = settings.voice
	voice_check.add_theme_font_size_override("font_size", 24)
	voice_check.toggled.connect(func(on: bool) -> void:
		settings.voice = on
		save_settings()
		if not on and voice_player:
			voice_player.stop())
	ov.add_child(voice_check)
	var quality_row := HBoxContainer.new()
	quality_row.add_theme_constant_override("separation", 12)
	ov.add_child(quality_row)
	quality_row.add_child(hud_label("Grafik-Qualität:", 24, Color.WHITE, Vector2.ZERO))
	for q in [[0, "Niedrig"], [1, "Mittel"], [2, "Hoch"]]:
		var qb := menu_button(q[1])
		qb.custom_minimum_size = Vector2(190, 50)
		var captured_q: int = q[0]
		qb.pressed.connect(func() -> void:
			settings.quality = captured_q
			save_settings()
			apply_quality())
		quality_row.add_child(qb)
	var fs_check := CheckBox.new()
	fs_check.text = "Vollbild"
	fs_check.button_pressed = settings.fullscreen
	fs_check.add_theme_font_size_override("font_size", 24)
	fs_check.toggled.connect(func(on: bool) -> void:
		settings.fullscreen = on
		save_settings()
		apply_quality())
	ov.add_child(fs_check)
	back_button(ov)
	# ---------- Steuerung ----------
	var kv := menu_screen("controls")
	kv.add_child(hud_label("STEUERUNG", 52, Color.WHITE, Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER))
	var ctrl_text := hud_label(
		"WASD / Pfeiltasten – Laufen\nMaus – Zielen (Kamera)\nLinksklick – Salzflinte schießen\nR – Nachladen\n" +
		"F – Eisen / Messing (Nahkampf)\nQ – Weihwasser (lähmt Dämonen)\nTab – Bruder wechseln (Sam ⇄ Dean)\n" +
		"E – Spur untersuchen / Ritual halten\nV – Impala ein-/aussteigen, WASD fahren, Leertaste bremsen\n" +
		"Shift – Sprinten\nLeertaste – Ausweichrolle\nL – Taschenlampe an/aus\nMausrad – Kamera-Distanz\n" +
		"Enter – Dialog weiter\nEsc – Pause\n\nFolge dem blauen Lichtstrahl zum Fall. Das EMF-Gerät piept schneller, je näher das Böse ist.",
		25, Color(0.92, 0.94, 0.98), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	kv.add_child(ctrl_text)
	back_button(kv)
	# ---------- Story-Intro ----------
	story_root = Control.new()
	story_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(story_root)
	var sbg := ColorRect.new()
	sbg.color = Color(0.002, 0.004, 0.014, 0.9)
	sbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	story_root.add_child(sbg)
	var sv := VBoxContainer.new()
	sv.set_anchors_preset(Control.PRESET_CENTER)
	sv.position = Vector2(-560, -400)
	sv.size = Vector2(1120, 800)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 18)
	story_root.add_child(sv)
	hud.story_title = hud_label("", 56, Color(0.93, 0.96, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	sv.add_child(hud.story_title)
	hud.story_ep = hud_label("", 27, Color(0.65, 0.82, 1.0), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	sv.add_child(hud.story_ep)
	hud.story_text = hud_label("", 27, Color(0.92, 0.9, 0.84), Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)
	hud.story_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.story_text.custom_minimum_size = Vector2(1080, 0)
	sv.add_child(hud.story_text)
	var btn_begin := menu_button("▶  Fall beginnen")
	btn_begin.pressed.connect(begin_case)
	sv.add_child(btn_begin)
	var btn_skip := menu_button("⏭  Erzählerin überspringen")
	btn_skip.pressed.connect(func() -> void:
		if voice_player:
			voice_player.stop())
	sv.add_child(btn_skip)
	story_root.visible = false
	# ---------- Pause ----------
	pause_root = Control.new()
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(pause_root)
	var pbg := ColorRect.new()
	pbg.color = Color(0.005, 0.01, 0.03, 0.78)
	pbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(pbg)
	var pv := VBoxContainer.new()
	pv.set_anchors_preset(Control.PRESET_CENTER)
	pv.position = Vector2(-240, -260)
	pv.size = Vector2(480, 520)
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
	var btn_voice := menu_button("Sprachausgabe an/aus")
	btn_voice.pressed.connect(func() -> void:
		settings.voice = not settings.voice
		save_settings()
		if not settings.voice and voice_player:
			voice_player.stop())
	pv.add_child(btn_voice)
	var btn_menu := menu_button("Zum Hauptmenü")
	btn_menu.pressed.connect(show_menu)
	pv.add_child(btn_menu)
	pause_root.visible = false

func add_option_slider(parent: VBoxContainer, label: String, key: String, mn: float, mx: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var l := hud_label(label, 24, Color.WHITE, Vector2.ZERO)
	l.custom_minimum_size = Vector2(380, 0)
	row.add_child(l)
	var slider := HSlider.new()
	slider.min_value = mn
	slider.max_value = mx
	slider.step = 0.01
	slider.value = settings[key]
	slider.custom_minimum_size = Vector2(420, 40)
	slider.value_changed.connect(func(val: float) -> void:
		settings[key] = val
		save_settings()
		apply_audio_settings())
	row.add_child(slider)

func refresh_cases() -> void:
	hud.btn_sam_sel.text = ("✔ " if start_brother_sel == 0 else "") + "Als SAM starten"
	hud.btn_dean_sel.text = ("✔ " if start_brother_sel == 1 else "") + "Als DEAN starten"
	for c in hud.cases_box.get_children():
		c.queue_free()
	for i in cases.size():
		var c: Dictionary = cases[i]
		var locked := i > unlocked
		var b := menu_button("%s  %s – %s%s" % ["🔒" if locked else "▶", c.ep, c.title,
			"  (noch gesperrt)" if locked else ""])
		b.custom_minimum_size = Vector2(980, 52)
		b.disabled = locked
		var captured: int = i
		b.pressed.connect(func() -> void: start_game(captured, start_brother_sel))
		hud.cases_box.add_child(b)

func refresh_journal() -> void:
	for c in hud.journal_box.get_children():
		c.queue_free()
	for ep in EpisodesData.EPISODES:
		if ep[0] != journal_season:
			continue
		var playable: int = ep[5]
		var head := hud_label("%s S%02dE%02d · %s – %s" % ["▶" if playable >= 0 else "·",
			ep[0], ep[1], ep[2], ep[3]], 26,
			Color(1.0, 0.8, 0.45) if playable >= 0 else Color(0.75, 0.85, 1.0), Vector2.ZERO)
		hud.journal_box.add_child(head)
		var body := hud_label(ep[4], 20, Color(0.88, 0.9, 0.94), Vector2.ZERO)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(980, 0)
		hud.journal_box.add_child(body)
		if playable >= 0:
			var b := menu_button("▶  Diese Folge spielen")
			b.custom_minimum_size = Vector2(420, 46)
			var captured: int = playable
			b.pressed.connect(func() -> void: start_game(captured, start_brother_sel))
			hud.journal_box.add_child(b)

func apply_quality() -> void:
	if env_ref:
		var q: int = settings.quality
		env_ref.ssao_enabled = q >= 1
		env_ref.ssil_enabled = q >= 2
		env_ref.volumetric_fog_enabled = q >= 1
		env_ref.glow_enabled = q >= 1
	if rain:
		rain.amount = [500, 1000, 1600][clampi(settings.quality, 0, 2)]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen
		else DisplayServer.WINDOW_MODE_WINDOWED)

func show_menu() -> void:
	state = "menu"
	driving = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_root.visible = true
	story_root.visible = false
	pause_root.visible = false
	hud.layer.visible = false
	show_screen("main")
	hud.menu_progress.text = "Fortschritt: Fall %d von %d freigeschaltet (%s)  ·  Startbruder: %s" % [
		mini(unlocked + 1, cases.size()), cases.size(),
		cases[mini(unlocked, cases.size() - 1)].title,
		"Dean" if start_brother_sel == 1 else "Sam"]
	set_battle_music(false)
	players.engine.stop()
	if voice_player:
		voice_player.stop()

func resume_game() -> void:
	if state in ["pause", "dead"]:
		state = "play"
	pause_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- Spielfluss
func start_game(from_case: int, start_brother := 1) -> void:
	active = start_brother
	start_brother_sel = start_brother
	menu_root.visible = false
	pause_root.visible = false
	hud.layer.visible = true
	player_pos = Vector3(0, 0, 26)
	cam_yaw = 0.0
	for i in 2:
		brothers[i].hp = brothers[i].maxhp
	ammo = 6
	shells = 60
	pending_case = clampi(from_case, 0, cases.size() - 1)
	if skip_story:
		state = "play"
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		start_case(pending_case)
	else:
		state = "story"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var c: Dictionary = cases[pending_case]
		hud.story_title.text = c.title.to_upper()
		hud.story_ep.text = c.ep + "  ·  Staffel %d" % c.season
		hud.story_text.text = STORY_TEXTS[pending_case]
		story_root.visible = true
		set_battle_music(false)
		play_voice("story%d" % pending_case)

func begin_case() -> void:
	story_root.visible = false
	if voice_player:
		voice_player.stop()
	state = "play"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	play_sfx("ui_click", -6.0)
	start_case(pending_case)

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
	queue_dialog(c.intro, "case%d_intro" % idx)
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

func queue_dialog(lines: Array, voice_prefix := "") -> void:
	for i in lines.size():
		var line: Array = lines[i].duplicate()
		if voice_prefix != "" and line.size() < 3:
			line.append(voice_prefix + str(i))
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
	var vlen := 0.0
	if line.size() > 2:
		vlen = play_voice(line[2])
	dialog_t = maxf(3.4, vlen + 0.5)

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
		"name": c.enemy, "walk": 0.0, "ch": node.get_meta("ch") if node.has_meta("ch") else {}}
	hud.enemy_bar.visible = true
	hud.enemy_name.text = "☠ " + c.enemy
	play_sfx("ghost", -2.0)
	play_sfx("stinger", -7.0)
	play_sfx("monster", -6.0, 0.9)
	set_battle_music(true)
	play_bark("boss")
	# Bei Sünden/Vampir/Lilith: zwei Diener
	if c.kind in ["sin", "vampire", "lilith"]:
		for i in 2:
			var mn := make_enemy("demon", Color(0.12, 0.1, 0.14), 0.98)
			mn.position = c.place + Vector3(-6 + i * 12, 0, -4)
			minions.append({"node": mn, "hp": 55.0, "maxhp": 55.0, "kind": "demon",
				"speed": 4.0, "dmg": 10, "attack_cd": 1.5, "stun": 0.0, "flicker": 0.0,
				"name": "Dämon", "walk": 0.0, "ch": mn.get_meta("ch") if mn.has_meta("ch") else {}})

func complete_case() -> void:
	phase = 4
	var c: Dictionary = cases[case_idx]
	clear_enemy()
	ritual_node.visible = false
	marker.visible = false
	set_battle_music(false)
	play_sfx("exorcism", -3.0)
	play_sfx("solved", -5.0)
	queue_dialog(c.outro, "case%d_outro" % case_idx)
	for i in 2:
		brothers[i].hp = minf(brothers[i].maxhp, brothers[i].hp + 55.0)
	shells += 24
	if case_idx + 1 < cases.size():
		unlocked = maxi(unlocked, case_idx + 1)
		save_game()
		show_title_card("FALL GELÖST ✔\n%s" % c.title)
		update_objective()
		await get_tree().create_timer(7.5).timeout
		if state == "play" and phase == 4:
			start_game(case_idx + 1, active)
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
		cam_yaw -= event.relative.x * 0.0026 * settings.sens
		cam_pitch = clamp(cam_pitch - event.relative.y * 0.0022 * settings.sens, -1.05, 0.55)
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
		"Ich übernehme." if active == 0 else "Lass mich mal, Sammy.",
		"bark_switch_sam" if active == 0 else "bark_switch_dean"]])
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
	muzzle.position = player_pos + aim_direction() * 1.1 + Vector3(0, 1.55, 0)
	muzzle.light_energy = 5.5
	muzzle_t = 0.07
	cam_shake = maxf(cam_shake, 0.32)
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
	play_bark("reload")

func melee() -> void:
	if melee_cd > 0.0 or driving:
		return
	melee_cd = 0.55
	brothers[active].melee_anim = 0.3
	play_sfx("swing", -6.0)
	play_bark("melee")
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
	play_bark("holy")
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
			play_bark("ritual")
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
	cam_shake = 0.55
	play_bark("hurt")
	if brothers[active].hp <= 0.0:
		brothers[active].hp = 0.0
		if brothers[1 - active].hp > 0.0:
			queue_dialog([[brothers[1 - active].name, "Nein! Ich hab dich – bleib bei mir!",
			"bark_rescue_dean" if active == 0 else "bark_rescue_sam"]])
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
		for b in brothers:
			b.speed_now = 0.0
			animate_brother(b, false, delta)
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
	bark_cd = maxf(0, bark_cd - delta)
	cam_shake = maxf(0, cam_shake - delta * 1.8)
	if muzzle_t > 0.0:
		muzzle_t -= delta
		if muzzle_t <= 0.0:
			muzzle.light_energy = 0.0
	if brothers[active].hp < 32.0 and not driving:
		heart_t -= delta
		if heart_t <= 0.0:
			heart_t = 0.95
			play_sfx("heartbeat", -7.0)
			play_bark("lowhp")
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
	brothers[active].speed_now = speed if move.length() > 0 else 0.0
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
	if move.length() > 0 and dodge_t <= 0.0:
		step_t -= delta * speed
		if step_t <= 0.0:
			step_t = 2.6
			play_sfx("step%d" % rng.randi_range(0, 3), -17.0, rng.randf_range(0.92, 1.08))
	# Taschenlampe
	flashlight.visible = flash_on
	flashlight.position = player_pos + Vector3(0, 1.7, 0)
	var look := player_pos + aim_direction() * 20.0 + Vector3(0, 1.2, 0)
	flashlight.look_at(look, Vector3.UP)

func animate_brother(b: Dictionary, moving: bool, delta: float) -> void:
	b.shoot_anim = maxf(0, b.shoot_anim - delta)
	b.melee_anim = maxf(0, b.get("melee_anim", 0.0) - delta)
	var ch: Dictionary = b.ch
	var sp: float = b.get("speed_now", 0.0)
	if b == brothers[active] and dodge_t > 0.05:
		play_clip(ch, "dodge", 1.5)
	elif b.shoot_anim > 0.12:
		play_clip(ch, "shoot", 1.6)
	elif b.melee_anim > 0.05:
		play_clip(ch, "melee", 1.7)
	elif b == brothers[active] and reloading > 0.0:
		play_clip(ch, "reload", 1.15)
	elif not moving or sp < 0.4:
		play_clip(ch, "idle", 1.0)
	elif sp < 6.4:
		play_clip(ch, "walk", clamp(sp / 4.6, 0.7, 1.5))
	else:
		play_clip(ch, "run", clamp(sp / 8.2, 0.8, 1.35))
	# Rueckstoss / Nahkampf-Schwung ueber Modell-Pitch
	var model: Node3D = ch.model
	var target_pitch := 0.0
	if b.shoot_anim > 0:
		target_pitch = -0.16 * (b.shoot_anim / 0.35)
	if b.melee_anim > 0:
		target_pitch = 0.34 * sin((0.3 - b.melee_anim) / 0.3 * PI)
	model.rotation.x = lerpf(model.rotation.x, target_pitch, delta * 16.0)
	model.position.y = 0.0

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
		comp.speed_now = sp
		animate_brother(comp, true, delta)
	else:
		comp.speed_now = 0.0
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
		if e.get("ch", {}).size() > 0:
			if e.stun > 0.0:
				play_clip(e.ch, "idle", 0.6)
			elif dist > 2.0:
				play_clip(e.ch, "run", clamp(e.speed / 4.6, 0.75, 1.4))
			else:
				play_clip(e.ch, "idle", 1.3)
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
				queue_dialog([["Dean", "Pass auf Baby auf, Sammy.", "bark_impala_out"]])
			elif player_pos.distance_to(impala_pos) < 4.2:
				driving = true
				for hl in headlights:
					hl.light_energy = 4.2
				queue_dialog([["Dean", "Steig ein. Wir haben einen Fall.", "bark_impala_dean"]])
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
					play_bark("clue")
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
	if cam_shake > 0.0:
		cam.position += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * cam_shake * 0.14
	cam.look_at(target + aim_offset(), Vector3.UP)
	var target_fov := 62.0
	if driving:
		target_fov += clamp(abs(impala_speed) / 27.0, 0, 1) * 9.0
	elif Input.is_key_pressed(KEY_SHIFT) and input_dir().length() > 0:
		target_fov += 5.0
	if dodge_t > 0.0:
		target_fov += 6.0
	cam.fov = lerpf(cam.fov, target_fov, delta * 6.0)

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
	var on_target := false
	for e in all_enemies():
		var to_e: Vector3 = (e.node.position + Vector3(0, 1.2, 0)) - (player_pos + Vector3(0, 1.55, 0))
		if to_e.length() < 42.0 and aim_direction().dot(to_e.normalized()) > 0.965:
			on_target = true
	hud.cross.add_theme_color_override("font_color",
		Color(1.0, 0.3, 0.25, 0.95) if on_target else Color(0.8, 0.92, 1.0, 0.9))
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


# ---------------------------------------------------------------- Stadt-Details (V2)
func build_details() -> void:
	var concrete := pbr_mat("concrete", Color(0.62, 0.63, 0.66), 8.0)
	var brick := pbr_mat("brick", Color(0.72, 0.6, 0.55), 3.0)
	var metal := pbr_mat("metal", Color(0.55, 0.58, 0.62), 2.0)
	# Gehwege entlang der Hauptstrassen
	for side in [-1, 1]:
		add_box(self, Vector3(side * 6.2, 0.09, 0), Vector3(3.2, 0.18, WORLD * 2), concrete)
		add_box(self, Vector3(0, 0.09, side * 6.2), Vector3(WORLD * 2, 0.18, 3.2), concrete)
	# Pfuetzen (reflektierend)
	var puddle := mat(Color(0.1, 0.16, 0.3), 0.05, 0.9, 0.25)
	for i in 26:
		var p := Vector3(rng.randf_range(-70, 70), 0.1, rng.randf_range(-80, 85))
		var disc := add_cyl(self, p, rng.randf_range(0.8, 2.2), rng.randf_range(0.8, 2.2), 0.03, puddle)
		disc.scale.z = rng.randf_range(0.5, 0.9)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Strommasten + Leitungen
	var pole_m := pbr_mat("planks", Color(0.4, 0.32, 0.24), 2.0)
	var wire_m := mat(Color(0.02, 0.02, 0.03), 0.6, 0.4)
	var prev_top := Vector3.ZERO
	for i in range(-5, 6):
		var p := Vector3(8.5, 0, i * 17.0)
		add_cyl(self, p + Vector3(0, 4.2, 0), 0.12, 0.16, 8.4, pole_m)
		add_box(self, p + Vector3(0, 7.9, 0), Vector3(2.6, 0.14, 0.14), pole_m)
		var top := p + Vector3(-1.1, 7.95, 0)
		if prev_top != Vector3.ZERO:
			var mid := (prev_top + top) / 2.0 + Vector3(0, -0.7, 0)
			var wire := add_box(self, mid, Vector3(0.03, 0.03, prev_top.distance_to(top)), wire_m)
			wire.look_at_from_position(mid, top, Vector3.UP)
			var top2 := p + Vector3(1.1, 7.95, 0)
			var prev2 := prev_top + Vector3(2.2, 0, 0)
			var mid2 := (prev2 + top2) / 2.0 + Vector3(0, -0.7, 0)
			var wire2 := add_box(self, mid2, Vector3(0.03, 0.03, prev2.distance_to(top2)), wire_m)
			wire2.look_at_from_position(mid2, top2, Vector3.UP)
		prev_top = top
	# Geparkte Autos
	for spec in [[Vector3(-12, 0, 30), 1.57, Color(0.25, 0.3, 0.45)], [Vector3(14, 0, 30), 1.57, Color(0.4, 0.12, 0.12)],
			[Vector3(-33, 0, 30), 1.57, Color(0.3, 0.32, 0.3)], [Vector3(38, 0, -12), 0.0, Color(0.16, 0.2, 0.16)],
			[Vector3(-38, 0, 12), 0.0, Color(0.45, 0.4, 0.3)]]:
		parked_car(spec[0], spec[1], spec[2])
	# Container, Tonnen, Kisten
	for spec in [[Vector3(48, 0, 52), Color(0.2, 0.35, 0.3)], [Vector3(-48, 0, -34), Color(0.4, 0.22, 0.14)],
			[Vector3(60, 0, 24), Color(0.25, 0.28, 0.4)]]:
		var cont := add_box(self, spec[0] + Vector3(0, 1.3, 0), Vector3(6, 2.6, 2.5), mat(spec[1], 0.55, 0.55))
		cont.rotation.y = rng.randf_range(-0.3, 0.3)
		add_obstacle(spec[0], Vector3(3.1, 0, 1.4))
	for i in 22:
		var p := Vector3(rng.randf_range(-75, 75), 0, rng.randf_range(-85, 88))
		if abs(p.x) < 8 or abs(p.z) < 8:
			continue
		add_cyl(self, p + Vector3(0, 0.45, 0), 0.32, 0.32, 0.9, metal)
	for i in 18:
		var p2 := Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-80, 85))
		if abs(p2.x) < 8 or abs(p2.z) < 8:
			continue
		var crate := add_box(self, p2 + Vector3(0, 0.4, 0), Vector3(0.85, 0.85, 0.85), pbr_mat("planks", Color(0.7, 0.58, 0.42), 1.0))
		crate.rotation.y = rng.randf_range(0, TAU)
	# Zusaetzliche Haeuser mit Backstein (Strassenzug)
	for spec in [[Vector3(-24, 0, -18), Vector3(13, 7, 10)], [Vector3(24, 0, -20), Vector3(12, 6, 10)],
			[Vector3(26, 0, 22), Vector3(12, 7.5, 10)], [Vector3(-26, 0, 58), Vector3(14, 6, 10)],
			[Vector3(30, 0, 58), Vector3(12, 8, 10)], [Vector3(-58, 0, 30), Vector3(12, 6.5, 10)]]:
		building(spec[0], spec[1], brick, Color(0.3, 0.24, 0.26))
	# Grasbueschel (instanziiert)
	var tuft_mesh := BoxMesh.new()
	tuft_mesh.size = Vector3(0.5, 0.55, 0.5)
	tuft_mesh.material = pbr_mat("grass", Color(0.5, 0.62, 0.42), 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tuft_mesh
	mm.instance_count = 700
	for i in 700:
		var p := Vector3(rng.randf_range(-92, 92), 0.24, rng.randf_range(-92, 92))
		if abs(p.x) < 7.5 or abs(p.z) < 7.5:
			p.x += 14.0
		var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.6))
		mm.set_instance_transform(i, Transform3D(basis, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# Motel-Details: Balkon, Eisautomat, Pool-Schild
	add_box(self, Vector3(-14, 3.4, 18.6), Vector3(24, 0.18, 1.6), concrete)
	for i in 13:
		add_box(self, Vector3(-25 + i * 1.85, 3.95, 19.3), Vector3(0.07, 1.0, 0.07), metal)
	add_box(self, Vector3(-14, 4.45, 19.3), Vector3(24, 0.08, 0.08), metal)
	add_box(self, Vector3(4.5, 1.0, 19.5), Vector3(1.1, 2.0, 0.8), mat(Color(0.75, 0.8, 0.85), 0.35, 0.6))
	add_label3d(self, Vector3(4.5, 2.5, 19.5), "ICE", 54, Color(0.6, 0.9, 1.0)).pixel_size = 0.004
	add_label3d(self, Vector3(-20, 1.6, 24), "POOL →", 48, Color(0.5, 0.85, 1.0)).pixel_size = 0.004
	# Lichtkegel unter Lampen (Fake-Volumen)
	var cone_m := mat(Color(1.0, 0.8, 0.5, 0.05), 1.0, 0, 0.5)
	for l in lamps:
		if l.fire:
			continue
		var lp: Vector3 = l.light.position
		var cone := add_cyl(self, lp + Vector3(0, -2.6, 0), 0.35, 2.6, 5.2, cone_m)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func parked_car(pos: Vector3, yaw: float, color: Color) -> void:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = yaw
	add_child(car)
	var paint := mat(color, 0.28, 0.75)
	var glass := mat(Color(0.08, 0.14, 0.24, 0.9), 0.12, 0.6)
	var chrome := mat(Color(0.8, 0.83, 0.88), 0.18, 1.0)
	add_box(car, Vector3(0, 0.58, 0), Vector3(1.85, 0.6, 4.7), paint)
	add_box(car, Vector3(0, 1.08, -0.2), Vector3(1.65, 0.55, 2.3), glass)
	add_box(car, Vector3(0, 1.4, -0.25), Vector3(1.7, 0.1, 2.4), paint)
	for side in [-1, 1]:
		for zz in [1.55, -1.55]:
			var wheel := add_cyl(car, Vector3(side * 0.88, 0.38, zz), 0.38, 0.38, 0.26, mat(Color(0.03, 0.03, 0.03), 0.95))
			wheel.rotation.z = PI / 2
		add_sphere(car, Vector3(side * 0.66, 0.72, 2.36), 0.12, mat(Color(0.9, 0.88, 0.75), 0.3, 0, 0.35))
		add_box(car, Vector3(side * 0.66, 0.72, -2.36), Vector3(0.36, 0.14, 0.06), mat(Color(0.7, 0.08, 0.08), 0.4, 0, 0.7))
	add_obstacle(pos, Vector3(2.4, 0, 2.4) if abs(sin(yaw)) > 0.5 else Vector3(1.1, 0, 2.5))
