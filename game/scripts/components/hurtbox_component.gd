class_name HurtboxComponent
extends Area2D

signal hit_received(hitbox: HitboxComponent, damage_dealt: int)
signal parried(hitbox: HitboxComponent)

const HIT_FLASH_SHADER: Shader = preload("res://shaders/hit_flash.gdshader")

@export var health_component: HealthComponent
@export var flash_target: CanvasItem
@export var flash_color: Color = Color.WHITE
@export_range(0.01, 1.0, 0.01) var flash_duration: float = 0.09

# Set this for the duration of a successful parry window.
var is_parrying: bool = false

var _flash_material: ShaderMaterial
var _flash_tween: Tween


func _ready() -> void:
	_resolve_health_component()
	if flash_target == null:
		flash_target = _find_sprite(get_parent())
	if flash_target != null:
		_setup_flash_material()
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area2D) -> void:
	if not (area is HitboxComponent) or health_component == null:
		return

	var hitbox := area as HitboxComponent
	if hitbox.damage <= 0 or health_component.current_hp <= 0 or _is_own_hitbox(hitbox):
		return

	if hitbox.parryable and is_parrying:
		var attacker: Node = hitbox.source_node if hitbox.source_node != null else hitbox.get_parent()
		SignalBus.parry_succeeded.emit(global_position, attacker)
		SignalBus.hitstop_requested.emit(0.06, 0.05)
		parried.emit(hitbox)
		return

	if health_component.is_invulnerable:
		return

	var damage_target := health_component.get_parent()
	if damage_target != null and damage_target.has_method("blocks_hit"):
		if damage_target.blocks_hit(hitbox):
			if damage_target.has_method("on_hit_blocked"):
				damage_target.on_hit_blocked(hitbox)
			return

	var damage_dealt := health_component.take_damage(hitbox.damage)
	if damage_dealt <= 0:
		return

	_play_hit_flash()
	hit_received.emit(hitbox, damage_dealt)
	if health_component.current_hp == 0:
		var target_node: Node = health_component.get_parent()
		if target_node == null:
			target_node = health_component
		hitbox.target_killed.emit(target_node)


func _resolve_health_component() -> void:
	if health_component != null:
		return

	var ancestor := get_parent()
	while ancestor != null and health_component == null:
		if ancestor is HealthComponent:
			health_component = ancestor as HealthComponent
			break
		for child in ancestor.get_children():
			if child is HealthComponent:
				health_component = child as HealthComponent
				break
		ancestor = ancestor.get_parent()


func _is_own_hitbox(hitbox: HitboxComponent) -> bool:
	if hitbox.source_node == null:
		return false
	var ancestor: Node = self
	while ancestor != null:
		if ancestor == hitbox.source_node:
			return true
		ancestor = ancestor.get_parent()
	return false


func _find_sprite(node: Node) -> CanvasItem:
	if node == null:
		return null
	if node is Sprite2D or node is AnimatedSprite2D:
		return node as CanvasItem
	for child in node.get_children():
		var found := _find_sprite(child)
		if found != null:
			return found
	return null


func _setup_flash_material() -> void:
	var existing := flash_target.material as ShaderMaterial
	if existing != null and existing.shader == HIT_FLASH_SHADER:
		_flash_material = existing.duplicate() as ShaderMaterial
	else:
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = HIT_FLASH_SHADER
	flash_target.material = _flash_material
	_flash_material.set_shader_parameter("flash_color", flash_color)
	_flash_material.set_shader_parameter("flash_amount", 0.0)


func _play_hit_flash() -> void:
	if _flash_material == null:
		return
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()

	_flash_material.set_shader_parameter("flash_amount", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(
		_flash_material,
		"shader_parameter/flash_amount",
		0.0,
		flash_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
