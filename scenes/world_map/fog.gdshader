shader_type canvas_item;
// Туман войны карты мира. Рисуется поверх земли и спрайтов.
// Текущий обзор: конус по направлению отряда + круг вокруг него,
// горы закрывают то, что за ними. Разведанное остаётся в полутьме.

uniform sampler2D explored_map : filter_linear;  // R = 1 разведано
uniform sampler2D height_map : filter_linear;
uniform sampler2D detail_noise : repeat_enable, filter_linear;
uniform vec2 map_size = vec2(2400.0, 1600.0);
uniform vec2 squad_pos = vec2(0.0);
uniform vec2 facing = vec2(1.0, 0.0);
uniform float view_range = 360.0;
uniform float half_angle = 0.87;
uniform float near_radius = 80.0;
uniform float block_height = 0.8;
uniform vec3 fog_color = vec3(0.015, 0.02, 0.03);

float view_shape(vec2 p) {
	vec2 d = p - squad_pos;
	float dist = length(d);
	float near = 1.0 - smoothstep(near_radius * 0.8, near_radius * 1.15, dist);
	float ang = acos(clamp(dot(d / max(dist, 0.001), facing), -1.0, 1.0));
	float cone = (1.0 - smoothstep(half_angle - 0.12, half_angle + 0.04, ang))
		* (1.0 - smoothstep(view_range * 0.82, view_range, dist));
	return max(near, cone);
}

float line_of_sight(vec2 p) {
	float viewer_h = texture(height_map, squad_pos / map_size).r;
	if (viewer_h > block_height) {
		return 1.0;  // с гор видно всё
	}
	float clear = 1.0;
	for (int i = 1; i < 20; i++) {
		float t = float(i) / 20.0;
		vec2 q = mix(squad_pos, p, t);
		float h = texture(height_map, q / map_size).r;
		clear *= 1.0 - smoothstep(block_height - 0.02, block_height + 0.04, h) * step(t, 0.93);
	}
	return clear;
}

void fragment() {
	vec2 p = UV * map_size;
	float visible = view_shape(p);
	if (visible > 0.001) {
		visible *= line_of_sight(p);
	}
	float explored = texture(explored_map, UV).r;
	float mist = texture(detail_noise, UV * 6.0 + vec2(TIME * 0.004, TIME * 0.002)).r;
	float alpha = mix(0.97, 0.66 + mist * 0.12, smoothstep(0.2, 0.8, explored));
	alpha = mix(alpha, 0.0, visible);
	COLOR = vec4(fog_color, alpha);
}
