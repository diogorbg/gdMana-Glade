shader_type spatial;
render_mode unshaded, cull_disabled;
// A tinta do TMW do dye.gdshaderinc (ver lá a regra), para um Sprite3D: o mesmo
// cálculo, com a textura num uniform (o material_override do Sprite3D não
// recebe a dele) e o recorte da transparência em 0,5 (alpha scissor), para a
// profundidade decidir quem fica na frente. O modulate do sprite vem no COLOR.
//
// A textura e as paletas são lidas cruas (sem source_color): a regra olha os
// valores de 0 a 255 do arquivo. Só a cor final vai para o linear do 3D.

uniform sampler2D textura : filter_nearest, repeat_disable;
uniform sampler2D palettes : filter_nearest, repeat_disable;
uniform int channels = 0;

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec4 c = texture(textura, UV);
	vec3 cor = c.rgb;
	vec3 v = round(c.rgb * 255.0);
	float cmax = max(v.r, max(v.g, v.b));
	float cmin = min(v.r, min(v.g, v.b));
	float sum = v.r + v.g + v.b;
	if (cmax > 0.0 && (cmin == cmax || (cmin == 0.0 && (sum == cmax || sum == 2.0 * cmax)))) {
		int i = int(v.r > 0.0) | (int(v.g > 0.0) << 1) | (int(v.b > 0.0) << 2);
		if ((channels & (1 << (i - 1))) != 0) {
			cor = texture(palettes, vec2((cmax + 0.5) / 256.0, (float(i - 1) + 0.5) / 7.0)).rgb;
		}
	}
	ALBEDO = linear(cor) * COLOR.rgb;
	ALPHA = c.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
