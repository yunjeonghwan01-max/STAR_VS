shader_type canvas_item;

// 사인 모양 궁극기 통: 텍스처 알파 = 사인 획. 아래에서부터 액체(liquid)가 fill만큼 차오르고, 물결이 출렁인다.
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec4 liquid : source_color = vec4(1.0);
uniform vec4 empty : source_color = vec4(1.0, 1.0, 1.0, 0.22);
// 1 = 가득 참: 밝게 맥동
uniform float full_glow = 0.0;

void fragment() {
	vec4 base = COLOR; // 텍스처(사인 획 알파) × modulate — 노드를 흐리게 하는 값이 살아 있도록 곱한다
	float wave = (sin(UV.x * 14.0 + TIME * 4.0) * 0.025 + sin(UV.x * 7.0 - TIME * 2.3) * 0.015) * step(0.001, fill) * step(fill, 0.999);
	vec4 c = UV.y > 1.0 - fill + wave ? liquid : empty;
	c.rgb = mix(c.rgb, vec3(1.0), full_glow * (0.15 + 0.2 * sin(TIME * 6.0)));
	COLOR = c * base;
}
