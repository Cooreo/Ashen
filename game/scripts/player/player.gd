class_name AshenKnight
extends CharacterBody2D

enum HitboxMode { NONE, SLASH, SOUL_LANCE }

const COMBAT_FX_SCENE: PackedScene = preload("res://scenes/fx/combat_fx.tscn")
const COMBO_DAMAGE: Array[int] = [15, 20, 32]
const MOVE_SPEED: float = 220.0
const DASH_SPEED: float = 580.0
const DASH_DURATION: float = 0.16
const DASH_INVULNERABILITY: float = 0.22
const DASH_COOLDOWN: float = 0.65
const PARRY_WINDOW: float = 0.18
const PARRY_WHIFF_RECOVERY: float = 0.55
const COMBO_RESET_TIME: float = 0.65
const SOUL_LANCE_DISTANCE: float = 360.0
const SOUL_LANCE_DAMAGE: int = 85
const SOUL_LANCE_HEAL_ON_KILL: int = 20
const AFTERIMAGE_INTERVAL: float = 0.045

var _dead: bool = false
var _dash_direction: Vector2 = Vector2.RIGHT
var _dash_remaining: float = 0.0
var _dash_cooldown_remaining: float = 0.0
var _invulnerability_remaining: float = 0.0
var _afterimage_remaining: float = 0.0
var _attack_direction: Vector2 = Vector2.RIGHT
var _attack_step_remaining: float = 0.0
var _attack_lock_remaining: float = 0.0
var _combo_reset_remaining: float = 0.0
var _combo_index: int = 0
var _parry_window_remaining: float = 0.0
var _parry_recovery_remaining: float = 0.0
var _parry_succeeded: bool = false
var _lance_direction: Vector2 = Vector2.RIGHT
var _lance_remaining: float = 0.0
var _hitbox_remaining: float = 0.0
var _hitbox_mode: HitboxMode = HitboxMode.NONE

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D as AnimatedSprite2D
@onready var health_component: HealthComponent = $HealthComponent as HealthComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent as HurtboxComponent
@onready var hitbox: HitboxComponent = $HitboxComponent as HitboxComponent
@onready var hitbox_shape: CollisionShape2D = $HitboxComponent/CollisionShape2D as CollisionShape2D
@onready var camera_rig: CameraRig = $CameraRig as CameraRig


func _ready() -> void:
	_build_animations()
	camera_rig.set_follow_target(self)
	hitbox.source_node = self
	hitbox.target_killed.connect(_on_hitbox_target_killed)
	hurtbox.parried.connect(_on_parried)
	health_component.health_changed.connect(_on_health_changed)
	health_component.died.connect(_on_died)
	SignalBus.player_health_changed.emit(health_component.current_hp, health_component.max_hp)
	_play_animation("idle", true)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		velocity = Vector2.ZERO
		return

	var lance_was_active := _lance_remaining > 0.0
	_tick_timers(delta)
	var movement_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aim_direction := _get_aim_direction()
	animated_sprite.flip_h = aim_direction.x < 0.0

	if Input.is_action_just_pressed("soul_lance"):
		_start_soul_lance(aim_direction)
	elif Input.is_action_just_pressed("parry"):
		_start_parry()
	elif Input.is_action_just_pressed("dash"):
		_start_dash(movement_input, aim_direction)
	elif Input.is_action_just_pressed("attack"):
		_start_attack(aim_direction)

	if _lance_remaining > 0.0:
		velocity = _lance_direction * DASH_SPEED
	elif _dash_remaining > 0.0:
		velocity = _dash_direction * DASH_SPEED
		_afterimage_remaining -= delta
		if _afterimage_remaining <= 0.0:
			_spawn_afterimage()
			_afterimage_remaining = AFTERIMAGE_INTERVAL
	elif _attack_step_remaining > 0.0:
		velocity = _attack_direction * 110.0
	else:
		velocity = movement_input * MOVE_SPEED

	move_and_slide()
	if lance_was_active and _lance_remaining <= 0.0:
		_finish_soul_lance()
	_update_animation(movement_input)


