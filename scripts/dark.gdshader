shader_type canvas_item;
// The dark, in dithered steps away from each light.
uniform vec2 size;
uniform int count = 0;
uniform vec3 lights[8]; // x, y, reach (pixels)

float bayer(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int v = ((x ^ y) & 1) * 8 + (y & 1) * 4 + (((x ^ y) >> 1) & 1) * 2 + ((y >> 1) & 1);
	return (float(v) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = floor(UV * size);
	float lit = 0.0;
	for (int i = 0; i < count; i++) {
		lit = max(lit, 1.0 - distance(p, lights[i].xy) / lights[i].z);
	}
	float steps = 5.0;
	float l = clamp(lit * 1.7, 0.0, 1.0) * steps;
	l = (floor(l) + step(bayer(ivec2(p)), fract(l))) / steps;
	COLOR = vec4(0.027, 0.024, 0.06, (1.0 - l) * 0.86);
}
