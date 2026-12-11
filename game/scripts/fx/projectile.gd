class_name AshenProjectile
extends Area2D

const COMBAT_FX_SCENE: PackedScene = preload("res://scenes/fx/combat_fx.tscn")
const PROJECTILE_FRAMES := {
	"fireball": [
		"res://assets/fx/fireball_0.png",
		"res://assets/fx/fireball_1.png",
		"res://assets/fx/fireball_2.png",
		"res://assets/fx/fireball_3.png",
	],
	"dark_skull": [
		"res://assets/fx/dark_skull_0.png",
		"res://assets/fx/dark_skull_1.png",
		"res://assets/fx/dark_skull_2.png",
		"res://assets/fx/dark_skull_3.png",
	],
}

@export var direction: Vector2 = Vector2.RIGHT
@export var speed: float = 290.0
@export var damage: int = 15
@export var projectile_animation: String = "fireball"
@export var source_node: Node

var _lifetime_remaining: float = 5.0
var _impacted: bool = false
var _was_parried: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D as AnimatedSprite2D
@onready var hitbox: HitboxComponent = $HitboxComponent as HitboxComponent


func _ready() -> void:
	_build_sprite_frames()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not hitbox.area_entered.is_connected(_on_hitbox_area_entered):
		hitbox.area_entered.connect(_on_hitbox_area_entered)
	hitbox.damage = damage
	hitbox.parryable = true
	hitbox.source_node = source_node if source_node != null else get_parent()
	_start_animation()


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	global_position += direction * speed * delta
	_lifetime_remaining -= delta
	if _lifetime_remaining <= 0.0:
		_impact()


func setup_projectile(
	anim_name: String,
	spawn_position: Vector2,
	travel_direction: Vector2,
	travel_speed: float,
	damage_amount: int,
	owner_node: Node
) -> void:
	projectile_animation = anim_name if PROJECTILE_FRAMES.has(anim_name) else "fireball"
	global_position = spawn_position
	direction = travel_direction.normalized()
	if direction.length_squared() <= 0.0001:
		direction = Vector2.RIGHT
	speed = travel_speed
	damage = damage_amount
	source_node = owner_node
	if is_node_ready():
		hitbox.damage = damage
		hitbox.parryable = true
		hitbox.source_node = source_node
		_start_animation()


func on_parried(new_dir: Vector2) -> void:
	if _impacted:
		return
	_was_parried = true
	direction = new_dir.normalized()
	if direction.length_squared() <= 0.0001:
		direction = Vector2.RIGHT
	source_node = get_tree().get_first_node_in_group("player")
	hitbox.source_node = source_node
	hitbox.collision_mask = 4
	hitbox.damage = damage
	hitbox.parryable = false
	rotation = direction.angle()
	animated_sprite.flip_h = direction.x < 0.0


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	for animation_key in PROJECTILE_FRAMES.keys():
		var animation_name := StringName(animation_key)
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, 14.0)
		frames.set_animation_loop(animation_name, true)
		for texture_path in PROJECTILE_FRAMES[animation_key]:
			frames.add_frame(animation_name, load(texture_path) as Texture2D)
	animated_sprite.sprite_frames = frames


func _start_animation() -> void:
	if not PROJECTILE_FRAMES.has(projectile_animation):
		projectile_animation = "fireball"
	animated_sprite.play(projectile_animation)
	rotation = direction.angle()
	animated_sprite.flip_h = direction.x < 0.0


func _on_body_entered(_body: Node2D) -> void:
	_impact()


func _on_hitbox_area_entered(area: Area2D) -> void:
	if _impacted or not (area is HurtboxComponent):
		return
	var hurtbox := area as HurtboxComponent
	if _was_parried and source_node != null and source_node.is_ancestor_of(hurtbox):
		return
	if hitbox.parryable and hurtbox.is_parrying:
		return
	_impact()


func _impact() -> void:
	if _impacted:
		return
	_impacted = true
	var fx := COMBAT_FX_SCENE.instantiate() as CombatFx
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	scene_root.add_child(fx)
	fx.play_fx("cinder_explosion", global_position, direction.angle())
	queue_free()
