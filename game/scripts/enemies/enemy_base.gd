class_name EnemyBase
extends CharacterBody2D

enum EnemyState { IDLE, CHASE, WINDUP, ATTACK, CAST, TELEPORT, RECOVERY, STAGGERED, DEAD }

const COMBAT_FX_SCENE: PackedScene = preload("res://scenes/fx/combat_fx.tscn")

@export_range(100.0, 4000.0, 10.0) var knockback_decay: float = 1250.0

var state: EnemyState = EnemyState.IDLE
var facing_dir: Vector2 = Vector2.DOWN
var _knockback_velocity: Vector2 = Vector2.ZERO
var _stagger_remaining: float = 0.0
var _hurt_lock_remaining: float = 0.0
var _melee_hitbox_remaining: float = 0.0
var _player: Node2D

@onready var health_component: HealthComponent = $HealthComponent as HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent as HurtboxComponent
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D as AnimatedSprite2D
@onready var body_collision: CollisionShape2D = $BodyCollision as CollisionShape2D
@onready var melee_hitbox: HitboxComponent = get_node_or_null("MeleeHitbox") as HitboxComponent
@onready var melee_shape: CollisionShape2D = (
	get_node_or_null("MeleeHitbox/CollisionShape2D") as CollisionShape2D
)


func _ready() -> void:
	add_to_group("enemies")
	health_component.died.connect(_on_died)
	hurtbox.hit_received.connect(_on_hurtbox_hit)
	SignalBus.parry_succeeded.connect(_on_parry_succeeded)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	if melee_hitbox != null:
		melee_hitbox.source_node = self


func _physics_process(delta: float) -> void:
	if state == EnemyState.DEAD:
		return
	_tick_melee_hitbox(delta)

	if state == EnemyState.STAGGERED:
		_stagger_remaining = maxf(_stagger_remaining - delta, 0.0)
		_apply_knockback_motion(delta)
		if _stagger_remaining <= 0.0:
			state = EnemyState.IDLE
			_on_stagger_finished()
		return

	if _hurt_lock_remaining > 0.0:
		_hurt_lock_remaining = maxf(_hurt_lock_remaining - delta, 0.0)
		_apply_knockback_motion(delta)
		if _hurt_lock_remaining <= 0.0:
			state = EnemyState.IDLE
		return

	_process_ai(delta)
	velocity += _knockback_velocity
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	move_and_slide()


func _process_ai(_delta: float) -> void:
	pass


func get_player() -> Node2D:
	if is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player") as Node2D
	return _player


func activate_melee_hitbox(
	direction: Vector2,
	damage: int,
	length: float,
	radius: float,
	duration: float,
	knockback: float = 180.0,
	true_damage: bool = false
) -> void:
	if melee_hitbox == null or melee_shape == null:
		return
	var attack_direction := direction.normalized()
	if attack_direction.length_squared() <= 0.0001:
		attack_direction = facing_dir
	var capsule := melee_shape.shape.duplicate(true) as CapsuleShape2D
	capsule.radius = radius
	capsule.height = maxf(length, radius * 2.0)
	melee_shape.shape = capsule
	melee_hitbox.position = attack_direction * (length * 0.5)
	melee_hitbox.rotation = attack_direction.angle() + PI * 0.5
	melee_hitbox.damage = damage
	melee_hitbox.knockback_force = knockback
	melee_hitbox.is_true_damage = true_damage
	melee_hitbox.parryable = true
	melee_hitbox.source_node = self
	melee_shape.set_deferred("disabled", false)
	_melee_hitbox_remaining = duration


func deactivate_melee_hitbox() -> void:
	if melee_shape != null:
		melee_shape.set_deferred("disabled", true)
	if melee_hitbox != null:
		melee_hitbox.position = Vector2.ZERO
		melee_hitbox.rotation = 0.0
	_melee_hitbox_remaining = 0.0


