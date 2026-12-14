shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// 三渲二：只保留"亮面 / 暗面"两阶硬边，天光做成不看方向的整块纯色。
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.45, 0.48, 0.78, 1.0);
uniform float shadow_level : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// 平面环境光：与法线无关，所以暗部是一整块纯色，这是去掉立体感的关键一步
	EMISSION = albedo.rgb * shadow_tint.rgb * shadow_level;
}

void light() {
	// 亮面全量、背光几乎为零，中间不给过渡带
	float lit = step(0.0, dot(NORMAL, LIGHT));
	// 阴影也二值化：阴影贴图用 PCF 模糊去抹 acne，这里再切回硬边。
	// 只对平行光成立（ATTENUATION 只剩阴影项）；以后加点光/聚光要改成
	// 单独拿阴影衰减，否则会把距离衰减也切成硬边。
	float shade = step(0.5, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * shade * (0.06 + 0.94 * lit) * 0.36;
}
