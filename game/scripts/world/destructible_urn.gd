class_name DestructibleUrn
extends StaticBody2D

const INTACT_TEXTURE: Texture2D = preload("res://assets/props/urn_intact_0.png")
const BROKEN_TEXTURE: Texture2D = preload("res://assets/props/urn_broken_0.png")

var _random := RandomNumberGenerator.new()
var _shattered: bool = false

@onready var sprite: Sprite2D = $Sprite2D as Sprite2D
@onready var health_component: HealthComponent = $HealthComponent as HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent as HurtboxComponent
@onready var body_shape: CollisionShape2D = $CollisionShape2D as CollisionShape2D
@onready var hurtbox_shape: CollisionShape2D = hurtbox.get_child(0) as CollisionShape2D


func _ready() -> void:
	_random.randomize()
	sprite.texture = INTACT_TEXTURE
	health_component.died.connect(_on_shattered)
	hurtbox.hit_received.connect(_on_hit_received)


func _on_hit_received(_hitbox: HitboxComponent, _damage_dealt: int) -> void:
	if not _shattered:
		_spawn_shatter_sparks()


func _spawn_shatter_sparks() -> void:
	var burst := CPUParticles2D.new()
	burst.amount = 10
	burst.lifetime = 0.28
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 120.0)
	burst.initial_velocity_min = 45.0
	burst.initial_velocity_max = 120.0
	burst.scale_amount_min = 1.0
	burst.scale_amount_max = 2.0
	burst.color = Color(0.72, 0.48, 0.3, 1.0)
	burst.emitting = true
	add_child(burst)


func _on_shattered() -> void:
	if _shattered:
		return
	_shattered = true
	_spawn_shatter_sparks()
	sprite.texture = BROKEN_TEXTURE
	sprite.modulate = Color(0.78, 0.66, 0.55, 1.0)
	body_shape.set_deferred("disabled", true)
	hurtbox_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	set_deferred("collision_layer", 0)
	_award_occasional_reward()


func _award_occasional_reward() -> void:
	var reward_roll := _random.randf()
	if reward_roll >= 0.6:
		return
	if reward_roll < 0.3:
		GameManager.add_ashen_gauge(10.0)
		return
	var player := get_tree().get_first_node_in_group("player") as AshenKnight
	if player != null and player.health_component.current_hp < player.health_component.max_hp:
		player.health_component.heal(10)
