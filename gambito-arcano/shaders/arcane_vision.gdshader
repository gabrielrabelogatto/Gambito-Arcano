shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 arcane_color : source_color = vec4(0.45, 0.22, 0.95, 1.0);
uniform vec4 accent_color : source_color = vec4(0.18, 0.85, 0.95, 1.0);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 1.45;
	float pulse = 0.5 + 0.5 * sin(TIME * 3.0 + dist * 6.0);
	float vignette = smoothstep(0.42, 1.02, dist);
	vec3 col = mix(arcane_color.rgb, accent_color.rgb, pulse * 0.38);
	float alpha = vignette * intensity * (0.48 + 0.14 * pulse);
	COLOR = vec4(col, alpha);
}
