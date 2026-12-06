extends Node3D
## Bootstraps the schoolyard test scene: lighting, the Blender-exported world,
## the walking student and a Burmese text check.
##
## Run with `-- --verify` (headless) to print a pass/fail report and quit.

const ENV_SCENE := preload("res://assets/art/schoolyard_env.glb")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")

## Blender (x, y, z) -> Godot (x, z, -y). Same conversion as the web prototype.
static func from_blender(bx: float, by: float, bz: float = 0.0) -> Vector3:
	return Vector3(bx, bz, -by)

const SPAWN_BLENDER := Vector3(-2.2, 13.8, 0.0) # School quad, matches web prototype
const BURMESE_TEST := "မြန်မာ့ရိုးရာ ကစားနည်းများ · ရွှံ့ခွက်ပေါက် · ကျောင်းကောင်စီ"

var world: Node3D
var player: CharacterBody3D
var collider_count := 0


func _ready() -> void:
	_build_lighting()
	world = ENV_SCENE.instantiate()
	world.name = "SchoolyardWorld"
	add_child(world)
	collider_count = _add_static_colliders(world)

	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	add_child(player)
	player.global_position = from_blender(SPAWN_BLENDER.x, SPAWN_BLENDER.y, SPAWN_BLENDER.z) + Vector3.UP * 0.5
	player.rotation.y = PI

	_build_hud()

	var shot_idx := OS.get_cmdline_user_args().find("--screenshot")
	if shot_idx != -1 and shot_idx + 1 < OS.get_cmdline_user_args().size():
		for i in 90: # let shadows, sky and animation settle
			await get_tree().process_frame
		var out_path: String = OS.get_cmdline_user_args()[shot_idx + 1]
		get_viewport().get_texture().get_image().save_png(out_path)
		print("SCREENSHOT saved ", out_path)
		get_tree().quit()
		return

	if "--verify" in OS.get_cmdline_user_args():
		for i in 60: # let the student land on the courtyard floor
			await get_tree().physics_frame
		var start := player.global_position
		print("VERIFY landed_on_floor=", player.is_on_floor(), " y=", snappedf(start.y, 0.01))
		player.forced_input = Vector2(0, -1) # walk forward for 1 second
		for i in 60:
			await get_tree().physics_frame
		var anim: AnimationPlayer = player.get("anim_player")
		print("VERIFY walked_m=", snappedf(start.distance_to(player.global_position), 0.01),
			" anim_while_walking=", anim.current_animation if anim else "none")
		player.forced_input = Vector2.ZERO
		_print_verification()
		get_tree().quit()


func _build_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.22
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm golden-hour sun (#FFDCA0, ~24 deg elevation) from the art-direction doc.
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffdca0")
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-24.0, 35.0, 0.0)
	add_child(sun)


## Gives every imported mesh a trimesh collider so the student can walk on
## floors, stairs and the 2nd-floor veranda. Fine for prototyping; replace
## with simple box/convex colliders before shipping to phones.
func _add_static_colliders(root: Node) -> int:
	var count := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var lname := mi.name.to_lower()
		if lname.contains("foliage") or lname.contains("canopy") or lname.contains("leaf") or lname.contains("npc"):
			continue
		mi.create_trimesh_collision()
		count += 1
	return count


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "ရွှေသဇင် ကျောင်းသားဘဝ\n" + BURMESE_TEST + "\nWASD / arrows: walk · Shift: run · Space: jump"
	label.position = Vector2(16, 12)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)


func _print_verification() -> void:
	var meshes := world.find_children("*", "MeshInstance3D", true, false).size()
	var anim: AnimationPlayer = player.get("anim_player")
	var anims: PackedStringArray = anim.get_animation_list() if anim else PackedStringArray()
	print("VERIFY engine=", Engine.get_version_info().string)
	print("VERIFY world_meshes=", meshes, " colliders=", collider_count)
	print("VERIFY player_pos=", player.global_position, " on_floor=", player.is_on_floor())
	print("VERIFY animations=", ", ".join(anims))
	var font: Font = load("res://assets/fonts/NotoSansMyanmar-Variable.ttf")
	print("VERIFY burmese_font_has_glyphs=", font.has_char("မ".unicode_at(0)) and font.has_char("ျ".unicode_at(0)))
	var ts := TextServerManager.get_primary_interface()
	print("VERIFY text_server=", ts.get_name(), " complex_shaping=", ts.has_feature(TextServer.FEATURE_SHAPING))
