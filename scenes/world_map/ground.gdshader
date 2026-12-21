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

// Текстуры земли из пака (если он есть). Порядок биомов как в BIOME_ORDER:
// 0 море, 1 озеро, 2 берег, 3 равнина, 4 лес, 5 болото, 6 пустошь,
// 7 холмы, 8 горы, 9 снег.
uniform bool use_textures = false;
uniform sampler2D tex_grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_forest : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_mud : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_dirt : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_rocky : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_gravel : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_water : repeat_enable, filter_linear_mipmap;
uniform vec4 tex_tint[16];          // множитель цвета текстуры для биома
uniform float tile_size = 150.0;     // сколько единиц карты занимает плитка
uniform float ground_saturation = 0.55;

int biome_index(vec2 uv) {
	return clamp(int(round(texture(biome_map, uv).r * 255.0)), 0, 15);
}

vec4 biome_at(vec2 uv) {
	return palette[biome_index(uv)];
}

// Цвет земли биома idx в точке карты: текстура пака или цвет палитры.
vec3 ground_color(int idx, vec2 tuv) {
	if (!use_textures) {
		return palette[idx].rgb;
	}
	vec3 c;
	if (idx == 3) { c = texture(tex_grass, tuv).rgb; }
	else if (idx == 4) { c = texture(tex_forest, tuv).rgb; }
	else if (idx == 5) { c = texture(tex_mud, tuv).rgb; }
	else if (idx == 6) { c = texture(tex_dirt, tuv).rgb; }
	else if (idx == 7) { c = mix(texture(tex_dirt, tuv).rgb, texture(tex_rocky, tuv * 0.7).rgb, 0.45); }
	else if (idx == 8 || idx == 9) { c = texture(tex_rocky, tuv).rgb; }
	else if (idx == 2) { c = texture(tex_gravel, tuv).rgb; }
	else { c = palette[idx].rgb; }
	return c * tex_tint[idx].rgb;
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
	vec2 tuv = uv * map_size / tile_size;
	vec2 taps[5] = vec2[](vec2(0.0), vec2(texel.x * 0.7, 0.0), vec2(-texel.x * 0.7, 0.0),
		vec2(0.0, texel.y * 0.7), vec2(0.0, -texel.y * 0.7));
	float weights[5] = float[](2.0, 1.0, 1.0, 1.0, 1.0);
	vec3 land = vec3(0.0);
	float land_part = 0.0;
	float land_weight = 0.0;
	for (int i = 0; i < 5; i++) {
		int idx = biome_index(p + taps[i]);
		float is_land = palette[idx].a;
		land_part += is_land * weights[i];
		// Вода в цвет суши не подмешивается, иначе берег грязнеет.
		land += ground_color(idx, tuv) * weights[i] * max(is_land, 0.001);
		land_weight += weights[i] * max(is_land, 0.001);
	}
	land /= max(land_weight, 0.001);
	land_part /= 6.0;

	// Текстура почвы: мелкое зерно и крупные пятна мха и грязи.
	float grain = texture(detail_noise, uv * 60.0).r;
	float patches = texture(detail_noise, uv * 11.0 + 0.37).r;
	float detail_amount = use_textures ? 0.35 : 1.0;
	land *= mix(1.0, 0.8 + 0.35 * grain, detail_amount);
	land = mix(land, land * vec3(0.78, 0.9, 0.72), smoothstep(0.55, 0.72, patches) * 0.6 * detail_amount + (use_textures ? 0.15 : 0.0) * smoothstep(0.55, 0.72, patches));
	land = mix(land, land * vec3(1.05, 0.95, 0.85), smoothstep(0.62, 0.3, patches) * 0.25);
	if (use_textures) {
		float g = dot(land, vec3(0.299, 0.587, 0.114));
		land = mix(vec3(g), land, ground_saturation);
	}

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
	if (use_textures) {
		vec3 wt = texture(tex_water, tuv * 0.6 + vec2(TIME * 0.004, TIME * 0.002)).rgb;
		float wg = dot(wt, vec3(0.299, 0.587, 0.114));
		water *= mix(vec3(wg), wt, 0.5) * 2.2;
	}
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
