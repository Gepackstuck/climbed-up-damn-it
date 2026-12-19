shader_type spatial;
uniform vec3 dye : source_color;
uniform float water;
uniform float dust;
uniform vec3 lumbar;
uniform vec3 thoracic;
uniform float width = 1.0;
void vertex() {
	float t = clamp(VERTEX.y * 2.0 + 0.5, 0.0, 1.0);
	float s = 1.0 - t;
	VERTEX.xz *= width;
	VERTEX += 3.0 * t * s * (s * lumbar + t * thoracic);
	NORMAL.y -= dot(NORMAL.xz, 6.0 * ((s*s-2.0*t*s)*lumbar.xz+(2.0*t*s-t*t)*thoracic.xz));
	NORMAL = normalize(NORMAL);
	UV = VERTEX.xy;
}
void fragment() {
	float soil = smoothstep(0.13,0.31,-UV.y+0.03*sin(UV.x*86.0));
	ALBEDO = mix(dye,vec3(0.14,0.067,0.029),soil*dust)*(1.0-water*0.41);
	ROUGHNESS = 0.82-water*0.55;
}
