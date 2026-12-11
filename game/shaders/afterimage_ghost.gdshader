shader_type canvas_item;

uniform vec4 ghost_tint : source_color = vec4(1.0, 0.34, 0.08, 1.0);
uniform float fade_amount : hint_range(0.0, 1.0) = 0.55;
uniform float tint_strength : hint_range(0.0, 1.0) = 0.72;

void fragment() {
	vec4 sprite_color = texture(TEXTURE, UV) * COLOR;
	vec3 tinted_rgb = mix(sprite_color.rgb, ghost_tint.rgb, tint_strength);
	float preserved_alpha = sprite_color.a * ghost_tint.a * clamp(fade_amount, 0.0, 1.0);
	COLOR = vec4(tinted_rgb, preserved_alpha);
}
