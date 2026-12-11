class_name CathedralArena
extends Node2D

const TILE_SIZE: int = 128
const ROOM_COLUMNS: int = 16
const ROOM_ROWS: int = 12
const ROOM_SIZE := Vector2(ROOM_COLUMNS * TILE_SIZE, ROOM_ROWS * TILE_SIZE)
const ROOM_CENTER := ROOM_SIZE * 0.5
const HUSK_SCENE: PackedScene = preload("res://scenes/enemies/ash_husk.tscn")
const ACOLYTE_SCENE: PackedScene = preload("res://scenes/enemies/cinder_acolyte.tscn")
const WARDEN_SCENE: PackedScene = preload("res://scenes/enemies/ironclad_warden.tscn")
const BOSS_SCENE: PackedScene = preload("res://scenes/boss/vael_boss.tscn")
const URN_SCENE: PackedScene = preload("res://scenes/world/destructible_urn.tscn")
const FLOOR_STONE: Array[String] = [
	"res://assets/tiles/floor_stone_0.png",
	"res://assets/tiles/floor_stone_1.png",
	"res://assets/tiles/floor_stone_2.png",
	"res://assets/tiles/floor_stone_3.png",
]
const FLOOR_ASH: Array[String] = [
	"res://assets/tiles/floor_ash_0.png",
	"res://assets/tiles/floor_ash_1.png",
	"res://assets/tiles/floor_ash_2.png",
	"res://assets/tiles/floor_ash_3.png",
]
const WALL_STONE: Array[String] = [
	"res://assets/tiles/wall_stone_0.png",
	"res://assets/tiles/wall_stone_1.png",
	"res://assets/tiles/wall_stone_2.png",
	"res://assets/tiles/wall_stone_3.png",
]
const DECOR_TEXTURES: Array[String] = [
	"res://assets/props/statue_knight_0.png",
	"res://assets/props/altar_0.png",
	"res://assets/props/bone_pile_0.png",
	"res://assets/props/banner_tattered_0.png",
]
const BRAZIER_FRAMES: Array[String] = [
	"res://assets/props/brazier_lit_0.png",
	"res://assets/props/brazier_lit_1.png",
	"res://assets/props/brazier_lit_2.png",
	"res://assets/props/brazier_lit_3.png",
]
const RUNE_TEXTURES: Array[String] = [
	"res://assets/tiles/rune_circle_0.png",
	"res://assets/tiles/rune_circle_1.png",
	"res://assets/tiles/rune_circle_2.png",
	"res://assets/tiles/rune_circle_3.png",
]

var _rng := RandomNumberGenerator.new()
var _active_wave_enemies: Array[Node] = []
var _run_active: bool = false
var _transition_pending: bool = false
var _flicker_time: float = 0.0
var _ambient_tween: Tween
var _lights: Array[PointLight2D] = []
var _gate_sprite: Sprite2D
var _gate_collision_shape: CollisionShape2D
var _canvas_modulate: CanvasModulate


func _ready() -> void:
	_rng.randomize()
	_build_cathedral()
	SignalBus.enemy_killed.connect(_on_enemy_killed)
	SignalBus.boss_health_changed.connect(_on_boss_health_changed)
	SignalBus.boss_defeated.connect(_on_boss_defeated)


func _process(delta: float) -> void:
	_flicker_time += delta
	if _flicker_time < 0.08:
		return
	_flicker_time = 0.0
	for light in _lights:
		if is_instance_valid(light):
			light.energy = 1.55 + _rng.randf_range(-0.22, 0.22)


func begin_encounter() -> void:
	if _run_active:
		return
	_run_active = true
	_transition_pending = false
	_open_north_gate(false)
	GameManager.current_wave = 1
	_spawn_wave(1)


