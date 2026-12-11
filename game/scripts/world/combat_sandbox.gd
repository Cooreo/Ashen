class_name CombatSandbox
extends Node2D

const FLOOR_TEXTURE: Texture2D = preload("res://assets/tiles/floor_stone_0.png")
const WALL_TEXTURE: Texture2D = preload("res://assets/tiles/wall_stone_0.png")
const ROOM_COLUMNS: int = 14
const ROOM_ROWS: int = 8
const ROOM_WIDTH: int = ROOM_COLUMNS * 128
const ROOM_HEIGHT: int = ROOM_ROWS * 128

var _hud_label: Label
var _dummy_attack_timer: Timer
var _dummy_attack_window: Timer
var _dummy_respawn_timer: Timer
var _player_hp: int = 100
var _player_max_hp: int = 100
var _dummy_hp: int = 80
var _dummy_max_hp: int = 80

@onready var player: AshenKnight = $Player as AshenKnight
@onready var dummy: Node2D = $TestDummy as Node2D
@onready var dummy_health: HealthComponent = $TestDummy/HealthComponent as HealthComponent
@onready var dummy_hurtbox: HurtboxComponent = $TestDummy/HurtboxComponent as HurtboxComponent
@onready var dummy_hitbox: HitboxComponent = $TestDummy/EnemyHitbox as HitboxComponent
@onready var dummy_attack_shape: CollisionShape2D = (
	$TestDummy/EnemyHitbox/CollisionShape2D as CollisionShape2D
)


func _ready() -> void:
	_build_arena()
	_build_hud()
	dummy.add_to_group("enemies")
	dummy_health.died.connect(_on_dummy_died)
	dummy_health.health_changed.connect(_on_dummy_health_changed)
	dummy_hurtbox.hit_received.connect(_on_dummy_hit_received)
	dummy_hitbox.source_node = dummy
	SignalBus.player_health_changed.connect(_on_player_health_changed)
	SignalBus.ashen_gauge_changed.connect(_on_ashen_gauge_changed)
	_player_hp = player.health_component.current_hp
	_player_max_hp = player.health_component.max_hp
	_dummy_hp = dummy_health.current_hp
	_dummy_max_hp = dummy_health.max_hp
	GameManager.start_new_run()
	_start_dummy_timers()
	_refresh_hud()


func _build_arena() -> void:
	var floor_layer := Node2D.new()
	floor_layer.name = "FloorTiles"
	floor_layer.z_index = -20
	add_child(floor_layer)
	for row in range(ROOM_ROWS):
		for column in range(ROOM_COLUMNS):
			var tile := Sprite2D.new()
			tile.texture = FLOOR_TEXTURE
			tile.position = Vector2(column * 128 + 64, row * 128 + 64)
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			floor_layer.add_child(tile)

	var wall_layer := Node2D.new()
	wall_layer.name = "WallTiles"
	wall_layer.z_index = -10
	add_child(wall_layer)
	for column in range(ROOM_COLUMNS):
		_add_wall_visual(wall_layer, Vector2(column * 128 + 64, 16))
		_add_wall_visual(wall_layer, Vector2(column * 128 + 64, ROOM_HEIGHT - 16))
	for row in range(1, ROOM_ROWS - 1):
		_add_wall_visual(wall_layer, Vector2(16, row * 128 + 64))
		_add_wall_visual(wall_layer, Vector2(ROOM_WIDTH - 16, row * 128 + 64))

	var wall_body := StaticBody2D.new()
	wall_body.name = "WorldWalls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	add_child(wall_body)
	_add_wall_collider(
		wall_body,
		Vector2(ROOM_WIDTH * 0.5, -18),
		Vector2(ROOM_WIDTH, 36)
	)
	_add_wall_collider(
		wall_body,
		Vector2(ROOM_WIDTH * 0.5, ROOM_HEIGHT + 18),
		Vector2(ROOM_WIDTH, 36)
	)
	_add_wall_collider(
		wall_body,
		Vector2(-18, ROOM_HEIGHT * 0.5),
		Vector2(36, ROOM_HEIGHT)
	)
	_add_wall_collider(
		wall_body,
		Vector2(ROOM_WIDTH + 18, ROOM_HEIGHT * 0.5),
		Vector2(36, ROOM_HEIGHT)
	)


