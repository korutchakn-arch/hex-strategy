shader_type canvas_item;
// Земля карты мира: смешивает биомы с мягкими рваными границами,
// добавляет текстуру почвы, рельеф (затенение по высоте) и воду.
// Рисуется в координатах карты; изометрию даёт трансформ узла Ground.

uniform sampler2D biome_map : filter_nearest;   // R = индекс биома, G = зона + 1
uniform sampler2D height_map : filter_linear;   // R = высота 0..1 (размытая)
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D warp_noise : repeat_enable, filter_linear;
uniform vec4 palette[16];        // rgb = цвет биома, a = 1 суша / 0 вода
uniform vec4 zone_colors[4];
uniform vec2 map_size = vec2(2400.0, 1600.0);
uniform vec2 texel = vec2(0.00333, 0.005);
uniform bool show_zones = false;
uniform float relief = 9.0;
uniform vec3 deep_water = vec3(0.05, 0.08, 0.1);

vec4 biome_at(vec2 uv) {
	int idx = int(round(texture(biome_map, uv).r * 255.0));
	return palette[clamp(idx, 0, 15)];
}

float height_at(vec2 uv) {
	return texture(height_map, uv).r + (texture(detail_noise, uv * 7.0).r - 0.5) * 0.05;
}

void fragment() {
	vec2 uv = UV;
	// Рваная граница: сдвигаем точку выборки шумом на 1-2 клетки данных.
	vec2 warp = (vec2(texture(warp_noise, uv * 5.0).r, texture(warp_noise, uv * 5.0 + vec2(0.43, 0.71)).r) - 0.5) * texel * 5.0;
	vec2 p = uv + warp;

	// Смешивание соседних биомов: несколько выборок вокруг точки.
	vec4 acc = vec4(0.0);
	acc += biome_at(p) * 2.0;
	acc += biome_at(p + vec2(texel.x * 0.7, 0.0));
	acc += biome_at(p - vec2(texel.x * 0.7, 0.0));
	acc += biome_at(p + vec2(0.0, texel.y * 0.7));
	acc += biome_at(p - vec2(0.0, texel.y * 0.7));
	acc /= 6.0;
	vec3 land = acc.rgb;
	float land_part = acc.a;

	// Текстура почвы: мелкое зерно и крупные пятна мха и грязи.
	float grain = texture(detail_noise, uv * 60.0).r;
	float patches = texture(detail_noise, uv * 11.0 + 0.37).r;
	land *= 0.8 + 0.35 * grain;
	land = mix(land, land * vec3(0.78, 0.9, 0.72), smoothstep(0.55, 0.72, patches) * 0.6);
	land = mix(land, land * vec3(1.05, 0.95, 0.85), smoothstep(0.62, 0.3, patches) * 0.25);

	// Рельеф: нормаль по разности высот, свет с северо-запада.
	vec2 e = texel * 0.9;
	float hx = height_at(uv + vec2(e.x, 0.0)) - height_at(uv - vec2(e.x, 0.0));
	float hy = height_at(uv + vec2(0.0, e.y)) - height_at(uv - vec2(0.0, e.y));
	vec3 n = normalize(vec3(-hx * relief, -hy * relief, 1.0));
	vec3 light_dir = normalize(vec3(-1.0, -1.0, 1.3));
	float shade = dot(n, light_dir) / dot(vec3(0.0, 0.0, 1.0), light_dir);
	land *= clamp(shade, 0.45, 1.45);

	// Вода: глубже = темнее, лёгкая рябь, светлая кромка у берега.
	float h = texture(height_map, uv).r;
	vec3 water = mix(deep_water, vec3(0.13, 0.19, 0.22), smoothstep(0.05, 0.4, h));
	float ripple = texture(detail_noise, uv * 25.0 + vec2(TIME * 0.006, TIME * 0.004)).r;
	water += (ripple - 0.5) * 0.04;
	float shore = smoothstep(0.1, 0.5, land_part) * (1.0 - smoothstep(0.5, 0.95, land_part));
	vec3 color = mix(water, land, smoothstep(0.35, 0.65, land_part));
	color = mix(color, vec3(0.42, 0.42, 0.36), shore * 0.45);

	if (show_zones) {
		int zone = int(round(texture(biome_map, p).g * 255.0)) - 1;
		if (zone >= 0) {
			color = mix(color, zone_colors[zone % 4].rgb, 0.28 * land_part);
		}
	}
	COLOR = vec4(color, 1.0);
}
