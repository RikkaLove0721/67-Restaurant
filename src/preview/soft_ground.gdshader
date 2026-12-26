shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// 预览舞台地面: 一块边缘渐隐的浅蓝灰圆台, 承接人物与餐桌的软阴影.

uniform vec3 base_color : source_color = vec3(0.902, 0.933, 0.957);
uniform float fade_start = 2.8;
uniform float fade_end = 4.9;
uniform vec2 fade_center = vec2(-0.35, 0.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(world_pos.xz - fade_center);
	ALBEDO = base_color;
	ROUGHNESS = 0.96;
	SPECULAR = 0.08;
	ALPHA = 1.0 - smoothstep(fade_start, fade_end, d);
}