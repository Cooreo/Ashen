class_name CameraRig
extends Camera2D

@export var target: Node2D
@export_range(0.1, 30.0, 0.1) var follow_speed: float = 8.0
@export_range(0.0, 1.0, 0.01) var cursor_lookahead_strength: float = 0.12
@export_range(0.0, 500.0, 1.0) var cursor_lookahead_max: float = 90.0
@export_range(0.0, 100.0, 0.1) var max_shake_offset: float = 12.0
@export_range(0.0, 1.0, 0.001) var max_shake_rotation: float = 0.035
@export_range(0.1, 100.0, 0.1) var shake_noise_speed: float = 28.0

var _trauma: float = 0.0
var _trauma_decay_rate: float = 0.0
var _shake_time: float = 0.0
var _base_offset: Vector2 = Vector2.ZERO
var _base_rotation: float = 0.0
var _noise: FastNoiseLite


func _ready() -> void:
	_base_offset = offset
	_base_rotation = rotation
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	if target == null:
		target = get_tree().get_first_node_in_group("player") as Node2D
	SignalBus.screen_shake_requested.connect(_on_screen_shake_requested)
	make_current()


func set_follow_target(follow_target: Node2D) -> void:
	target = follow_target
	var scene_root := get_tree().current_scene
	if scene_root != null and get_parent() != scene_root:
		reparent(scene_root, true)


func _process(delta: float) -> void:
	if is_instance_valid(target):
		var follow_weight := 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(target.global_position, follow_weight)

		var cursor_delta := get_global_mouse_position() - target.global_position
		if cursor_delta.length() > cursor_lookahead_max:
			cursor_delta = cursor_delta.normalized() * cursor_lookahead_max
		var lookahead := cursor_delta * cursor_lookahead_strength
		_update_shake(delta, lookahead)
	else:
		_update_shake(delta, Vector2.ZERO)


func _on_screen_shake_requested(intensity: float, duration: float) -> void:
	var added_trauma := clampf(intensity, 0.0, 1.0)
	if added_trauma <= 0.0:
		return
	_trauma = minf(_trauma + added_trauma, 1.0)
	var safe_duration := maxf(duration, 0.01)
	_trauma_decay_rate = maxf(_trauma_decay_rate, _trauma / safe_duration)


func _update_shake(delta: float, lookahead: Vector2) -> void:
	_shake_time += delta * shake_noise_speed
	if _trauma > 0.0:
		_trauma = maxf(_trauma - _trauma_decay_rate * delta, 0.0)
	else:
		_trauma_decay_rate = 0.0

	var shake_strength := _trauma * _trauma
	var noise_time := _shake_time
	var shake_offset := Vector2(
		_noise.get_noise_1d(noise_time),
		_noise.get_noise_1d(noise_time + 17.0)
	) * max_shake_offset * shake_strength
	var shake_angle := _noise.get_noise_1d(noise_time + 31.0) * max_shake_rotation * shake_strength
	offset = _base_offset + lookahead + shake_offset
	rotation = _base_rotation + shake_angle
