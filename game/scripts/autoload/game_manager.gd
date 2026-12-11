extends Node

enum GameState { MENU, PLAYING, BOSS_INTRO, PAUSED, GAME_OVER, VICTORY }

const MAX_ASHEN_GAUGE: float = 100.0
const PARRY_GAUGE_GAIN: float = 35.0
const HIT_GAUGE_GAIN: float = 8.0

var current_state: GameState = GameState.MENU
var current_wave: int = 0
var total_waves: int = 3
var kills: int = 0
var parries_landed: int = 0
var elapsed_time: float = 0.0
var ashen_gauge: float = 0.0
var restart_on_load: bool = false
var _hitstop_active: bool = false


func _ready() -> void:
	SignalBus.hitstop_requested.connect(trigger_hitstop)
	SignalBus.parry_succeeded.connect(_on_parry_succeeded)
	SignalBus.enemy_killed.connect(_on_enemy_killed)


func _process(delta: float) -> void:
	if current_state == GameState.PLAYING:
		elapsed_time += delta


func trigger_hitstop(duration: float = 0.06, time_scale: float = 0.05) -> void:
	if _hitstop_active:
		return

	_hitstop_active = true
	Engine.time_scale = time_scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false


func start_new_run() -> void:
	current_wave = 1
	kills = 0
	parries_landed = 0
	elapsed_time = 0.0
	ashen_gauge = 0.0
	SignalBus.ashen_gauge_changed.emit(ashen_gauge, MAX_ASHEN_GAUGE)
	SignalBus.wave_changed.emit(current_wave, total_waves)
	set_state(GameState.PLAYING)


func add_ashen_gauge(amount: float) -> void:
	ashen_gauge = clampf(ashen_gauge + amount, 0.0, MAX_ASHEN_GAUGE)
	SignalBus.ashen_gauge_changed.emit(ashen_gauge, MAX_ASHEN_GAUGE)


func can_use_soul_lance() -> bool:
	return ashen_gauge >= MAX_ASHEN_GAUGE


func consume_ashen_gauge() -> bool:
	if not can_use_soul_lance():
		return false

	ashen_gauge = 0.0
	SignalBus.ashen_gauge_changed.emit(ashen_gauge, MAX_ASHEN_GAUGE)
	return true


func set_state(new_state: GameState) -> void:
	current_state = new_state
	SignalBus.game_state_changed.emit(current_state)


func _on_parry_succeeded(_world_pos: Vector2, _attacker: Node) -> void:
	parries_landed += 1
	add_ashen_gauge(PARRY_GAUGE_GAIN)


func _on_enemy_killed(_enemy: Node, _world_pos: Vector2) -> void:
	if current_state in [GameState.PLAYING, GameState.BOSS_INTRO]:
		kills += 1