func stagger(duration: float = 0.65, push_velocity: Vector2 = Vector2.ZERO) -> void:
	if state == EnemyState.DEAD:
		return
	state = EnemyState.STAGGERED
	_stagger_remaining = maxf(_stagger_remaining, duration)
	_knockback_velocity += push_velocity
	deactivate_melee_hitbox()
	_on_stagger_started()


func blocks_hit(_hitbox: HitboxComponent) -> bool:
	return false


func on_hit_blocked(_hitbox: HitboxComponent) -> void:
	pass


func spawn_combat_fx(anim_name: String, world_position: Vector2, angle: float = 0.0) -> void:
	var fx := COMBAT_FX_SCENE.instantiate() as CombatFx
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	scene_root.add_child(fx)
	fx.play_fx(anim_name, world_position, angle)


func _play_animation(anim_name: String, restart: bool = false) -> void:
	if not animated_sprite.sprite_frames.has_animation(anim_name):
		return
	if animated_sprite.animation != anim_name or restart:
		animated_sprite.stop()
		animated_sprite.animation = anim_name
		animated_sprite.frame = 0
		animated_sprite.play()


func _add_animation(
	frames: SpriteFrames,
	anim_name: String,
	texture_paths: Array,
	should_loop: bool,
	fps: float
) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, should_loop)
	for texture_path in texture_paths:
		frames.add_frame(anim_name, load(texture_path) as Texture2D)


func _on_hurtbox_hit(hitbox: HitboxComponent, damage_dealt: int) -> void:
	if state == EnemyState.DEAD:
		return
	var attacker_position := hitbox.global_position
	if hitbox.source_node is Node2D:
		attacker_position = (hitbox.source_node as Node2D).global_position
	var push_direction := (global_position - attacker_position).normalized()
	if push_direction.length_squared() > 0.0001:
		_knockback_velocity += push_direction * hitbox.knockback_force
	_hurt_lock_remaining = 0.12
	state = EnemyState.RECOVERY
	var hurt_animation := "hurt" if animated_sprite.sprite_frames.has_animation("hurt") else "stagger"
	_play_animation(hurt_animation, true)
	_on_damaged(hitbox, damage_dealt)


func _on_damaged(_hitbox: HitboxComponent, _damage_dealt: int) -> void:
	pass


func _on_parry_succeeded(world_position: Vector2, attacker: Node) -> void:
	if state == EnemyState.DEAD or attacker != self:
		return
	var push_direction := (global_position - world_position).normalized()
	if push_direction.length_squared() <= 0.0001:
		push_direction = facing_dir
	stagger(0.68, push_direction * 115.0)


func _on_stagger_started() -> void:
	animated_sprite.modulate = Color.WHITE
	if animated_sprite.sprite_frames.has_animation("stagger"):
		_play_animation("stagger", true)


func _on_stagger_finished() -> void:
	pass


func _on_died() -> void:
	if state == EnemyState.DEAD:
		return
	state = EnemyState.DEAD
	velocity = Vector2.ZERO
	deactivate_melee_hitbox()
	collision_layer = 0
	collision_mask = 0
	if body_collision != null:
		body_collision.set_deferred("disabled", true)
	hurtbox.set_deferred("monitoring", false)
	hurtbox.set_deferred("monitorable", false)
	SignalBus.enemy_killed.emit(self, global_position)
	_play_animation("death", true)


func _on_animation_finished() -> void:
	if state == EnemyState.DEAD:
		queue_free()


func _tick_melee_hitbox(delta: float) -> void:
	if _melee_hitbox_remaining <= 0.0:
		return
	_melee_hitbox_remaining = maxf(_melee_hitbox_remaining - delta, 0.0)
	if _melee_hitbox_remaining <= 0.0:
		deactivate_melee_hitbox()


func _apply_knockback_motion(delta: float) -> void:
	velocity = _knockback_velocity
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	move_and_slide()
