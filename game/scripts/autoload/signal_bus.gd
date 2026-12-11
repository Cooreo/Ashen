extends Node

signal player_health_changed(current_hp: int, max_hp: int)
signal ashen_gauge_changed(current_value: float, max_value: float)
signal parry_succeeded(world_pos: Vector2, attacker: Node)
signal hitstop_requested(duration: float, time_scale: float)
signal screen_shake_requested(intensity: float, duration: float)
signal enemy_killed(enemy: Node, world_pos: Vector2)
signal boss_spawned(boss_name: String, max_hp: int)
signal boss_health_changed(current_hp: int, max_hp: int, phase: int)
signal boss_defeated()
signal wave_changed(wave_number: int, total_waves: int)
signal game_state_changed(new_state: int)
