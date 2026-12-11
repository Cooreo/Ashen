shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float force : hint_range(0.0, 0.1) = 0.035;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec4 ring_color = texture(TEXTURE, UV) * COLOR;
	vec2 radial = UV - vec2(0.5);
	float radial_length = max(length(radial), 0.0001);
	float radius = radial_length * 2.0;
	float ring_mask = 1.0 - smoothstep(0.025, 0.15, abs(radius - progress));
	vec2 direction = radial / radial_length;
	vec2 distorted_uv = SCREEN_UV + direction * force * ring_mask * (1.0 - progress);
	vec3 distorted_scene = texture(screen_texture, distorted_uv).rgb;
	float distortion_mix = ring_mask * ring_color.a * 0.78;
	COLOR = vec4(mix(ring_color.rgb, distorted_scene, distortion_mix), ring_color.a);
}
