shader_type canvas_item;
// The game's pixels, darkened away from the lights in dithered steps (a 4x4
// ordered dither on the game's own pixels), with a little grain.

uniform vec2 view_px = vec2(384.0, 216.0);
uniform vec4 lights[8]; // x, y (game pixels), radius, strength
uniform int count = 0;
uniform float ambient = 0.1;
uniform vec2 cam = vec2(0.0); // (grain sticks to the world, not the screen)

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(UV * view_px);
	vec4 col = texture(TEXTURE, UV);
	float b = ambient;
	for (int i = 0; i < 8; i++) {
		if (i >= count) break;
		vec4 l = lights[i];
		float d = distance(px + 0.5, l.xy);
		float k = clamp(1.0 - d / l.z, 0.0, 1.0);
		b += l.w * k * k;
	}
	b = clamp(b, 0.0, 1.2);
	float steps = 4.0;
	float lv = floor(b * steps + bayer(px)) / steps;
	vec2 wp = px + cam;
	float g = (hash(wp) - 0.5) * 0.06;
	COLOR = vec4(col.rgb * lv + g * lv, col.a);
}