func _build_cathedral() -> void:
	_canvas_modulate = CanvasModulate.new()
	_canvas_modulate.name = "CathedralAmbient"
	_canvas_modulate.color = Color(0.68, 0.64, 0.72, 1.0)
	add_child(_canvas_modulate)

	var floor_layer := Node2D.new()
	floor_layer.name = "WeatheredFloor"
	floor_layer.z_index = -20
	add_child(floor_layer)
	for row in range(ROOM_ROWS):
		for column in range(ROOM_COLUMNS):
			var texture_path := FLOOR_ASH[_rng.randi_range(0, FLOOR_ASH.size() - 1)]
			if _rng.randf() > 0.32:
				texture_path = FLOOR_STONE[_rng.randi_range(0, FLOOR_STONE.size() - 1)]
			var tile := Sprite2D.new()
			tile.texture = load(texture_path) as Texture2D
			tile.position = Vector2(column * TILE_SIZE + 64, row * TILE_SIZE + 64)
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			floor_layer.add_child(tile)

	var rune := Sprite2D.new()
	rune.name = "CentralRuneSeal"
	rune.texture = load(RUNE_TEXTURES[_rng.randi_range(0, RUNE_TEXTURES.size() - 1)]) as Texture2D
	rune.position = ROOM_CENTER
	rune.scale = Vector2(1.45, 1.45)
	rune.z_index = -12
	rune.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(rune)

	_build_perimeter()
	_build_tactical_pillars()
	_build_decor()
	_build_urns()
	_build_braziers()


func _build_perimeter() -> void:
	var wall_visuals := Node2D.new()
	wall_visuals.name = "PerimeterStonework"
	wall_visuals.z_index = -8
	add_child(wall_visuals)

	var wall_body := StaticBody2D.new()
	wall_body.name = "WorldWalls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	add_child(wall_body)

	for column in range(ROOM_COLUMNS):
		if column != 7 and column != 8:
			_add_wall_tile(wall_visuals, wall_body, Vector2(column * TILE_SIZE + 64, 64))
		_add_wall_tile(wall_visuals, wall_body, Vector2(column * TILE_SIZE + 64, ROOM_SIZE.y - 64))
	for row in range(1, ROOM_ROWS - 1):
		_add_wall_tile(wall_visuals, wall_body, Vector2(64, row * TILE_SIZE + 64))
		_add_wall_tile(wall_visuals, wall_body, Vector2(ROOM_SIZE.x - 64, row * TILE_SIZE + 64))

	var archway := Sprite2D.new()
	archway.name = "NorthArchway"
	archway.texture = load("res://assets/props/archway_0.png") as Texture2D
	archway.position = Vector2(ROOM_CENTER.x, 62.0)
	archway.scale = Vector2(2.0, 1.35)
	archway.z_index = -7
	archway.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(archway)

	_gate_sprite = Sprite2D.new()
	_gate_sprite.name = "NorthIronGate"
	_gate_sprite.texture = load("res://assets/props/iron_gate_closed_0.png") as Texture2D
	_gate_sprite.position = Vector2(ROOM_CENTER.x, 64.0)
	_gate_sprite.scale = Vector2(2.0, 1.25)
	_gate_sprite.z_index = -6
	_gate_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_gate_sprite)

	var gate_body := StaticBody2D.new()
	gate_body.name = "NorthGateCollider"
	gate_body.collision_layer = 1
	gate_body.collision_mask = 0
	add_child(gate_body)
	_gate_collision_shape = CollisionShape2D.new()
	var gate_rectangle := RectangleShape2D.new()
	gate_rectangle.size = Vector2(248.0, 112.0)
	_gate_collision_shape.shape = gate_rectangle
	gate_body.add_child(_gate_collision_shape)
	gate_body.position = Vector2(ROOM_CENTER.x, 64.0)


func _add_wall_tile(parent: Node2D, body: StaticBody2D, tile_position: Vector2) -> void:
	var wall := Sprite2D.new()
	wall.texture = load(WALL_STONE[_rng.randi_range(0, WALL_STONE.size() - 1)]) as Texture2D
	wall.position = tile_position
	wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(wall)
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(TILE_SIZE, TILE_SIZE)
	collision.shape = rectangle
	collision.position = tile_position
	body.add_child(collision)


