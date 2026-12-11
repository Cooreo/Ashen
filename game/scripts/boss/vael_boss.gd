class_name VaelBoss
extends EnemyBase

const HAZARD_SCENE: PackedScene = preload("res://scenes/fx/hazard_zone.tscn")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/fx/projectile.tscn")
const AFTERIMAGE_SHADER: Shader = preload("res://shaders/afterimage_ghost.gdshader")
const BOSS_NAME: String = "Vael, The Ashen Sovereign"

@export_range(1.0, 2000.0, 1.0) var dash_speed: float = 620.0
@export_range(1, 32, 1) var volley_count: int = 8

var phase: int = 1
var _attack_cooldown: float = 1.0
var _phase_transitioning: bool = false
var _attack_serial: int = 0
var _last_health_report: int = -1
var _aura_tween: Tween

@onready var ember_light: PointLight2D = $EmberLight as PointLight2D


func _ready() -> void:
	_build_boss_animations()
	super._ready()
	health_component.health_changed.connect(_on_boss_health_changed)
	health_component.max_hp = 450
	health_component.current_hp = 450
	_last_health_report = 450
	SignalBus.boss_spawned.emit(BOSS_NAME, 450)
	SignalBus.boss_health_changed.emit(450, 450, phase)
	_play_animation("idle")


