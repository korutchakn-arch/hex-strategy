shader_type canvas_item;
render_mode blend_mul, unshaded;
// Смена суток на карте мира. Прямоугольник поверх земли и построек,
// который умножает картинку на цвет освещения. Ночью вокруг отряда
// и у замков с огнями свет теплее и ярче. Цвет и «ночность» считает
// DayCycle, сюда они приходят параметрами.

const int MAX_LIGHTS = 8;

uniform vec3 ambient = vec3(1.0);
uniform float night = 0.0;
uniform vec2 squad_pos = vec2(0.0);
uniform float squad_radius = 110.0;
uniform vec3 squad_color = vec3(1.0, 0.82, 0.58);
// Огни построек: xy = место на карте, z = радиус.
uniform vec3 lights[MAX_LIGHTS];
uniform int light_count = 0;
uniform vec3 light_color = vec3(1.0, 0.74, 0.45);

varying vec2 map_pos;

void vertex() {
	map_pos = VERTEX;
}

float falloff(vec2 p, vec2 center, float radius) {
	float d = length(p - center) / max(radius, 1.0);
	return 1.0 - smoothstep(0.15, 1.0, d);
}

void fragment() {
	vec3 light = ambient;
	if (night > 0.001) {
		float lantern = falloff(map_pos, squad_pos, squad_radius) * night;
		light = mix(light, max(light, squad_color * 0.9), lantern);
		for (int i = 0; i < MAX_LIGHTS; i++) {
			if (i >= light_count) {
				break;
			}
			float k = falloff(map_pos, lights[i].xy, lights[i].z) * night * 0.8;
			light = mix(light, max(light, light_color * 0.85), k);
		}
	}
	COLOR = vec4(light, 1.0);
}