func _build_tactical_pillars() -> void:
	var pillar_positions: Array[Vector2] = [
		Vector2(620.0, 500.0),
		Vector2(ROOM_SIZE.x - 620.0, 500.0),
		Vector2(620.0, ROOM_SIZE.y - 500.0),
		Vector2(ROOM_SIZE.x - 620.0, ROOM_SIZE.y - 500.0),
	]
	var first_pair_ruined := _rng.randf() > 0.5
	for index in range(pillar_positions.size()):
		var pillar_position := pillar_positions[index]
		var pillar := StaticBody2D.new()
		pillar.name = "TacticalPillar"
		pillar.position = pillar_position
		pillar.collision_layer = 1
		pillar.collision_mask = 0
		add_child(pillar)
		var pillar_sprite := Sprite2D.new()
		var pair_ruined := first_pair_ruined if index < 2 else not first_pair_ruined
		var pillar_path := "res://assets/props/pillar_intact_0.png"
		if pair_ruined:
			pillar_path = "res://assets/props/pillar_ruined_0.png"
		pillar_sprite.texture = load(pillar_path) as Texture2D
		pillar_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pillar.add_child(pillar_sprite)
		var pillar_collision := CollisionShape2D.new()
		var pillar_circle := CircleShape2D.new()
		pillar_circle.radius = 27.0
		pillar_collision.shape = pillar_circle
		pillar.add_child(pillar_collision)


func _build_decor() -> void:
	var decor_layer := Node2D.new()
	decor_layer.name = "NonBlockingGothicDecor"
	decor_layer.y_sort_enabled = true
	add_child(decor_layer)
	var decor_positions: Array[Vector2] = [
		Vector2(330.0, 520.0),
		Vector2(ROOM_SIZE.x - 330.0, 520.0),
		Vector2(330.0, ROOM_SIZE.y - 520.0),
		Vector2(ROOM_SIZE.x - 330.0, ROOM_SIZE.y - 520.0),
		Vector2(ROOM_CENTER.x - 280.0, 330.0),
		Vector2(ROOM_CENTER.x + 280.0, 330.0),
		Vector2(ROOM_CENTER.x - 280.0, ROOM_SIZE.y - 330.0),
		Vector2(ROOM_CENTER.x + 280.0, ROOM_SIZE.y - 330.0),
	]
	var decor_offset := _rng.randi_range(0, DECOR_TEXTURES.size() - 1)
	for index in range(decor_positions.size()):
		var decor := Sprite2D.new()
		var decor_index := (index + decor_offset) % DECOR_TEXTURES.size()
		decor.texture = load(DECOR_TEXTURES[decor_index]) as Texture2D
		decor.position = decor_positions[index]
		decor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		decor_layer.add_child(decor)


func _build_urns() -> void:
	var urn_positions: Array[Vector2] = [
		Vector2(430.0, 310.0),
		Vector2(ROOM_SIZE.x - 430.0, 310.0),
		Vector2(430.0, ROOM_SIZE.y - 310.0),
		Vector2(ROOM_SIZE.x - 430.0, ROOM_SIZE.y - 310.0),
		Vector2(ROOM_CENTER.x - 440.0, ROOM_CENTER.y),
		Vector2(ROOM_CENTER.x + 440.0, ROOM_CENTER.y),
	]
	for urn_position in urn_positions:
		var urn := URN_SCENE.instantiate() as DestructibleUrn
		add_child(urn)
		urn.global_position = urn_position


func _build_braziers() -> void:
	var brazier_positions: Array[Vector2] = [
		Vector2(300.0, 300.0),
		Vector2(ROOM_SIZE.x - 300.0, 300.0),
		Vector2(300.0, ROOM_SIZE.y - 300.0),
		Vector2(ROOM_SIZE.x - 300.0, ROOM_SIZE.y - 300.0),
	]
	for brazier_position in brazier_positions:
		var brazier := Node2D.new()
		brazier.name = "FlickeringBrazier"
		brazier.position = brazier_position
		brazier.z_index = -1
		add_child(brazier)
		var candelabra := Sprite2D.new()
		candelabra.texture = load("res://assets/props/candelabra_0.png") as Texture2D
		candelabra.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		brazier.add_child(candelabra)
		var flame := AnimatedSprite2D.new()
		flame.name = "BrazierFlame"
		flame.position = Vector2(0.0, -30.0)
		flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var frames := SpriteFrames.new()
		frames.clear_all()
		frames.add_animation("flicker")
		frames.set_animation_speed("flicker", 8.0)
		frames.set_animation_loop("flicker", true)
		for frame_path in BRAZIER_FRAMES:
			frames.add_frame("flicker", load(frame_path) as Texture2D)
		flame.sprite_frames = frames
		flame.play("flicker")
		brazier.add_child(flame)
		var light := PointLight2D.new()
		light.name = "WarmEmberLight"
		light.position = Vector2(0.0, -24.0)
		light.color = Color(1.0, 0.48, 0.18, 1.0)
		light.energy = 1.55
		light.texture = _make_light_texture()
		light.texture_scale = 2.8
		light.shadow_enabled = true
		light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
		brazier.add_child(light)
		_lights.append(light)


