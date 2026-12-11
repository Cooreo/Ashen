class_name CinderAcolyte
extends EnemyBase

enum AcolytePhase { KEEPING_DISTANCE, CASTING, TELEPORTING, RECOVERY }

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/fx/projectile.tscn")
const MIN_DISTANCE: float = 220.0
const MAX_DISTANCE: float = 320.0
const TELEPORT_DISTANCE: float = 110.0
const KITE_SPEED: float = 105.0
const FIREBALL_SPEED: float = 290.0
const FIREBALL_DAMAGE: int = 15
const FIRE_COOLDOWN: float = 2.1

var _phase: AcolytePhase = AcolytePhase.KEEPING_DISTANCE
var _phase_remaining: float = 0.0
var _fire_cooldown: float = 0.65
var _teleport_cooldown: float = 0.0


func _ready() -> void:
	super._ready()
	_build_animations()
	_play_animation("idle", true)


func _process_ai(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	_teleport_cooldown = maxf(_teleport_cooldown - delta, 0.0)
	var target := get_player()
	if target == null:
		velocity = Vector2.ZERO
		_play_animation("idle")
		return

	var to_player := target.global_position - global_position
	var distance := to_player.length()
	if distance > 0.0001:
		facing_dir = to_player.normalized()
	animated_sprite.flip_h = facing_dir.x < 0.0

	match _phase:
		AcolytePhase.CASTING:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_fire_at(target)
				_fire_cooldown = FIRE_COOLDOWN
				_phase = AcolytePhase.RECOVERY
				_phase_remaining = 0.24
				state = EnemyState.RECOVERY
		AcolytePhase.TELEPORTING:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				animated_sprite.modulate = Color.WHITE
				_phase = AcolytePhase.KEEPING_DISTANCE
				state = EnemyState.IDLE
		AcolytePhase.RECOVERY:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_phase = AcolytePhase.KEEPING_DISTANCE
				state = EnemyState.IDLE
			_play_animation("idle")
		AcolytePhase.KEEPING_DISTANCE:
			if distance < TELEPORT_DISTANCE and _teleport_cooldown <= 0.0:
				_teleport_away(to_player)
			elif distance < MIN_DISTANCE:
				velocity = -facing_dir * KITE_SPEED
				state = EnemyState.CHASE
				_play_animation("move")
			elif distance > MAX_DISTANCE:
				velocity = facing_dir * KITE_SPEED
				state = EnemyState.CHASE
				_play_animation("move")
			elif _fire_cooldown <= 0.0:
				_begin_cast()
			else:
				velocity = Vector2.ZERO
				state = EnemyState.IDLE
				_play_animation("idle")


func _begin_cast() -> void:
	_phase = AcolytePhase.CASTING
	_phase_remaining = 0.34
	state = EnemyState.CAST
	velocity = Vector2.ZERO
	_play_animation("cast", true)


func _fire_at(target: Node2D) -> void:
	var direction := (target.global_position - global_position).normalized()
	if direction.length_squared() <= 0.0001:
		direction = facing_dir
	var projectile := PROJECTILE_SCENE.instantiate() as AshenProjectile
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	scene_root.add_child(projectile)
	projectile.setup_projectile(
		"fireball",
		global_position + direction * 24.0,
		direction,
		FIREBALL_SPEED,
		FIREBALL_DAMAGE,
		self
	)


func _teleport_away(to_player: Vector2) -> void:
	var old_position := global_position
	var escape_direction := -to_player.normalized()
	if escape_direction.length_squared() <= 0.0001:
		escape_direction = Vector2.RIGHT
	global_position += escape_direction * 160.0
	facing_dir = -escape_direction
	_teleport_cooldown = 0.8
	_phase = AcolytePhase.TELEPORTING
	_phase_remaining = 0.18
	state = EnemyState.TELEPORT
	velocity = Vector2.ZERO
	animated_sprite.modulate = Color(0.62, 0.5, 0.78, 0.55)
	spawn_combat_fx("cinder_explosion", old_position)
	spawn_combat_fx("cinder_explosion", global_position)


func _on_stagger_started() -> void:
	super._on_stagger_started()
	_phase = AcolytePhase.KEEPING_DISTANCE
	_phase_remaining = 0.0
	animated_sprite.modulate = Color.WHITE
	_play_animation("hurt", true)


func _build_animations() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	_add_animation(frames, "idle", [
		"res://assets/enemies/acolyte_idle_0.png",
		"res://assets/enemies/acolyte_idle_1.png",
		"res://assets/enemies/acolyte_idle_2.png",
		"res://assets/enemies/acolyte_idle_3.png",
	], true, 8.0)
	_add_animation(frames, "move", [
		"res://assets/enemies/acolyte_move_0.png",
		"res://assets/enemies/acolyte_move_1.png",
		"res://assets/enemies/acolyte_move_2.png",
		"res://assets/enemies/acolyte_move_3.png",
	], true, 10.0)
	_add_animation(frames, "cast", [
		"res://assets/enemies/acolyte_cast_0.png",
		"res://assets/enemies/acolyte_cast_1.png",
		"res://assets/enemies/acolyte_cast_2.png",
		"res://assets/enemies/acolyte_cast_3.png",
	], false, 12.0)
	_add_animation(frames, "hurt", ["res://assets/enemies/acolyte_hurt_0.png"], false, 8.0)
	_add_animation(frames, "death", [
		"res://assets/enemies/acolyte_death_0.png",
		"res://assets/enemies/acolyte_death_1.png",
		"res://assets/enemies/acolyte_death_2.png",
	], false, 8.0)
	animated_sprite.sprite_frames = frames
