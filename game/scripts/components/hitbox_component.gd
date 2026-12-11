class_name HitboxComponent
extends Area2D

signal target_killed(target: Node)

@export_range(0, 9999, 1) var damage: int = 0
@export_range(0.0, 5000.0, 0.1) var knockback_force: float = 0.0
@export var parryable: bool = true
@export var is_true_damage: bool = false
@export var source_node: Node


func _ready() -> void:
	if source_node == null:
		source_node = get_parent()
