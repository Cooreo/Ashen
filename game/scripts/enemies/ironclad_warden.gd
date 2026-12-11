class_name IroncladWarden
extends EnemyBase

enum WardenPhase { ADVANCE, WINDUP, SLAM, RECOVERY }

const ADVANCE_SPEED: float = 85.0
const MELEE_RANGE: float = 72.0

var _phase: WardenPhase = WardenPhase.ADVANCE
var _phase_remaining: float = 0.0
var _attack_cooldown: float = 0.3
var _shield_broken: bool = false

@onready var block_sparks: CPUParticles2D = get_node_or_null("BlockSparks") as CPUParticles2D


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
	if (
		to_player.length_squared() > 0.0001
		and _phase != WardenPhase.WINDUP
		and _phase != WardenPhase.SLAM
	):
		facing_dir = to_player.normalized()
	animated_sprite.flip_h = facing_dir.x < 0.0

	match _phase:
		WardenPhase.WINDUP:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_begin_slam()
		WardenPhase.SLAM:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				deactivate_melee_hitbox()
				_phase = WardenPhase.RECOVERY
				_phase_remaining = 0.7
				_attack_cooldown = 0.95
				state = EnemyState.RECOVERY
		WardenPhase.RECOVERY:
			velocity = Vector2.ZERO
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_phase = WardenPhase.ADVANCE
				state = EnemyState.IDLE
			_play_animation("idle")
		WardenPhase.ADVANCE:
			if to_player.length() <= MELEE_RANGE and _attack_cooldown <= 0.0:
				_begin_windup()
			elif to_player.length() > MELEE_RANGE:
				velocity = facing_dir * ADVANCE_SPEED
				state = EnemyState.CHASE
				_play_animation("walk")
			else:
				velocity = Vector2.ZERO
				state = EnemyState.IDLE
				_play_animation("idle")


func blocks_hit(hitbox: HitboxComponent) -> bool:
	if hitbox.is_true_damage:
		_shield_broken = true
		return false
	if _shield_broken or state == EnemyState.STAGGERED:
		return false

	var attacker_position := hitbox.global_position
	if hitbox.source_node is Node2D:
		attacker_position = (hitbox.source_node as Node2D).global_position
	var to_attacker := (attacker_position - global_position).normalized()
	return to_attacker.dot(facing_dir) > 0.35


func on_hit_blocked(hitbox: HitboxComponent) -> void:
	if block_sparks == null:
		return
	block_sparks.global_position = hitbox.global_position
	block_sparks.restart()
	block_sparks.emitting = true


func _begin_windup() -> void:
	_phase = WardenPhase.WINDUP
	_phase_remaining = 0.46
	state = EnemyState.WINDUP
	velocity = Vector2.ZERO
	_play_animation("slam", true)


func _begin_slam() -> void:
	_phase = WardenPhase.SLAM
	_phase_remaining = 0.28
	state = EnemyState.ATTACK
	activate_melee_hitbox(facing_dir, 25, 74.0, 22.0, 0.25, 340.0)
	_play_animation("slam", true)


func _on_stagger_started() -> void:
	super._on_stagger_started()
	_shield_broken = true
	_phase = WardenPhase.ADVANCE
	_phase_remaining = 0.0
	_attack_cooldown = maxf(_attack_cooldown, 0.35)
	if block_sparks != null:
		block_sparks.emitting = false
	_play_animation("stagger", true)


func _build_animations() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	_add_animation(frames, "idle", [
		"res://assets/enemies/warden_idle_0.png",
		"res://assets/enemies/warden_idle_1.png",
		"res://assets/enemies/warden_idle_2.png",
		"res://assets/enemies/warden_idle_3.png",
	], true, 7.0)
	_add_animation(frames, "walk", [
		"res://assets/enemies/warden_walk_0.png",
		"res://assets/enemies/warden_walk_1.png",
		"res://assets/enemies/warden_walk_2.png",
		"res://assets/enemies/warden_walk_3.png",
	], true, 9.0)
	_add_animation(frames, "slam", [
		"res://assets/enemies/warden_slam_0.png",
		"res://assets/enemies/warden_slam_1.png",
		"res://assets/enemies/warden_slam_2.png",
		"res://assets/enemies/warden_slam_3.png",
	], false, 12.0)
	_add_animation(frames, "stagger", ["res://assets/enemies/warden_stagger_0.png"], false, 8.0)
	_add_animation(frames, "death", [
		"res://assets/enemies/warden_death_0.png",
		"res://assets/enemies/warden_death_1.png",
		"res://assets/enemies/warden_death_2.png",
	], false, 8.0)
	animated_sprite.sprite_frames = frames
