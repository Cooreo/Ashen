class_name HazardZone
extends Area2D

enum HazardType { NONE, MOLTEN_FISSURE, SHOCKWAVE_RING }

const SHOCKWAVE_SHADER: Shader = preload("res://shaders/shockwave_distortion.gdshader")
const SHOCKWAVE_FRAMES: Array[String] = [
	"res://assets/fx/shockwave_ring_0.png",
	"res://assets/fx/shockwave_ring_1.png",
	"res://assets/fx/shockwave_ring_2.png",
	"res://assets/fx/shockwave_ring_3.png",
]

var hazard_type: HazardType = HazardType.NONE
var source_node: Node
var _started: bool = false
var _shockwave_tween: Tween
var _lifetime_timer: Timer
var _pulse_timer: Timer

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D as AnimatedSprite2D
@onready var hitbox: HitboxComponent = $HitboxComponent as HitboxComponent
@onready var hitbox_shape: CollisionShape2D = $HitboxComponent/CollisionShape2D as CollisionShape2D


func _ready() -> void:
	_build_sprite_frames()
	animated_sprite.animation_finished.connect(_on_animation_finished)
	hitbox.source_node = source_node if source_node != null else self
	if hazard_type != HazardType.NONE:
		_start_hazard()


func setup(hazard_name: String, world_pos: Vector2) -> void:
	match hazard_name:
		"molten_fissure":
			hazard_type = HazardType.MOLTEN_FISSURE
		"shockwave_ring":
			hazard_type = HazardType.SHOCKWAVE_RING
		_:
			push_warning("Unknown hazard type: %s" % hazard_name)
			queue_free()
			return
	global_position = world_pos
	if is_node_ready():
		_start_hazard()


func _start_hazard() -> void:
	if _started:
		return
	_started = true
	hitbox.source_node = source_node if source_node != null else self
	hitbox.collision_layer = 16
	hitbox.collision_mask = 2
	hitbox.parryable = hazard_type == HazardType.SHOCKWAVE_RING
	hitbox.is_true_damage = false

	var circle := hitbox_shape.shape.duplicate(true) as CircleShape2D
	if hazard_type == HazardType.MOLTEN_FISSURE:
		circle.radius = 34.0
		hitbox.damage = 12
		hitbox_shape.shape = circle
		hitbox_shape.set_deferred("disabled", false)
		animated_sprite.play("molten_fissure")
		_begin_molten_lifetime()
	else:
		circle.radius = 58.0
		hitbox.damage = 20
		hitbox_shape.shape = circle
		hitbox_shape.set_deferred("disabled", false)
		animated_sprite.material = _make_shockwave_material()
		scale = Vector2(0.12, 0.12)
		animated_sprite.play("shockwave_ring")
		_shockwave_tween = create_tween()
		_shockwave_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_shockwave_tween.tween_property(self, "scale", Vector2(3.2, 3.2), 0.34)
		_shockwave_tween.parallel().tween_property(
			animated_sprite.material,
			"shader_parameter/progress",
			1.0,
			0.34
		)


func _begin_molten_lifetime() -> void:
	_pulse_timer = Timer.new()
	_pulse_timer.wait_time = 0.55
	_pulse_timer.timeout.connect(_pulse_hitbox)
	add_child(_pulse_timer)
	_pulse_timer.start()

	_lifetime_timer = Timer.new()
	_lifetime_timer.wait_time = 3.5
	_lifetime_timer.one_shot = true
	_lifetime_timer.timeout.connect(queue_free)
	add_child(_lifetime_timer)
	_lifetime_timer.start()

	var fade := create_tween()
	fade.tween_interval(3.0)
	fade.tween_property(self, "modulate:a", 0.0, 0.5)


func _pulse_hitbox() -> void:
	if not is_instance_valid(hitbox) or hazard_type != HazardType.MOLTEN_FISSURE:
		return
	hitbox.set_deferred("monitoring", false)
	await get_tree().physics_frame
	if is_instance_valid(hitbox):
		hitbox.set_deferred("monitoring", true)


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	frames.add_animation("molten_fissure")
	frames.set_animation_speed("molten_fissure", 5.0)
	frames.set_animation_loop("molten_fissure", true)
	frames.add_frame("molten_fissure", load("res://assets/fx/molten_fissure_0.png") as Texture2D)
	frames.add_frame("molten_fissure", load("res://assets/fx/molten_fissure_1.png") as Texture2D)
	frames.add_animation("shockwave_ring")
	frames.set_animation_speed("shockwave_ring", 12.0)
	frames.set_animation_loop("shockwave_ring", false)
	for texture_path in SHOCKWAVE_FRAMES:
		frames.add_frame("shockwave_ring", load(texture_path) as Texture2D)
	animated_sprite.sprite_frames = frames


func _make_shockwave_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHOCKWAVE_SHADER
	material.set_shader_parameter("progress", 0.0)
	material.set_shader_parameter("force", 0.035)
	return material


func _on_animation_finished() -> void:
	if hazard_type == HazardType.SHOCKWAVE_RING:
		queue_free()