func _tick_timers(delta: float) -> void:
	_dash_remaining = maxf(_dash_remaining - delta, 0.0)
	_dash_cooldown_remaining = maxf(_dash_cooldown_remaining - delta, 0.0)
	_invulnerability_remaining = maxf(_invulnerability_remaining - delta, 0.0)
	_attack_step_remaining = maxf(_attack_step_remaining - delta, 0.0)
	_attack_lock_remaining = maxf(_attack_lock_remaining - delta, 0.0)
	_combo_reset_remaining = maxf(_combo_reset_remaining - delta, 0.0)
	_parry_recovery_remaining = maxf(_parry_recovery_remaining - delta, 0.0)
	_lance_remaining = maxf(_lance_remaining - delta, 0.0)

	if _hitbox_remaining > 0.0:
		_hitbox_remaining = maxf(_hitbox_remaining - delta, 0.0)
		if _hitbox_remaining <= 0.0:
			_deactivate_hitbox()

	if _parry_window_remaining > 0.0:
		_parry_window_remaining = maxf(_parry_window_remaining - delta, 0.0)
		hurtbox.is_parrying = _parry_window_remaining > 0.0
		if _parry_window_remaining <= 0.0 and not _parry_succeeded:
			_parry_recovery_remaining = PARRY_WHIFF_RECOVERY

	if _invulnerability_remaining <= 0.0 and _dash_remaining <= 0.0 and _lance_remaining <= 0.0:
		health_component.is_invulnerable = false


func _start_dash(movement_input: Vector2, aim_direction: Vector2) -> void:
	if _dash_cooldown_remaining > 0.0 or _dash_remaining > 0.0 or _lance_remaining > 0.0:
		return
	if movement_input.length_squared() > 0.0:
		_dash_direction = movement_input.normalized()
	else:
		_dash_direction = aim_direction
	_dash_remaining = DASH_DURATION
	_dash_cooldown_remaining = DASH_COOLDOWN
	_invulnerability_remaining = DASH_INVULNERABILITY
	_afterimage_remaining = 0.0
	health_component.is_invulnerable = true
	_deactivate_hitbox()
	_play_animation("dash", true)


func _start_attack(aim_direction: Vector2) -> void:
	if _attack_lock_remaining > 0.0 or _dash_remaining > 0.0 or _lance_remaining > 0.0:
		return
	if _parry_window_remaining > 0.0:
		return
	if _combo_reset_remaining <= 0.0:
		_combo_index = 0

	_attack_direction = aim_direction
	var damage: int = COMBO_DAMAGE[_combo_index]
	_combo_index = (_combo_index + 1) % COMBO_DAMAGE.size()
	_combo_reset_remaining = COMBO_RESET_TIME
	_attack_lock_remaining = 0.18
	_attack_step_remaining = 0.12
	_activate_hitbox(damage, _attack_direction, 64.0, 18.0, 0.13, 260.0, false, HitboxMode.SLASH)
	_spawn_fx("slash_arc", global_position + _attack_direction * 22.0, _attack_direction.angle())
	_play_animation("attack", true)


func _start_parry() -> void:
	if _parry_recovery_remaining > 0.0 or _parry_window_remaining > 0.0:
		return
	if _dash_remaining > 0.0 or _lance_remaining > 0.0:
		return
	_parry_succeeded = false
	_parry_window_remaining = PARRY_WINDOW
	hurtbox.is_parrying = true
	_play_animation("parry", true)


func _start_soul_lance(aim_direction: Vector2) -> void:
	if _lance_remaining > 0.0 or _dash_remaining > 0.0 or _parry_window_remaining > 0.0:
		return
	if not GameManager.consume_ashen_gauge():
		return

	_lance_direction = aim_direction
	_lance_remaining = SOUL_LANCE_DISTANCE / DASH_SPEED
	_invulnerability_remaining = _lance_remaining
	health_component.is_invulnerable = true
	_attack_lock_remaining = _lance_remaining
	_activate_hitbox(
		SOUL_LANCE_DAMAGE,
		_lance_direction,
		SOUL_LANCE_DISTANCE,
		18.0,
		_lance_remaining,
		420.0,
		true,
		HitboxMode.SOUL_LANCE
	)
	_spawn_fx("soul_lance", global_position + _lance_direction * 180.0, _lance_direction.angle())
	_play_animation("dash", true)


