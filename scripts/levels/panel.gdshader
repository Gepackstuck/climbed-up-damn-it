shader_type spatial;
uniform vec3 paint : source_color;
uniform vec3 extent;
uniform int finish = 0;
varying vec3 local;
varying vec3 face;

void vertex() {
	local = VERTEX;
	face = abs(NORMAL);
}

float grain(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	vec2 uv = face.y > 0.5 ? local.xz : vec2(local.x + local.z, local.y);
	vec2 span = face.y > 0.5 ? extent.xz : vec2(dot(extent.xz, face.zx), extent.y);
	vec2 tile = span / max(vec2(1.0), round(span / vec2(1.6, 2.0)));
	vec2 q = uv + span * 0.5;
	vec2 edge = abs(fract(q / tile) - 0.5);
	vec2 dist = (0.5 - edge) * tile;
	float d = min(dist.x, dist.y);
	float aa = max(fwidth(d), 0.002);
	float seam = smoothstep(0.004-aa, 0.008+aa, d);
	float bolt = 1.0-smoothstep(0.019-aa, 0.021+aa,length(dist-vec2(0.074)));
	float light = 0.89 + 0.14 * grain(floor(q / tile));
	light += (grain(floor(q*145.0))-0.5)*0.085;
	light *= mix(0.42, 1.0, seam) + 0.18 * exp(-d * 35.0);
	light *= 0.76 + 0.24 * smoothstep(0.0,0.22,min(q.y,span.y-q.y));
	ALBEDO = paint * light * (1.0-0.65*bolt);
	ROUGHNESS = 0.62;
	METALLIC = 0.18;
	if (finish == 1) {
		METALLIC = 0.72;
		ROUGHNESS = 0.30 + grain(floor(uv*vec2(4.0,170.0))) * 0.14;
	} else if (finish == 2) {
		ALBEDO *= 0.84 + 0.16*sin(q.x*115.0 + 1.6*sin(q.y*3.0));
		METALLIC = 0.0;
	} else if (finish == 3) {
		ROUGHNESS = 0.12;
		ALBEDO = mix(ALBEDO, paint, 0.58);
	} else if (finish == 4) {
		ALBEDO *= 0.68 + 0.5*grain(floor(q*22.0));
		ROUGHNESS = 0.95;
	}
}
