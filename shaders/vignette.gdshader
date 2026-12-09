shader_type canvas_item;
// Виньетка: затемняет края экрана. Накладывается поверх мира, под UI.

uniform float strength : hint_range(0.0, 1.0) = 0.85; // насколько тёмные края
uniform float inner : hint_range(0.0, 1.5) = 0.35;   // где начинается затемнение
uniform float outer : hint_range(0.0, 2.0) = 0.85;   // где затемнение максимально
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	float d = distance(UV, vec2(0.5));
	float v = smoothstep(inner, outer, d);
	COLOR = vec4(tint.rgb, v * strength);
}