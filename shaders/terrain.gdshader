shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// ============================================================
// Terreno fotorrealista: mezcla PBR triplanar por bioma.
// Capas: pasto pradera / pasto bosque / suelo de bosque /
// roca / muro de roca / nieve / arena / camino de tierra.
// La mezcla usa altura del mundo, pendiente (normal) y
// distancia a centros de bioma (uniformes).
// ============================================================

uniform sampler2D tex_grass_a : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_grass_a_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_grass_a_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_grass_b : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_grass_b_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_grass_b_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_forest_floor : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_forest_floor_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_forest_floor_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_forest_leaves : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_forest_leaves_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_forest_leaves_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_rock_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_rock_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_rock_wall : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_rock_wall_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_rock_wall_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_snow : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_snow_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_snow_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_sand : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_sand_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_sand_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_dirt_path : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_dirt_path_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_dirt_path_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_mushroom_ground : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_mushroom_ground_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_mushroom_ground_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_desert_sand : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_desert_sand_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_desert_sand_rough : repeat_enable, filter_linear_mipmap;

uniform sampler2D tex_volc_rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_volc_rock_nor : repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_volc_rock_rough : repeat_enable, filter_linear_mipmap;

uniform vec3 village_pos = vec3(-55.0, 0.0, 55.0);
uniform vec3 forest_pos = vec3(35.0, 0.0, 45.0);
uniform vec3 mine_pos = vec3(-70.0, 0.0, -55.0);
uniform vec3 lake_pos = vec3(70.0, 0.0, -75.0);
uniform vec3 ruins_pos = vec3(25.0, 0.0, -45.0);
uniform vec3 mushroom_pos = vec3(72.0, 0.0, 72.0);
uniform vec3 desert_pos = vec3(-72.0, 0.0, 78.0);
uniform vec3 volcano_pos = vec3(78.0, 0.0, -78.0);

uniform float grass_scale = 0.14;
uniform float detail_scale = 0.55;
uniform float roughness_master = 0.96;
uniform float normal_strength = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;
// _terrain_near devuelve sus resultados en esta estructura (Godot no permite
// variables globales mutables ni asignar ALBEDO/NORMAL fuera de fragment()).
struct NearResult {
	vec3 albedo;
	vec3 normal_view;
	float rough;
	float spec;
	vec3 glow;
};

struct Layer {
	vec3 albedo;
	vec3 normal;
	float rough;
};

