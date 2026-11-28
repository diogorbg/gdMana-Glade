shader_type canvas_item;
// Tinta do TMW (canal W do ManaVerse): o pixel cinza vira a cor da paleta na
// posição da intensidade dele. A paleta começa no preto (0) e tem as cores em
// k / N. Os pixels coloridos ficam como estão.

uniform sampler2D palette : filter_linear, repeat_disable;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float cmax = max(c.r, max(c.g, c.b));
	float cmin = min(c.r, min(c.g, c.b));
	if (cmax > 0.0 && cmax - cmin < 0.5 / 255.0) {
		COLOR.rgb = texture(palette, vec2(cmax, 0.5)).rgb;
	}
}
