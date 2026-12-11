class_name AshHusk
extends EnemyBase

enum HuskPhase { PURSUE, WINDUP, LUNGE, RECOVERY }

const CHASE_SPEED: float = 135.0
const LUNGE_SPEED: float = 380.0
const TELEGRAPH_DURATION: float = 0.45
const MELEE_RANGE: float = 54.0

var _phase: HuskPhase = HuskPhase.PURSUE
var _phase_remaining: float = 0.0
var _attack_cooldown: float = 0.0


func _ready() -> void:
	super._ready()
	_build_animations()
	_play_animation("idle", true)


func _process_ai(delta: float) -> void:
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	var target := get_player()
	if target == null:
		velocity = Vector2.ZERO
		_play_animation("idle")
		return

	var to_player := target.global_position - global_position
	if to_player.length_squared() > 0.0001:
		facing_dir = to_player.normalized()
	animated_sprite.flip_h = facing_dir.x < 0.0

	match _phase:
		HuskPhase.WINDUP:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_begin_lunge()
		HuskPhase.LUNGE:
			velocity = facing_dir * LUNGE_SPEED
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				deactivate_melee_hitbox()
				_phase = HuskPhase.RECOVERY
				_phase_remaining = 0.42
				_attack_cooldown = 0.72
				state = EnemyState.RECOVERY
		HuskPhase.RECOVERY:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_phase = HuskPhase.PURSUE
				state = EnemyState.IDLE
			_play_animation("idle")
		HuskPhase.PURSUE:
			if to_player.length() <= MELEE_RANGE and _attack_cooldown <= 0.0:
				_begin_windup()
			elif to_player.length() > MELEE_RANGE:
				velocity = facing_dir * CHASE_SPEED
				state = EnemyState.CHASE
				_play_animation("run")
			else:
				velocity = Vector2.ZERO
				state = EnemyState.IDLE
				_play_animation("idle")


func _begin_windup() -> void:
	_phase = HuskPhase.WINDUP
	_phase_remaining = TELEGRAPH_DURATION
	state = EnemyState.WINDUP
	velocity = Vector2.ZERO
	animated_sprite.modulate = Color(1.0, 0.22, 0.18, 1.0)
	_play_animation("attack", true)


func _begin_lunge() -> void:
	_phase = HuskPhase.LUNGE
	_phase_remaining = 0.2
	state = EnemyState.ATTACK
	animated_sprite.modulate = Color.WHITE
	activate_melee_hitbox(facing_dir, 15, 56.0, 15.0, 0.18, 240.0)
	_play_animation("attack", true)


func _on_stagger_started() -> void:
	super._on_stagger_started()
	_phase = HuskPhase.PURSUE
	_phase_remaining = 0.0
	_attack_cooldown = maxf(_attack_cooldown, 0.3)
	animated_sprite.modulate = Color.WHITE
	_play_animation("hurt", true)


func _build_animations() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	_add_animation(frames, "idle", [
		"res://assets/enemies/husk_idle_0.png",
		"res://assets/enemies/husk_idle_1.png",
		"res://assets/enemies/husk_idle_2.png",
		"res://assets/enemies/husk_idle_3.png",
	], true, 8.0)
	_add_animation(frames, "run", [
		"res://assets/enemies/husk_run_0.png",
		"res://assets/enemies/husk_run_1.png",
		"res://assets/enemies/husk_run_2.png",
		"res://assets/enemies/husk_run_3.png",
	], true, 12.0)
	_add_animation(frames, "attack", [
		"res://assets/enemies/husk_attack_0.png",
		"res://assets/enemies/husk_attack_1.png",
		"res://assets/enemies/husk_attack_2.png",
		"res://assets/enemies/husk_attack_3.png",
	], false, 14.0)
	_add_animation(frames, "hurt", ["res://assets/enemies/husk_hurt_0.png"], false, 8.0)
	_add_animation(frames, "death", [
		"res://assets/enemies/husk_death_0.png",
		"res://assets/enemies/husk_death_1.png",
		"res://assets/enemies/husk_death_2.png",
	], false, 8.0)
	animated_sprite.sprite_frames = frames
