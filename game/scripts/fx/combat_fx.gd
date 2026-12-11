class_name CombatFx
extends Node2D

const FX_FRAMES := {
	"slash_arc": [
		"res://assets/fx/slash_arc_0.png",
		"res://assets/fx/slash_arc_1.png",
		"res://assets/fx/slash_arc_2.png",
		"res://assets/fx/slash_arc_3.png",
	],
	"parry_burst": [
		"res://assets/fx/parry_burst_0.png",
		"res://assets/fx/parry_burst_1.png",
		"res://assets/fx/parry_burst_2.png",
		"res://assets/fx/parry_burst_3.png",
	],
	"soul_lance": [
		"res://assets/fx/soul_lance_0.png",
		"res://assets/fx/soul_lance_1.png",
		"res://assets/fx/soul_lance_2.png",
		"res://assets/fx/soul_lance_3.png",
	],
	"cinder_explosion": [
		"res://assets/fx/cinder_explosion_0.png",
		"res://assets/fx/cinder_explosion_1.png",
		"res://assets/fx/cinder_explosion_2.png",
		"res://assets/fx/cinder_explosion_3.png",
	],
}

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var ember_sparks: CPUParticles2D = $EmberSparks


func _ready() -> void:
	_build_sprite_frames()
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.stop()
	animated_sprite.frame = 0
	ember_sparks.emitting = false


func play_fx(anim_name: String, world_pos: Vector2, dir_angle: float = 0.0) -> void:
	if not FX_FRAMES.has(anim_name):
		push_warning("Unknown combat FX animation: %s" % anim_name)
		queue_free()
		return

	global_position = world_pos
	global_rotation = dir_angle
	animated_sprite.play(anim_name)
	ember_sparks.restart()
	ember_sparks.emitting = true


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	frames.clear_all()
	for animation_key in FX_FRAMES.keys():
		var anim_name := StringName(animation_key)
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, 14.0)
		frames.set_animation_loop(anim_name, false)
		for texture_path in FX_FRAMES[animation_key]:
			frames.add_frame(anim_name, load(texture_path) as Texture2D)
	animated_sprite.sprite_frames = frames


func _on_animation_finished() -> void:
	queue_free()