func _make_light_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.82, 0.56, 0.76))
	gradient.set_color(1, Color(1.0, 0.38, 0.08, 0.0))
	var texture := GradientTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.05)
	texture.gradient = gradient
	return texture


func _open_north_gate(open: bool) -> void:
	if _gate_sprite == null or _gate_collision_shape == null:
		return
	var asset := "res://assets/props/iron_gate_open_0.png"
	if not open:
		asset = "res://assets/props/iron_gate_closed_0.png"
	_gate_sprite.texture = load(asset) as Texture2D
	_gate_collision_shape.set_deferred("disabled", open)
	_gate_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _spawn_wave(wave_number: int) -> void:
	_active_wave_enemies.clear()
	var wave_changed := GameManager.current_wave != wave_number
	GameManager.current_wave = wave_number
	if wave_changed:
		SignalBus.wave_changed.emit(wave_number, GameManager.total_waves)
	var wave_scenes: Array[PackedScene] = []
	match wave_number:
		1:
			wave_scenes = [HUSK_SCENE, HUSK_SCENE, HUSK_SCENE]
		2:
			wave_scenes = [HUSK_SCENE, HUSK_SCENE, ACOLYTE_SCENE, ACOLYTE_SCENE]
		3:
			wave_scenes = [WARDEN_SCENE, WARDEN_SCENE, ACOLYTE_SCENE, HUSK_SCENE]
		_:
			return
	var spawn_points: Array[Vector2] = [
		Vector2(320.0, 320.0),
		Vector2(ROOM_SIZE.x - 320.0, 320.0),
		Vector2(320.0, ROOM_SIZE.y - 320.0),
		Vector2(ROOM_SIZE.x - 320.0, ROOM_SIZE.y - 320.0),
	]
	for index in range(wave_scenes.size()):
		var enemy := wave_scenes[index].instantiate() as Node2D
		add_child(enemy)
		enemy.global_position = spawn_points[index % spawn_points.size()]
		_active_wave_enemies.append(enemy)


func _on_enemy_killed(enemy: Node, _world_position: Vector2) -> void:
	if not _run_active or not _active_wave_enemies.has(enemy):
		return
	_active_wave_enemies.erase(enemy)
	if _active_wave_enemies.is_empty() and not _transition_pending:
		_transition_pending = true
		_advance_after_breath()


func _advance_after_breath() -> void:
	await get_tree().create_timer(1.15).timeout
	if not _run_active or GameManager.current_state != GameManager.GameState.PLAYING:
		_transition_pending = false
		return
	var next_wave := GameManager.current_wave + 1
	if next_wave <= GameManager.total_waves:
		_spawn_wave(next_wave)
		_transition_pending = false
	else:
		_begin_boss_intro()


func _begin_boss_intro() -> void:
	_open_north_gate(true)
	GameManager.set_state(GameManager.GameState.BOSS_INTRO)
	var boss := BOSS_SCENE.instantiate() as VaelBoss
	add_child(boss)
	boss.global_position = ROOM_CENTER
	await get_tree().create_timer(1.8).timeout
	if _run_active and GameManager.current_state == GameManager.GameState.BOSS_INTRO:
		GameManager.set_state(GameManager.GameState.PLAYING)


func _on_boss_health_changed(_current_hp: int, _max_hp: int, boss_phase: int) -> void:
	if boss_phase != 2 or _canvas_modulate == null:
		return
	if _ambient_tween != null and _ambient_tween.is_running():
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	(
		_ambient_tween
		. tween_property(_canvas_modulate, "color", Color(0.78, 0.52, 0.58, 1.0), 1.35)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_IN_OUT)
	)


func _on_boss_defeated() -> void:
	if not _run_active:
		return
	_run_active = false
	GameManager.set_state(GameManager.GameState.VICTORY)