func _activate_hitbox(
	damage: int,
	direction: Vector2,
	length: float,
	radius: float,
	duration: float,
	knockback: float,
	true_damage: bool,
	mode: HitboxMode
) -> void:
	var capsule := hitbox_shape.shape.duplicate(true) as CapsuleShape2D
	capsule.radius = radius
	capsule.height = maxf(length, radius * 2.0)
	hitbox_shape.shape = capsule
	hitbox_shape.set_deferred("disabled", false)
	hitbox.position = direction * (length * 0.5 if mode == HitboxMode.SOUL_LANCE else 26.0)
	hitbox.rotation = direction.angle() + PI * 0.5
	hitbox.damage = damage
	hitbox.knockback_force = knockback
	hitbox.parryable = false
	hitbox.is_true_damage = true_damage
	hitbox.source_node = self
	hitbox.set_deferred("monitoring", true)
	_hitbox_remaining = duration
	_hitbox_mode = mode


func _deactivate_hitbox() -> void:
	if hitbox_shape != null:
		hitbox_shape.set_deferred("disabled", true)
	if hitbox != null:
		hitbox.position = Vector2(26.0, 0.0)
		hitbox.rotation = 0.0
	_hitbox_remaining = 0.0
	_hitbox_mode = HitboxMode.NONE


func _finish_soul_lance() -> void:
	if _hitbox_mode == HitboxMode.SOUL_LANCE:
		_deactivate_hitbox()
	_spawn_fx("cinder_explosion", global_position, 0.0)
	_spawn_cinder_puddle(global_position)


func _on_hitbox_target_killed(_target: Node) -> void:
	if _hitbox_mode == HitboxMode.SOUL_LANCE:
		health_component.heal(SOUL_LANCE_HEAL_ON_KILL)


func _on_parried(enemy_hitbox: HitboxComponent) -> void:
	_parry_succeeded = true
	var attacker_node := enemy_hitbox.get_parent()
	if attacker_node != null and attacker_node.has_method("on_parried"):
		attacker_node.on_parried(_get_aim_direction())
	_parry_window_remaining = 0.0
	_parry_recovery_remaining = 0.0
	hurtbox.is_parrying = false
	_spawn_fx("parry_burst", global_position, _get_aim_direction().angle())
	SignalBus.screen_shake_requested.emit(0.28, 0.14)


func _on_health_changed(current_hp: int, max_hp: int) -> void:
	SignalBus.player_health_changed.emit(current_hp, max_hp)


func _on_died() -> void:
	_dead = true
	velocity = Vector2.ZERO
	_deactivate_hitbox()
	hurtbox.is_parrying = false
	hurtbox.set_deferred("monitoring", false)
	collision_layer = 0
	collision_mask = 0
	_play_animation("death", true)
	GameManager.set_state(GameManager.GameState.GAME_OVER)


func _spawn_fx(anim_name: String, position: Vector2, angle: float) -> void:
	var fx := COMBAT_FX_SCENE.instantiate() as CombatFx
	if anim_name == "soul_lance":
		fx.scale = Vector2(3.6, 1.15)
	_world_root().add_child(fx)
	fx.play_fx(anim_name, position, angle)


func _spawn_afterimage() -> void:
	var texture := animated_sprite.sprite_frames.get_frame_texture(
		animated_sprite.animation,
		animated_sprite.frame
	)
	if texture == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = texture
	ghost.flip_h = animated_sprite.flip_h
	ghost.global_position = animated_sprite.global_position
	ghost.global_rotation = animated_sprite.global_rotation
	ghost.scale = animated_sprite.global_scale
	ghost.z_index = animated_sprite.z_index - 1
	ghost.modulate = Color(0.75, 0.24, 0.1, 0.48)
	_world_root().add_child(ghost)
	var fade := ghost.create_tween()
	fade.tween_property(ghost, "modulate", Color(0.75, 0.24, 0.1, 0.0), 0.22)
	fade.tween_callback(ghost.queue_free)


