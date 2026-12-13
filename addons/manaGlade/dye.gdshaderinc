// Tinta do TMW (como o normalDye do ManaVerse). Um pixel "puro" (cinza, só um
// canal ou dois canais iguais e o terceiro zerado) pertence ao canal dos
// componentes acesos: R, G, Y (R+G), B, M (R+B), C (G+B) ou W (os três). Se o
// canal tem paleta, o pixel vira a cor da paleta na posição da intensidade
// dele (o maior componente). Os outros pixels ficam como estão.
//
// As paletas são uma textura de 256 x 7: a linha i é o canal i + 1 (R = 0,
// W = 6) e a coluna é a intensidade. O bit i de channels liga a linha i.

uniform sampler2D palettes : filter_nearest, repeat_disable;
uniform int channels = 0;

// Troca o color pela cor da paleta, vezes o tint, se o pixel c da textura pertence
// a um canal com tinta.
void applyDye(vec4 c, vec3 tint, inout vec3 color) {
	vec3 v = round(c.rgb * 255.0);
	float cmax = max(v.r, max(v.g, v.b));
	float cmin = min(v.r, min(v.g, v.b));
	float sum = v.r + v.g + v.b;
	if (cmax > 0.0 && (cmin == cmax || (cmin == 0.0 && (sum == cmax || sum == 2.0 * cmax)))) {
		int i = int(v.r > 0.0) | (int(v.g > 0.0) << 1) | (int(v.b > 0.0) << 2);
		if ((channels & (1 << (i - 1))) != 0) {
			color = texture(palettes, vec2((cmax + 0.5) / 256.0, (float(i - 1) + 0.5) / 7.0)).rgb * tint;
		}
	}
}
