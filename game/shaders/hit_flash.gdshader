shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 sprite_color = texture(TEXTURE, UV) * COLOR;
	float amount = clamp(flash_amount, 0.0, 1.0);
	COLOR = vec4(mix(sprite_color.rgb, flash_color.rgb, amount), sprite_color.a);
}
