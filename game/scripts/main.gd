extends Node2D

@onready var arena: CathedralArena = $CathedralArena as CathedralArena
@onready var hud: AshenHUD = $HUD as AshenHUD


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameManager.set_state(GameManager.GameState.MENU)
	hud.start_requested.connect(_start_run)
	hud.resume_requested.connect(_resume_run)
	hud.restart_requested.connect(_restart_run)
	if GameManager.restart_on_load:
		GameManager.restart_on_load = false
		_start_run.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if GameManager.current_state == GameManager.GameState.PLAYING:
		get_tree().paused = true
		GameManager.set_state(GameManager.GameState.PAUSED)
		get_viewport().set_input_as_handled()
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		_resume_run()
		get_viewport().set_input_as_handled()


func _start_run() -> void:
	get_tree().paused = false
	GameManager.start_new_run()
	arena.begin_encounter()


func _resume_run() -> void:
	get_tree().paused = false
	GameManager.set_state(GameManager.GameState.PLAYING)


func _restart_run() -> void:
	GameManager.restart_on_load = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