func _spawn_cinder_puddle(world_position: Vector2) -> void:
	var world := _world_root()
	var puddle := Node2D.new()
	puddle.name = "CinderPuddle"
	puddle.global_position = world_position

	var visual := Sprite2D.new()
	visual.texture = load("res://assets/fx/molten_fissure_0.png") as Texture2D
	visual.scale = Vector2(0.72, 0.72)
	visual.modulate = Color(1.0, 0.62, 0.34, 0.9)
	visual.z_index = -1
	puddle.add_child(visual)

	var hazard := HitboxComponent.new()
	hazard.name = "PuddleHitbox"
	hazard.collision_layer = 8
	hazard.collision_mask = 4
	hazard.damage = 6
	hazard.knockback_force = 18.0
	hazard.parryable = false
	hazard.source_node = self
	var hazard_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 34.0
	hazard_shape.shape = circle
	hazard.add_child(hazard_shape)
	puddle.add_child(hazard)

	var pulse_timer := Timer.new()
	pulse_timer.wait_time = 0.55
	pulse_timer.autostart = true
	pulse_timer.timeout.connect(_pulse_cinder_puddle.bind(hazard))
	puddle.add_child(pulse_timer)

	var lifetime_timer := Timer.new()
	lifetime_timer.wait_time = 3.0
	lifetime_timer.one_shot = true
	lifetime_timer.autostart = true
	lifetime_timer.timeout.connect(puddle.queue_free)
	puddle.add_child(lifetime_timer)
	world.add_child(puddle)


func _pulse_cinder_puddle(hazard: HitboxComponent) -> void:
	if not is_instance_valid(hazard):
		return
	hazard.set_deferred("monitoring", false)
	await get_tree().physics_frame
	if is_instance_valid(hazard):
		hazard.set_deferred("monitoring", true)


func _get_aim_direction() -> Vector2:
	var direction := get_global_mouse_position() - global_position
	if direction.length_squared() <= 0.0001:
		return _attack_direction
	return direction.normalized()


func _world_root() -> Node:
	var current_scene := get_tree().current_scene
	return current_scene if current_scene != null else get_parent()


func _update_animation(movement_input: Vector2) -> void:
	if _lance_remaining > 0.0 or _dash_remaining > 0.0:
		_play_animation("dash")
	elif _parry_window_remaining > 0.0:
		_play_animation("parry")
	elif _attack_lock_remaining > 0.0:
		_play_animation("attack")
	elif movement_input.length_squared() > 0.0:
		_play_animation("run")
	else:
		_play_animation("idle")


func _play_animation(anim_name: String, restart: bool = false) -> void:
	if animated_sprite.animation != anim_name or restart:
		animated_sprite.stop()
		animated_sprite.animation = anim_name
		animated_sprite.frame = 0
		animated_sprite.play()


func _build_animations() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	_add_animation(frames, "idle", [
		"res://assets/player/player_idle_0.png",
		"res://assets/player/player_idle_1.png",
		"res://assets/player/player_idle_2.png",
		"res://assets/player/player_idle_3.png",
	], true, 8.0)
	_add_animation(frames, "run", [
		"res://assets/player/player_run_0.png",
		"res://assets/player/player_run_1.png",
		"res://assets/player/player_run_2.png",
		"res://assets/player/player_run_3.png",
	], true, 12.0)
	_add_animation(frames, "attack", [
		"res://assets/player/player_attack_0.png",
		"res://assets/player/player_attack_1.png",
		"res://assets/player/player_attack_2.png",
		"res://assets/player/player_attack_3.png",
	], false, 16.0)
	_add_animation(frames, "parry", [
		"res://assets/player/player_parry_0.png",
		"res://assets/player/player_parry_1.png",
	], false, 12.0)
	_add_animation(frames, "dash", [
		"res://assets/player/player_dash_0.png",
	], false, 8.0)
	_add_animation(frames, "death", [
		"res://assets/player/player_death_0.png",
	], false, 6.0)
	animated_sprite.sprite_frames = frames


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
