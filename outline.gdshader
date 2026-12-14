shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

// 反向外壳描边：翻掉正面，沿法线外扩一层纯黑背面 → 屏幕上就是一圈线。
//
// 坑：硬边法线的网格（树冠就是）每个面一份法线，同一条棱上两个面各往
// 各的方向外扩，壳在棱上裂开 → 剪影断成虚线。所以树这类网格额外烘了一份
// 「角度加权平均法线」进顶点色，这里优先用它做外扩方向。
// 没有这份数据的网格（BoxMesh 之类）保持 smooth_push = false，退回 NORMAL。
uniform vec4 color : source_color = vec4(0.03, 0.03, 0.06, 1.0);
uniform float width = 0.025;
uniform bool smooth_push = false;

void vertex() {
	// shortcut: 模型空间外扩，模型缩放会改变线宽；当前物体 scale 都是 1，
	// 换缩放物体要改成视空间算法
	vec3 dir = NORMAL;
	if (smooth_push) {
		vec3 n = COLOR.rgb * 2.0 - 1.0;
		// 没有顶点色的网格 COLOR 是纯白 → 解出来是 (1,1,1)，长度 1.73，直接丢掉
		if (abs(length(n) - 1.0) < 0.25) {
			dir = normalize(n);
		}
	}
	VERTEX += dir * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
