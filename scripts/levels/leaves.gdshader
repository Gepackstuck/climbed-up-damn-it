shader_type spatial;
uniform vec3 paint : source_color;
void vertex() {
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.11, 0.23));
	float sway = sin(TIME * 1.6 + phase) + 0.45 * sin(TIME * 3.2 + phase * 1.7);
	VERTEX.xz += vec2(0.13, 0.06) * sway * smoothstep(-1.85, 1.85, VERTEX.y);
}
void fragment() {
	ALBEDO = paint * (1.18 - UV.y * 0.36);
	ROUGHNESS = 0.91;
}
