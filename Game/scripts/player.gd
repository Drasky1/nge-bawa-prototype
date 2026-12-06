extends CharacterBody3D
## Third-person student controller (Godot port of ThirdPersonStudentWalker.cs
## and the web prototype): WASD/arrows to walk, Shift to run, Space to jump,
## right-drag to orbit the camera. Plays Student_Idle / Student_WalkCycle.

const STUDENT_SCENE := preload("res://assets/art/student.glb")
const WALK_SPEED := 4.4   # m/s, same as web prototype
const RUN_SPEED := 7.4
const JUMP_VELOCITY := 4.2
const TURN_SPEED := 10.0
const CAM_DISTANCE := 4.2
const CAM_HEIGHT := 1.1

var anim_player: AnimationPlayer
var cam_pivot: Node3D
var model: Node3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _cam_yaw := PI
var _cam_pitch := -0.25
var _orbiting := false
## Extra input added to the keyboard (used by touch controls and the --verify test).
var forced_input := Vector2.ZERO


func _ready() -> void:
	# Capsule matches the Unity guide: height 1.28, radius 0.24, centre 0.64.
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.28
	capsule.radius = 0.24
	shape.shape = capsule
	shape.position.y = 0.64
	add_child(shape)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)

	model = STUDENT_SCENE.instantiate()
	add_child(model)
	for n in model.find_children("*", "AnimationPlayer", true, false):
		anim_player = n
		break
	if anim_player:
		for clip in ["Student_Idle", "Student_WalkCycle"]:
			if anim_player.has_animation(clip):
				anim_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_play("Student_Idle", 1.0)

	cam_pivot = Node3D.new()
	cam_pivot.position.y = CAM_HEIGHT
	add_child(cam_pivot)
	cam_pivot.top_level = true
	var arm := SpringArm3D.new()
	arm.spring_length = CAM_DISTANCE
	arm.add_excluded_object(get_rid())
	cam_pivot.add_child(arm)
	var cam := Camera3D.new()
	cam.fov = 52.0
	arm.add_child(cam)
	cam.current = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_orbiting = event.pressed
	elif event is InputEventMouseMotion and _orbiting:
		_cam_yaw -= event.relative.x * 0.006
		_cam_pitch = clampf(_cam_pitch - event.relative.y * 0.004, -1.1, 0.35)
	elif event is InputEventScreenDrag:
		_cam_yaw -= event.relative.x * 0.006


func _physics_process(delta: float) -> void:
	var input := Vector2(
		float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT)),
		float(_key(KEY_S) or _key(KEY_DOWN)) - float(_key(KEY_W) or _key(KEY_UP))) + forced_input
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _cam_yaw)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var running := _key(KEY_SHIFT)
	var speed := RUN_SPEED if running else WALK_SPEED

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if _key(KEY_SPACE):
			velocity.y = JUMP_VELOCITY
	else:
		velocity.y -= _gravity * delta
	move_and_slide()

	if dir.length() > 0.05:
		var target_yaw := atan2(dir.x, dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, TURN_SPEED * delta)
		_play("Student_WalkCycle", 1.6 if running else 1.0)
	else:
		_play("Student_Idle", 1.0)

	cam_pivot.global_position = global_position + Vector3.UP * CAM_HEIGHT
	cam_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)


func _play(clip: String, speed_scale: float) -> void:
	if anim_player == null or not anim_player.has_animation(clip):
		return
	anim_player.speed_scale = speed_scale
	if anim_player.current_animation != clip:
		anim_player.play(clip, 0.2)


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)