vec3 triplanar_sample(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(6.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 c1 = texture(tex, p.zy * scale).rgb;
	vec3 c2 = texture(tex, p.xz * scale).rgb;
	vec3 c3 = texture(tex, p.xy * scale).rgb;
	return c1 * w.x + c2 * w.y + c3 * w.z;
}

vec3 triplanar_normal(sampler2D tex, vec3 p, vec3 n, float scale, float strength) {
	vec3 w = pow(abs(n), vec3(6.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 nx = texture(tex, p.zy * scale).rgb * 2.0 - 1.0;
	vec3 ny = texture(tex, p.xz * scale).rgb * 2.0 - 1.0;
	vec3 nz = texture(tex, p.xy * scale).rgb * 2.0 - 1.0;
	nx = normalize(vec3(nx.xy * strength, 1.0));
	ny = normalize(vec3(ny.xy * strength, 1.0));
	nz = normalize(vec3(nz.xy * strength, 1.0));
	vec3 col = normalize(
		vec3(nx.z * w.x, ny.z * w.y, nz.z * w.z) +
		vec3(nx.x * w.x, ny.x * w.y, nz.x * w.z) +
		vec3(nx.y * w.x, ny.y * w.y, nz.y * w.z)
	);
	return col;
}

Layer get_layer(
	sampler2D alb, sampler2D nor, sampler2D rgh,
	vec3 p, vec3 n, float scale
) {
	Layer l;
	l.albedo = triplanar_sample(alb, p, n, scale);
	vec3 nrm = triplanar_normal(nor, p, n, scale, normal_strength);
	// Pasar normal tangente -> mundo aproximado con la base de la superficie
	l.normal = nrm;
	l.rough = texture(rgh, p.xz * scale).r;
	return l;
}

vec3 bump_normal(vec3 pos, vec3 norm, float height, float scale) {
	vec3 vSigmaX = dFdx(pos);
	vec3 vSigmaY = dFdy(pos);
	float dHx = dFdx(height);
	float dHy = dFdy(height);
	vec3 R1 = cross(vSigmaY, norm);
	vec3 R2 = cross(norm, vSigmaX);
	float fDet = dot(vSigmaX, R1);
	vec3 vGrad = sign(fDet) * (dHx * R1 + dHy * R2);
	return normalize(abs(fDet) * norm - vGrad * scale);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

NearResult _terrain_near(vec3 p, vec3 n, float path_mask_in, float time_in, mat4 inv_view_in) {
	float h = p.y;
	float slope = 1.0 - n.y; // 0 plano, 1 pared

	float d_forest = distance(p.xz, forest_pos.xz);
	float d_lake = distance(p.xz, lake_pos.xz);
	float d_mine = distance(p.xz, mine_pos.xz);
	float d_village = distance(p.xz, village_pos.xz);
	float d_mush = distance(p.xz, mushroom_pos.xz);
	float d_desert = distance(p.xz, desert_pos.xz);
	float d_volc = distance(p.xz, volcano_pos.xz);

	// Pesos por capa
	float w_snow = smoothstep(7.5, 11.0, h) * (1.0 - smoothstep(0.55, 0.85, slope));
	float w_rock_wall = smoothstep(0.18, 0.45, slope) * smoothstep(9.0, 5.0, h);
	float w_rock = smoothstep(3.2, 6.5, h) * (1.0 - w_snow) + smoothstep(0.12, 0.35, slope) * 0.7;
	w_rock = clamp(w_rock, 0.0, 1.0);
	float w_sand = smoothstep(26.0, 14.0, d_lake) * smoothstep(3.5, 1.2, h);
	float w_forest_floor = smoothstep(48.0, 22.0, d_forest);
	float w_forest_leaves = w_forest_floor * 0.45;
	// Biomas nuevos isekai
	float w_mushroom = smoothstep(42.0, 18.0, d_mush);
	float w_desert = smoothstep(44.0, 20.0, d_desert) * smoothstep(6.5, 3.0, h);
	float w_volc = smoothstep(46.0, 20.0, d_volc);

	// Camino de tierra (aprox. por red de segmentos vía distancia mínima a polilínea precomputada en código:
	// aquí se usa un truco: franjas cerca de los centros unidos). Mejor: usar COLOR del vértice como máscara de camino.
	// El vertex color que escribe world_builder codifica: canal R = peso camino tierra.
	float path_mask = path_mask_in;

	float base = 1.0;
	float remaining = base
		- w_snow
		- w_rock_wall * 0.8
		- w_rock * 0.55
		- w_sand * 0.85
		- w_forest_floor * 0.65
		- w_forest_leaves * 0.55
		- w_mushroom * 0.85
		- w_desert * 0.95
		- w_volc * 0.9
		- path_mask * 0.9;
	remaining = clamp(remaining, 0.0, 1.0);

	// Normalizar pesos finales (pasto base recibe el resto)
	float total = remaining + w_snow + w_rock_wall * 0.8 + w_rock * 0.55 + w_sand * 0.85 + w_forest_floor * 0.65 + w_forest_leaves * 0.55 + w_mushroom * 0.85 + w_desert * 0.95 + w_volc * 0.9 + path_mask * 0.9;
	total = max(total, 0.0001);
	float f_snow = w_snow / total;
	float f_wall = w_rock_wall * 0.8 / total;
	float f_rock = w_rock * 0.55 / total;
	float f_sand = w_sand * 0.85 / total;
	float f_ffloor = w_forest_floor * 0.65 / total;
	float f_fleaves = w_forest_leaves * 0.55 / total;
	float f_mush = w_mushroom * 0.85 / total;
	float f_desert = w_desert * 0.95 / total;
	float f_volc = w_volc * 0.9 / total;
	float f_path = path_mask * 0.9 / total;
	float f_grass = remaining / total;

	// Muestreo de capas con dos escalas mezcladas para romper repetición
	Layer l_grass_a = get_layer(tex_grass_a, tex_grass_a_nor, tex_grass_a_rough, p, n, grass_scale);
	Layer l_grass_b = get_layer(tex_grass_b, tex_grass_b_nor, tex_grass_b_rough, p, n, grass_scale * 1.7);
	Layer l_ffloor = get_layer(tex_forest_floor, tex_forest_floor_nor, tex_forest_floor_rough, p, n, grass_scale * 1.3);
	Layer l_fleaves = get_layer(tex_forest_leaves, tex_forest_leaves_nor, tex_forest_leaves_rough, p, n, detail_scale);
	Layer l_rock = get_layer(tex_rock, tex_rock_nor, tex_rock_rough, p, n, grass_scale * 0.9);
	Layer l_wall = get_layer(tex_rock_wall, tex_rock_wall_nor, tex_rock_wall_rough, p, n, grass_scale * 0.8);
	Layer l_snow = get_layer(tex_snow, tex_snow_nor, tex_snow_rough, p, n, grass_scale * 0.6);
	Layer l_sand = get_layer(tex_sand, tex_sand_nor, tex_sand_rough, p, n, detail_scale * 0.7);
	Layer l_path = get_layer(tex_dirt_path, tex_dirt_path_nor, tex_dirt_path_rough, p, n, detail_scale);
	Layer l_mush = get_layer(tex_mushroom_ground, tex_mushroom_ground_nor, tex_mushroom_ground_rough, p, n, grass_scale * 1.25);
	Layer l_desert = get_layer(tex_desert_sand, tex_desert_sand_nor, tex_desert_sand_rough, p, n, grass_scale * 0.75);
	Layer l_volc = get_layer(tex_volc_rock, tex_volc_rock_nor, tex_volc_rock_rough, p, n, grass_scale * 0.85);

	// Detalle fino adicional (multiplicativo) para acercamiento
	vec3 detail = triplanar_sample(tex_grass_b, p * 3.0, n, detail_scale * 2.2);
	float detail_amt = clamp(length(detail - 0.5) * 1.4, 0.0, 1.0) * 0.22;

	vec3 albedo = vec3(0.0);
	vec3 normal_blend = vec3(0.0, 0.0, 1.0);
	float rough = 0.9;

	albedo += l_grass_a.albedo * f_grass * 0.65;
	albedo += l_grass_b.albedo * f_grass * 0.35;
	normal_blend += l_grass_a.normal * f_grass;
	rough = mix(rough, l_grass_a.rough, f_grass);

	albedo += l_ffloor.albedo * f_ffloor;
	normal_blend += l_ffloor.normal * f_ffloor;
	rough = mix(rough, l_ffloor.rough, f_ffloor);

	albedo += l_fleaves.albedo * f_fleaves;
	normal_blend += l_fleaves.normal * f_fleaves;
	rough = mix(rough, l_fleaves.rough, f_fleaves);

	albedo += l_rock.albedo * f_rock;
	normal_blend += l_rock.normal * f_rock;
	rough = mix(rough, l_rock.rough, f_rock);

	albedo += l_wall.albedo * f_wall;
	normal_blend += l_wall.normal * f_wall;
	rough = mix(rough, l_wall.rough, f_wall);

	albedo += l_snow.albedo * f_snow;
	normal_blend += l_snow.normal * f_snow;
	rough = mix(rough, l_snow.rough, f_snow);

	albedo += l_sand.albedo * f_sand;
	normal_blend += l_sand.normal * f_sand;
	rough = mix(rough, l_sand.rough, f_sand);

	albedo += l_path.albedo * f_path;
	normal_blend += l_path.normal * f_path;
	rough = mix(rough, l_path.rough, f_path);

	albedo += l_mush.albedo * f_mush;
	normal_blend += l_mush.normal * f_mush;
	rough = mix(rough, l_mush.rough, f_mush);

	albedo += l_desert.albedo * f_desert;
	normal_blend += l_desert.normal * f_desert;
	rough = mix(rough, l_desert.rough, f_desert);

	albedo += l_volc.albedo * f_volc;
	normal_blend += l_volc.normal * f_volc;
	rough = mix(rough, l_volc.rough, f_volc);

	albedo *= (1.0 - detail_amt * 0.5);

	// Lava incandescente: se devuelve como "glow" y fragment() lo aplica a EMISSION
	// (EMISSION no existe dentro de funciones helper en Godot).
	float lava_mask = f_volc * smoothstep(0.42, 0.12, (l_volc.albedo.r + l_volc.albedo.g) * 0.5);
	float lava_pulse = 0.75 + 0.25 * sin(time_in * 1.8 + p.x * 0.35 + p.z * 0.3);
	vec3 glow_local = vec3(1.0, 0.32, 0.05) * lava_mask * lava_pulse * 2.2;

	// --- Relieve realista: bump por derivadas en espacio mundo ---
	// Altura de relieve = luminance ponderada de las capas activas.
	float rel_h = 0.0;
	rel_h += (l_grass_a.albedo.r * 0.5 + l_grass_a.albedo.g * 0.4 + l_grass_a.albedo.b * 0.1) * f_grass;
	rel_h += (l_ffloor.albedo.r * 0.5 + l_ffloor.albedo.g * 0.4 + l_ffloor.albedo.b * 0.1) * f_ffloor;
	rel_h += (l_rock.albedo.r * 0.5 + l_rock.albedo.g * 0.4 + l_rock.albedo.b * 0.1) * f_rock;
	rel_h += (l_wall.albedo.r * 0.5 + l_wall.albedo.g * 0.4 + l_wall.albedo.b * 0.1) * f_wall;
	rel_h += (l_snow.albedo.r * 0.5 + l_snow.albedo.g * 0.4 + l_snow.albedo.b * 0.1) * f_snow;
	rel_h += (l_sand.albedo.r * 0.5 + l_sand.albedo.g * 0.4 + l_sand.albedo.b * 0.1) * f_sand;
	rel_h += (l_path.albedo.r * 0.5 + l_path.albedo.g * 0.4 + l_path.albedo.b * 0.1) * f_path;
	rel_h += (l_mush.albedo.r * 0.5 + l_mush.albedo.g * 0.4 + l_mush.albedo.b * 0.1) * f_mush;
	rel_h += (l_desert.albedo.r * 0.5 + l_desert.albedo.g * 0.4 + l_desert.albedo.b * 0.1) * f_desert;
	rel_h += (l_volc.albedo.r * 0.5 + l_volc.albedo.g * 0.4 + l_volc.albedo.b * 0.1) * f_volc;
	rel_h = rel_h * 1.4;

	vec3 bumped = bump_normal(p, n, rel_h, 0.85);
	// Normal en espacio vista para Godot: NORMAL espera tangente local;
	// transformamos mundo->vista con VIEW_MATRIX inversa y forzamos la base.
	NearResult res;
	res.albedo = albedo;
	res.normal_view = normalize((inv_view_in * vec4(bumped, 0.0)).xyz);
	res.rough = clamp(rough * roughness_master, 0.05, 1.0);
	res.spec = 0.38;
	res.glow = glow_local;
	return res;
}

void fragment() {
	vec3 p = world_pos;
	vec3 n = normalize(world_normal);

	// Optimización por distancia a cámara (CAMERA_POSITION_WORLD en fragment):
	// lejos (>42 m) se usa una mezcla barata de 3 capas sin detalle ni bump.
	// NOTA: Godot prohíbe 'return' en fragment(); se usa if/else completo.
	float cam_dist = distance(p, CAMERA_POSITION_WORLD);
	bool far_mode = cam_dist > 42.0;
	if (far_mode) {
		float h_far = p.y;
		float slope_far = 1.0 - n.y;
		float w_snow_f = smoothstep(7.5, 11.0, h_far);
		float w_rock_f = clamp(smoothstep(3.2, 6.5, h_far) + smoothstep(0.18, 0.45, slope_far) * 0.8 - w_snow_f, 0.0, 1.0);
		float w_grass_f = clamp(1.0 - w_rock_f - w_snow_f, 0.0, 1.0);
		vec3 alb_far = triplanar_sample(tex_grass_a, p, n, grass_scale) * w_grass_f;
		alb_far += triplanar_sample(tex_rock, p, n, grass_scale * 0.9) * w_rock_f;
		alb_far += triplanar_sample(tex_snow, p, n, grass_scale * 0.6) * w_snow_f;
		ALBEDO = alb_far;
		ROUGHNESS = 0.95;
		SPECULAR = 0.30;
		EMISSION = vec3(0.0);
	} else {
		NearResult nr = _terrain_near(p, n, COLOR.r, TIME, INV_VIEW_MATRIX);
		ALBEDO = nr.albedo;
		NORMAL = nr.normal_view;
		ROUGHNESS = nr.rough;
		SPECULAR = nr.spec;
		EMISSION = nr.glow;
	}
}

