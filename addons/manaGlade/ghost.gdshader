shader_type canvas_item;
// O fantasma do que o cenário encobre (TmwGhost): pinta só uma parte dos pixels,
// num padrão, e esses opacos. O padrão é preso ao mapa, e não ao desenho: onde
// dois se encostam, o fantasma do da frente cobre o do de trás, sem misturar as
// cores. Com paletas, leva também a tinta.

#include "res://addons/manaGlade/dye.gdshaderinc"

// A parte dos pixels pintados: 0.5 é o xadrez, 0.25 um pixel a cada quatro.
uniform float density : hint_range(0.0, 1.0, 0.0625) = 0.5;

// A ordem em que os pixels acendem (a matriz de Bayer 4 x 4).
const float ORDER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

varying vec2 mapPos;
varying vec4 vertexColor;

void vertex() {
	mapPos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vertexColor = COLOR;
}

void fragment() {
	ivec2 p = ivec2(floor(mapPos)) & ivec2(3);
	// o pixel translúcido (sombra, borda) fica de fora: pintado duas vezes, escureceria
	if (COLOR.a < 0.8 || ORDER[p.y * 4 + p.x] >= density * 16.0) {
		discard;
	}
	applyDye(texture(TEXTURE, UV), vertexColor.rgb, COLOR.rgb);
}