func _add_wall_visual(parent: Node2D, tile_position: Vector2) -> void:
	var tile := Sprite2D.new()
	tile.texture = WALL_TEXTURE
	tile.position = tile_position
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(tile)


func _add_wall_collider(parent: StaticBody2D, shape_position: Vector2, shape_size: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = shape_size
	collision.shape = rectangle
	collision.position = shape_position
	parent.add_child(collision)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "SandboxHUD"
	add_child(canvas)
	_hud_label = Label.new()
	_hud_label.position = Vector2(18, 14)
	_hud_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.66, 1.0))
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_hud_label.add_theme_constant_override("shadow_offset_x", 2)
	_hud_label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(_hud_label)


func _start_dummy_timers() -> void:
	_dummy_attack_timer = Timer.new()
	_dummy_attack_timer.wait_time = 1.8
	_dummy_attack_timer.autostart = true
	_dummy_attack_timer.timeout.connect(_begin_dummy_attack)
	add_child(_dummy_attack_timer)

	_dummy_attack_window = Timer.new()
	_dummy_attack_window.wait_time = 0.28
	_dummy_attack_window.one_shot = true
	_dummy_attack_window.timeout.connect(_end_dummy_attack)
	add_child(_dummy_attack_window)

	_dummy_respawn_timer = Timer.new()
	_dummy_respawn_timer.wait_time = 1.4
	_dummy_respawn_timer.one_shot = true
	_dummy_respawn_timer.timeout.connect(_respawn_dummy)
	add_child(_dummy_respawn_timer)


func _begin_dummy_attack() -> void:
	if not dummy.visible:
		return
	dummy_hitbox.monitoring = true
	dummy_attack_shape.set_deferred("disabled", false)
	_dummy_attack_window.start()


func _end_dummy_attack() -> void:
	dummy_attack_shape.set_deferred("disabled", true)


func _on_dummy_died() -> void:
	dummy.visible = false
	dummy_hitbox.set_deferred("monitoring", false)
	dummy_attack_shape.set_deferred("disabled", true)
	dummy_hurtbox.set_deferred("monitoring", false)
	_dummy_respawn_timer.start()


func _respawn_dummy() -> void:
	dummy_health.current_hp = dummy_health.max_hp
	dummy.visible = true
	dummy_hurtbox.monitoring = true
	dummy_health.health_changed.emit(dummy_health.current_hp, dummy_health.max_hp)


func _on_dummy_hit_received(_hitbox: HitboxComponent, _damage_dealt: int) -> void:
	_refresh_hud()


func _on_dummy_health_changed(current_hp: int, max_hp: int) -> void:
	_dummy_hp = current_hp
	_dummy_max_hp = max_hp
	_refresh_hud()


func _on_player_health_changed(current_hp: int, max_hp: int) -> void:
	_player_hp = current_hp
	_player_max_hp = max_hp
	_refresh_hud()


func _on_ashen_gauge_changed(current_value: float, max_value: float) -> void:
	_refresh_hud(current_value, max_value)


func _refresh_hud(gauge_value: float = -1.0, gauge_max: float = -1.0) -> void:
	if _hud_label == null:
		return
	var gauge := GameManager.ashen_gauge if gauge_value < 0.0 else gauge_value
	var max_gauge := GameManager.MAX_ASHEN_GAUGE if gauge_max < 0.0 else gauge_max
	var hud_text := (
		"ASHEN KNIGHT  HP %d / %d  |  ASHEN %d / %d  |  DUMMY %d / %d\n"
		+ "WASD/Arrows move  ·  Space dash  ·  J/Left-click attack  ·  Shift/K/Right-click parry\n"
		+ "Aim with mouse  ·  Q/E/Middle-click Soul-Lance  ·  Parry dummy to build gauge"
	)
	_hud_label.text = hud_text % [
		_player_hp,
		_player_max_hp,
		roundi(gauge),
		roundi(max_gauge),
		_dummy_hp,
		_dummy_max_hp,
	]