func _process_ai(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		velocity = Vector2.ZERO
		return
	var target := get_player()
	if target == null or _phase_transitioning:
		return
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	if state != EnemyState.IDLE:
		return
	facing_dir = (target.global_position - global_position).normalized()
	if _attack_cooldown > 0.0:
		if global_position.distance_to(target.global_position) > 180.0:
			velocity = facing_dir * 135.0
			move_and_slide()
		else:
			velocity = Vector2.ZERO
			_play_animation("idle")
		return

	_attack_serial += 1
	if phase == 1:
		match _attack_serial % 3:
			0:
				_attack_cooldown = 3.1
				_phase_one_combo()
			1:
				_attack_cooldown = 3.0
				_telegraphed_thrust()
			_:
				_attack_cooldown = 3.4
				_cinder_slam()
	else:
		match _attack_serial % 2:
			0:
				_attack_cooldown = 3.7
				_abyssal_leap()
			_:
				_attack_cooldown = 3.0
				_rotating_skull_volley()


func _on_boss_health_changed(current_hp: int, max_hp: int) -> void:
	if current_hp != _last_health_report:
		_last_health_report = current_hp
		SignalBus.boss_health_changed.emit(current_hp, max_hp, phase)
	if phase == 1 and current_hp > 0 and current_hp * 2 < max_hp and not _phase_transitioning:
		_begin_phase_two()


func _begin_phase_two() -> void:
	_phase_transitioning = true
	phase = 2
	state = EnemyState.CAST
	health_component.is_invulnerable = true
	deactivate_melee_hitbox()
	_play_animation("phase2", true)
	SignalBus.boss_health_changed.emit(health_component.current_hp, health_component.max_hp, phase)
	SignalBus.screen_shake_requested.emit(13.0, 0.8)
	_play_phase_aura()
	_spawn_afterimage(0.55)
	await get_tree().create_timer(1.25).timeout
	if not is_inside_tree() or state == EnemyState.DEAD:
		return
	health_component.is_invulnerable = false
	_phase_transitioning = false
	state = EnemyState.IDLE
	_play_animation("idle", true)


func _phase_one_combo() -> void:
	for hit_index in range(3):
		if state == EnemyState.DEAD or phase != 1:
			return
		var target := get_player()
		if target == null:
			return
		facing_dir = (target.global_position - global_position).normalized()
		state = EnemyState.ATTACK
		_play_animation("slash", true)
		spawn_combat_fx("slash_arc", global_position + facing_dir * 42.0, facing_dir.angle())
		await get_tree().create_timer(0.22).timeout
		if state == EnemyState.DEAD:
			return
		activate_melee_hitbox(facing_dir, 22, 100.0, 32.0, 0.2, 260.0)
		await get_tree().create_timer(0.42).timeout
		deactivate_melee_hitbox()
		if hit_index < 2:
			await get_tree().create_timer(0.16).timeout
	state = EnemyState.IDLE


func _telegraphed_thrust() -> void:
	var target := get_player()
	if target == null:
		return
	facing_dir = (target.global_position - global_position).normalized()
	state = EnemyState.WINDUP
	_play_animation("thrust", true)
	await get_tree().create_timer(0.72).timeout
	if state == EnemyState.DEAD:
		return
	state = EnemyState.ATTACK
	activate_melee_hitbox(facing_dir, 25, 150.0, 24.0, 0.3, 320.0)
	velocity = facing_dir * dash_speed
	move_and_slide()
	await get_tree().create_timer(0.3).timeout
	velocity = Vector2.ZERO
	deactivate_melee_hitbox()
	state = EnemyState.IDLE


func _cinder_slam() -> void:
	state = EnemyState.CAST
	_play_animation("slam", true)
	await get_tree().create_timer(0.55).timeout
	if state == EnemyState.DEAD:
		return
	spawn_combat_fx("cinder_explosion", global_position)
	SignalBus.screen_shake_requested.emit(5.0, 0.3)
	_spawn_hazard("shockwave_ring", global_position)
	state = EnemyState.IDLE


func _abyssal_leap() -> void:
	var target := get_player()
	if target == null:
		return
	state = EnemyState.CAST
	var landing_position := target.global_position
	var takeoff_position := global_position
	_play_animation("leap", true)
	_spawn_afterimage(0.35)
	await get_tree().create_timer(0.42).timeout
	if state == EnemyState.DEAD:
		return
	global_position = landing_position
	SignalBus.screen_shake_requested.emit(8.0, 0.45)
	spawn_combat_fx("cinder_explosion", global_position)
	for fissure_index in range(1, 5):
		var fissure_position := takeoff_position.lerp(landing_position, float(fissure_index) / 5.0)
		_spawn_hazard("molten_fissure", fissure_position)
	_spawn_hazard("molten_fissure", landing_position)
	state = EnemyState.IDLE


func _rotating_skull_volley() -> void:
	state = EnemyState.CAST
	_play_animation("phase2")
	var origin := global_position
	var base_angle := (get_player().global_position - origin).angle() if get_player() != null else 0.0
	base_angle += float(_attack_serial) * 0.31
	for projectile_index in range(volley_count):
		var angle := base_angle + TAU * float(projectile_index) / float(volley_count)
		var direction := Vector2.RIGHT.rotated(angle)
		var projectile := PROJECTILE_SCENE.instantiate() as AshenProjectile
		projectile.setup_projectile("dark_skull", origin + direction * 38.0, direction, 245.0, 18, self)
		_add_to_scene(projectile)
		await get_tree().create_timer(0.075).timeout
		if state == EnemyState.DEAD:
			return
	state = EnemyState.IDLE


func _spawn_hazard(hazard_name: String, world_position: Vector2) -> void:
	var hazard := HAZARD_SCENE.instantiate() as HazardZone
	hazard.source_node = self
	hazard.setup(hazard_name, world_position)
	_add_to_scene(hazard)


func _spawn_afterimage(fade_amount: float) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = animated_sprite.sprite_frames.get_frame_texture(
		animated_sprite.animation,
		animated_sprite.frame
	)
	ghost.global_position = animated_sprite.global_position
	ghost.global_rotation = animated_sprite.global_rotation
	ghost.scale = animated_sprite.global_scale
	ghost.flip_h = animated_sprite.flip_h
	var material := ShaderMaterial.new()
	material.shader = AFTERIMAGE_SHADER
	material.set_shader_parameter("ghost_tint", Color(0.57, 0.15, 0.92, 1.0))
	material.set_shader_parameter("fade_amount", fade_amount)
	ghost.material = material
	_add_to_scene(ghost)
	var fade := create_tween()
	fade.tween_property(ghost, "modulate:a", 0.0, 0.48)
	fade.tween_callback(ghost.queue_free)


func _play_phase_aura() -> void:
	if _aura_tween != null and _aura_tween.is_running():
		_aura_tween.kill()
	ember_light.color = Color(0.72, 0.2, 1.0, 1.0)
	ember_light.energy = 2.2
	_aura_tween = create_tween().set_loops()
	_aura_tween.tween_property(ember_light, "energy", 3.0, 0.34)
	_aura_tween.tween_property(ember_light, "energy", 1.8, 0.34)


func _build_boss_animations() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	_add_animation(frames, "idle", [
		"res://assets/boss/boss_idle_0.png",
		"res://assets/boss/boss_idle_1.png",
		"res://assets/boss/boss_idle_2.png",
		"res://assets/boss/boss_idle_3.png",
	], true, 5.0)
	_add_animation(frames, "slash", [
		"res://assets/boss/boss_slash_0.png",
		"res://assets/boss/boss_slash_1.png",
		"res://assets/boss/boss_slash_2.png",
		"res://assets/boss/boss_slash_3.png",
	], false, 13.0)
	_add_animation(frames, "thrust", [
		"res://assets/boss/boss_slash_0.png",
		"res://assets/boss/boss_slash_1.png",
		"res://assets/boss/boss_slash_2.png",
		"res://assets/boss/boss_slash_3.png",
	], false, 13.0)
	_add_animation(frames, "slam", [
		"res://assets/boss/boss_slash_0.png",
		"res://assets/boss/boss_slash_1.png",
		"res://assets/boss/boss_slash_2.png",
		"res://assets/boss/boss_slash_3.png",
	], false, 9.0)
	_add_animation(frames, "leap", [
		"res://assets/boss/boss_leap_0.png",
		"res://assets/boss/boss_leap_1.png",
		"res://assets/boss/boss_leap_2.png",
		"res://assets/boss/boss_leap_3.png",
	], false, 10.0)
	_add_animation(frames, "phase2", ["res://assets/boss/boss_phase2_0.png"], true, 6.0)
	_add_animation(frames, "stagger", ["res://assets/boss/boss_stagger_0.png"], false, 8.0)
	_add_animation(frames, "death", [
		"res://assets/boss/boss_death_0.png",
		"res://assets/boss/boss_death_1.png",
	], false, 5.0)
	animated_sprite.sprite_frames = frames


func _add_to_scene(node: Node) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	if scene_root != null:
		scene_root.add_child(node)


func _on_died() -> void:
	if state == EnemyState.DEAD:
		return
	super._on_died()
	SignalBus.boss_defeated.emit()


func _on_stagger_started() -> void:
	deactivate_melee_hitbox()
	_play_animation("stagger", true)
