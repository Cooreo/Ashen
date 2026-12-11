class_name HealthComponent
extends Node

signal health_changed(current_hp: int, max_hp: int)
signal damaged(amount: int)
signal died()

@export_range(1, 9999, 1) var max_hp: int = 100
@export var is_invulnerable: bool = false

var current_hp: int = 0


func _ready() -> void:
	current_hp = max_hp
	health_changed.emit(current_hp, max_hp)


func take_damage(amount: int) -> int:
	if amount <= 0 or current_hp <= 0 or is_invulnerable:
		return 0

	var previous_hp := current_hp
	current_hp = maxi(current_hp - amount, 0)
	var damage_dealt := previous_hp - current_hp
	if damage_dealt == 0:
		return 0

	damaged.emit(damage_dealt)
	health_changed.emit(current_hp, max_hp)
	if current_hp == 0:
		died.emit()
	return damage_dealt


func heal(amount: int) -> void:
	if amount <= 0 or current_hp <= 0:
		return

	var healed_hp := mini(current_hp + amount, max_hp)
	if healed_hp == current_hp:
		return

	current_hp = healed_hp
	health_changed.emit(current_hp, max_hp)
