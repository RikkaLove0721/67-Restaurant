shader_type canvas_item;

// 主页底色: 左浅右深的蓝灰渐变, 顶部轻提亮, 右上标题区一团白色柔光.
// 参照曲率启动主页: 左侧留给 3D 预览, 右侧渐变加重托住文字.

void fragment() {
	vec2 uv = UV;
	float aspect = 16.0 / 9.0;
	vec3 left_col = vec3(0.933, 0.957, 0.975);
	vec3 right_col = vec3(0.788, 0.866, 0.925);
	float t = smoothstep(0.24, 1.0, uv.x);
	vec3 col = mix(left_col, right_col, t);
	col = mix(col, vec3(0.972, 0.983, 0.992), smoothstep(0.62, 0.0, uv.y) * 0.42);
	vec2 p = vec2(uv.x * aspect, uv.y);
	vec2 c = vec2(0.86 * aspect, 0.20);
	float d = distance(p, c);
	col = mix(col, vec3(1.0), smoothstep(0.46, 0.0, d) * 0.62);
	COLOR = vec4(col, 1.0);
}